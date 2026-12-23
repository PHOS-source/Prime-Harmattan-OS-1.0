# Firewall Policy Modes

<cite>
**Referenced Files in This Document**
- [firewall/README.md](file://firewall/README.md)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [firewall/etc/nftables/prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [system/daemons/primed.c](file://system/daemons/primed.c)
- [system/daemons/prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [firewall/etc/unbound/unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [ui/qml/components/FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [tests/test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains the four firewall policy modes in Prime Firewall: strict, balanced, audit, and panic. It describes how each mode affects DNS resolution, network packets, and app behavior; provides practical usage scenarios; outlines security implications; and offers guidance on switching between modes while balancing privacy and usability.

## Project Structure
Prime Firewall is implemented across configuration files, kernel rules, system daemons, and a UI panel:
- Configuration defines default mode and toggles for DNS enforcement, company blocking, and logging.
- Kernel nftables rules enforce zero third-party DNS leaks, block known corporate CIDRs, and gate outbound traffic through operator-approved sets.
- System daemons manage mode changes, persist settings, and protect the local resolver.
- The UI presents mode selection, pending requests, and company block controls.

```mermaid
graph TB
subgraph "User Interface"
FWUI["FirewallPanel.qml"]
end
subgraph "System Services"
PRIMED["primed (mode control)"]
DNSGUARD["prime-dnsguard (resolv.conf guard)"]
end
subgraph "DNS Layer"
UNBOUND["Unbound (local recursive)"]
RESOLV["/etc/resolv.conf"]
end
subgraph "Kernel Network Stack"
NFTABLES["nftables ruleset"]
end
FWUI --> PRIMED
PRIMED --> NFTABLES
PRIMED --> UNBOUND
DNSGUARD --> RESOLV
RESOLV --> UNBOUND
UNBOUND --> NFTABLES
```

**Diagram sources**
- [ui/qml/components/FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [system/daemons/primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [system/daemons/prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:10-118](file://firewall/etc/nftables/prime-firewall.nft#L10-L118)

**Section sources**
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [system/daemons/primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [system/daemons/prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [ui/qml/components/FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

## Core Components
- Mode definitions and defaults are declared in the firewall configuration file.
- The primed daemon validates and applies mode changes via the prime-firewall CLI, then persists the selected mode.
- The nftables ruleset enforces DNS leak prevention, corporate telemetry blocking, and operator-gated outbound access.
- Unbound runs as a local recursive resolver with DNSSEC and QNAME minimization, configured to never forward to third-party resolvers.
- The UI exposes mode buttons, request approvals, and company block toggles.

Key responsibilities:
- primed: validate mode, invoke prime-firewall, update config, emit events.
- prime-dnsguard: ensure /etc/resolv.conf always points to the local resolver.
- nftables: drop unauthorized DNS, DoH/DoT, corporate CIDRs, and log gated requests.
- Unbound: perform root-recursive DNS with privacy hardening.
- UI: present modes, pending requests, and allow/block actions.

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [system/daemons/primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [ui/qml/components/FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Architecture Overview
The firewall operates at two layers:
- DNS layer: Unbound resolves domains locally using ICANN roots and DNSSEC; third-party DNS is blocked at both resolv.conf and kernel level.
- Packet layer: nftables drops unauthorized DNS, DoH/DoT, corporate tracking ranges, and logs/approves all other outbound traffic based on the active mode.

```mermaid
sequenceDiagram
participant App as "App"
participant OS as "Linux Kernel"
participant NFT as "nftables"
participant U as "Unbound"
participant P as "primed"
participant UI as "FirewallPanel"
App->>OS : Outbound DNS or packet
OS->>NFT : Output hook evaluation
alt DNS port 53/853 or DoH to known providers
NFT-->>App : Drop (DNS-LEAK / 3P-DNS)
else Corporate CIDR
NFT-->>App : Drop (CORP-BLOCK)
else Operator-approved set
NFT-->>App : Accept
else Other outbound
NFT-->>P : Log "[PRIME-FW REQUEST]" and drop
P->>UI : Show pending request
UI-->>P : Allow or Block
alt Allow
P->>NFT : Add address to operator_allowed_v[4|6]
NFT-->>App : Accept
else Block
NFT-->>App : Drop
end
end
```

**Diagram sources**
- [firewall/etc/nftables/prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [system/daemons/primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [ui/qml/components/FirewallPanel.qml:122-179](file://ui/qml/components/FirewallPanel.qml#L122-L179)

## Detailed Component Analysis

### Mode Definitions and Behavior
- Strict: Every DNS request and network packet requires explicit approval from the Prime Operator.
- Balanced: Open apps, Messages, and Mail can send/receive without prompting; closed apps prompt the operator.
- Audit: Open apps are allowed and logged; closed apps and Messages/Mail prompt the operator.
- Panic: All DNS requests and network packets are blocked except loopback.

These behaviors are documented in the firewall README and mirrored in the UI descriptions.

Practical examples:
- Use strict when you want full operator control over every connection.
- Use balanced for daily use where open apps work seamlessly but background activity still prompts.
- Use audit to observe and log open-app traffic while retaining control over sensitive apps.
- Use panic during travel or high-risk environments to completely cut off network access.

Security implications:
- Strict maximizes privacy by requiring explicit consent for all traffic.
- Balanced improves usability while still protecting against unsolicited background connections.
- Audit adds visibility and logging, useful for incident analysis.
- Panic eliminates exposure but may break essential services until exceptions are added.

Performance considerations:
- Strict and audit increase operator interactions and logging overhead.
- Balanced reduces prompts for foreground apps, improving responsiveness.
- Panic has minimal runtime cost but prevents all networking.

Switching modes:
- Via UI: select a mode button in the Firewall panel.
- Via system: primed validates the mode, invokes prime-firewall, and persists PRIME_FW_MODE.

**Section sources**
- [firewall/README.md:17-26](file://firewall/README.md#L17-L26)
- [firewall/etc/prime-firewall.conf:1-7](file://firewall/etc/prime-firewall.conf#L1-L7)
- [ui/qml/components/FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [system/daemons/primed.c:189-221](file://system/daemons/primed.c#L189-L221)

### DNS Enforcement and Leak Prevention
- /etc/resolv.conf is guarded to always point to the local resolver (127.0.0.1).
- Unbound performs root-recursive queries with DNSSEC and QNAME minimization.
- nftables blocks outbound UDP/TCP port 53 and DoT 853 for any process other than unbound.
- Known third-party DNS and DoH IPs are dropped on port 443.

Impact per mode:
- All modes enforce zero third-party DNS leakage.
- In panic, even local DNS may be effectively unusable depending on upstream reachability; however, loopback remains accepted.
- In strict/balanced/audit, operator approval gates non-local DNS beyond what Unbound handles.

Operational safeguards:
- prime-dnsguard monitors resolv.conf and restores the canonical loopback-only version if tampered with.
- Tests verify that no third-party forward-zone exists and that generated lists contain expected entries.

**Section sources**
- [system/daemons/prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:86-100](file://firewall/etc/nftables/prime-firewall.nft#L86-L100)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Packet Gating and Operator Approval
- The output chain uses a default drop policy.
- Essential bootstrap traffic (DHCP, NTP, WireGuard) is accepted.
- Corporate CIDRs and STUN ports are dropped.
- Operator-approved addresses are accepted; all other outbound traffic is logged and dropped, surfacing a pending request for approval.

Mode effects on packets:
- Strict: every packet prompts unless explicitly approved.
- Balanced: open apps, Messages, and Mail bypass prompts; others prompt.
- Audit: open apps are allowed and logged; others prompt.
- Panic: all packets blocked (loopback exception).

Approval flow:
- When a packet is gated, primed surfaces a pending request in the UI.
- On Allow, the destination address is added to operator_allowed_v4/v6 with a one-hour timeout.
- On Block, the packet is dropped.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> CheckDNS["Is it DNS/DoT/DoH?"]
CheckDNS --> |Yes| BlockDNS["Drop (DNS-LEAK / 3P-DNS)"]
CheckDNS --> |No| CheckCorp["Destination in corporate CIDR?"]
CheckCorp --> |Yes| BlockCorp["Drop (CORP-BLOCK)"]
CheckCorp --> |No| CheckApproved["In operator_allowed set?"]
CheckApproved --> |Yes| Accept["Accept"]
CheckApproved --> |No| LogRequest["Log '[PRIME-FW REQUEST]' and drop"]
LogRequest --> Prompt["Show pending request in UI"]
Prompt --> Decision{"Allow or Block?"}
Decision --> |Allow| AddSet["Add to operator_allowed_v[4|6]"]
AddSet --> Accept
Decision --> |Block| Drop["Drop"]
```

**Diagram sources**
- [firewall/etc/nftables/prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [ui/qml/components/FirewallPanel.qml:122-179](file://ui/qml/components/FirewallPanel.qml#L122-L179)
- [system/daemons/primed.c:391-407](file://system/daemons/primed.c#L391-L407)

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [ui/qml/components/FirewallPanel.qml:122-179](file://ui/qml/components/FirewallPanel.qml#L122-L179)
- [system/daemons/primed.c:391-407](file://system/daemons/primed.c#L391-L407)

### UI Integration and User Workflow
- The Firewall panel displays the current mode and provides buttons for strict, balanced, audit, and panic.
- A description text updates to explain the selected mode’s behavior.
- Pending requests appear with Allow/Block actions; counts reflect waiting decisions.
- Company block toggles let users enable/disable blocking for specific vendors.

Workflow:
- Select a mode to change policy.
- Review pending requests and approve or deny them.
- Adjust company blocks to refine telemetry filtering.

**Section sources**
- [ui/qml/components/FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [ui/qml/components/FirewallPanel.qml:122-179](file://ui/qml/components/FirewallPanel.qml#L122-L179)
- [ui/qml/components/FirewallPanel.qml:183-217](file://ui/qml/components/FirewallPanel.qml#L183-L217)

## Dependency Analysis
- primed depends on the prime-firewall executable to apply mode changes and on the firewall configuration file to persist PRIME_FW_MODE.
- nftables rules depend on generated blocklists and operator-approved sets.
- Unbound depends on root hints and trust anchors; its configuration includes compiled blocklists for sinkholing.
- prime-dnsguard depends on resolv.conf and communicates with primed to report remediation.

```mermaid
graph LR
PRIMED["primed"] --> CLI["prime-firewall CLI"]
PRIMED --> CONF["prime-firewall.conf"]
CLI --> NFT["nftables ruleset"]
NFT --> SETS["operator_allowed_v[4|6]"]
UNBOUND["Unbound"] --> BLOCKCONF["unbound-block.conf"]
DNSGUARD["prime-dnsguard"] --> RESOLV["/etc/resolv.conf"]
RESOLV --> UNBOUND
```

**Diagram sources**
- [system/daemons/primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/etc/nftables/prime-firewall.nft:10-52](file://firewall/etc/nftables/prime-firewall.nft#L10-L52)
- [firewall/etc/unbound/unbound.conf:51-63](file://firewall/etc/unbound/unbound.conf#L51-L63)
- [system/daemons/prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

**Section sources**
- [system/daemons/primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/etc/nftables/prime-firewall.nft:10-52](file://firewall/etc/nftables/prime-firewall.nft#L10-L52)
- [firewall/etc/unbound/unbound.conf:51-63](file://firewall/etc/unbound/unbound.conf#L51-L63)
- [system/daemons/prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

## Performance Considerations
- Logging rate limits reduce overhead for high-volume events.
- Unbound caching and prefetch minimize repeated lookups.
- Strict and audit modes increase operator interactions and log volume; expect more UI prompts and higher log throughput.
- Balanced mode reduces prompts for foreground apps, improving perceived performance.
- Panic mode avoids network I/O entirely, minimizing latency but disabling connectivity.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No DNS resolution: Ensure /etc/resolv.conf points to 127.0.0.1; prime-dnsguard will restore it automatically if modified.
- Blocked legitimate sites: Approve pending requests in the UI or add destinations to operator-approved sets.
- Unexpected blocks: Check corporate CIDR and third-party DNS blocklists; adjust company toggles in the UI.
- Mode not applied: Verify primed successfully invoked prime-firewall and persisted PRIME_FW_MODE.

Verification steps:
- Run the provided test script to confirm generated blocklists and nftables syntax.
- Confirm no third-party forward-zone exists in Unbound configuration.

**Section sources**
- [system/daemons/prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Conclusion
Prime Firewall’s four modes provide a spectrum from maximum privacy (strict) to complete lockdown (panic), with balanced and audit offering pragmatic trade-offs between usability and oversight. The architecture enforces zero third-party DNS leakage, blocks corporate telemetry, and gates outbound traffic through an operator-driven approval workflow. Users can switch modes via the UI or system commands, understanding that stricter modes enhance privacy at the cost of increased interaction and logging, while more permissive modes improve convenience with reduced oversight.

[No sources needed since this section summarizes without analyzing specific files]