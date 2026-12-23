# DNS Filtering Rules

<cite>
**Referenced Files in This Document**
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [resolv.conf](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [prime.conf](file://system/etc/prime/prime.conf)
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
This document explains how Prime Harmattan OS prevents DNS leaks and blocks third-party DNS resolvers, including DNS over HTTPS (DoH). It focuses on the BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY settings, the third_party_dns.list format, integration with the local Unbound resolver and custom root hints, and practical guidance for managing exceptions, testing leak protection, and troubleshooting while preserving privacy.

## Project Structure
The DNS filtering system spans configuration files, a list builder, nftables rules, a local Unbound resolver, and a watchdog daemon that enforces loopback-only DNS resolution.

```mermaid
graph TB
subgraph "Firewall Lists"
L1["third_party_dns.list"]
L2["companies/*.list"]
L3["security_threats.list"]
BLD["build-lists.sh"]
end
subgraph "Generated Artifacts"
G1["generated/unbound-block.conf"]
G2["generated/nft-block.nft"]
end
subgraph "Firewall"
N1["prime-firewall.nft"]
C1["prime-firewall.conf"]
end
subgraph "Resolver"
U1["unbound.conf"]
R1["root.hints"]
R2["resolv.conf"]
R3["resolv.conf.prime"]
end
subgraph "Guard"
D1["prime-dnsguard.c"]
S1["prime-dnsguard.service"]
end
L1 --> BLD
L2 --> BLD
L3 --> BLD
BLD --> G1
BLD --> G2
C1 --> BLD
G2 --> N1
G1 --> U1
R2 --> D1
R3 --> D1
D1 --> R2
U1 --> R1
R2 --> U1
```

**Diagram sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

## Core Components
- BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY: Global toggles that enable blocking of external DNS endpoints and enforce use of the local Unbound resolver only.
- third_party_dns.list: A curated list of known public DNS and DoH endpoints (IPs and domains) to block.
- build-lists.sh: Compiles lists into Unbound sinkholes and nftables sets based on active firewall mode and company/block flags.
- prime-firewall.nft: Kernel-level enforcement that drops non-Unbound DNS traffic and packets to blocked IPs.
- unbound.conf: Local root-recursive resolver configured to query ICANN roots directly with DNSSEC trust anchors and no forward zones.
- prime-dnsguard: Watchdog that ensures /etc/resolv.conf always points to the local resolver and notifies the UI when it is tampered with.

Key behaviors:
- All outbound DNS (:53) and DoT (:853) are dropped unless owned by the unbound user; this blocks both plain DNS and encrypted DNS channels used by apps.
- Known third-party DNS IP ranges are explicitly blocked via nftables sets generated from third_party_dns.list.
- The resolver uses root hints and trust anchors to perform recursive resolution without delegating to any upstream resolver.

**Section sources**
- [prime-firewall.conf:10-13](file://firewall/etc/prime-firewall.conf#L10-L13)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Architecture Overview
The system combines multiple layers to prevent DNS leaks:

- Configuration layer: prime-firewall.conf enables global DNS protections and per-company toggles.
- List compilation: build-lists.sh reads third_party_dns.list and company/security lists, producing Unbound sinkhole entries and nftables sets.
- Enforcement layer: prime-firewall.nft drops all non-Unbound DNS and DoT traffic and blocks known third-party DNS IPs.
- Resolver layer: unbound.conf configures a local root-recursive resolver using root hints and DNSSEC trust anchors, with no forward zones.
- Guard layer: prime-dnsguard watches /etc/resolv.conf and restores the loopback-only resolver if any process changes it.

```mermaid
sequenceDiagram
participant App as "Application"
participant NF as "nftables (prime-firewall.nft)"
participant UB as "Unbound (unbound.conf)"
participant RH as "Root Hints"
participant DG as "prime-dnsguard"
participant RC as "/etc/resolv.conf"
App->>NF : Outbound DNS/DoT packet
NF-->>App : Drop (skuid != unbound or daddr in third-party set)
Note over NF : Blocks : 53/ : 853 and known DoH IPs
App->>RC : Resolve hostname
RC-->>UB : nameserver 127.0.0.1
UB->>RH : Recursive query via root hints
RH-->>UB : Signed responses
UB-->>App : Resolved result
DG->>RC : Monitor resolv.conf
DG-->>DG : Restore loopback resolver if changed
```

**Diagram sources**
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)
- [unbound.conf:51-63](file://firewall/etc/unbound/unbound.conf#L51-L63)
- [prime-dnsguard.c:182-193](file://system/daemons/prime-dnsguard.c#L182-L193)
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)

## Detailed Component Analysis

### Settings: BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY
- BLOCK_THIRD_PARTY_DNS=1 enables parsing of third_party_dns.list and inclusion of its CIDR/domain entries into generated artifacts.
- ENFORCE_UNBOUND_ONLY=1 signals intent to restrict all DNS to the local resolver; combined with nftables skuid checks, it ensures only the unbound user can send DNS/DoT.

These flags are consumed by the list builder and reflected in the generated nftables sets and Unbound sinkholes.

**Section sources**
- [prime-firewall.conf:10-13](file://firewall/etc/prime-firewall.conf#L10-L13)
- [build-lists.sh:16-28](file://firewall/lists/build-lists.sh#L16-L28)
- [build-lists.sh:94-96](file://firewall/lists/build-lists.sh#L94-L96)

### third_party_dns.list Format and DoH Identification
Format:
- Lines starting with # are comments.
- Supported entry types:
  - DOMAIN <name> — matches domain names resolved by Unbound sinkholes.
  - CIDR4 <ipv4/mask> — IPv4 address ranges to drop at the kernel level.
  - CIDR6 <ipv6/mask> — IPv6 address ranges to drop at the kernel level.

How DoH is identified:
- DoH endpoints are included as both IP addresses (CIDR4/CIDR6) and their associated domain names. Blocking the IPs covers direct connections, while blocking the domains ensures Unbound does not resolve them to allowed endpoints.
- Examples include Google Public DNS, Cloudflare DNS, Quad9, OpenDNS/Cisco Umbrella, AdGuard, and NextDNS.

```mermaid
flowchart TD
Start(["List Entry"]) --> Type{"Type?"}
Type --> |DOMAIN| Dom["Add to Unbound sinkhole list"]
Type --> |CIDR4| V4["Add to nftables IPv4 set"]
Type --> |CIDR6| V6["Add to nftables IPv6 set"]
Dom --> End(["Generated Artifacts"])
V4 --> End
V6 --> End
```

**Diagram sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:118-142](file://firewall/lists/build-lists.sh#L118-L142)

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)

### Integration with Unbound and Custom Root Hints
- unbound.conf binds to loopback interfaces and refuses remote access, ensuring only local processes can query it.
- It queries ICANN root servers directly using root-hints and validates responses with auto-trust-anchor-file, with no forward-zone directives.
- Private-address hardening and qname minimization reduce information leakage.
- The generated unbound-block.conf includes sinkholes for domains from third-party and company lists.

```mermaid
classDiagram
class UnboundConfig {
+interface 127.0.0.1
+interface : : 1
+port 53
+access-control allow loopback
+access-control refuse all
+root-hints "/etc/unbound/root.hints"
+auto-trust-anchor-file "/var/lib/unbound/root.key"
+include "/etc/prime-firewall/generated/unbound-block.conf"
}
class GeneratedBlockConf {
+local-zone always_nxdomain
}
UnboundConfig --> GeneratedBlockConf : "includes"
```

**Diagram sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)

### Kernel Enforcement: nftables Anti-DNS-Leak Rules
- Output chain policy is drop; essential bootstrap traffic (DHCP, NTP, WireGuard) is allowed.
- Only the unbound user may send DNS/DoT; all other processes’ attempts are logged and dropped.
- Known third-party DNS IPs are matched against generated sets and dropped.
- Corporate tracking CIDRs are also blocked.

```mermaid
flowchart TD
Pkt["Outbound Packet"] --> CheckSkuid{"skuid == unbound?"}
CheckSkuid --> |Yes| AllowDNS["Allow :53/:853"]
CheckSkuid --> |No| BlockDNS["Drop :53/:853 (log)"]
Pkt --> CheckThirdParty{"daddr in third-party set?"}
CheckThirdParty --> |Yes| BlockTP["Drop (log)"]
CheckThirdParty --> |No| Continue["Continue to corp/operator checks"]
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

**Section sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

### DNS Guard: Enforcing Loopback-Only Resolution
- prime-dnsguard periodically scans /etc/resolv.conf for non-loopback nameservers.
- If found, it atomically restores the canonical loopback-only file and notifies primed for UI events.
- Service runs with hardened systemd options and restarts automatically.

```mermaid
sequenceDiagram
participant Sys as "System"
participant DG as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant CAN as "resolv.conf.prime"
participant UI as "primed (UI)"
Sys->>DG : Start service
DG->>FS : Read nameserver lines
alt Foreign nameserver detected
DG->>CAN : Load canonical content
DG->>FS : Write atomic loopback-only file
DG->>UI : Notify event "Blocked third-party DNS"
else All loopback
DG->>DG : Sleep interval
end
```

**Diagram sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-dnsguard.c:182-193](file://system/daemons/prime-dnsguard.c#L182-L193)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

## Dependency Analysis
- prime-firewall.conf drives build-lists.sh behavior through variables like PRIME_FW_MODE, BLOCK_THIRD_PARTY_DNS, and per-company flags.
- build-lists.sh consumes third_party_dns.list and company/security lists to generate:
  - unbound-block.conf (domain sinkholes)
  - nft-block.nft (IP sets for v4/v6)
- prime-firewall.nft includes generated nft-block.nft and applies anti-leak rules.
- unbound.conf includes generated unbound-block.conf and relies on root.hints and trust anchors.
- prime-dnsguard depends on resolv.conf and resolv.conf.prime to maintain loopback-only resolution.

```mermaid
graph LR
CFG["prime-firewall.conf"] --> BL["build-lists.sh"]
TP["third_party_dns.list"] --> BL
CO["companies/*.list"] --> BL
ST["security_threats.list"] --> BL
BL --> UBCONF["unbound-block.conf"]
BL --> NFTCONF["nft-block.nft"]
NFTCONF --> NFT["prime-firewall.nft"]
UBCONF --> UNB["unbound.conf"]
RES["resolv.conf"] --> DG["prime-dnsguard"]
RESPRIME["resolv.conf.prime"] --> DG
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
- Unbound caching: message and RRset caches, prefetching, and serve-expired improve performance under strict isolation.
- Rate limiting: nftables rate-limits logging for DNS-leak and corporate-block events to avoid log storms.
- Minimal responses and qname minimization reduce payload size and metadata exposure.
- Keep third_party_dns.list concise; large lists increase nftables set size and memory usage.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide

Common issues and resolutions:
- DNS resolution fails after VPN/DHCP change:
  - Cause: /etc/resolv.conf was overwritten with a third-party resolver.
  - Resolution: Ensure prime-dnsguard is running; it will restore the loopback-only resolver and notify the UI. Verify resolv.conf contains nameserver 127.0.0.1.
  - Section sources
    - [prime-dnsguard.c:182-193](file://system/daemons/prime-dnsguard.c#L182-L193)
    - [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)

- Applications cannot reach services behind blocked corporate CIDRs:
  - Cause: Corporate IP ranges are blocked by default in strict mode.
  - Resolution: Use operator approval workflow to temporarily allow specific endpoints. Logs show "[PRIME-FW REQUEST]" for denied requests.
  - Section sources
    - [prime-firewall.nft:102-117](file://firewall/etc/nftables/prime-firewall.nft#L102-L117)

- DoH still leaking despite BLOCK_THIRD_PARTY_DNS:
  - Cause: Missing or outdated third_party_dns.list entries for new DoH endpoints.
  - Resolution: Add the DoH domain and IP ranges to third_party_dns.list and rebuild lists. Confirm nft sets and Unbound sinkholes are regenerated.
  - Section sources
    - [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
    - [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)

- DNSSEC validation failures:
  - Cause: Missing or stale trust anchor or root hints.
  - Resolution: Ensure root.hints and auto-trust-anchor-file paths exist and are readable by unbound. Verify unbound.conf includes these directives.
  - Section sources
    - [unbound.conf:51-63](file://firewall/etc/unbound/unbound.conf#L51-L63)

- Testing DNS leak protection:
  - Validate that nftables output chain has skuid-based DNS/DoT restrictions and third-party DNS sets.
  - Confirm Unbound has no forward-zone and uses root-hints.
  - Run verification checks that assert these properties.
  - Section sources
    - [verify-prime-os.ps1:152-164](file://tests/verify-prime-os.ps1#L152-L164)

- Managing DNS exceptions:
  - For temporary needs, approve specific endpoints via the Operator flow; they are added to operator_allowed sets with timeouts.
  - Avoid broad exceptions; prefer precise domain/IP allowances.
  - Section sources
    - [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
    - [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)

## Conclusion
Prime Harmattan OS enforces a zero-trust DNS posture by combining:
- Explicit blocking of known third-party DNS and DoH endpoints
- Kernel-level enforcement that allows only the local Unbound resolver to send DNS/DoT
- A local root-recursive resolver with DNSSEC trust anchors and no upstream delegation
- A watchdog that guarantees loopback-only resolution even under dynamic network changes

Together, BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY provide robust protection against DNS leaks while maintaining privacy and verifiability.

[No sources needed since this section summarizes without analyzing specific files]