# Signal Handling & Process Lifecycle

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [ipc.h](file://system/include/prime/ipc.h)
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
This document explains the primed daemon’s signal handling and process lifecycle management. It focuses on:
- The on_signal() handler that sets flags for SIGTERM/SIGINT (graceful shutdown) and SIGHUP (configuration reload).
- The volatile sig_atomic_t flags stop_requested and reload_requested used for thread-safe signal processing.
- The main() function’s signal registration, initialization, and cleanup procedures during shutdown (socket unlinking, PID file removal, resource deallocation).
- Process supervision patterns, logging initialization, and the status file writing mechanism.
- Practical examples of proper daemon termination and configuration hot-reload scenarios.

## Project Structure
The primed daemon is implemented in a single C source file with supporting libraries for common utilities, configuration parsing, and IPC over UNIX sockets. Key files involved in this topic are:
- system/daemons/primed.c: daemon entry point, signal handling, main loop, status/PID file management, and shutdown cleanup.
- system/include/prime/common.h and system/lib/common.c: logging API and atomic file write helpers.
- system/include/prime/config.h and system/lib/config.c: configuration loading, saving, and memory management.
- system/include/prime/ipc.h: UNIX socket listen/accept/receive/send helpers used by the main loop.

```mermaid
graph TB
subgraph "Daemon"
A["primed.c<br/>main(), on_signal(), reload_configs()<br/>status/pid file, shutdown"]
end
subgraph "Libraries"
B["common.h / common.c<br/>logging, mkdir_p, prime_write_atomic"]
C["config.h / config.c<br/>prime_config_load/save/free"]
D["ipc.h<br/>listen/accept/recv/send"]
end
A --> B
A --> C
A --> D
```

**Diagram sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)
- [common.h:16-39](file://system/include/prime/common.h#L16-L39)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:104-170](file://system/lib/common.c#L104-L170)
- [config.h:11-30](file://system/include/prime/config.h#L11-L30)
- [config.c:126-190](file://system/lib/config.c#L126-L190)
- [ipc.h:9-25](file://system/include/prime/ipc.h#L9-L25)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-39](file://system/include/prime/common.h#L1-L39)
- [common.c:1-177](file://system/lib/common.c#L1-L177)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

## Core Components
- Signal handler on_signal(): Sets stop_requested or reload_requested based on received signal.
- Main loop: Checks reload_requested to perform hot-reload; checks stop_requested to exit gracefully.
- Status file writer: Writes JSON status to /run/prime/status.json periodically.
- PID file writer: Writes current PID to /run/prime/primed.pid.
- Shutdown cleanup: Closes listening socket, unlinks socket path, removes PID file, frees configs, closes logging.

Key responsibilities:
- Graceful shutdown via SIGTERM/SIGINT.
- Configuration hot-reload via SIGHUP.
- Safe, atomic writes for status and PID files.
- Logging initialization and teardown.

**Section sources**
- [primed.c:36-37](file://system/daemons/primed.c#L36-L37)
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)

## Architecture Overview
The daemon registers signal handlers early in main(), initializes logging, creates the run directory, binds a UNIX socket, loads configurations, writes PID and status files, then enters a main loop that accepts requests and periodically updates the status file. On receiving SIGTERM/SIGINT, it sets stop_requested to break out of the loop and performs cleanup. On SIGHUP, it sets reload_requested to trigger a safe reload of platform and firewall configurations.

```mermaid
sequenceDiagram
participant OS as "OS Kernel"
participant Primed as "primed.c main()"
participant Handler as "on_signal()"
participant Config as "reload_configs()"
participant FS as "Status/PID writers"
participant IPC as "IPC accept loop"
OS->>Primed : Start process
Primed->>Primed : prime_log_open("primed", 1)
Primed->>OS : signal(SIGTERM, on_signal)
Primed->>OS : signal(SIGINT, on_signal)
Primed->>OS : signal(SIGHUP, on_signal)
Primed->>FS : write_pidfile()
Primed->>FS : write_status_file()
Primed->>IPC : prime_ipc_listen(...)
loop Main Loop
IPC-->>Primed : client_fd (timeout)
alt SIGHUP received
OS->>Handler : SIGHUP
Handler->>Primed : reload_requested = 1
Primed->>Config : reload_configs()
else SIGTERM/SIGINT received
OS->>Handler : SIGTERM/SIGINT
Handler->>Primed : stop_requested = 1
end
IPC-->>Primed : handle_request(client_fd)
Primed->>FS : write_status_file() (periodic)
end
Primed->>IPC : close(listen_fd)
Primed->>FS : unlink(socket_path), unlink(pid_path)
Primed->>Config : free(platform_cfg), free(firewall_cfg)
Primed->>Primed : prime_log_close()
```

**Diagram sources**
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)

## Detailed Component Analysis

### Signal Handler and Flags
- on_signal(int sig):
  - If sig == SIGHUP, sets reload_requested = 1.
  - Otherwise (SIGTERM/SIGINT), sets stop_requested = 1.
- Flags:
  - static volatile sig_atomic_t stop_requested = 0;
  - static volatile sig_atomic_t reload_requested = 0;
  - Using volatile sig_atomic_t ensures atomic access from both signal context and main loop without data races.

```mermaid
flowchart TD
Start(["Signal Received"]) --> Check{"Signal Type?"}
Check --> |SIGHUP| SetReload["reload_requested = 1"]
Check --> |SIGTERM/SIGINT| SetStop["stop_requested = 1"]
SetReload --> End(["Return"])
SetStop --> End
```

**Diagram sources**
- [primed.c:36-37](file://system/daemons/primed.c#L36-L37)
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)

**Section sources**
- [primed.c:36-37](file://system/daemons/primed.c#L36-L37)
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)

### Main Function: Initialization and Signal Registration
- Parses command-line options (-s, -c, -f, -a, -w, -v).
- Initializes logging with prime_log_open("primed", 1).
- Registers signal handlers:
  - signal(SIGTERM, on_signal)
  - signal(SIGINT, on_signal)
  - signal(SIGHUP, on_signal)
  - signal(SIGPIPE, SIG_IGN)
- Creates run directory using prime_mkdir_p(run_dir, 0750).
- Starts listening on UNIX socket via prime_ipc_listen(...).
- Records start time, reloads configs, writes PID file, logs startup event, writes initial status file.

```mermaid
flowchart TD
Entry(["main(argc, argv)"]) --> ParseOpts["Parse CLI options"]
ParseOpts --> LogOpen["prime_log_open('primed', 1)"]
LogOpen --> RegSignals["Register SIGTERM/SIGINT/SIGHUP handlers"]
RegSignals --> MakeRunDir["prime_mkdir_p(run_dir, 0750)"]
MakeRunDir --> ListenSock["prime_ipc_listen(socket_path, ...)"]
ListenSock --> InitState["started_ms = now(); reload_configs(); write_pidfile(); push_event('primed started'); write_status_file()"]
InitState --> LoopStart["Enter main loop"]
```

**Diagram sources**
- [primed.c:596-652](file://system/daemons/primed.c#L596-L652)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:71-102](file://system/lib/common.c#L71-L102)

**Section sources**
- [primed.c:596-652](file://system/daemons/primed.c#L596-L652)
- [common.h:16-39](file://system/include/prime/common.h#L16-L39)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:71-102](file://system/lib/common.c#L71-L102)

### Main Loop: Request Handling and Periodic Status Updates
- While !stop_requested:
  - If reload_requested, clear flag and call reload_configs().
  - Accept client connections with timeout via prime_ipc_accept(...).
  - Receive request line and dispatch to handle_request(...).
  - Every ~5 seconds, update status file via write_status_file().

```mermaid
flowchart TD
LoopStart(["while (!stop_requested)"]) --> CheckReload{"reload_requested?"}
CheckReload --> |Yes| Reload["reload_requested = 0; reload_configs()"]
CheckReload --> |No| Accept["client_fd = prime_ipc_accept(listen_fd, 500)"]
Reload --> Accept
Accept --> HasClient{"client_fd >= 0?"}
HasClient --> |Yes| Recv["prime_ipc_recv_line(...)"]
Recv --> Handle["handle_request(client_fd, request)"]
Handle --> CloseClient["close(client_fd)"]
HasClient --> |No| StatusCheck["Periodic status check"]
CloseClient --> StatusCheck
StatusCheck --> UpdateStatus{">= 5s since last status?"}
UpdateStatus --> |Yes| WriteStatus["write_status_file(); last_status = now()"]
UpdateStatus --> |No| LoopStart
WriteStatus --> LoopStart
```

**Diagram sources**
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)

**Section sources**
- [primed.c:654-676](file://system/daemons/primed.c#L654-L676)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)

### Shutdown Cleanup
On exit due to stop_requested:
- Logs "stopping".
- Closes listening socket.
- Unlinks UNIX socket path.
- Removes PID file.
- Frees platform and firewall configurations.
- Closes logging.

```mermaid
flowchart TD
ExitLoop(["stop_requested set"]) --> LogStop["prime_info('stopping')"]
LogStop --> CloseListen["close(listen_fd)"]
CloseListen --> UnlinkSock["unlink(socket_path)"]
UnlinkSock --> UnlinkPid["unlink('/run/prime/primed.pid')"]
UnlinkPid --> FreeCfg["prime_config_free(platform_cfg); prime_config_free(firewall_cfg)"]
FreeCfg --> CloseLog["prime_log_close()"]
CloseLog --> ReturnZero["return 0"]
```

**Diagram sources**
- [primed.c:678-691](file://system/daemons/primed.c#L678-L691)

**Section sources**
- [primed.c:678-691](file://system/daemons/primed.c#L678-L691)

### Configuration Hot-Reload Mechanism
- reload_configs():
  - Frees existing platform and firewall configs.
  - Loads new configs from paths.
  - Logs successful reload.
- Triggered by SIGHUP via reload_requested flag in main loop.

```mermaid
sequenceDiagram
participant OS as "Kernel"
participant Handler as "on_signal()"
participant Main as "main loop"
participant Cfg as "reload_configs()"
OS->>Handler : SIGHUP
Handler->>Main : reload_requested = 1
Main->>Main : if (reload_requested) { reload_requested = 0; }
Main->>Cfg : reload_configs()
Cfg-->>Main : configs reloaded
```

**Diagram sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-660](file://system/daemons/primed.c#L654-L660)

**Section sources**
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-660](file://system/daemons/primed.c#L654-L660)

### Status File Writing Mechanism
- write_status_file():
  - Builds JSON payload via status_json(...).
  - Writes atomically to /run/prime/status.json using prime_write_atomic(...).
  - Logs warnings on failure.
- Called at startup and every ~5 seconds in the main loop.

```mermaid
flowchart TD
Start(["write_status_file()"]) --> Build["status_json(body, cap)"]
Build --> Path["snprintf(path, '%s/status.json', run_dir)"]
Path --> AtomicWrite["prime_write_atomic(path, body, len, 0644)"]
AtomicWrite --> Success{"Success?"}
Success --> |Yes| Done(["Done"])
Success --> |No| Warn["prime_warn('cannot write ...')"]
Warn --> Done
```

**Diagram sources**
- [primed.c:558-570](file://system/daemons/primed.c#L558-L570)
- [common.c:104-170](file://system/lib/common.c#L104-L170)

**Section sources**
- [primed.c:558-570](file://system/daemons/primed.c#L558-L570)
- [common.c:104-170](file://system/lib/common.c#L104-L170)

### PID File Management
- write_pidfile():
  - Writes current PID to /run/prime/primed.pid atomically.
  - Logs warnings on failure.
- Removed during shutdown via unlink.

**Section sources**
- [primed.c:572-581](file://system/daemons/primed.c#L572-L581)
- [primed.c:681-686](file://system/daemons/primed.c#L681-L686)

### Logging Initialization and Teardown
- prime_log_open("primed", 1):
  - Initializes logging identity and output mode (stderr for tools, syslog for daemons).
- prime_log_set_level(PRIME_LOG_DEBUG):
  - Enables debug logging when -v is passed.
- prime_log_close():
  - Closes syslog if not writing to stderr.

**Section sources**
- [common.h:16-39](file://system/include/prime/common.h#L16-L39)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [primed.c:619-621](file://system/daemons/primed.c#L619-L621)
- [primed.c:689-690](file://system/daemons/primed.c#L689-L690)

## Dependency Analysis
- primed.c depends on:
  - common.h/common.c for logging and atomic file operations.
  - config.h/config.c for configuration load/save/free.
  - ipc.h for UNIX socket operations.
- Signal handling relies on volatile sig_atomic_t flags to communicate between signal context and main loop safely.
- Status and PID files use atomic writes to avoid partial reads by consumers.

```mermaid
graph LR
P["primed.c"] --> CH["common.h"]
P --> CC["common.c"]
P --> CFGH["config.h"]
P --> CFGC["config.c"]
P --> IPCH["ipc.h"]
```

**Diagram sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [common.h:1-39](file://system/include/prime/common.h#L1-L39)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

**Section sources**
- [primed.c:9-16](file://system/daemons/primed.c#L9-L16)
- [common.h:1-39](file://system/include/prime/common.h#L1-L39)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

## Performance Considerations
- Signal handling is minimal and non-blocking, only setting flags to avoid heavy work in signal context.
- Configuration reload occurs in the main loop, avoiding blocking in signal handlers.
- Status file updates are throttled to every ~5 seconds to reduce I/O overhead.
- Atomic writes ensure consistency but involve temporary file creation and rename; acceptable for periodic status updates.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Daemon does not respond to SIGTERM/SIGINT:
  - Verify signal handlers are registered in main() before entering the main loop.
  - Ensure stop_requested is checked in the main loop condition.
- Configuration reload not applied:
  - Confirm SIGHUP handler sets reload_requested.
  - Ensure main loop clears reload_requested and calls reload_configs().
- Status file missing or stale:
  - Check write_status_file() is called at startup and periodically.
  - Verify prime_write_atomic() succeeds and permissions allow reading.
- PID file not removed on shutdown:
  - Ensure unlink(pid_path) is executed in shutdown sequence.
- Logging issues:
  - Confirm prime_log_open() is called early.
  - Use -v to enable debug logging for detailed traces.

**Section sources**
- [primed.c:596-691](file://system/daemons/primed.c#L596-L691)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:104-170](file://system/lib/common.c#L104-L170)

## Conclusion
The primed daemon implements robust signal handling and process lifecycle management:
- Graceful shutdown via SIGTERM/SIGINT using stop_requested.
- Configuration hot-reload via SIGHUP using reload_requested.
- Safe, atomic writes for status and PID files.
- Proper initialization and cleanup of resources including logging, sockets, and configurations.
These patterns ensure reliable operation under supervision systems and provide predictable behavior for operators managing the daemon.

[No sources needed since this section summarizes without analyzing specific files]