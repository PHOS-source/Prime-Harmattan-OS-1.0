# IPC Communication with primed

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
This document explains the inter-process communication (IPC) protocol used by Prime OS applications to talk to the platform daemon primed over a UNIX domain socket at /run/prime/primed.sock. It covers message formats, request/response patterns, available endpoints for system state and service coordination, connection management, timeouts, error handling, debugging techniques, and performance guidance for high-frequency use.

The protocol is intentionally simple: each request is a single line terminated by a newline, and each response is a single JSON line terminated by a newline. The client library provides helpers to connect, send, receive one line, and perform a one-shot request.

## Project Structure
The IPC implementation spans three main areas:
- Client-side C library that implements UNIX socket helpers and the one-shot request pattern.
- Server-side daemon primed that listens on the UNIX socket and dispatches commands.
- Shared constants and logging utilities used by both sides.

```mermaid
graph TB
subgraph "Client"
APP["Prime OS Application"]
LIB["libprime-ipc<br/>UNIX socket helpers"]
end
subgraph "System"
PRIMED["primed daemon<br/>/run/prime/primed.sock"]
UTILS["Shared utils<br/>logging, paths"]
end
APP --> LIB
LIB --> |AF_UNIX SOCK_STREAM| PRIMED
PRIMED --> UTILS
```

**Diagram sources**
- [ipc.c:47-144](file://system/lib/ipc.c#L47-L144)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [common.h:11-14](file://system/include/prime/common.h#L11-L14)

**Section sources**
- [ipc.h:1-29](file://system/include/prime/ipc.h#L1-L29)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Core Components
- Client library (libprime-ipc): Provides functions to listen, accept, connect, send all bytes, read one line, and perform a one-shot request with timeout support.
- Daemon (primed): Owns the UNIX socket, accepts connections, reads one request line, dispatches to command handlers, and replies with one JSON line.
- Shared definitions: Defines default socket path, run directory, and version constants.

Key responsibilities:
- Connection lifecycle: create socket, bind/listen (server), connect (client), set timeouts, close.
- Message framing: one-line request, one-line JSON response.
- Error propagation: return -1 on errors, set errno appropriately, and include structured JSON error responses from the server.

**Section sources**
- [ipc.h:1-29](file://system/include/prime/ipc.h#L1-L29)
- [ipc.c:14-250](file://system/lib/ipc.c#L14-L250)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [common.h:11-14](file://system/include/prime/common.h#L11-L14)

## Architecture Overview
The architecture is a classic client-server model using a UNIX domain stream socket. Clients open a connection, send a single request line, receive a single JSON response line, and close the connection. The daemon processes requests synchronously per connection.

```mermaid
sequenceDiagram
participant App as "Application"
participant Lib as "libprime-ipc"
participant Sock as "UNIX Socket<br/>/run/prime/primed.sock"
participant D as "primed daemon"
App->>Lib : prime_ipc_request(path, request, reply, cap, timeout_ms)
Lib->>Sock : Connect (non-blocking + poll)
Sock-->>Lib : Connected or error
Lib->>Sock : Send request line (newline-terminated)
Lib->>Sock : Receive one line (newline-terminated)
Sock-->>Lib : JSON response line
Lib-->>App : Reply buffer or error
Note over Lib,D : Each request uses a new connection
```

**Diagram sources**
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)

## Detailed Component Analysis

### Protocol Specification
- Transport: AF_UNIX SOCK_STREAM.
- Address: /run/prime/primed.sock (default).
- Framing: One request line followed by a newline; one response line followed by a newline.
- Request format: Command string optionally followed by arguments separated by spaces. Some commands accept fields separated by pipe characters.
- Response format: A single JSON object ending with a newline. Successful responses include an ok field; failures include ok:false and an error field.

Message examples (described conceptually):
- Ping: request "ping\n", response includes ok:true and service name.
- Version: request "version\n", response includes version string.
- Status: request "status\n", response includes service metadata, hostname, uptime, load averages, CPU count, firewall mode, shell and power settings, and optional battery info.
- Sysinfo: request "sysinfo\n", response includes load averages, uptime, memory and swap sizes, CPU count, and network counters.
- Events: request "events\n", response includes recent events with timestamps and text.
- Notify: request "notify <text>\n", response ok:true if accepted.
- Firewall mode: request "firewall-mode <mode>\n", where mode is strict, balanced, audit, or panic.
- Reload: request "reload\n", reloads configuration files.
- Network checks: request "net-check\n" returns online status; "net-get <url>\n" fetches via firewall and returns result.
- Web: request "web fetch <url>\n" or "web history\n".
- Contacts: request "contacts list [q]\n", "contacts add <Name>|<Phone>\n", "contacts remove <Name>\n", "contacts count\n".
- Messages: request "messages threads\n", "messages read <thread>\n", "messages send <thread>|<text>\n".
- Mail: request "mail list [q]\n", "mail send <to>|<subject>|<body>\n", "mail read <id>\n", "mail unread\n".
- Weather: request "weather get\n" or "weather set <json>\n".
- Voices: request "voices list\n" or "voices find <lang> [gender]\n".

Error handling:
- Unknown commands return ok:false with an error field and the command echoed.
- Missing required arguments return ok:false with descriptive error messages.
- I/O and parsing errors propagate through the client library as -1 with errno set.

Timeouts:
- Client connect uses non-blocking connect plus poll with a timeout. If no timeout is provided, a default is applied.
- Read operations wait up to the specified timeout for a complete line.
- Daemon accepts clients with a short polling interval and reads a request line with a fixed timeout.

Connection model:
- Each request-response pair uses a fresh connection. There is no persistent session or multiplexing.

Authentication and security:
- Access control relies on UNIX file permissions for the socket file. The daemon binds the socket with restricted permissions and sets umask/mode accordingly.
- No application-level authentication is implemented; trust is based on local process identity and filesystem permissions.

```mermaid
flowchart TD
Start(["Client calls prime_ipc_request"]) --> Connect["Connect to /run/prime/primed.sock<br/>with timeout"]
Connect --> ConnOK{"Connected?"}
ConnOK --> |No| ReturnErr["Return -1 with errno"]
ConnOK --> |Yes| SendReq["Send request line (newline-terminated)"]
SendReq --> SendOK{"Sent?"}
SendOK --> |No| CloseConn["Close socket"] --> ReturnErr
SendOK --> |Yes| RecvLine["Receive one line with timeout"]
RecvLine --> RecvOK{"Received line?"}
RecvOK --> |No| CloseConn2["Close socket"] --> ReturnErr
RecvOK --> |Yes| ParseJSON["Parse JSON response"]
ParseJSON --> Done(["Return reply buffer"])
```

**Diagram sources**
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [ipc.c:14-250](file://system/lib/ipc.c#L14-L250)

### Available Endpoints and Use Cases
- System state access:
  - ping, version, status, sysinfo, events.
- Service discovery and health:
  - status includes service name, version, pid, hostname, uptime, load averages, CPU count, firewall mode, and optional battery information.
- Inter-process coordination:
  - notify to push events visible in the UI.
  - firewall-mode to change firewall policy.
  - reload to refresh configuration without restart.
- Internet and app data:
  - net-check, net-get, web fetch/history.
  - contacts, messages, mail, weather, voices.

These endpoints are exposed by the daemon’s command dispatcher and are consumed by tools such as prime-ctl and other system components.

**Section sources**
- [primed.c:370-556](file://system/daemons/primed.c#L370-L556)
- [prime-ctl.c:12-38](file://system/daemons/prime-ctl.c#L12-L38)

### Connection Management
- Listen/bind (server): Creates a UNIX socket, unlinks any stale file, sets permissions, and starts listening with a backlog.
- Accept (server): Polls for incoming connections with a timeout and accepts with close-on-exec.
- Connect (client): Creates a non-blocking socket, attempts connect, polls for POLLOUT with a timeout, then retrieves SO_ERROR to determine success or failure.
- Send/recv: Sends all bytes reliably; reads one line at a time with timeout and size limits.
- Close: Ensures sockets are closed after use.

Timeouts:
- Client connect defaults to a bounded timeout when none is specified.
- Line reading respects the caller-provided timeout.
- Daemon accepts with a short poll interval and reads with a fixed timeout.

**Section sources**
- [ipc.c:47-144](file://system/lib/ipc.c#L47-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)

### Authentication and Security Considerations
- Filesystem-based access control: The daemon binds the socket with restrictive permissions. Only authorized users can connect.
- No application-level auth: Trust is delegated to the operating system’s user/group permissions and socket file modes.
- Input validation: Commands validate arguments and reject unknown commands or missing parameters with structured error responses.
- Logging: The daemon logs events and configuration reloads for operational visibility.

**Section sources**
- [primed.c:640-651](file://system/daemons/primed.c#L640-L651)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Synchronous and Asynchronous Patterns
- Synchronous: The one-shot request function connects, sends, receives, and closes for each call. This is simple and safe for low-frequency calls.
- Asynchronous: Applications can implement their own event loop by using connect, send_all, and recv_line directly, integrating with poll/epoll for non-blocking I/O. The library exposes these primitives for advanced usage.

Retry logic:
- The library does not implement retries. Callers should implement retry with backoff for transient failures such as ETIMEDOUT or ECONNREFUSED.

Graceful degradation:
- When primed is unavailable, clients should detect connection errors and fall back to cached state or degraded functionality. For example, UI components can show offline indicators and defer actions until connectivity is restored.

**Section sources**
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

### Code Examples and Usage Paths
- One-shot request: Use the one-shot helper to send a command and receive a JSON line. See the client helper path for connecting, sending, and receiving.
- CLI tool: The prime-ctl utility demonstrates how to build request lines and parse responses for common commands.

For concrete code references:
- One-shot request flow: [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- CLI usage patterns: [prime-ctl.c:12-38](file://system/daemons/prime-ctl.c#L12-L38)

[No code snippets included here; refer to the source paths above.]

### Debugging Techniques
- Monitor socket activity: Use standard UNIX socket monitoring tools to observe connections and traffic on /run/prime/primed.sock.
- Enable debug logging: The daemon supports a verbose logging flag for detailed output during troubleshooting.
- Check status file: The daemon writes a status file under the run directory for external monitoring.

Operational tips:
- Verify socket permissions and ownership.
- Confirm the daemon is running and listening.
- Inspect daemon logs for configuration reloads and events.

**Section sources**
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)

## Dependency Analysis
The IPC layer depends on shared utilities for logging, paths, and JSON escaping. The daemon depends on system info, networking, apps, and TTS modules to produce responses.

```mermaid
graph LR
IPC_LIB["libprime-ipc<br/>ipc.c"] --> COMMON["common.h<br/>paths, logging"]
PRIMED["primed.c"] --> IPC_LIB
PRIMED --> SYSINFO["sysinfo module"]
PRIMED --> NET["net module"]
PRIMED --> APPS["apps module"]
PRIMED --> TTS["tts module"]
PRIMED --> FS["fs module"]
```

**Diagram sources**
- [ipc.c:1-13](file://system/lib/ipc.c#L1-L13)
- [primed.c:9-17](file://system/daemons/primed.c#L9-L17)
- [common.h:11-14](file://system/include/prime/common.h#L11-L14)

**Section sources**
- [ipc.c:1-13](file://system/lib/ipc.c#L1-L13)
- [primed.c:9-17](file://system/daemons/primed.c#L9-L17)

## Performance Considerations
- Connection overhead: Each request opens a new connection. For high-frequency calls, consider implementing a lightweight connection pool in your application while respecting the one-request-per-connection contract.
- Buffer sizing: Ensure response buffers are large enough to avoid truncation. The daemon caps response sizes and escapes content safely.
- Timeouts: Set appropriate timeouts to avoid blocking indefinitely. Use shorter timeouts for health checks and longer ones for network fetches.
- Avoid busy loops: Use poll-based waits rather than tight loops to reduce CPU usage.
- Minimize payload size: Prefer compact commands and avoid large bodies unless necessary.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Connection refused: The daemon may not be running or the socket file has incorrect permissions. Verify the daemon process and socket permissions.
- Timeout errors: Increase client timeouts or investigate network-heavy commands like net-get.
- Unknown command errors: Ensure the command string matches supported commands exactly.
- Argument errors: Provide required arguments in the correct format, including pipe-separated fields where applicable.

Diagnostic steps:
- Check daemon logs for errors and events.
- Validate socket existence and permissions.
- Use the CLI tool to reproduce the issue and inspect responses.

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

## Conclusion
The primed IPC protocol provides a simple, reliable mechanism for Prime OS applications to query system state, coordinate services, and access app data. By adhering to the one-line request/response contract, using appropriate timeouts, and leveraging filesystem-based access control, applications can build robust integrations. For high-throughput scenarios, implement careful connection management and retry strategies while respecting the daemon’s constraints and error semantics.