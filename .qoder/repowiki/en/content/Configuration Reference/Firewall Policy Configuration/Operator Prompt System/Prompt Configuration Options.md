# Prompt Configuration Options

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [README.md](file://firewall/README.md)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [index.html](file://preview/index.html)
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
This document explains the operator prompt configuration options in prime-firewall.conf that control when users are prompted about network requests: PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, and ALLOW_ONLY_OPERATOR_APPROVED. It describes how these settings interact with firewall modes (strict, balanced, audit, panic), the kernel nftables ruleset, and the Prime Operator UI to determine whether a request is allowed, blocked, or shown for approval. Guidance is provided for choosing appropriate configurations across development and production scenarios.

## Project Structure
The prompt behavior is governed by three layers:
- Configuration file: firewall/etc/prime-firewall.conf defines mode and prompt-related toggles.
- Kernel enforcement: firewall/etc/nftables/prime-firewall.nft implements default-deny output policy, DNS leak protection, company blocking, and an operator-approved allowlist.
- User interface: ui/qml/components/FirewallPanel.qml and preview/index.html render pending requests and implement mode-based gating logic.

```mermaid
graph TB
A["prime-firewall.conf<br/>PRIME_FW_MODE<br/>PROMPT_APP_REQUESTS<br/>BLOCK_ALL_APP_PACKETS<br/>ALLOW_ONLY_OPERATOR_APPROVED"] --> B["nftables ruleset<br/>output chain default drop<br/>operator_allowed_v4/v6 sets"]
B --> C["Kernel packet path<br/>DNS leak blocks<br/>Company CIDR drops<br/>Operator-approved accept"]
D["UI: FirewallPanel.qml"] --> E["Preview: index.html<br/>fwModeRule / fwRequest"]
E --> F["Pending requests list<br/>Allow / Block actions"]
F --> G["Update operator_allowed_* sets"]
G --> B
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

## Core Components
- PRIME_FW_MODE: Selects one of strict, balanced, audit, or panic. Determines baseline ask/allow/drop behavior before user decisions.
- PROMPT_APP_REQUESTS: Enables showing app packets and third-party DNS requests to the Prime Operator for approval.
- BLOCK_ALL_APP_PACKETS: Enforces a default-deny posture for outbound app traffic unless explicitly approved.
- ALLOW_ONLY_OPERATOR_APPROVED: Restricts outbound access to endpoints previously approved by the operator; unapproved traffic is dropped.

These three flags work together with PRIME_FW_MODE to decide when prompts appear and what happens to unapproved traffic. The nftables output chain enforces default drop and only accepts traffic from operator-approved sets or essential services.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)

## Architecture Overview
The firewall pipeline applies multiple policies in order:
1. Essential bootstrap (DHCP, NTP, WireGuard).
2. Local Unbound DNS exceptions.
3. Anti-DNS-leak blocks for non-unbound processes.
4. Third-party DNS IP blocks.
5. Company telemetry CIDR drops.
6. Operator-approved endpoint accept.
7. Default drop with rate-limited logging for all other outbound packets.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> Bootstrap["Bootstrap Accept<br/>DHCP/NTP/WG"]
Bootstrap --> Unbound["Unbound DNS Allow"]
Unbound --> DNSLeak{"Non-unbound DNS?"}
DNSLeak --> |Yes| DropDNS["Drop + Log DNS-LEAK"]
DNSLeak --> |No| ThirdParty{"To known 3P DNS IPs?"}
ThirdParty --> |Yes| Drop3P["Drop + Log 3P-DNS"]
ThirdParty --> |No| Corp{"To blocked company CIDRs?"}
Corp --> |Yes| DropCorp["Drop + Log CORP-BLOCK"]
Corp --> |No| Approved{"In operator_allowed_*?"}
Approved --> |Yes| Allow["Accept"]
Approved --> |No| Ask["Log REQUEST + Drop<br/>Show prompt in UI"]
Ask --> Decision{"User chooses"}
Decision --> |Allow| UpdateSet["Add to operator_allowed_*"]
Decision --> |Block| KeepBlocked["Keep dropped"]
UpdateSet --> Allow
KeepBlocked --> End(["End"])
Allow --> End
DropDNS --> End
Drop3P --> End
DropCorp --> End
```

**Diagram sources**
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)

## Detailed Component Analysis

### PROMPT_APP_REQUESTS
Effect:
- When enabled, every app packet and third-party DNS request is routed through the Prime Operator decision flow. Requests appear in the Firewall panel as pending items requiring Allow or Block.
- Combined with PRIME_FW_MODE, it controls which apps trigger prompts. In strict mode, all requests ask. In balanced/audit, open apps may be auto-allowed depending on mode, while closed apps still ask.

User experience:
- Users see a “Waiting for Prime Operator” count and can approve or deny each request.
- Once approved, the host is added to operator_allowed_v4/v6 and subsequent traffic to that host is accepted until timeout.

Security implications:
- High visibility into app network activity.
- Requires active operator attention; risk of fatigue if too many prompts occur.

Configuration reference:
- See PROMPT_APP_REQUESTS flag in the config file.

**Section sources**
- [prime-firewall.conf:22-25](file://firewall/etc/prime-firewall.conf#L22-L25)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

### BLOCK_ALL_APP_PACKETS
Effect:
- Enforces a default-deny posture for outbound app packets. Only traffic matching explicit allow conditions (bootstrap, local Unbound DNS, operator-approved endpoints) passes.
- Works with the nftables output chain’s default drop policy and the operator_approved sets.

User experience:
- Without approval, applications cannot reach the network. Users must explicitly approve hosts/domains via the UI.

Security implications:
- Strongest baseline security posture for app networking.
- Reduces accidental data exfiltration and tracking.

Configuration reference:
- See BLOCK_ALL_APP_PACKETS flag in the config file.

**Section sources**
- [prime-firewall.conf:22-25](file://firewall/etc/prime-firewall.conf#L22-L25)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)

### ALLOW_ONLY_OPERATOR_APPROVED
Effect:
- Restricts outbound access to endpoints previously approved by the operator. Unapproved destinations are dropped at the kernel level.
- Complements BLOCK_ALL_APP_PACKETS by ensuring only whitelisted endpoints are reachable.

User experience:
- Applications fail to connect unless the operator approves the destination.
- Approved endpoints persist in operator_allowed_v4/v6 sets with timeouts.

Security implications:
- Tightest control over egress; minimizes exposure to unknown or malicious endpoints.
- Requires careful management of allowlists to avoid breaking legitimate functionality.

Configuration reference:
- See ALLOW_ONLY_OPERATOR_APPROVED flag in the config file.

**Section sources**
- [prime-firewall.conf:22-25](file://firewall/etc/prime-firewall.conf#L22-L25)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-118](file://firewall/etc/nftables/prime-firewall.nft#L109-L118)

### How the Three Settings Work Together
- With PRIME_FW_MODE="strict", PROMPT_APP_REQUESTS=1, BLOCK_ALL_APP_PACKETS=1, ALLOW_ONLY_OPERATOR_APPROVED=1:
  - Every app packet and DNS request asks the operator.
  - Only operator-approved endpoints are accepted; everything else is dropped.
  - Best for high-security environments where manual oversight is acceptable.

- With PRIME_FW_MODE="balanced":
  - Open apps and Messages/Mail are auto-allowed; closed apps ask.
  - Prompts appear selectively based on app state.
  - Good balance between usability and control.

- With PRIME_FW_MODE="audit":
  - Open apps are allowed and logged; closed apps and Messages/Mail ask.
  - Useful for observing app behavior without disrupting active usage.

- With PRIME_FW_MODE="panic":
  - All DNS and network packets are blocked except loopback and essential services.
  - Maximum isolation; no prompts for normal app traffic.

```mermaid
sequenceDiagram
participant App as "App"
participant FW as "nftables output"
participant UI as "Prime Operator UI"
participant Sets as "operator_allowed_* sets"
App->>FW : Outbound packet
FW->>FW : Check bootstrap/unbound/third-party/company rules
alt Not approved
FW-->>UI : Log "[PRIME-FW REQUEST]" and show pending request
UI->>Sets : On Allow, add host to operator_allowed_*
Sets-->>FW : Updated allowlist
FW-->>App : Accept (after approval)
else Already approved
FW-->>App : Accept immediately
end
```

**Diagram sources**
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Dependency Analysis
- Configuration to enforcement:
  - prime-firewall.conf sets PRIME_FW_MODE and prompt toggles.
  - nftables rules enforce default-deny output, DNS leak prevention, company blocking, and operator-approved acceptance.
- UI to enforcement:
  - FirewallPanel.qml exposes mode selection and pending request handling.
  - preview/index.html implements fwModeRule and fwRequest to compute ask/allow/drop and update operator_approved sets.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Mode["PRIME_FW_MODE"]
Conf --> Flags["PROMPT_APP_REQUESTS<br/>BLOCK_ALL_APP_PACKETS<br/>ALLOW_ONLY_OPERATOR_APPROVED"]
Mode --> Rules["nftables output chain"]
Flags --> Rules
UI["FirewallPanel.qml"] --> Logic["index.html fwModeRule/fwRequest"]
Logic --> Sets["operator_allowed_v4/v6"]
Sets --> Rules
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

## Performance Considerations
- Rate-limited logging:
  - DNS leak and third-party DNS drops use rate limiting to prevent log flooding.
- Operator-approved sets:
  - Timeouts on operator_allowed_v4/v6 reduce memory pressure and stale entries.
- UI rendering:
  - Pending request lists are capped to limit UI overhead.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No prompts appear:
  - Ensure PROMPT_APP_REQUESTS=1 and PRIME_FW_MODE is not set to panic.
  - Verify the UI shows pending requests and the “Waiting for Prime Operator” counter updates.
- Apps cannot connect:
  - Confirm ALLOW_ONLY_OPERATOR_APPROVED=1 and BLOCK_ALL_APP_PACKETS=1 are intended.
  - Approve required hosts via the UI; check operator_allowed_v4/v6 sets.
- Excessive prompts:
  - Switch to balanced or audit mode to auto-allow open apps while still prompting for closed apps.
- Logs indicate drops:
  - Review “[PRIME-FW REQUEST]”, “[PRIME-FW DNS-LEAK]”, “[PRIME-FW 3P-DNS]”, and “[PRIME-FW CORP-BLOCK]” prefixes to identify blocked categories.

**Section sources**
- [prime-firewall.conf:22-38](file://firewall/etc/prime-firewall.conf#L22-L38)
- [prime-firewall.nft:90-118](file://firewall/etc/nftables/prime-firewall.nft#L90-L118)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Conclusion
PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, and ALLOW_ONLY_OPERATOR_APPROVED provide fine-grained control over when users are prompted and how outbound traffic is handled. Combined with PRIME_FW_MODE, they enable secure-by-default configurations suitable for both development and production. For maximum security, use strict mode with all three flags enabled and actively manage approvals. For better usability, prefer balanced or audit modes to reduce prompt fatigue while retaining control. Always validate behavior using the UI and logs to ensure expected outcomes.