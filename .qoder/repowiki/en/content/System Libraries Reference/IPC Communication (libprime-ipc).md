# IPC Communication (libprime-ipc)

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.h](file://system/include/prime/common.h)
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
This document describes the libprime-ipc UNIX socket protocol used by Prime OS to communicate with the platform daemon primed over /run/prime/primed.sock. It explains the client-server model, connection lifecycle, message framing, request-response patterns, supported commands, JSON payload formats, error handling, and operational guidance for debugging and monitoring.

The protocol is intentionally simple: each connection carries one request line followed by exactly one JSON reply line. The server owns the UNIX domain socket and processes requests synchronously per connection.

## Project Structure
The IPC implementation spans a small set of focused files:
- Daemon entry point and request handlers: system/daemons/primed.c
- IPC library for clients and server: system/lib/ipc.c and system/include/prime/ipc.h
- Common definitions and helpers: system/include/prime/common.h
- Security policy reference: system/etc/prime/permissions.conf

```mermaid
graph TB
subgraph "Client"
C["Application or tool"]
end
subgraph "Server"
P["primed daemon"]
H["Request handler"]
S["System services<br/>sysinfo, net, apps, fs, tts"]
end
U["UNIX socket<br/>/run/prime/primed.sock"]
C --> |"connect + send line"| U
U --> P
P --> H
H --> S
H --> |"JSON line"| U
U --> C
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Core Components
- primed daemon: Owns the UNIX socket at /run/prime/primed.sock, accepts connections, parses one-line requests, executes handlers, and replies with a single JSON line.
- libprime-ipc: Provides functions to listen, accept, connect, send, receive lines, and perform one-shot request/response calls.
- Common helpers: Logging, file utilities, JSON escaping, monotonic time, and path constants such as PRIME_SOCK_PATH.

Key responsibilities:
- Connection management: non-blocking connect with timeout, blocking I/O for line framing, and safe close.
- Message framing: newline-delimited text request; newline-delimited JSON response.
- Command dispatch: command name plus optional arguments parsed from the same line.
- JSON responses: all replies are JSON objects on a single line.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Architecture Overview
The architecture is a classic UNIX domain socket client-server model:
- Server binds to /run/prime/primed.sock with restricted permissions and listens for connections.
- Clients connect, send a single request line, and read a single JSON response line.
- The server processes requests synchronously and returns immediately after replying.

```mermaid
sequenceDiagram
participant Client as "Client process"
participant Socket as "/run/prime/primed.sock"
participant Primed as "primed daemon"
participant Handler as "handle_request()"
participant Services as "sysinfo/net/apps/fs/tts"
Client->>Socket : connect(path, timeout)
Socket-->>Primed : accept()
Primed->>Client : prime_ipc_recv_line(request)
Primed->>Handler : parse(command,args)
Handler->>Services : query or action
Services-->>Handler : result
Handler-->>Primed : JSON string
Primed->>Client : prime_ipc_send_all(JSON + "\\n")
Client-->>Primed : close()
```

**Diagram sources**
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Detailed Component Analysis

### Protocol Framing and Transport
- Transport: AF_UNIX SOCK_STREAM.
- Framing: One request line terminated by newline; one JSON response line terminated by newline.
- Timeouts: Connect and recv operations support configurable timeouts.
- Line length: Request buffer is bounded; oversized input triggers an error.

```mermaid
flowchart TD
Start(["Connect"]) --> SendLine["Send request line ending with '\\n'"]
SendLine --> WaitReply["Wait for response line"]
WaitReply --> ReplyOK{"Response received?"}
ReplyOK --> |Yes| Parse["Parse JSON object"]
ReplyOK --> |No| Error["Return error or timeout"]
Parse --> End(["Close connection"])
Error --> End
```

**Diagram sources**
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

**Section sources**
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)

### Request-Line Format
- Format: command [arguments...]
- Parsing: The first whitespace-delimited token is the command; the remainder is treated as arguments.
- Some commands take subcommands and bar-separated fields for multi-word values.

Examples of argument styles:
- Simple: ping
- Subcommand: web fetch https://example.com
- Bar-separated: mail send user@example.com|Subject|Body

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Supported Commands and JSON Responses
All commands return a JSON object on a single line. Success responses include "ok": true; errors include "ok": false and an "error" field.

- ping
  - Purpose: Liveness check.
  - Response: service name and ok flag.

- version
  - Purpose: Report daemon version.
  - Response: service name and version string.

- status
  - Purpose: High-level service status.
  - Response: includes service, version, pid, hostname, uptime_s, load averages, cpu_count, firewall mode, platform shell and power settings, and optional battery info.

- sysinfo
  - Purpose: Detailed system metrics.
  - Response: load averages, uptime_s, memory and swap sizes, cpu_count, network rx/tx bytes.

- events
  - Purpose: Retrieve recent events pushed via notify.
  - Response: array of events with at_ms and text.

- notify
  - Purpose: Push a new event into the ring buffer.
  - Arguments: free-form text.
  - Response: ok flag.

- firewall-mode
  - Purpose: Change firewall mode.
  - Arguments: strict, balanced, audit, or panic.
  - Response: ok and new mode.

- reload
  - Purpose: Reload configuration files.
  - Response: ok flag.

- net-check
  - Purpose: Check online status.
  - Response: ok and online boolean.

- net-get
  - Purpose: Fetch a URL and return a truncated body with metadata.
  - Arguments: URL.
  - Response: ok, url, bytes, title, body (escaped).

- web
  - Subcommands:
    - fetch <url>: Same behavior as net-get.
    - history: Return web history entries.
  - Response: ok and data or error.

- contacts
  - Subcommands: list, add, remove, count.
  - Add format: Name|Phone.
  - Response: ok and data or error.

- messages
  - Subcommands: threads, read <thread>, send <thread>|<text>.
  - Response: ok and data or error.

- mail
  - Subcommands: list, send <to>|<subject>|<body>, read <id>, unread.
  - Response: ok and data or error.

- weather
  - Subcommands: set <json>, get.
  - Response: ok and data or error.

- voices
  - Subcommands: list, find <lang> [gender].
  - Response: ok and voice details or error.

Error codes and messages:
- Errors are returned as JSON with "ok": false and an "error" string describing the issue.
- Unknown commands return an error including the attempted command.

**Section sources**
- [primed.c:103-187](file://system/daemons/primed.c#L103-L187)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Authentication and Permission Model
- Authentication: There is no explicit authentication handshake in the protocol. Access control relies on UNIX domain socket file permissions.
- Socket permissions: The server creates the socket with restrictive permissions, limiting access to authorized users.
- Process boundaries: The daemon runs as a privileged process; clients must be appropriately authorized to connect.
- Application permissions: A separate manifest defines app-level permissions for storage, camera, mic, and location. While not enforced directly by the IPC layer, it informs which capabilities applications may use.

Operational notes:
- Ensure the socket directory and file have appropriate ownership and mode bits.
- Restrict who can connect to the socket based on OS user/group permissions.
- Validate inputs on the client side before sending to avoid unnecessary privileged operations.

**Section sources**
- [primed.c:634-644](file://system/daemons/primed.c#L634-L644)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Connection Lifecycle Management
- Server startup:
  - Create run directory if needed.
  - Listen on the socket path with a defined backlog.
  - Write PID and status files.
  - Enter main loop accepting connections.
- Per-connection flow:
  - Accept connection.
  - Read one request line with timeout.
  - Dispatch to handler and send one JSON line.
  - Close connection.
- Shutdown:
  - Handle SIGTERM/SIGINT to stop the loop.
  - Clean up socket and PID files.

```mermaid
stateDiagram-v2
[*] --> Listening
Listening --> Accepting : "client connects"
Accepting --> Processing : "recv request line"
Processing --> Replying : "build JSON"
Replying --> Closed : "close fd"
Closed --> Accepting : "next client"
Listening --> Stopping : "signal"
Stopping --> [*]
```

**Diagram sources**
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

**Section sources**
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

### Error Handling Strategies
- Invalid parameters: EINVAL or EMSGSIZE for malformed buffers or oversized lines.
- Network errors: ETIMEDOUT for connect/recv timeouts; ECONNREFUSED when server is unavailable.
- Command errors: JSON "ok": false with descriptive "error" strings.
- Resource limits: Truncated outputs and safe escapes prevent buffer overflows.

Best practices:
- Always handle timeouts on connect and recv.
- Treat any non-zero return from send/recv as a terminal error for that request.
- Log and surface detailed error strings from the server for diagnostics.

**Section sources**
- [ipc.c:14-32](file://system/lib/ipc.c#L14-L32)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Performance Considerations
- One request per connection: Each call opens a new connection, sends a line, reads a line, and closes. For high-frequency communication, consider batching multiple logical operations on the client side between calls.
- Backlog and accept: The server uses a fixed backlog; under heavy load, ensure clients retry with backoff.
- Buffer sizes: Request and response buffers are bounded; large payloads are truncated or rejected safely.
- Poll-based I/O: Non-blocking connect and poll-based waits reduce CPU usage during idle periods.
- Status updates: The daemon periodically writes a status file; clients can monitor this for health checks without frequent IPC calls.

[No sources needed since this section provides general guidance]

### Examples of Common IPC Operations
- System queries:
  - Use status or sysinfo to retrieve system state and metrics.
- Event subscriptions:
  - Use events to poll recent events; push new events with notify.
- Command execution:
  - Use firewall-mode to change firewall behavior.
  - Use web fetch or net-get to retrieve content.
  - Use contacts, messages, mail, weather, and voices for application features.

Implementation references:
- See the command dispatch and JSON builders in the daemon for exact payload shapes.
- Use the one-shot request helper to simplify client code.

**Section sources**
- [primed.c:103-187](file://system/daemons/primed.c#L103-L187)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Dependency Analysis
The IPC layer depends on low-level POSIX sockets and common helpers:
- primed depends on ipc.h/c for socket operations and on common.h for logging, paths, and JSON escaping.
- libprime-ipc depends on poll, fcntl, and standard socket APIs.

```mermaid
graph LR
A["primed.c"] --> B["ipc.h"]
A --> C["common.h"]
D["ipc.c"] --> B
D --> E["POSIX sockets<br/>poll/fcntl"]
A --> F["sysinfo/net/apps/fs/tts"]
```

**Diagram sources**
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-12](file://system/lib/ipc.c#L1-L12)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

**Section sources**
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-12](file://system/lib/ipc.c#L1-L12)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Performance Considerations
- Minimize round-trips: Group related operations logically on the client side; the protocol does not support pipelining within a single connection.
- Use timeouts wisely: Set reasonable connect and recv timeouts to avoid hanging clients.
- Monitor status.json: Use the periodically updated status file for lightweight health checks instead of frequent IPC calls.
- Avoid large payloads: Keep requests concise; responses are bounded and may truncate large bodies.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Cannot connect:
  - Verify the socket exists at /run/prime/primed.sock and has correct permissions.
  - Check that primed is running and listening.
  - Inspect errno for ETIMEDOUT or ECONNREFUSED.
- Empty or truncated responses:
  - Ensure the request line ends with a newline.
  - Check buffer sizes; oversized requests are rejected.
- Permission denied:
  - Confirm the calling process has access to the socket path.
  - Review socket directory and file modes created by the daemon.
- Unexpected errors:
  - Look for "ok": false and the "error" string in the JSON response.
  - Enable debug logging in the daemon to see internal diagnostics.

Monitoring and debugging:
- Use status.json for periodic health checks.
- Use ping for quick liveness tests.
- Enable verbose logging in the daemon to capture detailed traces.

**Section sources**
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)

## Conclusion
The libprime-ipc protocol provides a minimal, robust, and secure mechanism for local inter-process communication with the primed daemon. Its line-framed JSON design simplifies client implementations while maintaining strong safety through bounded buffers and permission-based access control. By following the recommended patterns for connection management, error handling, and performance tuning, applications can reliably interact with system services, manage events, and execute controlled commands.