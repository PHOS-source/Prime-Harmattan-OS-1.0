# IPC Integration

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.h](file://system/include/prime/common.h)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [main.qml](file://ui/qml/main.qml)
- [SystemMonitorApp.qml](file://ui/qml/apps/SystemMonitorApp.qml)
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
This document explains the IPC integration between QML components and the primed daemon service. The UI communicates with system services through UNIX socket communication via /run/prime/primed.sock. It details the event-driven architecture where QML components receive real-time updates about system state changes, firewall events, and application lifecycle. It also documents data binding patterns used to sync UI properties like firewallMode, blockedPacketsCount, and eventFeed with backend services, examples of app launching triggering IPC calls, error handling strategies for IPC failures, reconnection mechanisms, and security considerations for IPC communication and permission validation.

## Project Structure
The IPC layer is implemented in C within the system library and daemon:
- Daemon (primed): listens on a UNIX socket, parses requests, returns JSON responses, and maintains an event log.
- IPC library: provides low-level UNIX socket helpers for listening, accepting, connecting, sending, receiving line-based messages, and one-shot request/response.
- QML UI: exposes shell properties and functions that represent system state and user actions; it binds these to components and can trigger IPC calls via platform integrations.

```mermaid
graph TB
subgraph "QML UI"
QMain["main.qml<br/>Shell properties and handlers"]
QSysMon["SystemMonitorApp.qml<br/>Status display"]
end
subgraph "System Services"
Primed["primed.c<br/>Platform daemon"]
IpcLib["ipc.c / ipc.h<br/>UNIX socket helpers"]
Common["common.h<br/>Constants and macros"]
Perm["permissions.conf<br/>App permissions manifest"]
end
QMain --> Primed
QSysMon --> Primed
Primed --> IpcLib
Primed --> Common
Primed --> Perm
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:12-12](file://system/include/prime/common.h#L12-L12)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [SystemMonitorApp.qml:143-143](file://ui/qml/apps/SystemMonitorApp.qml#L143-L143)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:12-12](file://system/include/prime/common.h#L12-L12)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [SystemMonitorApp.qml:143-143](file://ui/qml/apps/SystemMonitorApp.qml#L143-L143)

## Core Components
- primed daemon: Owns the UNIX socket at /run/prime/primed.sock, serves system state and events, and handles commands such as status, sysinfo, events, notify, firewall-mode, reload, net-check, web fetch/history, contacts, messages, mail, weather, and voices. It writes a periodic status file and logs events.
- IPC library: Provides functions to create/bind/listen on a UNIX socket path, accept clients with timeouts, connect to a socket path with non-blocking connect and error checking, send all bytes reliably, read line-based messages with timeouts, and perform one-shot request/response.
- QML shell: Exposes properties like firewallMode, blockedPacketsCount, blockedDnsCount, eventFeed, openApps, and functions like launchApp, addFirewallRequest, answerFirewallRequest, and others that reflect or mutate system state. These are bound to UI components and drive interactions.

Key responsibilities:
- primed: Request routing, JSON response generation, event buffering, config reload, firewall mode enforcement via prime-firewall, network checks, and web history management.
- IPC: Socket lifecycle, blocking/non-blocking transitions, poll-based waits, safe send/receive loops, and error propagation.
- QML: Data binding for UI state, event feed updates, firewall policy decisions, and app lifecycle management.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

## Architecture Overview
The IPC protocol is line-based over a UNIX domain stream socket. Each request is a single line ending with newline; each reply is a single JSON line ending with newline. The daemon accepts connections, reads a request line, dispatches to command handlers, and sends back a JSON response.

```mermaid
sequenceDiagram
participant QML as "QML Shell (main.qml)"
participant Primed as "primed daemon"
participant IPC as "IPC Library (ipc.c)"
participant FS as "Filesystem (/run/prime)"
QML->>Primed : Connect to "/run/prime/primed.sock"
Primed-->>QML : Accept client fd
QML->>Primed : Send request line (e.g., "status")
Primed->>Primed : Parse command and args
Primed->>FS : Read configs/sysinfo/firewall state
Primed-->>QML : Reply JSON line (e.g., {"ok" : true,...})
Note over QML,Primed : One request per connection; close after reply
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [common.h:12-12](file://system/include/prime/common.h#L12-L12)

## Detailed Component Analysis

### primed daemon request handling
The daemon implements a central request dispatcher that parses the command word and arguments, validates inputs, performs side effects (like changing firewall mode), and returns JSON replies. It also maintains a circular buffer of recent events and exposes them via the events command.

```mermaid
flowchart TD
Start(["handle_request entry"]) --> Trim["Trim request and parse command"]
Trim --> Switch{"Command?"}
Switch --> |ping/version/status/sysinfo/events| BuildJSON["Build JSON payload"]
Switch --> |notify| PushEvent["Push event to ring buffer"]
Switch --> |firewall-mode| ValidateMode["Validate mode"]
ValidateMode --> ApplyFW["Apply prime-firewall mode"]
ApplyFW --> SaveCfg["Save firewall config"]
SaveCfg --> PushFWEvent["Push 'firewall mode changed'"]
PushFWEvent --> FWReply["Send {ok:true, mode:...}"]
Switch --> |reload| ReloadCfg["Reload platform and firewall configs"]
ReloadCfg --> ReloadReply["Send {ok:true}"]
Switch --> |net-check/net-get/web/*| NetOps["Network operations"]
NetOps --> NetReply["Send network result JSON"]
Switch --> |contacts/messages/mail/weather/voices| AppOps["App-specific operations"]
AppOps --> AppReply["Send app result JSON"]
Switch --> |unknown| ErrReply["Send error JSON"]
BuildJSON --> End(["Return to loop"])
FWReply --> End
ReloadReply --> End
NetReply --> End
AppReply --> End
ErrReply --> End
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

### IPC library implementation
The IPC library encapsulates UNIX socket operations with robust timeout handling and error checking. It supports both server-side listen/accept and client-side connect/send/recv with non-blocking connect and SO_ERROR retrieval.

```mermaid
classDiagram
class IPC {
+listen(path, mode, backlog) int
+accept(listen_fd, timeout_ms) int
+connect(path, timeout_ms) int
+send_all(fd, data, len) int
+recv_line(fd, buf, cap, timeout_ms) int
+request(path, request, reply, cap, timeout_ms) int
+close(fd) void
}
```

**Diagram sources**
- [ipc.h:9-27](file://system/include/prime/ipc.h#L9-L27)
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:83-95](file://system/lib/ipc.c#L83-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-165](file://system/lib/ipc.c#L146-L165)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [ipc.c:245-249](file://system/lib/ipc.c#L245-L249)

**Section sources**
- [ipc.h:9-27](file://system/include/prime/ipc.h#L9-L27)
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:83-95](file://system/lib/ipc.c#L83-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-165](file://system/lib/ipc.c#L146-L165)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [ipc.c:245-249](file://system/lib/ipc.c#L245-L249)

### QML shell data binding and event flow
The QML shell defines properties that mirror system state and user-facing counters. These include firewallMode, blockedPacketsCount, blockedDnsCount, eventFeed, and openApps. Functions like addFirewallRequest and answerFirewallRequest update local state and eventFeed, while launchApp manages app lifecycle and sandboxing rules.

```mermaid
sequenceDiagram
participant User as "User"
participant QML as "QML Shell (main.qml)"
participant Primed as "primed daemon"
participant IPC as "IPC Library"
User->>QML : Click firewall mode button
QML->>QML : Update firewallMode property
QML->>Primed : IPC call "firewall-mode <mode>"
Primed-->>QML : JSON reply {ok : true, mode : <mode>}
QML->>QML : Update UI bindings (firewallMode)
Primed->>QML : Event "firewall mode changed" via events command
QML->>QML : Append to eventFeed
```

**Diagram sources**
- [main.qml:41-44](file://ui/qml/main.qml#L41-L44)
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)

**Section sources**
- [main.qml:41-44](file://ui/qml/main.qml#L41-L44)
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)

### App launching and IPC triggers
Launching an app from the launcher updates the openApps list and sets the active app. While the QML code shows local app lifecycle management, IPC integration typically occurs when the shell needs to start or manage apps via primed or other services. The primed daemon exposes commands for various subsystems (web, contacts, messages, mail, weather, voices) which can be invoked by the UI through IPC.

```mermaid
flowchart TD
Launch["User selects app in LauncherView"] --> CheckSandbox{"Play Store allowed?"}
CheckSandbox --> |No| Block["Add event: Play Store blocked"]
CheckSandbox --> |Yes| AddOpen["Add to openApps if not present"]
AddOpen --> SetActive["Set activeAppId and lastAppId"]
SetActive --> ShowApp["Load app component via Loader"]
Block --> End(["End"])
ShowApp --> End
```

**Diagram sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:430-450](file://ui/qml/main.qml#L430-L450)

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:430-450](file://ui/qml/main.qml#L430-L450)

## Dependency Analysis
The primed daemon depends on:
- IPC library for socket operations.
- Config module for platform and firewall configuration.
- Sysinfo and net modules for system metrics and network counters.
- Apps, fs, tts modules for app-related features, filesystem access, and text-to-speech.
- Permissions manifest for app capability controls.

```mermaid
graph LR
Primed["primed.c"] --> IPC["ipc.c / ipc.h"]
Primed --> Common["common.h"]
Primed --> Config["config module"]
Primed --> Sysinfo["sysinfo module"]
Primed --> Net["net module"]
Primed --> Apps["apps module"]
Primed --> FS["fs module"]
Primed --> TTS["tts module"]
Primed --> Perm["permissions.conf"]
```

**Diagram sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:12-12](file://system/include/prime/common.h#L12-L12)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:12-12](file://system/include/prime/common.h#L12-L12)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Performance Considerations
- Use line-based protocol to avoid large payloads and simplify parsing.
- Employ poll-based waits with timeouts to prevent blocking indefinitely.
- Keep JSON responses compact and escape strings safely to avoid overflow.
- Periodically write status.json to provide out-of-band health checks without extra IPC overhead.
- Limit event buffer size to control memory usage and ensure timely delivery of recent events.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common IPC issues and resolutions:
- Connection refused or timeout: Ensure primed is running and the socket path exists. Verify permissions on /run/prime and socket file mode.
- Empty or malformed request: primed returns error JSON for unknown commands or missing parameters. Validate request format before sending.
- Firewall mode change failure: primed validates modes and reports errors if prime-firewall fails. Check logs and config paths.
- Network operations offline: primed distinguishes offline vs blocked scenarios and returns appropriate flags. Inspect net-check results.

Reconnection strategy:
- Clients should retry connect with exponential backoff on transient errors.
- After reconnect, re-fetch status and events to synchronize UI state.
- Handle POLLHUP/POLLERR and close/reopen sockets gracefully.

Security considerations:
- Socket path is restricted to specific users/groups; ensure proper file permissions.
- Validate all incoming requests and sanitize outputs to prevent injection.
- Enforce app permissions via permissions.conf and deny sensitive capabilities unless explicitly allowed.

**Section sources**
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:411-416](file://system/daemons/primed.c#L411-L416)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Conclusion
The IPC integration between QML and primed uses a simple, robust line-based protocol over UNIX sockets. The daemon centralizes system state and event management, while the IPC library abstracts socket operations with safe timeouts and error handling. QML binds UI properties to system state and drives actions that translate into IPC calls. Proper error handling, reconnection logic, and permission validation ensure reliable and secure operation across the UI and system services.

[No sources needed since this section summarizes without analyzing specific files]