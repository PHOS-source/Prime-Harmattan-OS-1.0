# System Services Architecture

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [prime.conf](file://system/etc/prime/prime.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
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
This document describes the system services layer of Prime Harmattan OS with a focus on the daemon architecture centered around primed, the platform state daemon. It explains how primed owns the UNIX socket at /run/prime/primed.sock, manages system state and events, and exposes a line-based JSON protocol for tools and other daemons. The document also covers prime-dnsguard for DNS protection, gguf-ai-model-runner for local AI execution, and prime-drivers for hardware management. It details systemd integration, service lifecycle, signal handling, logging, event ring buffer behavior, and inter-process communication patterns through libprime-* libraries and shared configuration files.

## Project Structure
The system services layer is organized into:
- Daemons under system/daemons
- Shared C libraries under system/lib
- Public headers under system/include/prime
- Configuration under system/etc/prime
- systemd units under system/etc/systemd/system

```mermaid
graph TB
subgraph "Systemd"
S1["primed.service"]
S2["prime-dnsguard.service"]
end
subgraph "Daemons"
D1["primed<br/>Platform state daemon"]
D2["prime-dnsguard<br/>DNS guard"]
D3["gguf-ai-model-runner<br/>Local GGUF inference"]
D4["prime-drivers<br/>Driver manifest checker"]
end
subgraph "Libraries"
L1["libprime-common<br/>Logging, files, helpers"]
L2["libprime-ipc<br/>UNIX socket IPC"]
end
subgraph "Configuration"
C1["/etc/prime/prime.conf"]
C2["/etc/prime/drivers.conf"]
C3["/usr/share/prime/resolv.conf.prime"]
end
subgraph "Runtime"
R1["/run/prime/primed.sock"]
R2["/run/prime/status.json"]
R3["/run/prime/primed.pid"]
end
S1 --> D1
S2 --> D2
D1 --> L1
D1 --> L2
D2 --> L2
D2 --> L1
D3 --> L1
D4 --> L1
D1 --> C1
D4 --> C2
D2 --> C3
D1 --> R1
D1 --> R2
D1 --> R3
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Core Components
- primed: Platform state daemon that owns /run/prime/primed.sock, serves status, sysinfo, events, firewall mode control, web fetch, contacts, messages, mail, weather, and voice discovery via a one-request-line, one-JSON-line protocol over UNIX sockets. It maintains an in-memory event ring buffer (EVENT_MAX=32), writes runtime status to /run/prime/status.json, and persists PID to /run/prime/primed.pid. It reloads configuration on SIGHUP and exits on SIGTERM/SIGINT.
- prime-dnsguard: Watches /etc/resolv.conf, detects third-party nameservers, restores loopback-only resolver from /usr/share/prime/resolv.conf.prime, and notifies primed via the same IPC channel.
- gguf-ai-model-runner: Standalone offline GGUF model runner supporting Phi-4-mini-instruct (phi3) and Ministral-3-3B-Instruct (mistral3). Implements CPU inference, tokenizer, dequantization, and parallel matrix-vector operations.
- prime-drivers: Reads /etc/prime/drivers.conf and checks kernel modules, file systems, and device classes. Supports list, check, and modules commands.

Key shared libraries:
- libprime-common: Logging, atomic file writes, directory creation, JSON escaping, time utilities.
- libprime-ipc: UNIX socket listen/accept/connect, send/receive line protocol, one-shot request helper.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)

## Architecture Overview
The system services layer follows a central daemon pattern:
- primed is the primary IPC endpoint at /run/prime/primed.sock.
- Other daemons communicate with primed using libprime-ipc primitives.
- Configuration is centralized in /etc/prime/prime.conf and consumed by primed; drivers.conf drives prime-drivers.
- systemd supervises services, enforces security profiles, and ensures ordering.

```mermaid
sequenceDiagram
participant Client as "Client Tool or App"
participant Primed as "primed"
participant DNSGuard as "prime-dnsguard"
participant LibIPC as "libprime-ipc"
participant FS as "Filesystem"
Client->>Primed : "status" over UNIX socket
Primed->>FS : Read /etc/prime/prime.conf
Primed-->>Client : JSON status response
DNSGuard->>FS : Watch /etc/resolv.conf
DNSGuard->>Primed : "notify <message>" via LibIPC
Primed->>Primed : push_event() into ring buffer
Primed-->>Client : "events" returns recent notifications
Client->>Primed : "firewall-mode balanced"
Primed->>Primed : set_firewall_mode()
Primed->>FS : Save PRIME_FW_MODE
Primed-->>Client : JSON success
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Detailed Component Analysis

### primed: Platform State Daemon
Responsibilities:
- Owns /run/prime/primed.sock and handles requests like ping, version, status, sysinfo, events, notify, firewall-mode, reload, net-check, net-get, web, contacts, messages, mail, weather, voices.
- Maintains an event ring buffer with EVENT_MAX=32 entries, each storing timestamp and text.
- Persists runtime status to /run/prime/status.json and PID to /run/prime/primed.pid.
- Reloads configuration on SIGHUP and exits cleanly on SIGTERM/SIGINT.
- Uses libprime-ipc for UNIX socket I/O and libprime-common for logging and file utilities.

Event ring buffer design:
- Fixed-size array of struct prime_event with at_ms and text fields.
- Circular index wraps around EVENT_MAX; event_count tracks capacity until full.
- Events are pushed via push_event() and read via events_json().

Signal handling:
- SIGTERM/SIGINT sets stop_requested to exit main loop.
- SIGHUP sets reload_requested to reload configs without restart.

Configuration:
- Loads platform config from /etc/prime/prime.conf and firewall config path.
- Exposes PRIME_SHELL_CMD, PRIME_POWER_SAVE, and firewall mode via status.

Firewall mode change:
- Validates mode against allowed values.
- Spawns prime-firewall process and waits for completion.
- Updates and saves PRIME_FW_MODE in firewall config.
- Pushes event and replies with new mode.

Web and network features:
- net-check reports online status.
- net-get/web fetch performs HTTP GET with timeout and records history.
- Handles offline detection and error reporting.

Contacts, messages, mail, weather, voices:
- Provide JSON APIs for listing, adding, removing, counting, sending, reading, and finding resources.

Lifecycle:
- Creates /run/prime directory if needed.
- Listens on socket with backlog 16.
- Writes status periodically every 5 seconds.
- On shutdown, closes socket, removes PID and status files, frees config.

```mermaid
flowchart TD
Start(["primed main"]) --> Init["Open logs, install signals,<br/>create /run/prime,<br/>listen on /run/prime/primed.sock"]
Init --> LoadCfg["Load /etc/prime/prime.conf<br/>and firewall config"]
LoadCfg --> WriteFiles["Write /run/prime/primed.pid<br/>and /run/prime/status.json"]
WriteFiles --> Loop{"stop_requested?"}
Loop --> |No| Accept["Accept client fd"]
Accept --> Parse["Parse command and args"]
Parse --> Dispatch{"Command"}
Dispatch --> |status/sysinfo/events| BuildJSON["Build JSON response"]
Dispatch --> |notify| PushEvent["push_event()<br/>log event"]
Dispatch --> |firewall-mode| SetMode["Validate, spawn prime-firewall,<br/>save config, push event"]
Dispatch --> |reload| ReloadCfg["Reload configs"]
Dispatch --> |net-check/net-get/web| NetOps["Network ops and history"]
Dispatch --> |contacts/messages/mail/weather/voices| FeatureAPI["Feature API handlers"]
BuildJSON --> Reply["Send JSON reply"]
PushEvent --> Reply
SetMode --> Reply
ReloadCfg --> Reply
NetOps --> Reply
FeatureAPI --> Reply
Reply --> Close["Close client fd"]
Close --> Loop
Loop --> |Yes| Shutdown["Close socket, unlink pid/status,<br/>free config, close logs"]
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### prime-dnsguard: DNS Protection Service
Responsibilities:
- Periodically checks /etc/resolv.conf for non-loopback nameservers.
- Restores canonical loopback resolver from /usr/share/prime/resolv.conf.prime when foreign servers are detected.
- Notifies primed via the IPC channel so events appear in the UI.

Behavior:
- Parses resolv.conf lines, identifies first non-loopback nameserver.
- Writes canonical content atomically to /etc/resolv.conf.
- Sends "notify <message>" to primed using libprime-ipc.
- Supports interval tuning, single-run mode, and custom paths.

Integration:
- systemd unit starts after network.target and primed.service.
- Restricts address families to AF_UNIX and applies security hardening.

```mermaid
sequenceDiagram
participant Guard as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant Canonical as "/usr/share/prime/resolv.conf.prime"
participant Primed as "primed"
participant LibIPC as "libprime-ipc"
Guard->>FS : Read resolv.conf
alt Foreign nameserver found
Guard->>Canonical : Load canonical content
Guard->>FS : Write atomic restore
Guard->>Primed : "notify Blocked third-party DNS ..."
Primed->>Primed : push_event()
else All loopback or unreadable
Guard->>Guard : Log debug info
end
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### gguf-ai-model-runner: Local AI Execution
Responsibilities:
- Loads GGUF models for Phi-4-mini-instruct (phi3) and Ministral-3-3B-Instruct (mistral3).
- Implements tokenizer (GPT-2 BPE), vocabulary lookup, merges, and context parameters.
- Performs CPU inference with dequantization for F32, Q4_K, Q5_K, Q6_K tensor types.
- Uses a persistent thread pool for parallel matrix-vector operations.

Data structures:
- model_t holds metadata, tensors, layers, tokenizers, and rope parameters.
- layer_t represents transformer blocks with fused or separate attention and FFN weights.
- tensor_t maps GGUF tensor metadata and data pointers.

Execution flow:
- Maps model file into memory, parses header and key-value pairs.
- Builds vocab hash tables and merge tables.
- Computes matvec_row with fused dequant-and-dot for performance.
- Coordinates worker threads via condition variables and mutexes.

```mermaid
classDiagram
class model_t {
+base : uint8_t*
+size : size_t
+data_off : size_t
+gguf_version : uint32_t
+tensors : tensor_t*
+n_tensors : uint64_t
+layers : layer_t*
+arch : char[32]
+model_name : char[128]
+is_mistral : int
+n_embd : uint32_t
+n_ff : uint32_t
+n_layers : uint32_t
+n_head : uint32_t
+n_head_kv : uint32_t
+rot_dim : uint32_t
+head_dim : uint32_t
+kv_head_dim : uint32_t
+q_dim : uint32_t
+kv_dim : uint32_t
+n_ctx_train : uint32_t
+n_ctx_orig : uint32_t
+sliding_window : uint32_t
+rms_eps : float
+rope_freq_base : float
+attn_factor : float
+rope_yarn_factor : float
+rope_beta_fast : float
+rope_beta_slow : float
+rope_short : float[256]
+rope_long : float[256]
+bos_id : uint32_t
+eos_id : uint32_t
+unk_id : uint32_t
+add_bos : int
+add_eos : int
+tokens : char**
+token_type : int32_t*
+n_vocab : uint32_t
+token_buf : char*
+token_buf_len : size_t
+vocab_slots : int32_t*
+vocab_mask : size_t
+merge_keys : char**
+merge_rank : int32_t*
+merge_slots : size_t
+merge_mask : size_t
+tok_embd : tensor_t*
+out_norm : tensor_t*
+rope_short_t : tensor_t*
+rope_long_t : tensor_t*
}
class layer_t {
+attn_norm : tensor_t*
+attn_qkv : tensor_t*
+attn_out : tensor_t*
+attn_q : tensor_t*
+attn_k : tensor_t*
+attn_v : tensor_t*
+ffn_norm : tensor_t*
+ffn_up : tensor_t*
+ffn_down : tensor_t*
+ffn_gate : tensor_t*
+fused_qkv : int
}
class tensor_t {
+name : char*
+ndim : uint32_t
+ne : uint64_t[4]
+type : uint32_t
+offset : uint64_t
+data : const uint8_t*
}
model_t --> tensor_t : "contains"
model_t --> layer_t : "contains"
```

**Diagram sources**
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)

**Section sources**
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)

### prime-drivers: Hardware Management
Responsibilities:
- Reads /etc/prime/drivers.conf to build a manifest of required and optional drivers.
- Checks presence of file systems, kernel modules, and device classes.
- Provides commands:
  - list: JSON output including loaded module count and missing required flags.
  - check: Exit code 1 if any required driver is missing; prints per-driver status.
  - modules: Lists loaded kernel modules.

Configuration:
- drivers.conf defines DRIVER entries with kind (fs, module, class), name, required flag, and description.

```mermaid
flowchart TD
Start(["prime-drivers main"]) --> LoadConf["Load /etc/prime/drivers.conf"]
LoadConf --> CheckCmd{"Command"}
CheckCmd --> |list| Iterate["Iterate drivers,<br/>check presence,<br/>print JSON"]
CheckCmd --> |check| Required["Count required,<br/>print OK/MISSING,<br/>exit 1 if missing"]
CheckCmd --> |modules| Modules["Read /proc/modules,<br/>print names"]
Iterate --> End(["Exit 0"])
Required --> End
Modules --> End
```

**Diagram sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Dependency Analysis
Component relationships:
- primed depends on libprime-common and libprime-ipc for logging, file operations, and UNIX socket protocol.
- prime-dnsguard depends on libprime-ipc to notify primed and libprime-common for file reads/writes.
- gguf-ai-model-runner is self-contained but uses standard POSIX threading and math libraries.
- prime-drivers depends only on POSIX filesystem introspection.

Shared configuration:
- primed reads /etc/prime/prime.conf for platform settings and firewall mode persistence.
- prime-dnsguard uses /usr/share/prime/resolv.conf.prime as canonical resolver.
- prime-drivers reads /etc/prime/drivers.conf for driver manifest.

Systemd integration:
- primed.service starts after local-fs.target and before UI/firewall services.
- prime-dnsguard.service starts after network.target and primed.service, with Restart=always.
- Both services apply security hardening and restrict capabilities.

```mermaid
graph LR
Primed["primed"] --> Common["libprime-common"]
Primed --> IPC["libprime-ipc"]
DNSGuard["prime-dnsguard"] --> IPC
DNSGuard --> Common
Drivers["prime-drivers"] --> Common
Runner["gguf-ai-model-runner"] --> StdLib["POSIX stdlib"]
Primed --> Conf["/etc/prime/prime.conf"]
DNSGuard --> Resolv["/usr/share/prime/resolv.conf.prime"]
Drivers --> Manifest["/etc/prime/drivers.conf"]
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [gguf-ai-model-runner.c:1-800](file://system/daemons/gguf-ai-model-runner.c#L1-L800)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Performance Considerations
- primed uses a fixed-size event ring buffer (EVENT_MAX=32) to avoid dynamic allocation during high-frequency events.
- Status file updates are throttled to every 5 seconds to reduce disk I/O.
- libprime-ipc uses poll-based timeouts for accept and recv_line to prevent blocking indefinitely.
- gguf-ai-model-runner employs a persistent thread pool and fused dequant-and-dot routines to minimize memory traffic and thread overhead.
- Atomic file writes ensure readers never see partial data, improving reliability under concurrent access.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- primed not reachable:
  - Ensure /run/prime exists and primed.service is active.
  - Verify socket permissions and that primed is listening on /run/prime/primed.sock.
  - Use `prime-ctl status` or connect via libprime-ipc to test connectivity.
- DNS guard not restoring resolver:
  - Confirm /usr/share/prime/resolv.conf.prime exists and is readable.
  - Check logs for errors writing /etc/resolv.conf.
  - Validate that prime-dnsguard.service started after primed.service.
- Firewall mode changes failing:
  - Ensure prime-firewall binary exists at expected paths.
  - Check that PRIME_FW_MODE value is one of strict, balanced, audit, panic.
  - Review primed logs for spawn failures.
- Driver checks failing:
  - Inspect /etc/prime/drivers.conf for required entries.
  - Run `prime-drivers check` to identify missing required drivers.
  - Verify kernel modules and device classes exist under /sys/module and /sys/class.

Signal handling and logging:
- primed responds to SIGHUP by reloading configuration and to SIGTERM/SIGINT by graceful shutdown.
- Logs are written via syslog for daemons or stderr for tools; enable debug level with -v where supported.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)

## Conclusion
Prime Harmattan OS system services center around primed, which provides a robust platform state interface over UNIX sockets, manages events, and coordinates with other daemons. prime-dnsguard enforces DNS policy by monitoring resolv.conf and notifying primed. gguf-ai-model-runner enables offline AI inference with efficient CPU execution. prime-drivers validates hardware readiness against a declarative manifest. Together, these components form a cohesive, secure, and configurable system services layer integrated with systemd for lifecycle management and hardened operation.

[No sources needed since this section summarizes without analyzing specific files]