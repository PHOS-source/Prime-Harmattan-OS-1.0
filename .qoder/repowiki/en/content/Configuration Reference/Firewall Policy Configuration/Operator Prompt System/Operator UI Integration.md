# Operator UI Integration

<cite>
**Referenced Files in This Document**
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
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
This document explains how the Prime Operator UI integrates with firewall decisions, focusing on the FirewallPanel component and its interaction with system services via IPC. It covers request handling workflows, permission persistence across restarts, visual indicators for different request types, and troubleshooting guidance for common integration issues.

## Project Structure
The relevant parts of the codebase include:
- UI layer: QML components that render the firewall panel and expose signals for user actions.
- System daemon: primed, which accepts IPC commands, validates firewall modes, invokes the firewall tool, and persists configuration.
- IPC library: a UNIX socket-based protocol for one-shot requests and replies between UI and system services.
- Firewall configuration: policy toggles controlling prompts, blocking behavior, and encryption settings.

```mermaid
graph TB
subgraph "UI Layer"
FW["FirewallPanel.qml"]
end
subgraph "System Services"
PRIMED["primed (daemon)"]
IPC_LIB["libprime-ipc (UNIX sockets)"]
FW_CONF["prime-firewall.conf"]
end
FW --> |"modeChangedByUser / requestAnswered"| PRIMED
PRIMED --> |"IPC command + JSON reply"| IPC_LIB
PRIMED --> |"persist mode"| FW_CONF
```

**Diagram sources**
- [FirewallPanel.qml:10-14](file://ui/qml/components/FirewallPanel.qml#L10-L14)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:189-402](file://system/daemons/primed.c#L189-L402)
- [ipc.c:1-249](file://system/lib/ipc.c#L1-L249)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Core Components
- FirewallPanel.qml: Renders firewall status, mode selection, pending requests list, and company block toggles. Exposes two key signals:
  - modeChangedByUser(mode): notifies the parent to change firewall mode.
  - requestAnswered(id, allow): notifies the parent to approve or deny a specific network request.
- primed daemon: Accepts IPC commands, validates firewall modes, runs the firewall tool to apply changes, and persists the selected mode into configuration.
- libprime-ipc: Provides low-level UNIX socket helpers for connecting, sending, receiving line-based messages, and one-shot request/reply semantics.
- prime-firewall.conf: Defines operational policies such as prompt behavior, app packet blocking, third-party DNS enforcement, and encryption options.

**Section sources**
- [FirewallPanel.qml:10-14](file://ui/qml/components/FirewallPanel.qml#L10-L14)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
The UI communicates with the system daemon over a UNIX socket using a simple line-based protocol. The UI exposes signals for user actions; the parent controller translates these into IPC commands. The daemon validates inputs, applies firewall rules by invoking the firewall tool, and persists configuration so changes survive restarts.

```mermaid
sequenceDiagram
participant User as "User"
participant UI as "FirewallPanel.qml"
participant Parent as "Parent Controller"
participant Primed as "primed daemon"
participant IPC as "libprime-ipc"
participant FWTool as "prime-firewall"
User->>UI : Click "Allow"/"Block" or select Mode
UI-->>Parent : signal requestAnswered(id, allow) or modeChangedByUser(mode)
Parent->>Primed : IPC command (e.g., firewall-mode <mode>)
Primed->>FWTool : execute "prime-firewall mode <mode>"
FWTool-->>Primed : exit status
Primed->>Primed : persist PRIME_FW_MODE to config
Primed-->>Parent : JSON reply {"ok" : true}
Parent-->>UI : update requests/mode state
```

**Diagram sources**
- [FirewallPanel.qml:13-14](file://ui/qml/components/FirewallPanel.qml#L13-L14)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Detailed Component Analysis

### FirewallPanel.qml: Request Handling and Visual Indicators
- Properties and signals:
  - firewallMode: current mode string ("strict", "balanced", "audit", "panic").
  - encryptionOn: boolean indicating encryption status.
  - requests: array of request objects with fields like id, app, host, kind, policy, time, status.
  - Signals: modeChangedByUser(mode), requestAnswered(id, allow).
- Pending count:
  - pendingCount() counts items with status "pending".
- Mode buttons:
  - Repeater renders four mode buttons; clicking emits modeChangedByUser with the selected mode.
- Requests list:
  - Each item shows app → host • kind, status badge, policy/time, and Allow/Block buttons when status is "pending".
  - Status colors:
    - pending: warning color.
    - allowed: shield/accent color.
    - blocked/denied: danger color.
- Company block toggles:
  - ListView displays per-company labels and switches; enabled state reflects whether the company is blocked.

```mermaid
flowchart TD
Start(["Render Requests"]) --> CheckPending{"Any pending?"}
CheckPending --> |Yes| ShowList["Show request cards<br/>with Allow/Block buttons"]
CheckPending --> |No| EmptyMsg["Show 'No network requests waiting'"]
ShowList --> UserAction{"User clicks Allow/Block"}
UserAction --> |Allow| EmitAllow["Emit requestAnswered(id, true)"]
UserAction --> |Block| EmitBlock["Emit requestAnswered(id, false)"]
EmitAllow --> UpdateStatus["Update status to 'allowed'"]
EmitBlock --> UpdateStatus2["Update status to 'blocked'"]
UpdateStatus --> End(["Done"])
UpdateStatus2 --> End
EmptyMsg --> End
```

**Diagram sources**
- [FirewallPanel.qml:25-31](file://ui/qml/components/FirewallPanel.qml#L25-L31)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)

**Section sources**
- [FirewallPanel.qml:10-14](file://ui/qml/components/FirewallPanel.qml#L10-L14)
- [FirewallPanel.qml:25-31](file://ui/qml/components/FirewallPanel.qml#L25-L31)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)

### IPC Protocol and Daemon Flow
- Protocol basics:
  - One request line and one JSON reply line per connection.
  - Functions: connect, send_all, recv_line, request (one-shot).
- primed command handling:
  - Validates firewall mode against allowed values.
  - Invokes the firewall tool to apply mode changes.
  - Persists PRIME_FW_MODE to configuration file.
  - Returns JSON responses including ok/error fields.

```mermaid
classDiagram
class IPC_Library {
+connect(path, timeout_ms) int
+send_all(fd, data, len) int
+recv_line(fd, buf, cap, timeout_ms) int
+request(path, request, reply, cap, timeout_ms) int
}
class PrimedDaemon {
+handle_command(cmd, args) void
+set_firewall_mode(mode) int
+send_reply(fd, json) void
}
class FirewallConfig {
+PRIME_FW_MODE
+PROMPT_APP_REQUESTS
+BLOCK_ALL_APP_PACKETS
+ALLOW_ONLY_OPERATOR_APPROVED
}
IPC_Library <.. PrimedDaemon : "uses"
PrimedDaemon --> FirewallConfig : "persists PRIME_FW_MODE"
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)

### Permission Persistence Across Restarts
- Firewall mode persistence:
  - When the daemon receives a valid firewall-mode command, it applies the mode via the firewall tool and writes PRIME_FW_MODE to the firewall configuration file.
- App permissions manifest:
  - A separate permissions manifest defines per-app storage, camera, mic, and location policies. These are distinct from firewall network policies but part of overall permission management.

```mermaid
flowchart TD
Cmd["Receive 'firewall-mode <mode>'"] --> Validate{"Mode valid?"}
Validate --> |No| ReplyErr["Reply error JSON"]
Validate --> |Yes| Apply["Run 'prime-firewall mode <mode>'"]
Apply --> Persist["Persist PRIME_FW_MODE to config"]
Persist --> ReplyOk["Reply ok JSON"]
```

**Diagram sources**
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Dependency Analysis
- UI depends on signals emitted by FirewallPanel to trigger IPC calls.
- primed depends on libprime-ipc for communication and on the firewall tool to enforce policy.
- Configuration files drive runtime behavior and persistence.

```mermaid
graph LR
FW["FirewallPanel.qml"] --> |"signals"| Parent["Parent Controller"]
Parent --> |"IPC commands"| Primed["primed daemon"]
Primed --> |"IPC helpers"| IPC["libprime-ipc"]
Primed --> |"apply rules"| FWTool["prime-firewall"]
Primed --> |"persist"| Conf["prime-firewall.conf"]
```

**Diagram sources**
- [FirewallPanel.qml:13-14](file://ui/qml/components/FirewallPanel.qml#L13-L14)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [FirewallPanel.qml:13-14](file://ui/qml/components/FirewallPanel.qml#L13-L14)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Performance Considerations
- IPC throughput:
  - Line-based protocol with one-shot request/reply minimizes overhead for discrete commands.
- UI rendering:
  - Pending request lists use Flickable and Repeater; keep request arrays small to avoid layout thrashing.
- Daemon operations:
  - Applying firewall mode spawns a child process; ensure timeouts and error paths are handled to prevent hangs.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- UI does not show pending requests:
  - Verify that the parent populates the requests array with items containing status "pending" and required fields (id, app, host, kind, policy, time).
  - Ensure pendingCount() returns non-zero when there are pending items.
- Allow/Block buttons do nothing:
  - Confirm that requestAnswered(id, allow) is wired to an IPC call updating the daemon.
  - Check that the daemon responds with JSON including ok/error fields.
- Firewall mode changes not persisted:
  - Ensure the daemon receives a valid mode and successfully invokes the firewall tool.
  - Verify PRIME_FW_MODE is written to the firewall configuration file.
- Connection errors:
  - Inspect IPC connect/send/recv functions for timeouts and error codes.
  - Validate socket path and permissions.

**Section sources**
- [FirewallPanel.qml:25-31](file://ui/qml/components/FirewallPanel.qml#L25-L31)
- [FirewallPanel.qml:122-178](file://ui/qml/components/FirewallPanel.qml#L122-L178)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Conclusion
The FirewallPanel component provides a clear interface for users to manage firewall modes and respond to network requests. Through well-defined signals and a robust IPC layer, the UI integrates seamlessly with the primed daemon, which enforces policies and persists configuration. Proper handling of request states, visual indicators, and error paths ensures reliable operation across restarts.