# DNS Leak Protection Mechanisms

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [resolv.conf](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
- [test-firewall.sh](file://tests/test-firewall.sh)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
</cite>

## Table of Contents
1. [Introduction](#introduction)
2. [Project Structure](#project-structure)
3. [Core Components](#core-components)
4. [Architecture Overview](#architecture-overview)
5. [Detailed Component Analysis](#detailed-component-analysis)
6. [Dependency Analysis](#dependency-analysis)
7. [Performance Considerations](#performance-considerations)
8. [Troubleshooting Guide](#troubleshooting-guide)
9. [Conclusion](#conclusion)

## Introduction
This document explains how Prime Harmattan OS prevents DNS leaks by forcing all DNS resolution through the local Unbound resolver and blocking direct connections to third-party DNS servers. It covers the configuration flags BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY, the nftables rules that enforce routing through Unbound only, the packet filtering logic that blocks known third-party DNS endpoints, and guidance for testing, verifying enforcement, and troubleshooting failures.

## Project Structure
The DNS leak protection spans several layers:
- Firewall configuration and mode toggles
- nftables ruleset enforcing output policy and DNS-only access via Unbound
- Unbound configuration as a local root-recursive resolver with no external forwarders
- Build-time list compilation into Unbound sinkholes and nftables sets
- A daemon that enforces resolv.conf to always point to the local resolver

```mermaid
graph TB
subgraph "Firewall Config"
PFC["prime-firewall.conf"]
end
subgraph "Build-Time Lists"
TPL["third_party_dns.list"]
BLS["build-lists.sh"]
end
subgraph "Runtime Artifacts"
NFT["prime-firewall.nft"]
UBC["unbound-block.conf (generated)"]
end
subgraph "Resolver"
UNB["unbound.conf"]
end
subgraph "Enforcement"
DNG["prime-dnsguard.c"]
SVC["prime-dnsguard.service"]
RC["resolv.conf (locked to 127.0.0.1)"]
end
PFC --> BLS
TPL --> BLS
BLS --> NFT
BLS --> UBC
NFT --> UNB
UNB --> RC
DNG --> RC
SVC --> DNG
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [resolv.conf:1-3](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L3)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [resolv.conf:1-3](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L3)

## Core Components
- Configuration toggles:
  - BLOCK_THIRD_PARTY_DNS=1 enables building and applying third-party DNS blocklists.
  - ENFORCE_UNBOUND_ONLY=1 ensures only the unbound user may send DNS traffic on ports 53/853.
- nftables ruleset:
  - Default drop policy on output chain.
  - Only unbound is allowed to use UDP/TCP :53 and :853.
  - Known third-party DNS IPs are blocked via sets populated from lists.
- Unbound resolver:
  - Listens only on loopback interfaces.
  - Queries ICANN root servers directly; no forward-zone to external resolvers.
  - Includes generated sinkhole zones for blocked domains.
- resolv.conf guard:
  - prime-dnsguard watches /etc/resolv.conf and restores it to the loopback-only version if any non-loopback nameserver appears.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:29-113](file://system/daemons/prime-dnsguard.c#L29-L113)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

## Architecture Overview
The system uses a layered approach:
- Build time: build-lists.sh reads BLOCK_THIRD_PARTY_DNS and company/block lists to generate:
  - unbound-block.conf (local-zone sinkholes)
  - nft-block.nft (defines PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6)
- Runtime:
  - nftables applies a strict output policy, allowing only unbound to perform DNS and blocking known third-party DNS endpoints.
  - Unbound runs locally on loopback, performing recursive queries against root hints without delegating to external resolvers.
  - prime-dnsguard enforces resolv.conf to always point to 127.0.0.1.

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "Kernel nftables"
participant Unb as "Unbound (loopback)"
participant Root as "ICANN Root Servers"
participant Guard as "prime-dnsguard"
App->>OS : DNS query (UDP/TCP : 53 or DoT : 853)
OS->>OS : Check skuid == unbound?
alt Not unbound
OS-->>App : Drop + log "[PRIME-FW DNS-LEAK]"
else Unbound
OS->>Unb : Forward to 127.0.0.1 : 53
Unb->>Root : Recursive query (root-hints)
Root-->>Unb : Answer (DNSSEC validated)
Unb-->>App : Response
end
Note over Guard : Watches /etc/resolv.conf<br/>Restores to 127.0.0.1 if foreign nameserver found
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Detailed Component Analysis

### Configuration Flags: BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY
- BLOCK_THIRD_PARTY_DNS=1
  - Causes build-lists.sh to parse third_party_dns.list and include CIDR/DOMAIN entries into generated artifacts.
  - Results in nftables sets containing known third-party DNS endpoints and Unbound local-zone sinkholes for listed domains.
- ENFORCE_UNBOUND_ONLY=1
  - Combined with nftables output policy, this ensures only the unbound user can send DNS traffic on ports 53 and 853.
  - Any other process attempting to contact external DNS is dropped and logged.

These flags are read by build-lists.sh and influence both Unbound and nftables generation.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)

### nftables Rules Enforcing DNS Through Unbound Only
Key behaviors:
- Output chain default policy is drop.
- Essential bootstrap traffic (DHCP, NTP, WireGuard) is allowed.
- Only packets originating from the unbound user are permitted on UDP/TCP :53 and :853.
- All outbound packets to known third-party DNS addresses are dropped (including DoH/DoQ destinations).
- Corporate tracking CIDRs and STUN ports are also blocked.
- Operator-approved endpoints are accepted via dynamic sets.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> Policy{"Default policy?"}
Policy --> |Drop| End([Dropped])
Policy --> |Check skuid| Skuid{"skuid == unbound?"}
Skuid --> |No| PortCheck{"dst port in {53,853}?"}
PortCheck --> |Yes| LogDrop["Log '[PRIME-FW DNS-LEAK]' and drop"]
PortCheck --> |No| ThirdParty{"dst in third_party_dns_v4/v6?"}
ThirdParty --> |Yes| LogDrop2["Log '[PRIME-FW 3P-DNS]' and drop"]
ThirdParty --> |No| CorpBlock{"dst in blocked_company_v4/v6?"}
CorpBlock --> |Yes| LogDrop3["Log '[PRIME-FW CORP-BLOCK]' and drop"]
CorpBlock --> |No| Operator{"dst in operator_allowed_v4/v6?"}
Operator --> |Yes| Allow["Accept"]
Operator --> |No| RequestLog["Log '[PRIME-FW REQUEST]' and drop"]
Skuid --> |Yes| Allow
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

**Section sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

### Packet Filtering Logic Against Known Third-Party DNS
- The third_party_dns.list contains IP ranges and domain names for major public DNS providers.
- build-lists.sh compiles these into:
  - nft-block.nft defines sets PRIME_DNS_BLOCK_V4 and PRIME_DNS_BLOCK_V6 used by nftables.
  - unbound-block.conf adds local-zone always_nxdomain entries for listed domains.
- nftables drops all traffic destined to those IPs regardless of protocol (including DoH/DoQ), preventing bypasses even when apps attempt alternative DNS protocols.

```mermaid
flowchart TD
LStart(["List Parser"]) --> ReadTPL["Read third_party_dns.list"]
ReadTPL --> ParseEntries["Parse DOMAIN/CIDR4/CIDR6"]
ParseEntries --> GenNFT["Generate nft-block.nft sets"]
ParseEntries --> GenUB["Generate unbound-block.conf zones"]
GenNFT --> ApplyNFT["Apply to nftables sets"]
GenUB --> IncludeUB["Include in unbound.conf"]
```

**Diagram sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:56-145](file://firewall/lists/build-lists.sh#L56-L145)
- [prime-firewall.nft:10-23](file://firewall/etc/nftables/prime-firewall.nft#L10-L23)
- [unbound.conf:61-63](file://firewall/etc/unbound/unbound.conf#L61-L63)

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:56-145](file://firewall/lists/build-lists.sh#L56-L145)
- [prime-firewall.nft:10-23](file://firewall/etc/nftables/prime-firewall.nft#L10-L23)
- [unbound.conf:61-63](file://firewall/etc/unbound/unbound.conf#L61-L63)

### resolv.conf Enforcement via prime-dnsguard
- prime-dnsguard periodically scans /etc/resolv.conf for any non-loopback nameserver.
- If found, it atomically replaces the file with the canonical loopback-only version and notifies primed for event logging.
- systemd service ensures the daemon restarts automatically and runs with hardened privileges.

```mermaid
sequenceDiagram
participant Watcher as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant Canonical as "resolv.conf.prime"
participant Primed as "primed IPC"
Watcher->>FS : Read nameservers
alt Foreign nameserver detected
Watcher->>Canonical : Load loopback-only template
Watcher->>FS : Write atomic restore
Watcher->>Primed : Notify "Blocked third-party DNS ... restored 127.0.0.1"
else Loopback-only
Watcher->>Watcher : No action
end
```

**Diagram sources**
- [prime-dnsguard.c:29-113](file://system/daemons/prime-dnsguard.c#L29-L113)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [prime-dnsguard.c:29-113](file://system/daemons/prime-dnsguard.c#L29-L113)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

## Dependency Analysis
- prime-firewall.conf drives build-lists.sh behavior (BLOCK_THIRD_PARTY_DNS, ENFORCE_UNBOUND_ONLY, per-company toggles).
- build-lists.sh consumes third_party_dns.list and company/security lists to produce:
  - unbound-block.conf (included by unbound.conf)
  - nft-block.nft (included by prime-firewall.nft)
- prime-firewall.nft enforces:
  - Only unbound can use :53/:853
  - Blocks known third-party DNS endpoints
  - Drops corporate tracking CIDRs and STUN probes
- unbound.conf configures a local root-recursive resolver with no external forwarders and includes generated sinkholes.
- prime-dnsguard enforces resolv.conf to always point to 127.0.0.1.

```mermaid
graph LR
CFG["prime-firewall.conf"] --> BL["build-lists.sh"]
TPL["third_party_dns.list"] --> BL
BL --> NFT["nft-block.nft"]
BL --> UBC["unbound-block.conf"]
NFT --> FW["prime-firewall.nft"]
UBC --> UB["unbound.conf"]
FW --> NET["Kernel nftables"]
UB --> RES["Local Unbound"]
DNG["prime-dnsguard"] --> RESO["resolv.conf"]
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Performance Considerations
- Unbound tuning:
  - Caching (msg-cache-size, rrset-cache-size), prefetch, serve-expired, minimal-responses, and ratelimit improve performance under load.
- nftables efficiency:
  - Sets with interval and auto-merge reduce lookup overhead.
  - Rate-limited logging avoids excessive I/O while still capturing anomalies.
- System hardening:
  - prime-dnsguard runs with restricted privileges and limited system calls, reducing overhead and attack surface.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- DNS resolution fails entirely:
  - Verify Unbound is running and listening on 127.0.0.1:53.
  - Ensure root.hints and trust anchor files exist and are readable by unbound.
  - Confirm unbound.conf does not contain forward-zone directives pointing to external resolvers.
- Applications cannot resolve despite correct settings:
  - Check that nftables output chain policy is drop and only unbound is allowed on :53/:853.
  - Validate that third-party DNS IPs are present in the generated nft-block.nft sets.
  - Ensure prime-dnsguard is active and has restored resolv.conf to 127.0.0.1.
- Unexpected blocks:
  - Review logs for prefixes [PRIME-FW DNS-LEAK], [PRIME-FW 3P-DNS], [PRIME-FW CORP-BLOCK], and [PRIME-FW REQUEST].
  - If legitimate services are blocked, add operator-approved endpoints via the operator_allowed sets or adjust allowlist entries.
- Testing and verification:
  - Run test-firewall.sh to validate generated artifacts and syntax.
  - Use verify-prime-os.ps1 assertions to confirm nftables rules and Unbound configuration meet expectations.

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)
- [verify-prime-os.ps1:152-177](file://tests/verify-prime-os.ps1#L152-L177)

## Conclusion
Prime Harmattan OS enforces DNS leak protection through coordinated configuration, build-time list compilation, kernel-level packet filtering, and runtime enforcement:
- BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY ensure only the local Unbound resolver performs DNS and that known third-party endpoints are blocked.
- nftables rules enforce a strict output policy, permitting only unbound to use DNS ports and dropping all other attempts.
- Unbound operates as a local root-recursive resolver with no external forwarders, including generated sinkholes for blocked domains.
- prime-dnsguard guarantees resolv.conf remains locked to the loopback resolver.
Together, these mechanisms provide robust protection against DNS leaks and unauthorized network access, with clear paths for testing, verification, and troubleshooting.

[No sources needed since this section summarizes without analyzing specific files]