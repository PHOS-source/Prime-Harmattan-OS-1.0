# IPC Communication Layer

<cite>
**Referenced Files in This Document**
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.c](file://system/daemons/primed.c)
- [common.h](file://system/include/prime/common.h)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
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
This document describes the Inter-Process Communication (IPC) layer used by Prime Harmattan OS to expose system state and control operations via a UNIX domain socket. The primed daemon listens on a well-known path, accepts client connections, and implements a simple request-response protocol: one line-based JSON message per connection. Clients such as prime-ctl connect, send a single command line, receive a single JSON response line, and close the connection.

The design emphasizes:
- A minimal, line-oriented JSON protocol over UNIX sockets
- Robust socket lifecycle management with timeouts and error handling
- Strict input validation and safe JSON output escaping
- Secure defaults for file permissions and path handling
- Graceful shutdown and resource cleanup

## Project Structure
The IPC implementation is split across a small set of focused files:
- Header defining the public API
- Library implementing low-level socket helpers
- Daemon implementing the server-side protocol and business logic
- Client utility demonstrating usage
- Common configuration constants

```mermaid
graph TB
subgraph "Client"
CTL["prime-ctl.c"]
end
subgraph "Library"
IPCH["ipc.h"]
IPCC["ipc.c"]
end
subgraph "Server"
PRIMED["primed.c"]
COMMON["common.h"]
end
CTL --> |connect/send/recv| PRIMED
CTL --> |uses| IPCH
IPCH --> IPCC
PRIMED --> |uses| IPCH
PRIMED --> |uses| COMMON
```

**Diagram sources**
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Core Components
- IPC header defines the public API for listening, accepting, connecting, sending, receiving lines, and one-shot requests.
- IPC library provides robust implementations using poll-based waiting, non-blocking connect with timeout, and line-oriented I/O.
- primed daemon owns the UNIX socket, parses commands, validates inputs, generates JSON responses, and manages resources.
- prime-ctl client demonstrates how to build and send requests and print responses.

Key responsibilities:
- Socket lifecycle: create/bind/listen, accept with timeout, connect with timeout, close on errors
- Protocol framing: ensure exactly one request line and one response line per connection
- Security: validate paths, enforce mode bits, sanitize inputs, escape outputs
- Reliability: handle EINTR, partial writes, timeouts, and graceful shutdown

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Architecture Overview
The IPC architecture follows a classic UNIX domain socket pattern with a clear separation between transport and protocol:

- primed creates and binds a UNIX socket at a configured path with restrictive permissions
- Clients connect to that path and send a single-line request
- primed reads the line, dispatches to a handler, and replies with a single-line JSON response
- All I/O uses timeouts and careful error handling; resources are cleaned up on exit or error

```mermaid
sequenceDiagram
participant Client as "prime-ctl"
participant Lib as "libprime-ipc"
participant Server as "primed"
Client->>Lib : prime_ipc_request(path, request, reply, cap, timeout)
Lib->>Lib : prime_ipc_connect(path, timeout)
Lib-->>Client : fd or error
Client->>Lib : prime_ipc_send_all(fd, line)
Lib->>Server : TCP-like stream over UNIX socket
Server->>Server : prime_ipc_recv_line()
Server->>Server : handle_request()
Server->>Lib : prime_ipc_send_all(fd, json)
Lib-->>Client : prime_ipc_recv_line()
Lib-->>Client : reply buffer
Lib->>Lib : prime_ipc_close(fd)
```

**Diagram sources**
- [prime-ctl.c:46-95](file://system/daemons/prime-ctl.c#L46-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

## Detailed Component Analysis

### IPC API and Implementation
The IPC layer exposes a compact API for UNIX socket communication:
- Listen: create socket, bind to path, set permissions, listen with backlog
- Accept: wait for incoming connections with optional timeout
- Connect: non-blocking connect with timeout and error retrieval
- Send/Recv: reliable send-all and line-based recv with timeout
- One-shot request: convenience wrapper for connect/send/recv/close

Implementation highlights:
- Poll-based waiting ensures consistent timeout behavior
- Non-blocking connect with getsockopt SO_ERROR for accurate failure reporting
- Line reader stops at newline, handles EOF, and enforces capacity limits
- Send-all loops until all bytes are written or an error occurs

```mermaid
flowchart TD
Start(["prime_ipc_listen"]) --> ValidatePath["Validate path length"]
ValidatePath --> CreateSocket["socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC)"]
CreateSocket --> UnlinkOld["unlink(path)"]
UnlinkOld --> Bind["bind()"]
Bind --> SetMode{"chmod OK?"}
SetMode --> |No| Cleanup1["close + unlink"]
SetMode --> |Yes| Listen["listen(backlog)"]
Listen --> ReturnFD["return fd"]
Cleanup1 --> Fail(["fail"])
```

**Diagram sources**
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:14-45](file://system/lib/ipc.c#L14-L45)
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:83-95](file://system/lib/ipc.c#L83-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [ipc.c:245-249](file://system/lib/ipc.c#L245-L249)

### primed Daemon: Server-Side Protocol
The primed daemon:
- Initializes logging, signals, and directories
- Creates and binds the UNIX socket with mode 0660
- Enters a loop accepting clients with short timeouts, reading one request line, handling it, and replying with one JSON line
- Periodically writes status.json and pidfile
- Handles SIGHUP for config reload and SIGTERM/SIGINT for graceful shutdown

Command parsing and argument splitting:
- First token is the command; remaining text is arguments
- Some commands use bar-separated fields for values containing spaces
- Arguments are trimmed and validated before use

JSON generation:
- Responses are built into buffers and terminated with a newline
- Strings are escaped to prevent injection and malformed JSON

Security considerations:
- Path validation prevents overly long paths
- Mode bits restrict access to owner/group only
- Inputs are validated against allowed sets (e.g., firewall modes)
- Outputs are escaped

Timeouts and resource cleanup:
- Accept waits with a short timeout to allow periodic tasks
- Receive has a fixed timeout to avoid hanging connections
- On shutdown, the daemon closes the listen fd, unlinks the socket, removes pidfile, and frees configs

```mermaid
flowchart TD
A(["main()"]) --> B["Parse options"]
B --> C["Initialize logging and signals"]
C --> D["Create run dir and listen socket (mode 0660)"]
D --> E["Start event loop"]
E --> F{"accept(timeout=500ms)"}
F --> |client| G["recv_line(timeout=3000ms)"]
G --> H{"got > 0?"}
H --> |Yes| I["handle_request()"]
I --> J["send_reply(json)"]
J --> K["close(client_fd)"]
K --> E
H --> |No| L["continue loop"]
L --> E
E --> M{"stop_requested?"}
M --> |Yes| N["Close listen_fd, unlink socket, remove pidfile, free configs"]
N --> O(["exit(0)"])
```

**Diagram sources**
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### prime-ctl Client
The prime-ctl client:
- Parses options including an optional custom socket path
- Builds a single-line request from argv
- Uses the IPC one-shot request helper to connect, send, and receive
- Prints the response and returns a non-zero exit code if the response indicates an error

Usage examples:
- status, sysinfo, events, notify, firewall-mode, reload, ping, version
- Internet and app data commands like net-check, web fetch, contacts, messages, mail, weather, voices

**Section sources**
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

### Message Format Specification
Protocol rules:
- Transport: UNIX domain socket, SOCK_STREAM
- Framing: one request line followed by one response line per connection
- Request format: command followed by space-separated arguments; some commands use bar separators for multi-word values
- Response format: JSON object ending with a newline

Common commands:
- ping: health check
- version: service version
- status: platform and firewall state
- sysinfo: load, memory, swap, CPU count, network counters
- events: recent events ring
- notify <text>: add an event
- firewall-mode <strict|balanced|audit|panic>: change firewall mode
- reload: reload configuration files
- net-check: online/offline status
- net-get <url>: fetch URL through firewall
- web fetch <url>, web history: web browsing helpers
- contacts list/search/add/remove/count
- messages threads/read/send
- mail list/send/read/unread
- weather get/set
- voices list/find

Argument splitting:
- Commands that need values with spaces use bar separators
- Fields are trimmed before processing

JSON safety:
- All user-supplied strings are escaped before inclusion in responses

Error responses:
- Errors return a JSON object with ok=false and an error field describing the issue

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [prime-ctl.c:12-44](file://system/daemons/prime-ctl.c#L12-L44)

### Socket Management and Timeouts
Listen setup:
- Validates path length
- Creates AF_UNIX SOCK_STREAM socket with SOCK_CLOEXEC
- Removes stale socket file, binds, sets mode bits, and listens with a default backlog

Accept with timeout:
- Uses poll to wait for incoming connections
- Returns -1 on timeout or error

Connect with timeout:
- Sets socket non-blocking, initiates connect, and polls for POLLOUT
- Retrieves SO_ERROR to distinguish real failures from timeouts
- Defaults to 3000ms when no explicit timeout is provided

Receive line with timeout:
- Reads byte-by-byte until newline or EOF
- Enforces buffer capacity and returns appropriate errors

Send reliability:
- Loops until all bytes are sent or an error occurs
- Ignores EINTR and avoids SIGPIPE

Graceful shutdown:
- Listens for SIGTERM/SIGINT to stop the main loop
- On exit, closes listen fd, unlinks socket, removes pidfile, and frees configurations

**Section sources**
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:83-95](file://system/lib/ipc.c#L83-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)

### Security Considerations
- Socket permissions: listen socket created with mode 0660, restricting access to owner and group
- Path validation: rejects NULL or too-long paths to prevent overflow
- Input sanitization: trims whitespace, validates allowed values (e.g., firewall modes), and escapes all user-controlled strings in JSON responses
- Resource safety: uses SOCK_CLOEXEC to avoid leaking descriptors across exec, and cleans up on errors
- Error propagation: sets errno appropriately and returns -1 on failures

**Section sources**
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Examples of Common IPC Patterns
- Status query: send "status", receive JSON with service info, hostname, uptime, firewall mode, platform settings, and battery status
- Event notification: send "notify <message>", receive confirmation, event appears in the events ring
- Firewall mode change: send "firewall-mode balanced", receive updated mode, configuration saved, event logged

These patterns are implemented by the handlers in the daemon and exercised by the client tool.

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [prime-ctl.c:12-44](file://system/daemons/prime-ctl.c#L12-L44)

## Dependency Analysis
The IPC layer has clear boundaries:
- primed depends on the IPC API for socket operations and on common utilities for logging, filesystem helpers, and JSON escaping
- prime-ctl depends on the IPC API for one-shot requests
- The IPC library depends only on POSIX socket/poll/fcntl APIs

```mermaid
graph LR
PRIMECTL["prime-ctl.c"] --> IPCAPI["ipc.h / ipc.c"]
PRIMED["primed.c"] --> IPCAPI
PRIMED --> COMMON["common.h"]
IPCAPI --> POSIX["POSIX sockets/poll/fcntl"]
```

**Diagram sources**
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

**Section sources**
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Performance Considerations
- Use of poll avoids busy-waiting and supports precise timeouts
- Non-blocking connect with SO_ERROR reduces latency on immediate failures
- Line-based protocol minimizes buffering overhead
- Short accept timeouts allow periodic tasks (status updates, config reload checks) without blocking
- Avoid SIGPIPE by using MSG_NOSIGNAL and ignoring SIGPIPE in the daemon

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Cannot reach primed: verify socket path exists and permissions allow access; check that primed is running and listening
- Connection timeout: ensure primed is responsive; consider increasing client timeout
- Permission denied: confirm socket mode 0660 and process UID/GID membership
- Unknown command: verify command spelling and supported commands
- Bad firewall mode: use one of strict, balanced, audit, panic
- Empty request: include at least a command token

Diagnostic steps:
- Check primed logs for errors and events
- Verify status.json and pidfile presence
- Use prime-ctl with verbose logging to inspect errors

**Section sources**
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)
- [prime-ctl.c:46-95](file://system/daemons/prime-ctl.c#L46-L95)

## Conclusion
The IPC layer provides a secure, efficient, and easy-to-use mechanism for inter-process communication in Prime Harmattan OS. Its line-based JSON protocol over UNIX sockets, combined with robust socket management, timeouts, and strict input/output handling, ensures reliable operation. The primed daemon centralizes system state and control operations, while prime-ctl offers a straightforward client interface. Together, they form a solid foundation for building additional tools and services that interact safely with the platform.

[No sources needed since this section summarizes without analyzing specific files]