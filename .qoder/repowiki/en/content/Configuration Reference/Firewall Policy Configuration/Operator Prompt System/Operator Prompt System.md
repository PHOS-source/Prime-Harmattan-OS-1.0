# Operator Prompt System

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [README.md](file://firewall/README.md)
- [prime.conf](file://system/etc/prime/prime.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [primed.c](file://system/daemons/primed.c)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [index.html](file://preview/index.html)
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
This document explains the operator prompt system that controls user interaction with firewall decisions in Prime Harmattan OS. It focuses on three key configuration settings:
- PROMPT_APP_REQUESTS
- BLOCK_ALL_APP_PACKETS
- ALLOW_ONLY_OPERATOR_APPROVED

It also documents how the Prime Operator UI integrates with firewall decisions, including request approval workflows, batch operations, and permission persistence. Guidance is provided for configuring prompt behavior across app categories, managing device permissions, and balancing security with usability.

## Project Structure
The operator prompt system spans several layers:
- Firewall configuration defines global policy toggles and modes.
- The platform configuration exposes related flags to the system daemon.
- The system daemon coordinates mode changes and persists configuration.
- The systemd service starts the firewall component at boot.
- The QML UI panel presents pending requests and allows the operator to approve or block them.
- A preview implementation demonstrates the decision flow and logging used by the UI.

```mermaid
graph TB
FWConf["Firewall Configuration<br/>prime-firewall.conf"] --> Primed["System Daemon<br/>primed.c"]
Primed --> Service["Systemd Service<br/>prime-firewall.service"]
Service --> FWBin["Firewall Binary<br/>prime-firewall (installed)"]
Primed --> UI["Prime Operator UI<br/>FirewallPanel.qml"]
FWConf --> UI
Preview["Preview Decision Flow<br/>index.html"] --> UI
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

## Core Components
- Firewall configuration file sets global behavior for prompts, packet blocking, and operator-only approvals.
- Platform configuration exposes related flags to the system daemon.
- System daemon validates and applies firewall modes and persists changes.
- Systemd service ensures the firewall binary runs with required privileges.
- QML UI panel displays pending requests and provides Allow/Block actions.
- Preview logic models the decision flow and request lifecycle.

Key configuration entries:
- PROMPT_APP_REQUESTS=1 enables showing every app packet and third-party DNS request to the Prime Operator.
- BLOCK_ALL_APP_PACKETS=1 blocks all app packets until explicitly allowed.
- ALLOW_ONLY_OPERATOR_APPROVED=1 enforces that only operator-approved traffic is permitted.

These settings work together with firewall modes (strict, balanced, audit, panic) to shape user experience.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime.conf:49-52](file://system/etc/prime/prime.conf#L49-L52)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

## Architecture Overview
The operator prompt system follows a layered architecture:
- Configuration layer: firewall and platform configs define intent.
- Orchestration layer: system daemon validates modes and updates persistent config.
- Enforcement layer: systemd service launches the firewall binary with network capabilities.
- Interaction layer: QML UI panel shows pending requests and collects operator decisions.
- Simulation layer: preview logic demonstrates request gating, logging, and status transitions.

```mermaid
sequenceDiagram
participant App as "App Process"
participant FW as "Firewall Rules<br/>nftables + Unbound"
participant Primed as "System Daemon<br/>primed.c"
participant UI as "Prime Operator UI<br/>FirewallPanel.qml"
participant Conf as "Config Files<br/>prime-firewall.conf"
App->>FW : Outbound DNS / Packet
FW-->>Primed : Request needs operator decision
Primed->>UI : Show pending request
UI->>Primed : Allow or Block
Primed->>Conf : Persist mode / policy
Primed-->>FW : Apply allowlist / drop rule
FW-->>App : Allow or Drop
```

**Diagram sources**
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Detailed Component Analysis

### Firewall Configuration Settings
- PROMPT_APP_REQUESTS=1
  - Effect: Every app packet and third-party DNS request is shown to the Prime Operator for approval.
  - User experience: High visibility into app networking; more frequent prompts.
- BLOCK_ALL_APP_PACKETS=1
  - Effect: All app packets are blocked by default until explicitly allowed.
  - User experience: Stronger default privacy; apps may fail until approved.
- ALLOW_ONLY_OPERATOR_APPROVED=1
  - Effect: Only traffic explicitly approved by the operator is permitted.
  - User experience: Maximum control; requires active management.

These settings interact with firewall modes:
- Strict: Operator decides each request.
- Balanced: Open apps and Messages/Mail can send/receive; closed apps ask the operator.
- Audit: Open apps are allowed and logged; closed apps ask the operator.
- Panic: All DNS and packets are blocked except loopback.

Operational notes:
- Third-party DNS enforcement and company blocking complement these settings.
- Logging prefixes help identify dropped packets and requests.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [README.md:1-42](file://firewall/README.md#L1-L42)

### System Daemon Integration
The system daemon:
- Validates firewall modes (strict, balanced, audit, panic).
- Invokes the firewall binary to apply the selected mode.
- Persists the chosen mode back to the firewall configuration.

This ensures consistent state between UI selections and enforced rules.

```mermaid
flowchart TD
Start(["Mode Change Request"]) --> Validate{"Valid Mode?"}
Validate --> |No| Error["Return Error"]
Validate --> |Yes| RunFW["Run prime-firewall mode <mode>"]
RunFW --> Success{"Exit Code 0?"}
Success --> |No| Fail["Report Failure"]
Success --> |Yes| Persist["Persist PRIME_FW_MODE"]
Persist --> End(["Done"])
```

**Diagram sources**
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)

**Section sources**
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)

### Systemd Service and Privileges
The systemd service:
- Starts the firewall binary with network administration and raw socket capabilities.
- Ensures it runs after Unbound and before general network targets.
- Restricts privileges and isolates temporary files.

This guarantees secure enforcement of firewall rules at boot.

**Section sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

### Prime Operator UI Workflow
The QML panel:
- Displays current firewall mode and encryption status.
- Lists pending requests with app, host, kind, policy, and timestamp.
- Provides Allow and Block buttons for pending items.
- Exposes signals for mode changes and request answers.

Batch operations:
- The UI supports multiple pending requests; operators can process them sequentially.
- Status indicators show pending, allowed, or blocked states.

Permission persistence:
- When an operator approves a request, the system updates allowlists and logs the decision.
- Mode changes are persisted via the system daemon.

```mermaid
sequenceDiagram
participant UI as "FirewallPanel.qml"
participant Model as "Requests List"
participant Primed as "primed.c"
participant FW as "Firewall Rules"
UI->>Model : Render pending requests
UI->>UI : User clicks Allow/Block
UI->>Primed : Emit requestAnswered(id, allow)
Primed->>FW : Update allowlist or drop rule
FW-->>UI : Status updated (allowed/blocked)
```

**Diagram sources**
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)

**Section sources**
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

### Preview Decision Flow
The preview logic demonstrates:
- Mapping app names to launcher IDs.
- Applying mode-specific rules (ask, allow, drop).
- Logging events and updating UI state.
- Handling special metadata types such as map tiles and SOS messages.

This flow mirrors the real system’s decision gate and helps validate UX behaviors.

```mermaid
flowchart TD
Entry(["App Network Request"]) --> CheckCompany{"Company Blocked?"}
CheckCompany --> |Yes| LogBlocked["Log Blocked"]
LogBlocked --> ReturnBlocked["Return Blocked"]
CheckCompany --> |No| ModeRule{"Apply Mode Rule"}
ModeRule --> |Allow| LogAllowed["Log Allowed"]
LogAllowed --> ReturnAllowed["Return Allowed"]
ModeRule --> |Ask| CreateRequest["Create Pending Request"]
CreateRequest --> UIShow["Show in UI"]
UIShow --> WaitDecision["Wait for Operator Decision"]
WaitDecision --> |Allow| UpdateAllow["Update Allowlist"]
UpdateAllow --> ReturnAllowed
WaitDecision --> |Block| ReturnBlocked
```

**Diagram sources**
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

**Section sources**
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

### Device Permissions and App Categories
Device permissions are defined per app:
- Storage access levels (read/write, read-only, scoped, none).
- Camera, microphone, and location access (allow, deny, ask).

These settings influence which apps require operator prompts and how they interact with hardware resources.

Guidance:
- Use scoped storage for sensitive apps like browsers and Android APKs.
- Ask for camera/mic/location where necessary; deny otherwise.
- Keep system monitoring tools read-only to reduce risk.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Dependency Analysis
The operator prompt system depends on:
- Configuration files for policy definitions.
- System daemon for orchestration and persistence.
- Systemd service for privilege isolation and startup ordering.
- QML UI for operator interaction.
- Preview logic for simulating decision flows.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Primed["primed.c"]
Primed --> Service["prime-firewall.service"]
Service --> FW["prime-firewall (binary)"]
Primed --> UI["FirewallPanel.qml"]
UI --> Preview["index.html (preview)"]
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [index.html:1842-1908](file://preview/index.html#L1842-L1908)

## Performance Considerations
- Enabling PROMPT_APP_REQUESTS increases UI load due to frequent pending requests.
- Blocking all app packets reduces background telemetry but may cause app failures until approved.
- Using strict mode maximizes security but requires more operator attention.
- Audit mode balances visibility and performance by allowing open apps while logging activity.
- Company blocking reduces unnecessary DNS queries and kernel drops, improving overall efficiency.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Requests never appear in UI:
  - Verify PROMPT_APP_REQUESTS=1 and firewall mode is not panic.
  - Ensure the systemd service started successfully and has required capabilities.
- Apps cannot connect after approval:
  - Confirm allowlist updates were applied and no company blocking matches the target host.
  - Check logging prefixes for dropped packets and review operator decisions.
- Mode changes not persisting:
  - Validate system daemon response and ensure PRIME_FW_MODE is saved.
  - Re-run mode change through the UI or CLI and confirm exit code success.

Operational tips:
- Use audit mode during onboarding to observe app behavior without excessive prompts.
- Gradually tighten policies by switching from balanced to strict once trusted patterns are established.
- Review blocked company lists and adjust enable/disable toggles in the UI.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-220](file://system/daemons/primed.c#L189-L220)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

## Conclusion
The operator prompt system provides granular control over app networking through configurable prompts, default blocking, and operator-only approvals. Combined with firewall modes, device permissions, and company blocking, it offers a flexible balance between security and usability. Proper configuration and ongoing operator engagement ensure strong privacy protections while maintaining functional app experiences.

[No sources needed since this section summarizes without analyzing specific files]