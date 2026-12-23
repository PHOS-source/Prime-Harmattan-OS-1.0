# System Services

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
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
Prime Harmattan OS provides a small set of system services that coordinate platform state, DNS protection, driver verification, and offline AI model execution. The central daemon is `primed`, which owns the local UNIX socket at `/run/prime/primed.sock` and writes `/run/prime/status.json`. It exposes commands such as `status`, `sysinfo`, `events`, `notify`, and `firewall-mode`. The `prime-dnsguard` service protects `/etc/resolv.conf` by restoring the loopback resolver when other programs change it. `prime-drivers` validates required kernel modules and file systems from `/etc/prime/drivers.conf`. The `gguf-ai-model-runner` executes GGUF models locally without external libraries or network access. All services are hardened through systemd units and kernel sysctl hardening settings.

## Project Structure
The relevant system services live under `system/`:
- Daemons: `system/daemons/`
- Shared IPC library: `system/lib/ipc.c` with header `system/include/prime/ipc.h`
- Systemd unit files: `system/etc/systemd/system/`
- Driver manifest: `system/etc/prime/drivers.conf`
- Kernel hardening: `system/etc/sysctl.d/99-prime-hardening.conf`
- Tests: `tests/test-system.sh`

```mermaid
graph TB
primed["primed<br/>Platform daemon"]
dnsguard["prime-dnsguard<br/>DNS guard"]
drivers["prime-drivers<br/>Driver checker"]
ai["gguf-ai-model-runner<br/>Offline GGUF runner"]
ctl["prime-ctl<br/>CLI client"]
sock["UNIX socket<br/>/run/prime/primed.sock"]
status["/run/prime/status.json"]
resolv["/etc/resolv.conf"]
drivers_conf["/etc/prime/drivers.conf"]
sysctl["Kernel hardening<br/>99-prime-hardening.conf"]
ctl --> sock
dnsguard --> sock
primed --> sock
primed --> status
dnsguard --> resolv
drivers --> drivers_conf
sysctl -.-> primed
sysctl -.-> dnsguard
sysctl -.-> drivers
sysctl -.-> ai
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

## Core Components
- **primed**: Central coordinator for system state and events. Owns `/run/prime/primed.sock`, serves JSON over one request line per connection, and periodically writes `/run/prime/status.json`. Supports commands including `ping`, `version`, `status`, `sysinfo`, `events`, `notify`, `firewall-mode`, `reload`, `net-check`, `net-get`, `web fetch`, `web history`, contacts, messages, mail, weather, and voices.
- **prime-dnsguard**: Watches `/etc/resolv.conf`, detects non-loopback nameservers, restores the canonical loopback configuration, and notifies `primed` via its socket.
- **prime-drivers**: Reads `/etc/prime/drivers.conf`, checks kernel modules, file systems, and device classes, and reports missing required entries.
- **gguf-ai-model-runner**: Loads GGUF models (Phi-4-mini-instruct and Ministral-3-3B-Instruct), performs CPU inference with quantized tensor types, and supports interactive or command-line usage.
- **prime-ctl**: CLI client that connects to `primed` and forwards commands.
- **IPC layer**: Reusable UNIX socket helpers used by all services.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)

## Architecture Overview
The system uses a simple client-server architecture centered on `primed`. Clients connect to the UNIX socket, send a single-line request, and receive a single-line JSON response. Other services like `prime-dnsguard` also act as clients to notify `primed` about security events. Systemd manages startup order, restart policies, and sandboxing.

```mermaid
sequenceDiagram
participant Client as "prime-ctl"
participant Primed as "primed"
participant Socket as "/run/prime/primed.sock"
participant Status as "/run/prime/status.json"
participant Guard as "prime-dnsguard"
participant Resolv as "/etc/resolv.conf"
Client->>Socket : Connect
Client->>Primed : Request line (e.g., "status")
Primed-->>Client : JSON reply line
Note over Primed,Status : Every 5 seconds, write status.json
Guard->>Resolv : Read resolv.conf
alt Non-loopback nameserver found
Guard->>Resolv : Restore canonical loopback config
Guard->>Socket : Notify primed ("notify ...")
Primed-->>Guard : JSON reply line
end
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)

## Detailed Component Analysis

### primed: Platform State Daemon
`primed` is the central coordinator for system state and events. It listens on a UNIX socket, handles requests, updates an event ring buffer, persists status, and coordinates firewall mode changes by invoking `prime-firewall`.

Key responsibilities:
- Listen on `/run/prime/primed.sock` and accept connections.
- Parse one-line requests and return one-line JSON responses.
- Maintain an in-memory event ring buffer for recent events.
- Write `/run/prime/status.json` every five seconds.
- Reload platform and firewall configuration on `SIGHUP` or `reload` command.
- Change firewall mode by executing `prime-firewall mode <mode>` and persisting the new mode.

```mermaid
flowchart TD
Start(["primed main"]) --> Init["Open logs, install signals,<br/>create runtime dir, listen socket"]
Init --> LoadCfg["Load platform and firewall configs"]
LoadCfg --> WritePid["Write PID file"]
WritePid --> PushStart["Push 'primed started' event"]
PushStart --> Loop{"Stop requested?"}
Loop --> |No| Accept["Accept client with timeout"]
Accept --> HasConn{"Connection received?"}
HasConn --> |Yes| ReadReq["Read request line"]
ReadReq --> Dispatch{"Command"}
Dispatch --> |status| StatusJson["Build status JSON"]
Dispatch --> |sysinfo| SysinfoJson["Build sysinfo JSON"]
Dispatch --> |events| EventsJson["Build events JSON"]
Dispatch --> |notify| PushEvent["Push event and log"]
Dispatch --> |firewall-mode| SetMode["Validate mode, exec prime-firewall,<br/>save config, push event"]
Dispatch --> |reload| ReloadCfg["Reload configs"]
Dispatch --> |net-check/net-get/web/*| SubCmd["Handle subcommands"]
StatusJson --> Reply["Send JSON reply"]
SysinfoJson --> Reply
EventsJson --> Reply
PushEvent --> Reply
SetMode --> Reply
ReloadCfg --> Reply
SubCmd --> Reply
Reply --> Close["Close client fd"]
Close --> Loop
HasConn --> |No| CheckStatus["Every 5s write status.json"]
CheckStatus --> Loop
Loop --> |Yes| Cleanup["Close socket, unlink files, free configs, close logs"]
Cleanup --> End(["Exit 0"])
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### prime-dnsguard: DNS Protection Service
`prime-dnsguard` ensures `/etc/resolv.conf` always points to the local resolver. It scans the file for non-loopback nameservers, restores the canonical loopback configuration, logs the action, and notifies `primed` so the UI can show the event.

```mermaid
flowchart TD
Start(["prime-dnsguard main"]) --> Watch["Watch /etc/resolv.conf every N seconds"]
Watch --> Scan["Scan for nameserver lines"]
Scan --> Found{"Non-loopback nameserver found?"}
Found --> |Yes| Restore["Load canonical resolv.conf,<br/>write atomically"]
Restore --> Notify["Notify primed via socket"]
Notify --> Sleep["Sleep interval"]
Found --> |No| Sleep
Sleep --> Stop{"Stop requested or once mode?"}
Stop --> |No| Watch
Stop --> |Yes| Exit(["Exit 0"])
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

### prime-drivers: File System and Driver Manager
`prime-drivers` reads `/etc/prime/drivers.conf` and verifies required kernel modules, file systems, and device classes. It outputs JSON for listing and exits with a failure code if required drivers are missing, enabling boot scripts and tests to catch misconfigurations.

```mermaid
flowchart TD
Start(["prime-drivers main"]) --> LoadConf["Load /etc/prime/drivers.conf"]
LoadConf --> ForEach["For each DRIVER entry"]
ForEach --> CheckKind{"Kind: fs | module | class"}
CheckKind --> |fs| CheckFS["Check /proc/filesystems and /sys/module"]
CheckKind --> |module| CheckModule["Check /sys/module/<name>"]
CheckKind --> |class| CheckClass["Check /sys/class/<name>"]
CheckFS --> MarkPresent["Mark present if found"]
CheckModule --> MarkPresent
CheckClass --> MarkPresent
MarkPresent --> CountMissing["Count missing required drivers"]
CountMissing --> Command{"Command: list | check | modules"}
Command --> |list| PrintJSON["Print JSON with loaded_modules,<br/>missing_required, drivers[]"]
Command --> |check| PrintReport["Print OK/MISSING per required driver,<br/>exit 1 if any missing"]
Command --> |modules| PrintLoaded["Print loaded kernel modules"]
PrintJSON --> End(["Exit 0"])
PrintReport --> End
PrintLoaded --> End
```

**Diagram sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### gguf-ai-model-runner: Offline AI Model Execution
`gguf-ai-model-runner` loads GGUF models directly from disk using memory mapping, parses headers and tensors, dequantizes blocks, and runs CPU inference for supported architectures (phi3 and mistral3). It includes a persistent thread pool for matrix-vector operations and supports F32, Q4_K, Q5_K, and Q6_K tensor types.

```mermaid
flowchart TD
Start(["gguf-ai-model-runner"]) --> OpenModel["Open and mmap model file"]
OpenModel --> ParseHeader["Parse GGUF header and metadata"]
ParseHeader --> LoadTensors["Load tensor descriptors and data offsets"]
LoadTensors --> DetectArch{"Architecture phi3 or mistral3?"}
DetectArch --> |phi3| SetupPhi["Setup phi3 parameters"]
DetectArch --> |mistral3| SetupMistral["Setup mistral3 parameters"]
SetupPhi --> RunInference["Run inference with dequantized blocks"]
SetupMistral --> RunInference
RunInference --> Output["Print result or interact"]
Output --> Shutdown["Shutdown thread pool"]
Shutdown --> End(["Exit 0"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)

**Section sources**
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)

### prime-ctl: CLI Reference
`prime-ctl` is a small client for the `primed` socket. It accepts `-s SOCKET` to override the default path and forwards arguments as a single request line.

Common commands:
- `status`: Returns platform and firewall state.
- `sysinfo`: Returns load averages, uptime, memory, swap, CPU count, and network counters.
- `events`: Returns recent events pushed via `notify`.
- `notify <text>`: Adds an event visible in the Events pane.
- `firewall-mode <mode>`: Sets strict, balanced, audit, or panic mode.
- `reload`: Reloads platform and firewall configuration.
- `ping` and `version`: Health checks.
- Internet and app data commands: `net-check`, `net-get <url>`, `web fetch <url>`, `web history`, contacts, messages, mail, weather, and voices.

Example usage paths:
- `prime-ctl status`
- `prime-ctl sysinfo`
- `prime-ctl events`
- `prime-ctl notify "System test"`
- `prime-ctl firewall-mode balanced`

**Section sources**
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [primed.c:370-408](file://system/daemons/primed.c#L370-L408)

### Inter-Service Communication Patterns
All inter-service communication uses the shared IPC library:
- One request line sent over a UNIX socket.
- One JSON reply line returned.
- Timeouts are enforced on connect, accept, and read operations.
- `prime-dnsguard` calls `prime_ipc_request` to notify `primed`.
- `prime-ctl` uses the same helper to issue commands.

```mermaid
classDiagram
class IPC {
+prime_ipc_listen(path, mode, backlog) int
+prime_ipc_accept(listen_fd, timeout_ms) int
+prime_ipc_connect(path, timeout_ms) int
+prime_ipc_send_all(fd, data, len) int
+prime_ipc_recv_line(fd, buf, cap, timeout_ms) int
+prime_ipc_request(path, request, reply, cap, timeout_ms) int
+prime_ipc_close(fd) void
}
class Primed {
+handle_request(fd, request) void
+write_status_file() void
+set_firewall_mode(mode) int
}
class PrimeDnsguard {
+restore(resolv_path, canonical_path, socket_path, offender) int
+notify_primed(socket_path, message) void
}
class PrimeCtl {
+main(argc, argv) int
}
Primed --> IPC : "uses"
PrimeDnsguard --> IPC : "uses"
PrimeCtl --> IPC : "uses"
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Dependency Analysis
Startup dependencies and relationships:
- `primed.service` starts after `local-fs.target` and before `prime-ui.service` and `prime-firewall.service`.
- `prime-dnsguard.service` starts after `network.target` and `primed.service`, and wants `primed.service`.
- Both services use restrictive systemd hardening options.
- `prime-drivers` depends on `/etc/prime/drivers.conf` and kernel interfaces (`/sys/module`, `/proc/filesystems`, `/sys/class`).
- `gguf-ai-model-runner` depends on model files and CPU math routines.

```mermaid
graph TB
systemd["systemd"]
primed_svc["primed.service"]
dnsguard_svc["prime-dnsguard.service"]
ui_svc["prime-ui.service"]
fw_svc["prime-firewall.service"]
primed_bin["primed binary"]
dnsguard_bin["prime-dnsguard binary"]
drivers_bin["prime-drivers binary"]
ai_bin["gguf-ai-model-runner binary"]
systemd --> primed_svc
systemd --> dnsguard_svc
primed_svc --> primed_bin
dnsguard_svc --> dnsguard_bin
primed_svc --> ui_svc
primed_svc --> fw_svc
primed_bin --> ipc_lib["libprime IPC"]
dnsguard_bin --> ipc_lib
drivers_bin --> drivers_conf["drivers.conf"]
ai_bin --> model_files["GGUF models"]
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Performance Considerations
- `primed` writes status JSON every five seconds to avoid excessive I/O while keeping `/run/prime/status.json` current.
- `prime-dnsguard` polls `/etc/resolv.conf` at a configurable interval (default five seconds) to balance responsiveness and CPU usage.
- `gguf-ai-model-runner` uses a persistent thread pool for matrix-vector operations to reduce thread creation overhead during inference.
- Kernel hardening enables TCP BBR congestion control and restricts privileged operations, improving both performance and security posture.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and diagnostics:
- **Socket not created**: Verify `primed` created `/run/prime/primed.sock`. Use `prime-ctl ping` or check the log output.
- **Status file missing**: Ensure `primed` has write permission to `/run/prime` and that the periodic status writer ran.
- **DNS guard not restoring resolv.conf**: Confirm `/etc/resolv.conf` is readable and that the canonical file exists. Check logs for “Blocked third-party DNS” messages.
- **Drivers missing**: Run `prime-drivers check` to see required vs present drivers. Use `prime-drivers list` for JSON details.
- **Firewall mode change failed**: Validate mode values (`strict`, `balanced`, `audit`, `panic`) and ensure `prime-firewall` is installed and executable.
- **AI model runner errors**: Verify GGUF file integrity, supported architecture (phi3 or mistral3), and available memory for memory-mapped loading.

Useful references:
- Systemd unit hardening options for restricted privileges and namespaces.
- Kernel sysctl hardening for exploit mitigations and network protections.
- Test script expectations for socket existence, status JSON fields, and command behavior.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [test-system.sh:60-92](file://tests/test-system.sh#L60-L92)

## Conclusion
Prime Harmattan OS system services provide a compact, secure, and interoperable foundation. `primed` acts as the central coordinator for state and events, exposing a simple JSON protocol over a UNIX socket. `prime-dnsguard` enforces DNS policy by restoring loopback resolution. `prime-drivers` validates kernel and file system requirements from a declarative manifest. `gguf-ai-model-runner` enables offline AI inference with minimal dependencies. Systemd units and kernel hardening ensure safe operation, while `prime-ctl` offers a consistent CLI interface for monitoring and control.

[No sources needed since this section summarizes without analyzing specific files]