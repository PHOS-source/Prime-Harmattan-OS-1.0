# Operator Request Prompt System

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [primed.c](file://system/daemons/primed.c)
- [README.md](file://firewall/README.md)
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
The Operator Request Prompt System is the user-facing authorization layer for network access in Prime Harmattan OS. It ensures that every app packet and third-party DNS request passes through the Prime Firewall gate, where a policy mode determines whether the request is allowed, logged, or blocked. The system presents waiting requests in the Prime Firewall panel with Allow and Block actions. When an operator allows a host, it is automatically added to kernel nftables allowlists so future traffic can pass until expiration. All other packets are logged with the `[PRIME-FW REQUEST]` prefix and dropped.

## Project Structure
The operator prompt system spans configuration, kernel firewall rules, UI components, and daemon integration:

- Configuration defines policy modes, DNS hardening, per-company toggles, and logging prefixes.
- Kernel nftables rules enforce zero third-party DNS leaks, block known bad destinations, and implement the operator-approved allowlist.
- The QML Firewall Panel displays pending requests and exposes mode switching and decision buttons.
- The primed daemon validates and applies mode changes by invoking the firewall CLI.

```mermaid
graph TB
Config["prime-firewall.conf<br/>Policy modes, DNS hardening, logging"] --> Rules["prime-firewall.nft<br/>nftables output chain"]
Rules --> AllowLists["operator_allowed_v4 / operator_allowed_v6<br/>Auto-expiring allowlists"]
Rules --> Log["Rate-limited log<br/>[PRIME-FW REQUEST]"]
Panel["FirewallPanel.qml<br/>Mode buttons + Pending requests"] --> Daemon["primed.c<br/>mode validation + CLI call"]
Daemon --> Rules
Panel --> User["Prime Operator<br/>Allow / Block decisions"]
User --> AllowLists
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-116](file://firewall/etc/nftables/prime-firewall.nft#L109-L116)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Core Components
- Policy Modes: Strict, Balanced, Audit, Panic.
- DNS Hardening: Zero third-party DNS, Unbound-only enforcement, DNSSEC.
- App Packet Gating: Every app packet and third-party DNS request passes through the firewall gate.
- Operator Prompt UI: Waiting requests shown with Allow and Block options.
- Auto-Allow Lists: Hosts approved by the operator are added to `operator_allowed_v4` and `operator_allowed_v6`.
- Logging: Non-approved packets are logged with `[PRIME-FW REQUEST]` and dropped.

Key configuration flags:
- PRIME_FW_MODE controls the active policy mode.
- BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY enforce local Unbound DNS.
- PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, ALLOW_ONLY_OPERATOR_APPROVED enable operator gating for app packets.
- LOG_PREFIX_REQUEST sets the log prefix for operator-requested packets.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [README.md:5-27](file://firewall/README.md#L5-L27)

## Architecture Overview
The architecture enforces strict outbound control while providing an interactive operator prompt for exceptions.

```mermaid
sequenceDiagram
participant App as "App Process"
participant NF as "nftables Output Chain"
participant FW as "Operator Prompt System"
participant UI as "FirewallPanel.qml"
participant OS as "Kernel Sets"
App->>NF : Outbound packet (DNS/DoH/HTTP)
NF->>FW : Evaluate policy mode and third-party DNS rules
alt Third-party DNS or non-approved
NF-->>UI : Add pending request {app, host, kind, time}
UI->>User : Show Allow / Block
User->>UI : Click Allow
UI->>OS : Add host to operator_allowed_v4/v6
OS-->>NF : Updated allowlist
NF-->>App : Accept (allowed)
else Approved or loopback/bootstrap
NF-->>App : Accept
else Blocked by policy
NF-->>UI : Log "[PRIME-FW REQUEST]"
NF-->>App : Drop
end
```

**Diagram sources**
- [prime-firewall.nft:86-116](file://firewall/etc/nftables/prime-firewall.nft#L86-L116)
- [prime-firewall.conf:22-37](file://firewall/etc/prime-firewall.conf#L22-L37)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)

## Detailed Component Analysis

### Policy Modes and Behavior
- Strict: Every DNS request and network packet requires operator approval.
- Balanced: Open apps, Messages, and Mail can send/receive; closed apps require approval.
- Audit: Open apps are allowed and logged; closed apps require approval; Messages and Mail are not auto-allowed.
- Panic: All DNS requests and network packets are blocked except loopback and essential bootstrap traffic.

These behaviors are defined in configuration and documented in the firewall README.

```mermaid
flowchart TD
Start(["Packet Arrives"]) --> Mode{"PRIME_FW_MODE"}
Mode --> |strict| Ask["Ask Operator"]
Mode --> |balanced| CheckOpen{"App open or Messages/Mail?"}
CheckOpen --> |Yes| Allow["Allow"]
CheckOpen --> |No| Ask
Mode --> |audit| CheckAudit{"App open?"}
CheckAudit --> |Yes| AllowLog["Allow and Log"]
CheckAudit --> |No| Ask
Mode --> |panic| Block["Block All"]
Ask --> Decision{"Operator Choice"}
Decision --> |Allow| AddList["Add to operator_allowed_v4/v6"]
Decision --> |Block| Drop["Drop and Log"]
AllowLog --> End(["Done"])
AddList --> End
Drop --> End
Allow --> End
Block --> End
```

**Diagram sources**
- [prime-firewall.conf:1-7](file://firewall/etc/prime-firewall.conf#L1-L7)
- [README.md:17-26](file://firewall/README.md#L17-L26)

**Section sources**
- [prime-firewall.conf:1-7](file://firewall/etc/prime-firewall.conf#L1-L7)
- [README.md:17-26](file://firewall/README.md#L17-L26)

### Prime Firewall Panel Interface
The QML component provides:
- Mode selection buttons for strict, balanced, audit, panic.
- A live count of waiting requests.
- A scrollable list of pending requests showing app, host, kind, policy, and timestamp.
- Allow and Block buttons for each pending request.
- Company blocking toggles for telemetry domains.

When the operator clicks Allow, the request is answered and the host is added to the kernel allowlists. When Block is clicked, the packet is dropped and logged.

```mermaid
classDiagram
class FirewallPanel {
+string firewallMode
+bool encryptionOn
+var requests
+signal modeChangedByUser(mode)
+signal requestAnswered(id, allow)
+function pendingCount() number
}
class Requests {
+string id
+string app
+string host
+string kind
+string policy
+string status
+string time
}
class Companies {
+string key
+string label
+bool enabled
}
FirewallPanel --> Requests : "displays"
FirewallPanel --> Companies : "toggles"
```

**Diagram sources**
- [FirewallPanel.qml:10-23](file://ui/qml/components/FirewallPanel.qml#L10-L23)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)
- [FirewallPanel.qml:183-217](file://ui/qml/components/FirewallPanel.qml#L183-L217)

**Section sources**
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

### Automatic Allowlist Management
When the operator allows a host:
- The host is added to `operator_allowed_v4` or `operator_allowed_v6`.
- These sets have a 1-hour timeout unless refreshed.
- The nftables output chain accepts traffic destined to these addresses before applying the general request rule.

```mermaid
flowchart TD
AllowDecision["Operator clicks Allow"] --> UpdateSet["Update operator_allowed_v4/v6"]
UpdateSet --> SetTimeout["Set 1h timeout"]
SetTimeout --> MatchRule["Output chain matches daddr @operator_allowed_*"]
MatchRule --> Accept["Accept packet"]
```

**Diagram sources**
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-112](file://firewall/etc/nftables/prime-firewall.nft#L109-L112)

**Section sources**
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-112](file://firewall/etc/nftables/prime-firewall.nft#L109-L112)

### Logging and Packet Handling
Non-approved packets are rate-limited and logged with the configured prefix before being dropped. The default request prefix is `[PRIME-FW REQUEST]`.

```mermaid
flowchart TD
Packet["Outbound Packet"] --> Allowed{"In operator_allowed_*?"}
Allowed --> |Yes| Accept["Accept"]
Allowed --> |No| Log["Log with [PRIME-FW REQUEST]"]
Log --> Drop["Drop"]
```

**Diagram sources**
- [prime-firewall.nft:109-116](file://firewall/etc/nftables/prime-firewall.nft#L109-L116)
- [prime-firewall.conf:33-37](file://firewall/etc/prime-firewall.conf#L33-L37)

**Section sources**
- [prime-firewall.nft:109-116](file://firewall/etc/nftables/prime-firewall.nft#L109-L116)
- [prime-firewall.conf:33-37](file://firewall/etc/prime-firewall.conf#L33-L37)

### Configuration Options
- PRIME_FW_MODE: strict | balanced | audit | panic
- BLOCK_THIRD_PARTY_DNS: Enforce zero third-party DNS
- ENFORCE_UNBOUND_ONLY: Require local Unbound resolver
- Per-company toggles: BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE
- PROMPT_APP_REQUESTS: Show every app packet and third-party DNS request
- BLOCK_ALL_APP_PACKETS: Block all app packets by default
- ALLOW_ONLY_OPERATOR_APPROVED: Only allow operator-approved hosts
- Encryption settings: PRIME_ENCRYPTION, PRIME_ENCRYPTION_CIPHER, PRIME_ENCRYPTION_KDF, ENCRYPT_DNS
- Logging: LOG_DROPPED_PACKETS, LOG_PREFIX_DNS, LOG_PREFIX_CORP, LOG_PREFIX_REQUEST

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Policy Mode Switching
The primed daemon validates the requested mode and invokes the firewall CLI to apply it. Valid modes are strict, balanced, audit, and panic.

```mermaid
sequenceDiagram
participant UI as "FirewallPanel.qml"
participant Daemon as "primed.c"
participant CLI as "prime-firewall CLI"
participant NF as "nftables"
UI->>Daemon : modeChangedByUser(mode)
Daemon->>Daemon : valid_mode(mode)
Daemon->>CLI : prime-firewall mode <mode>
CLI->>NF : Apply new ruleset
NF-->>Daemon : Success
Daemon-->>UI : Mode applied
```

**Diagram sources**
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

**Section sources**
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Dependency Analysis
- Configuration drives nftables behavior via variables and includes.
- The output chain enforces DNS restrictions, company blocks, and operator approvals.
- The UI depends on the daemon to apply mode changes and on the kernel sets for allowlist state.
- Logging prefixes are centralized in configuration and referenced by nftables rules.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Nft["prime-firewall.nft"]
Nft --> Sets["operator_allowed_v4/v6"]
Nft --> Logs["[PRIME-FW REQUEST]"]
Panel["FirewallPanel.qml"] --> Daemon["primed.c"]
Daemon --> Nft
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Performance Considerations
- Rate limiting protects logs and prevents flooding from denied packets.
- Auto-expiring allowlists reduce stale entries and memory growth.
- Local Unbound with DNSSEC avoids external dependencies and reduces latency for trusted queries.
- Keep the operator prompt responsive by limiting visible pending requests and using efficient UI rendering.

## Troubleshooting Guide
Common issues and resolutions:
- No requests appear in the panel:
  - Ensure PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, and ALLOW_ONLY_OPERATOR_APPROVED are enabled.
  - Verify the output chain is active and logging is enabled.
- Requests are always blocked:
  - Confirm the correct policy mode is selected.
  - Check if the destination is in third-party DNS or company block lists.
- Allow does not persist:
  - Verify operator_allowed_v4/v6 sets exist and have timeouts configured.
  - Refresh or re-add the host after expiration.
- Mode switch fails:
  - Validate the mode string and ensure the firewall CLI is available.
  - Check primed logs for errors when invoking the CLI.

Useful checks:
- Inspect nftables output chain rules for `[PRIME-FW REQUEST]` logging.
- Review configuration for correct PRIME_FW_MODE and logging prefixes.
- Use the panel’s pending count to confirm activity.

**Section sources**
- [prime-firewall.conf:22-37](file://firewall/etc/prime-firewall.conf#L22-L37)
- [prime-firewall.nft:109-116](file://firewall/etc/nftables/prime-firewall.nft#L109-L116)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Conclusion
The Operator Request Prompt System provides robust, user-controlled network authorization across all app packets and third-party DNS requests. With clear policy modes, an intuitive panel interface, automatic allowlist management, and consistent logging, it balances security and usability. Proper configuration and troubleshooting ensure reliable operation across Strict, Balanced, Audit, and Panic modes.