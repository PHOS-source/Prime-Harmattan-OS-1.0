# Secure IPC Communication

<cite>
**Referenced Files in This Document**
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [README.md](file://system/README.md)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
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
This document describes the secure inter-process communication (IPC) system used by Prime Harmattan OS. The system uses UNIX domain sockets to provide a simple, line-based request-reply protocol between privileged system services and applications. The platform daemon primed owns the main socket and exposes commands for status, networking, contacts, messages, mail, weather, and voice capabilities. Clients such as prime-ctl and other daemons connect over this socket using a one-line JSON request and receive a one-line JSON reply.

The documentation explains:
- The UNIX socket-based IPC protocol and message format
- Authentication and authorization boundaries enforced by process identity and file permissions
- Message serialization and validation performed on both client and server sides
- Error handling and timeout mechanisms that protect against denial-of-service conditions
- Security context propagation through process credentials and sandboxing configuration
- Usage patterns for common operations and debugging techniques for IPC-related security issues
- Security implications and best practices for implementing secure IPC in applications

## Project Structure
The IPC implementation is split into three layers:
- A shared C library providing low-level UNIX socket helpers
- A privileged platform daemon primed that listens on a UNIX socket and handles requests
- Client tools and daemons that connect to the socket and issue commands

```mermaid
graph TB
subgraph "Client Processes"
CTL["prime-ctl"]
DNSGUARD["prime-dnsguard"]
APPS["Built-in Apps"]
end
subgraph "Platform Daemon"
PRIMED["primed"]
LIB["libprime-ipc"]
end
SOCKET["UNIX Socket<br/>/run/prime/primed.sock"]
CTL --> SOCKET
DNSGUARD --> SOCKET
APPS --> SOCKET
SOCKET --> PRIMED
PRIMED --> LIB
```

**Diagram sources**
- [primed.c:640-670](file://system/daemons/primed.c#L640-L670)
- [prime-ctl.c:46-94](file://system/daemons/prime-ctl.c#L46-L94)
- [prime-dnsguard.c:92](file://system/daemons/prime-dnsguard.c#L92)
- [ipc.c:47-144](file://system/lib/ipc.c#L47-L144)

**Section sources**
- [README.md:25-69](file://system/README.md#L25-L69)
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [prime-ctl.c:1-44](file://system/daemons/prime-ctl.c#L1-L44)

## Core Components
- libprime-ipc: Provides functions to create, bind, listen, accept, connect, send, receive lines, and perform one-shot requests over UNIX sockets with timeouts and error handling.
- primed: Privileged daemon that owns the platform socket, parses commands, validates arguments, performs actions, and returns JSON responses.
- prime-ctl: Command-line client that builds a request line, connects to the socket, sends the request, and prints the JSON reply.
- prime-dnsguard: Another daemon that queries primed for network state using the same IPC interface.

Key responsibilities:
- Socket lifecycle management and permission enforcement via file modes
- Line-based framing with newline delimiters
- Request parsing and command dispatch in primed
- JSON response construction and escaping
- Timeouts on connect, accept, and read paths to prevent resource exhaustion

**Section sources**
- [ipc.h:1-29](file://system/include/prime/ipc.h#L1-L29)
- [ipc.c:14-249](file://system/lib/ipc.c#L14-L249)
- [primed.c:232-243](file://system/daemons/primed.c#L232-L243)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [prime-ctl.c:46-94](file://system/daemons/prime-ctl.c#L46-L94)
- [prime-dnsguard.c:92](file://system/daemons/prime-dnsguard.c#L92)

## Architecture Overview
The architecture centers around a single UNIX socket owned by primed. Clients connect, send a single line containing a command and optional arguments, and receive a single JSON line. primed enforces argument validation and performs privileged operations under its own process credentials. File permissions on the socket restrict access to authorized users and groups.

```mermaid
sequenceDiagram
participant Client as "Client Process"
participant Lib as "libprime-ipc"
participant Primed as "primed"
participant FS as "Filesystem Permissions"
Client->>Lib : prime_ipc_request(path, request, reply, cap, timeout_ms)
Lib->>FS : Check socket path and mode
Lib->>Primed : Connect to UNIX socket
Primed-->>Lib : Accept connection
Lib->>Primed : Send request line
Primed->>Primed : Parse command and validate args
Primed->>Primed : Perform action or query state
Primed->>Lib : Send JSON reply line
Lib-->>Client : Return reply buffer
```

**Diagram sources**
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:640-670](file://system/daemons/primed.c#L640-L670)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

## Detailed Component Analysis

### libprime-ipc: UNIX Socket Helpers
The IPC library provides:
- Listening and binding with stale socket cleanup and explicit mode setting
- Non-blocking connect with timeout and error retrieval
- Buffered send-all ensuring complete transmission
- Line-based receive with size limits and timeout
- One-shot request helper combining connect, send, and receive

Security-relevant behaviors:
- Stale socket removal before bind prevents hijacking via leftover files
- Explicit chmod sets restrictive permissions on the socket file
- SOCK_CLOEXEC reduces risk of leaking descriptors across exec
- MSG_NOSIGNAL avoids unexpected process termination on broken pipes
- Strict buffer bounds checking prevents overflow on receive

```mermaid
flowchart TD
Start(["prime_ipc_listen"]) --> ValidatePath["Validate path length"]
ValidatePath --> CreateSocket["Create AF_UNIX socket"]
CreateSocket --> UnlinkOld["Unlink stale socket file"]
UnlinkOld --> Bind["Bind to address"]
Bind --> SetMode["chmod socket file"]
SetMode --> Listen["listen() with backlog"]
Listen --> Done(["Return fd"])
Start2(["prime_ipc_connect"]) --> ValidatePath2["Validate path length"]
ValidatePath2 --> CreateSocket2["Create AF_UNIX socket"]
CreateSocket2 --> SetNonBlock["Set non-blocking"]
SetNonBlock --> TryConnect["connect()"]
TryConnect --> InProgress{"EINPROGRESS/EAGAIN?"}
InProgress --> |Yes| WaitOut["poll POLLOUT with timeout"]
WaitOut --> GetError["getsockopt SO_ERROR"]
GetError --> Success{"error == 0?"}
Success --> |Yes| SetBlocking["Set blocking"]
Success --> |No| Fail(["Return -1"])
InProgress --> |No| CheckErr{"errno != EINPROGRESS/EAGAIN?"}
CheckErr --> |Yes| CloseFail["close() and return -1"]
CheckErr --> |No| SetBlocking
SetBlocking --> Done2(["Return fd"])
```

**Diagram sources**
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)

**Section sources**
- [ipc.h:1-29](file://system/include/prime/ipc.h#L1-L29)
- [ipc.c:14-249](file://system/lib/ipc.c#L14-L249)

### primed: Platform Daemon and Command Dispatcher
primed owns the platform socket and implements a command dispatcher. It:
- Creates the run directory and binds the socket with mode 0660 and backlog 16
- Accepts connections with a short timeout loop
- Reads a single request line with a bounded buffer and timeout
- Parses the first word as the command and routes to handlers
- Validates arguments and constructs JSON replies with escaping

Security-relevant behaviors:
- Socket mode 0660 restricts access to owner and group
- Bounded buffers for request and reply reduce memory pressure
- Argument validation prevents malformed input from causing errors
- JSON escaping prevents injection into responses
- Commands like firewall-mode are whitelisted and validated

```mermaid
flowchart TD
Entry(["main()"]) --> Setup["Open logs, signals, dirs"]
Setup --> Listen["prime_ipc_listen(path, 0660, 16)"]
Listen --> Loop{"stop_requested?"}
Loop --> |No| Accept["prime_ipc_accept(listen_fd, 500)"]
Accept --> GotConn{"client_fd >= 0?"}
GotConn --> |Yes| ReadLine["prime_ipc_recv_line(request, 1536, 3000)"]
ReadLine --> Handle["handle_request(client_fd, request)"]
Handle --> CloseConn["close(client_fd)"]
CloseConn --> Loop
GotConn --> |No| Loop
Loop --> |Yes| Cleanup["Close listen fd, unlink socket, free config"]
```

**Diagram sources**
- [primed.c:640-670](file://system/daemons/primed.c#L640-L670)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [primed.c:232-243](file://system/daemons/primed.c#L232-L243)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

### prime-ctl: CLI Client Pattern
prime-ctl demonstrates the standard client pattern:
- Builds a request line from argv
- Calls prime_ipc_request with a fixed-size reply buffer and timeout
- Prints the JSON reply and exits with a non-zero code if ok is false

Usage examples:
- status, sysinfo, events, notify, firewall-mode, reload, ping, version
- net-check, net-get, web fetch/history, contacts list/add/remove/count
- messages threads/read/send, mail list/send/read/unread
- weather get/set, voices list/find

**Section sources**
- [prime-ctl.c:1-44](file://system/daemons/prime-ctl.c#L1-L44)
- [prime-ctl.c:46-94](file://system/daemons/prime-ctl.c#L46-L94)
- [README.md:25-69](file://system/README.md#L25-L69)

### prime-dnsguard: Daemon Using IPC
prime-dnsguard connects to primed to check network state using the same IPC interface with a short timeout. This shows how background daemons can safely query system state without direct kernel access.

**Section sources**
- [prime-dnsguard.c:92](file://system/daemons/prime-dnsguard.c#L92)

## Dependency Analysis
The IPC layer depends on POSIX sockets and filesystem permissions. primed depends on libprime-ipc for transport and on internal modules for system info, networking, contacts, messages, mail, weather, and voices. Clients depend only on libprime-ipc and the socket path.

```mermaid
graph LR
IPC_LIB["libprime-ipc"] --> PRIMED["primed"]
IPC_LIB --> CTL["prime-ctl"]
IPC_LIB --> DNSGUARD["prime-dnsguard"]
PRIMED --> SYSINFO["sysinfo module"]
PRIMED --> NET["net module"]
PRIMED --> APPS["apps module"]
PRIMED --> TTS["tts module"]
PRIMED --> FS["fs module"]
```

**Diagram sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [prime-ctl.c:4-5](file://system/daemons/prime-ctl.c#L4-L5)
- [prime-dnsguard.c:92](file://system/daemons/prime-dnsguard.c#L92)

**Section sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [prime-ctl.c:4-5](file://system/daemons/prime-ctl.c#L4-L5)

## Performance Considerations
- Backlog and timeouts: primed uses a backlog of 16 and accepts with a 500 ms poll timeout; clients use timeouts on connect and read to avoid hanging.
- Buffer sizes: request buffer is 1536 bytes and reply buffer is 16384 bytes; libprime-ipc enforces caps to prevent unbounded growth.
- Non-blocking connect: connect uses non-blocking I/O with poll and SO_ERROR to fail fast on refused or unreachable endpoints.
- Minimal per-request overhead: one request line and one reply line per connection simplifies concurrency and reduces resource usage.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and diagnostics:
- Connection refused or timeout: verify primed is running and the socket path matches PRIME_SOCK_PATH. Check errno values returned by prime_ipc_connect and ETIMEDOUT behavior.
- Permission denied: ensure the socket file mode allows the calling user/group. primed creates the socket with mode 0660; adjust ownership or group membership as needed.
- Request too long: prime-ctl rejects oversized requests; trim arguments or split operations.
- Unknown command or empty request: primed returns an error JSON; verify command spelling and argument formatting.
- Network operations failing: primed delegates to the firewall and network modules; check online status and firewall mode.

Debugging steps:
- Use prime-ctl to test connectivity and parse JSON output.
- Enable debug logging in primed with the verbose flag to inspect startup and errors.
- Inspect /run/prime/primed.sock permissions and ownership.
- Review primed logs for event notifications and configuration reloads.

**Section sources**
- [prime-ctl.c:46-94](file://system/daemons/prime-ctl.c#L46-L94)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

## Conclusion
Prime Harmattan OS uses a minimal, secure UNIX socket IPC design centered on primed. The protocol is simple and auditable: one request line and one JSON reply line per connection. Security is enforced through process credentials, restrictive socket file permissions, bounded buffers, argument validation, and JSON escaping. Timeouts and non-blocking connect logic mitigate denial-of-service risks. Applications should follow the established client pattern, respect buffer limits, validate inputs, and rely on primed for privileged operations.

[No sources needed since this section summarizes without analyzing specific files]