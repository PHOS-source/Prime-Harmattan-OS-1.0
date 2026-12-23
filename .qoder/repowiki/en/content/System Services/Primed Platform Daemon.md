# Primed Platform Daemon

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [prime.conf](file://system/etc/prime/prime.conf)
- [test-system.sh](file://tests/test-system.sh)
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
The primed platform daemon is the central coordinator for Prime Harmattan OS. It owns the UNIX domain socket at /run/prime/primed.sock and exposes a simple line-based JSON protocol to clients such as prime-ctl, shell components, and system services. It provides system status, system information, event history, firewall mode control, configuration hot-reload, network checks, web fetching, contacts and messages management, mail operations, weather data, and voice registry queries. It also writes a status.json snapshot and a PID file under /run/prime for external monitoring.

## Project Structure
The daemon is implemented in C with a modular library layout:
- Daemon entry point and request dispatcher: system/daemons/primed.c
- IPC helpers (UNIX sockets, line framing): system/lib/ipc.c and system/include/prime/ipc.h
- Common utilities (logging, atomic writes, JSON escaping, time): system/lib/common.c and system/include/prime/common.h
- Configuration loader/saver: system/lib/config.c and system/include/prime/config.h
- System info and battery: system/lib/sysinfo.c and system/include/prime/sysinfo.h
- Network stack (HTTP GET, online check): system/lib/net.c and system/include/prime/net.h
- Platform configuration defaults: system/etc/prime/prime.conf
- Tests validating behavior: tests/test-system.sh

```mermaid
graph TB
subgraph "Daemon"
P["primed.c"]
end
subgraph "Libraries"
I["ipc.c / ipc.h"]
C["common.c / common.h"]
G["config.c / config.h"]
S["sysinfo.c / sysinfo.h"]
N["net.c / net.h"]
end
subgraph "Config"
PC["prime.conf"]
end
subgraph "Runtime"
R["/run/prime"]
end
P --> I
P --> C
P --> G
P --> S
P --> N
P --> PC
P --> R
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Core Components
- Request dispatcher: Parses one-line commands and routes to handlers for status, sysinfo, events, notify, firewall-mode, reload, net-check, web, contacts, messages, mail, weather, voices.
- IPC layer: Creates and listens on a UNIX domain socket, accepts connections, reads/writes line-delimited JSON.
- Event ring buffer: Fixed-size circular queue of recent events with timestamps.
- Configuration hot-reload: On SIGHUP or explicit reload command, re-reads platform and firewall configs and persists changes where applicable.
- Status and PID files: Writes /run/prime/status.json and /run/prime/primed.pid atomically.
- System integration: Reads load, memory, CPU, network counters, battery, hostname; performs HTTP GET through libprime-net; spawns prime-firewall for mode changes.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)

## Architecture Overview
The daemon runs a single-threaded event loop that accepts client connections, reads a single request line, dispatches to a handler, and replies with a single JSON line. Periodically it updates /run/prime/status.json. Signals are used for graceful shutdown and configuration reload.

```mermaid
sequenceDiagram
participant Client as "Client (prime-ctl)"
participant IPC as "IPC Layer"
participant D as "primed.c"
participant CFG as "Config Loader"
participant NET as "Network Stack"
participant SYS as "Sysinfo/Battery"
Client->>IPC : Connect to /run/prime/primed.sock
IPC-->>D : Accept connection
Client->>D : Send "status\\n"
D->>SYS : Read system info and battery
D->>CFG : Read platform/firewall config
D-->>Client : JSON reply
Note over D : Every ~5s write /run/prime/status.json
Client->>D : Send "firewall-mode balanced\\n"
D->>D : Validate mode
D->>D : Spawn prime-firewall mode balanced
D->>CFG : Persist PRIME_FW_MODE
D-->>Client : JSON reply
Client->>D : Send "reload\\n"
D->>CFG : Reload both configs
D-->>Client : JSON reply
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [ipc.c:47-95](file://system/lib/ipc.c#L47-L95)
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

## Detailed Component Analysis

### Command Protocol and Dispatch
- Protocol: One request line per connection, terminated by newline. The daemon replies with exactly one JSON line.
- Commands:
  - ping/version/status/sysinfo/events/notify/reload/net-check/net-get/web/*
  - contacts list/add/remove/count
  - messages threads/read/send
  - mail list/send/read/unread
  - weather get/set
  - voices list/find
- Validation: Unknown commands return an error JSON with the command name. Mode values are validated against allowed set.

```mermaid
flowchart TD
Start(["Receive request line"]) --> Parse["Parse command and args"]
Parse --> Switch{"Command?"}
Switch --> |ping| Ping["Reply ok service=primed"]
Switch --> |version| Ver["Reply ok version"]
Switch --> |status| Stat["Build status JSON"]
Switch --> |sysinfo| Info["Build sysinfo JSON"]
Switch --> |events| Ev["Build events JSON"]
Switch --> |notify| Not["Push event and reply ok"]
Switch --> |firewall-mode| FW["Validate mode, spawn prime-firewall, persist config"]
Switch --> |reload| RL["Reload configs"]
Switch --> |net-check| NC["Report online/offline"]
Switch --> |web fetch| WF["Fetch URL, escape body, update history"]
Switch --> |contacts ...| CT["Delegate to contacts API"]
Switch --> |messages ...| MS["Delegate to messages API"]
Switch --> |mail ...| ML["Delegate to mail API"]
Switch --> |weather ...| WE["Get/Set weather cache"]
Switch --> |voices ...| VO["List/Find voice metadata"]
Switch --> |unknown| Err["Reply error unknown command"]
Ping --> End(["Close connection"])
Ver --> End
Stat --> End
Info --> End
Ev --> End
Not --> End
FW --> End
RL --> End
NC --> End
WF --> End
CT --> End
MS --> End
ML --> End
WE --> End
VO --> End
Err --> End
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Event Ring Buffer
- Data structure: Fixed-size array of events with timestamp and text.
- Circular indexing: Uses a next index and count to maintain a rolling window.
- Access pattern: Events are returned in chronological order from oldest to newest.

```mermaid
flowchart LR
A["push_event(text)"] --> B["slot = events[next]"]
B --> C["store at_ms and text"]
C --> D["next = (next + 1) % EVENT_MAX"]
D --> E{"count < EVENT_MAX?"}
E --> |Yes| F["count++"]
E --> |No| G["overwrite oldest"]
F --> H["done"]
G --> H
```

**Diagram sources**
- [primed.c:31-42](file://system/daemons/primed.c#L31-L42)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

**Section sources**
- [primed.c:31-42](file://system/daemons/primed.c#L31-L42)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

### Configuration Hot-Reload
- Triggers: SIGHUP sets a flag; main loop reloads configs when flagged. Explicit reload command also triggers reload.
- Behavior: Frees old configs, loads platform and firewall configs, logs reload, and persists changes when applicable (e.g., firewall mode).

```mermaid
sequenceDiagram
participant OS as "OS Signal"
participant D as "primed.c"
participant CFG as "Config Loader"
OS->>D : SIGHUP
D->>D : Set reload_requested
loop Main loop
D->>D : Check reload_requested
alt true
D->>CFG : Reload platform and firewall configs
D->>D : Clear reload_requested
end
end
```

**Diagram sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-660](file://system/daemons/primed.c#L654-L660)

**Section sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-660](file://system/daemons/primed.c#L654-L660)

### Status and PID File Generation
- status.json: Built from current system info, hostname, uptime, firewall mode, and platform settings. Written atomically every ~5 seconds.
- primed.pid: Contains the daemon PID, written atomically after startup.

```mermaid
flowchart TD
T["Timer >= 5s"] --> J["Build status JSON"]
J --> W["Write /run/prime/status.json atomically"]
S["Startup"] --> P["Write /run/prime/primed.pid atomically"]
```

**Diagram sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:646-652](file://system/daemons/primed.c#L646-L652)
- [primed.c:672-675](file://system/daemons/primed.c#L672-L675)

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:646-652](file://system/daemons/primed.c#L646-L652)
- [primed.c:672-675](file://system/daemons/primed.c#L672-L675)

### Web Operations (fetch/history)
- web fetch: Performs HTTP GET via libprime-net, extracts title if HTML, escapes body, records history, returns JSON with url, bytes, title, and truncated body.
- web history: Returns JSON array of recorded URLs and titles.

```mermaid
sequenceDiagram
participant Client as "Client"
participant D as "primed.c"
participant NET as "libprime-net"
participant FS as "Web History"
Client->>D : web fetch <url>
D->>NET : prime_http_get(url)
alt success
NET-->>D : body, len
D->>FS : Record URL and title
D-->>Client : {ok,url,bytes,title,body}
else offline/blocked
NET-->>D : error
D->>FS : Record failure
D-->>Client : {ok : false,offline,error}
end
```

**Diagram sources**
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

**Section sources**
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

### Contacts Management
- list: Returns JSON list of contacts.
- add: Requires Name|Phone fields; validates and adds contact.
- remove: Removes contact by name; returns error if not found.
- count: Returns number of contacts.

**Section sources**
- [primed.c:429-453](file://system/daemons/primed.c#L429-L453)

### Messages Handling
- threads: Lists message threads as JSON.
- read: Reads messages for a thread and returns JSON.
- send: Sends a message to a thread using pipe-separated fields; returns ok or error.

**Section sources**
- [primed.c:454-476](file://system/daemons/primed.c#L454-L476)

### Mail Operations
- list: Returns JSON list of mail entries.
- send: Sends mail with to|subject|body; returns id on success.
- read: Marks a mail item as read by id.
- unread: Returns count of unread items.

**Section sources**
- [primed.c:477-504](file://system/daemons/primed.c#L477-L504)

### Weather Services
- get: Returns cached weather JSON if available.
- set: Updates weather cache with provided JSON value.

**Section sources**
- [primed.c:505-519](file://system/daemons/primed.c#L505-L519)

### Voice Registry
- list: Returns JSON list of installed voices.
- find: Finds a voice by language and optional gender; returns metadata including engine and model size.

**Section sources**
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)

### Startup Sequence and Lifecycle
- Argument parsing: Supports -s, -c, -f, -a, -w, -v options.
- Initialization: Opens logging, installs signal handlers, creates run directory, binds UNIX socket, loads configs, writes PID file, pushes start event, logs listening address, writes initial status file.
- Main loop: Accepts clients, handles requests, periodically updates status.json.
- Shutdown: On SIGTERM/SIGINT, stops loop, closes socket, unlinks socket and pid file, frees resources, closes logging.

```mermaid
flowchart TD
A["main()"] --> B["Parse options (-s -c -f -a -w -v)"]
B --> C["Open logging"]
C --> D["Install signals (SIGTERM,SIGINT,SIGHUP,SIGPIPE)"]
D --> E["Create /run/prime dir"]
E --> F["Listen on /run/prime/primed.sock"]
F --> G["Load configs, write PID, push start event"]
G --> H["Write initial status.json"]
H --> I["Loop: accept, handle, update status.json"]
I --> J{"Stop requested?"}
J --> |No| I
J --> |Yes| K["Close socket, unlink files, free resources, close log"]
```

**Diagram sources**
- [primed.c:583-594](file://system/daemons/primed.c#L583-L594)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

**Section sources**
- [primed.c:583-594](file://system/daemons/primed.c#L583-L594)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)

### Integration Patterns
- Firewall mode change: Spawns prime-firewall binary with mode argument and waits for completion; persists new mode into firewall config.
- System info: Reads load averages, uptime, memory, swap, CPU count, and network counters from /proc.
- Battery: Scans power supply class for capacity and charging state.
- Hostname: Retrieves host name safely with fallback.

**Section sources**
- [primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)
- [sysinfo.c:184-194](file://system/lib/sysinfo.c#L184-L194)

## Dependency Analysis
The daemon depends on several libraries for core functionality. The following diagram shows key dependencies between modules.

```mermaid
graph TB
D["primed.c"]
LIPC["ipc.c / ipc.h"]
LC["common.c / common.h"]
LG["config.c / config.h"]
LS["sysinfo.c / sysinfo.h"]
LN["net.c / net.h"]
PC["prime.conf"]
D --> LIPC
D --> LC
D --> LG
D --> LS
D --> LN
D --> PC
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Performance Considerations
- Single-threaded event loop: Suitable for low-to-moderate concurrency; high-frequency clients should batch requests or use efficient clients.
- Line-based protocol: Minimal overhead per request; ensure clients send one line per request and handle timeouts.
- Status file updates: Throttled to every ~5 seconds to avoid excessive disk writes.
- Web fetch limits: Body length capped before JSON escaping to prevent large allocations; HTTPS uses curl with timeout.
- Socket backlog: Configured to 16; tune if many concurrent clients are expected.
- Atomic writes: Use temp files and rename to avoid partial reads by other processes.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Socket creation failures: Ensure /run/prime exists and is writable; check permissions and path length.
- Connection refused: Verify primed is running and socket exists; confirm client connects to correct path.
- Unknown command errors: Ensure command names match supported set; check spelling and case.
- Firewall mode validation: Only strict, balanced, audit, panic are accepted; invalid modes return error.
- Reload issues: Confirm config paths are valid; reload preserves comments and key order.
- Status/PID files missing: Check process has permission to write /run/prime; verify atomic write succeeded.
- Network errors: For web fetch, offline detection sets offline flag; ensure default route exists and DNS resolves.

**Section sources**
- [primed.c:634-644](file://system/daemons/primed.c#L634-L644)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:408-410](file://system/daemons/primed.c#L408-L410)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [test-system.sh:60-92](file://tests/test-system.sh#L60-L92)

## Conclusion
The primed platform daemon provides a compact, robust IPC interface for Prime Harmattan OS, exposing essential system state and operational controls. Its design emphasizes simplicity, safety (atomic writes, bounded buffers), and operability (signals, hot-reload, status snapshots). Clients can rely on predictable JSON responses and clear error reporting for reliable integration across the system.