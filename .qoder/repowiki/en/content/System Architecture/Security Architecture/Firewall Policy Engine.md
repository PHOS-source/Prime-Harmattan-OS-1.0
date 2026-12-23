# Firewall Policy Engine

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [primed.c](file://system/daemons/primed.c)
- [prime.conf](file://system/etc/prime/prime.conf)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains the Prime Firewall policy engine that implements defense-in-depth network security for Prime Harmattan OS. It covers:
- Four operational modes and their behaviors for DNS requests and network packets
- The policy decision matrix used to allow, block, or prompt for operator approval
- The nftables rule generation system that compiles high-level policies into kernel-level firewall rules
- Configuration parameters for per-company blocking toggles, third-party DNS enforcement, and encryption settings
- Logging prefixes for DNS leaks, corporate blocks, and app requests
- Example configurations for different security postures
- Integration with the Unbound DNS resolver

## Project Structure
The firewall subsystem is organized around configuration, list compilation, kernel rules, and a local DNS resolver:
- Configuration: firewall mode, company toggles, DNS enforcement, logging, and encryption
- List compilation: builds Unbound sinkholes and nftables sets from domain/CIDR lists
- Kernel rules: nftables table with anti-DNS-leak, third-party DNS drops, corporate CIDR drops, and operator-gated output
- Local resolver: Unbound configured as a root-recursive DNSSEC resolver bound to loopback only
- Guard service: ensures resolv.conf always points to the local resolver
- UI panel: shows pending requests and allows the operator to approve or deny them

```mermaid
graph TB
subgraph "Configuration"
C1["prime-firewall.conf"]
C2["allowlist.conf"]
end
subgraph "List Compilation"
L1["build-lists.sh"]
L2["third_party_dns.list"]
L3["companies/*.list"]
end
subgraph "Generated Artifacts"
G1["generated/unbound-block.conf"]
G2["generated/nft-block.nft"]
end
subgraph "Kernel & Resolver"
K1["nftables prime-firewall.nft"]
U1["unbound.conf"]
end
subgraph "Guard & Services"
S1["prime-dnsguard.c"]
S2["prime-firewall.service"]
S3["prime-dnsguard.service"]
end
C1 --> L1
C2 --> L1
L2 --> L1
L3 --> L1
L1 --> G1
L1 --> G2
G2 --> K1
G1 --> U1
S2 --> K1
S3 --> S1
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Core Components
- Operational modes: strict, balanced, audit, panic
- Policy decision matrix: allow, block, or prompt based on application state and request type
- nftables rule generation: compile high-level policies into kernel rules
- Unbound integration: root-recursive DNSSEC resolver with zero third-party DNS
- Logging: distinct prefixes for DNS leaks, corporate blocks, and app requests
- Encryption settings: OS volume encryption and encrypted DNS flag

Key configuration parameters include:
- PRIME_FW_MODE
- BLOCK_THIRD_PARTY_DNS, ENFORCE_UNBOUND_ONLY
- Per-company toggles: BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE
- PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, ALLOW_ONLY_OPERATOR_APPROVED
- PRIME_ENCRYPTION, PRIME_ENCRYPTION_CIPHER, PRIME_ENCRYPTION_KDF, ENCRYPT_DNS
- LOG_DROPPED_PACKETS and log prefixes for DNS leak, corporate block, and request

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Architecture Overview
The firewall enforces defense-in-depth across three layers:
- DNS layer: Unbound resolves via ICANN roots with DNSSEC; no third-party resolvers are allowed
- Kernel layer: nftables blocks non-Unbound DNS, known third-party DNS endpoints, and corporate tracking CIDRs
- Operator gate: every other outbound packet is logged and dropped until approved by the operator

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "Linux Kernel (nftables)"
participant Unb as "Unbound (127.0.0.1 : 53)"
participant Root as "ICANN Root Servers"
participant UI as "Prime Operator UI"
App->>OS : Outbound DNS / TCP / UDP
OS->>OS : Check skuid and destination
alt Non-Unbound DNS or third-party DNS
OS-->>App : Drop + log "[PRIME-FW DNS-LEAK]" or "[PRIME-FW 3P-DNS]"
else Corporate CIDR
OS-->>App : Drop + log "[PRIME-FW CORP-BLOCK]"
else Operator-approved or wg0
OS-->>App : Accept
else Other outbound
OS-->>UI : Log "[PRIME-FW REQUEST]" and wait
UI-->>OS : Allow host -> add to operator_allowed set
OS-->>App : Accept
end
App->>Unb : DNS query (only Unbound process may send DNS)
Unb->>Root : Recursive DNSSEC query
Root-->>Unb : Signed response
Unb-->>App : Resolved answer
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Detailed Component Analysis

### Operational Modes and Decision Matrix
Modes define how the firewall treats DNS and network packets:
- Strict: Every DNS request and network packet requires operator approval
- Balanced: Open apps, Messages, and Mail can send/receive; closed apps ask the operator
- Audit: Open apps are allowed and logged; closed apps and Messages/Mail ask the operator
- Panic: All DNS and network packets blocked except loopback and essential services

Decision logic considers:
- Application state (open vs closed)
- Request type (DNS vs general packet)
- Destination (third-party DNS, corporate CIDR, operator-approved)
- Mode-specific auto-allow rules

```mermaid
flowchart TD
Start(["Request Received"]) --> Mode{"Mode?"}
Mode --> |strict| Ask["Prompt Operator"]
Mode --> |balanced| CheckOpen{"App open or Messages/Mail?"}
CheckOpen --> |Yes| Allow["Allow"]
CheckOpen --> |No| Ask
Mode --> |audit| CheckAudit{"App open?"}
CheckAudit --> |Yes| AllowLog["Allow and Log"]
CheckAudit --> |No| Ask
Mode --> |panic| BlockAll["Block all except essentials"]
Ask --> Decide{"Operator chooses"}
Decide --> |Allow| AddAllowed["Add to operator_allowed set"]
Decide --> |Block| Drop["Drop and Log"]
AddAllowed --> End(["Accept"])
Allow --> End
AllowLog --> End
BlockAll --> End
Drop --> End
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

### nftables Rule Generation System
The build script compiles high-level policies into:
- Unbound sinkhole entries for domains
- nftables defines for DNS and corporate CIDR blocks

Inputs:
- third_party_dns.list (known public DNS endpoints)
- companies/*.list (tracking domains and CIDRs)
- allowlist.conf (exemptions)
- prime-firewall.conf (mode and toggles)

Outputs:
- generated/unbound-block.conf (local-zone always_nxdomain entries)
- generated/nft-block.nft (define sets for DNS and corporate blocks)

```mermaid
flowchart TD
A["prime-firewall.conf"] --> B["build-lists.sh"]
C["third_party_dns.list"] --> B
D["companies/*.list"] --> B
E["allowlist.conf"] --> B
B --> F["generated/unbound-block.conf"]
B --> G["generated/nft-block.nft"]
G --> H["prime-firewall.nft includes"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Unbound DNS Integration
Unbound is configured as a hardened, root-recursive resolver:
- Bound to loopback only (127.0.0.1 and ::1)
- DNSSEC enabled with root hints and trust anchor
- Privacy hardening (hide identity/version, qname minimization, aggressive NSEC)
- No forward-zone to external resolvers
- Includes generated sinkhole list

```mermaid
graph LR
Apps["Applications"] --> |DNS queries| Unb["Unbound (127.0.0.1:53)"]
Unb --> Roots["ICANN Root Servers"]
Unb --> Sink["Local Zones (always_nxdomain)"]
Sink --> Blocked["Blocked Domains"]
```

**Diagram sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### DNS Guard Service
The DNS guard ensures resolv.conf always points to the local resolver:
- Scans resolv.conf for foreign nameservers
- Restores canonical loopback-only resolver
- Notifies primed for event display

```mermaid
sequenceDiagram
participant Sys as "System"
participant Guard as "prime-dnsguard"
participant File as "/etc/resolv.conf"
participant Primed as "primed"
Sys->>Guard : Start service
loop Every interval
Guard->>File : Read nameserver entries
alt Foreign nameserver found
Guard->>File : Restore canonical loopback resolver
Guard->>Primed : Notify event
else All loopback
Guard->>Guard : Continue monitoring
end
end
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### Operator Approval Flow
When a packet matches the operator gate:
- The firewall logs with prefix "[PRIME-FW REQUEST]"
- The UI displays the pending request
- The operator selects Allow or Block
- On Allow, the destination is added to operator_allowed_v4/v6 with a timeout
- On Block, the packet is dropped

```mermaid
sequenceDiagram
participant App as "Application"
participant NF as "nftables output chain"
participant UI as "Firewall Panel"
participant Set as "operator_allowed sets"
App->>NF : Outbound packet
NF-->>UI : Log "[PRIME-FW REQUEST]" and show request
UI->>Set : Allow -> add IP/host with timeout
Set-->>NF : Approved endpoint
NF-->>App : Accept
UI->>NF : Block -> drop
NF-->>App : Drop
```

**Diagram sources**
- [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)
- [FirewallPanel.qml:163-175](file://ui/qml/components/FirewallPanel.qml#L163-L175)

**Section sources**
- [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)
- [FirewallPanel.qml:163-175](file://ui/qml/components/FirewallPanel.qml#L163-L175)

### Logging System
Distinct log prefixes categorize events:
- DNS leaks: "[PRIME-FW DNS-LEAK]"
- Third-party DNS attempts: "[PRIME-FW 3P-DNS]"
- Corporate blocks: "[PRIME-FW CORP-BLOCK]"
- STUN/WebRTC probes: "[PRIME-FW STUN]"
- Operator requests: "[PRIME-FW REQUEST]"

Rate limiting is applied to logs to prevent flooding.

**Section sources**
- [prime-firewall.conf:33-38](file://firewall/etc/prime-firewall.conf#L33-L38)
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)

### Configuration Parameters
Key parameters for policy control:
- PRIME_FW_MODE: strict | balanced | audit | panic
- BLOCK_THIRD_PARTY_DNS: enforce zero third-party DNS
- ENFORCE_UNBOUND_ONLY: require local resolver
- Per-company toggles: BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE
- PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, ALLOW_ONLY_OPERATOR_APPROVED
- PRIME_ENCRYPTION, PRIME_ENCRYPTION_CIPHER, PRIME_ENCRYPTION_KDF, ENCRYPT_DNS
- LOG_DROPPED_PACKETS and log prefixes

These values influence list compilation and runtime behavior.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)

### Example Policy Configurations
Security posture examples:
- Maximum privacy: strict mode, all company blocks enabled, third-party DNS blocked, operator prompts for all app packets
- Balanced productivity: balanced mode, open apps allowed, Messages/Mail allowed when open, third-party DNS blocked
- Audit trail: audit mode, open apps allowed and logged, closed apps prompted, third-party DNS blocked
- Emergency lockdown: panic mode, all DNS and packets blocked except loopback and essential services

These configurations are controlled via prime-firewall.conf and reflected in the UI.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Dependency Analysis
Component relationships:
- prime-firewall.conf drives build-lists.sh behavior
- build-lists.sh generates unbound-block.conf and nft-block.nft
- prime-firewall.nft includes generated nft-block.nft
- unbound.conf includes generated unbound-block.conf
- prime-firewall.service loads nftables rules early in boot
- prime-dnsguard.service ensures resolv.conf stays local

```mermaid
graph TB
Conf["prime-firewall.conf"] --> Build["build-lists.sh"]
TP["third_party_dns.list"] --> Build
Corp["companies/*.list"] --> Build
Allow["allowlist.conf"] --> Build
Build --> UConf["unbound-block.conf"]
Build --> NConf["nft-block.nft"]
NConf --> NF["prime-firewall.nft"]
UConf --> UB["unbound.conf"]
FWService["prime-firewall.service"] --> NF
DGService["prime-dnsguard.service"] --> DG["prime-dnsguard.c"]
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Performance Considerations
- Rate-limited logging prevents log storms during bursts
- nftables sets use interval and auto-merge for efficient matching
- Unbound caches responses and prefetches keys to reduce latency
- Minimal resolver exposure (loopback only) reduces attack surface
- Early boot loading of nftables rules ensures immediate protection

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and checks:
- Verify generated artifacts exist and contain expected entries
- Ensure unbound.conf does not configure third-party forward-zone
- Validate nftables syntax before applying rules
- Confirm resolv.conf points to 127.0.0.1 and is restored by prime-dnsguard
- Check log prefixes for DNS leaks, corporate blocks, and operator requests

Verification steps:
- Run the test script to build and validate generated files
- Inspect nftables syntax using nft -c
- Confirm Unbound sinkhole entries for known domains

**Section sources**
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Conclusion
The Prime Firewall policy engine provides layered defense through:
- Zero third-party DNS enforcement via Unbound and nftables
- Granular operator control over app traffic
- Configurable per-company blocking and logging
- Robust integration with system services and UI

This design balances security, privacy, and usability while maintaining clear visibility into network activity.

[No sources needed since this section summarizes without analyzing specific files]