# System Service Configuration

<cite>
**Referenced Files in This Document**
- [prime.conf](file://system/etc/prime/prime.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-ui.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [tmpfiles.d prime.conf](file://system/etc/tmpfiles.d/prime.conf)
- [sysusers.d prime.conf](file://system/etc/sysusers.d/prime.conf)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.c](file://system/daemons/primed.c)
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
This document explains the system service configuration for Prime Harmattan OS, focusing on:
- The primed daemon configuration (prime.conf), including IPC settings, event monitoring, application data management, and voice registry parameters.
- systemd service hardening configurations, security contexts, and resource limits.
- sysctl security parameters for kernel-level hardening, covering network stack protection, memory security, and filesystem restrictions.
- Service dependency management, startup ordering, and failure recovery mechanisms.
- Configuration templates, validation procedures, and troubleshooting guides for service-related issues.

## Project Structure
The relevant configuration and runtime components are organized as follows:
- Daemon configuration: system/etc/prime/prime.conf
- System services: system/etc/systemd/system/*.service and buildroot overlay service files
- Kernel hardening: system/etc/sysctl.d/99-prime-hardening.conf
- App permissions and sandbox policy: system/etc/prime/permissions.conf, system/etc/prime/sandbox.conf
- Runtime directories and users: system/etc/tmpfiles.d/prime.conf, system/etc/sysusers.d/prime.conf
- IPC and config library: system/include/prime/{ipc.h,config.h}, system/lib/{ipc.c,config.c}
- Primed daemon implementation: system/daemons/primed.c

```mermaid
graph TB
subgraph "System Services"
S1["primed.service"]
S2["prime-dnsguard.service"]
S3["prime-ui.service"]
end
subgraph "Daemon Config"
C1["prime.conf"]
P1["permissions.conf"]
B1["sandbox.conf"]
end
subgraph "Kernel Hardening"
K1["99-prime-hardening.conf"]
end
subgraph "Runtime & Users"
T1["tmpfiles.d/prime.conf"]
U1["sysusers.d/prime.conf"]
end
subgraph "IPC & Config Library"
L1["ipc.c / ipc.h"]
L2["config.c / config.h"]
end
D1["primed.c"]
S1 --> D1
S2 --> D1
S3 --> D1
D1 --> C1
D1 --> P1
D1 --> B1
D1 --> L1
D1 --> L2
S1 --> T1
S1 --> U1
K1 -.->|"applied at boot"| D1
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [sysusers.d prime.conf:1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [sysusers.d prime.conf:1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)

## Core Components
- primed daemon: Provides platform state, events, firewall mode control, and IPC over a UNIX socket. It reads prime.conf and related configs, manages events, and exposes JSON responses to clients.
- prime.conf: Central platform configuration for device name, shell command, power save, internet access, offline voices, AI models, encryption, firewall behavior, and model runner paths.
- systemd services: primed.service, prime-dnsguard.service, and prime-ui.service define startup order, restart policies, and hardening directives.
- sysctl hardening: Network congestion control, memory tuning, exploit mitigations, and filesystem protections.
- Permissions and sandbox: per-app permission manifest and sandbox policy controlling storage, camera, mic, location, seccomp, memory, CPU weight, PID limits, and environment stripping.
- Runtime dirs and users: tmpfiles.d creates runtime/log/app directories; sysusers.d defines the prime group used by tools and daemons.

**Section sources**
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [sysusers.d prime.conf:1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)

## Architecture Overview
The primed daemon is the central orchestrator for platform state and IPC. It listens on a UNIX socket, serves status, system info, and events, and can change firewall modes by invoking the firewall tool. Services depend on primed or each other via After/Wants directives. Sysctl hardening applies kernel-level protections at boot.

```mermaid
sequenceDiagram
participant Client as "Client Tool"
participant IPC as "libprime-ipc"
participant Primed as "primed daemon"
participant FW as "prime-firewall"
participant Conf as "prime.conf"
Client->>IPC : "Connect to /run/prime/primed.sock"
IPC->>Primed : "Send request line"
Primed->>Conf : "Read keys (shell, power, models, etc.)"
Primed-->>IPC : "JSON response (status/info/events)"
Note over Primed,Conf : "Config values influence responses"
Client->>IPC : "Request firewall mode change"
IPC->>Primed : "Forward request"
Primed->>FW : "Invoke mode change command"
FW-->>Primed : "Result"
Primed-->>IPC : "Updated status"
IPC-->>Client : "Final JSON reply"
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Detailed Component Analysis

### primed Daemon and IPC
- Responsibilities:
  - Owns the UNIX socket under /run/prime and handles one-line requests with JSON replies.
  - Exposes status, system info, and recent events.
  - Reads platform configuration from prime.conf and firewall configuration.
  - Can invoke the firewall tool to change operating modes.
- IPC protocol:
  - One request line in, one JSON line out per connection.
  - Uses poll-based timeouts and non-blocking connect patterns.
- Event monitoring:
  - Maintains a fixed-size circular buffer of recent events with timestamps.
  - Events are exposed via an events endpoint.

```mermaid
classDiagram
class PrimeConfig {
+load(path)
+get(key)
+get_int(key, fallback)
+get_bool(key, fallback)
+set(key, value)
+save()
}
class IPC {
+listen(path, mode, backlog)
+accept(listen_fd, timeout_ms)
+connect(path, timeout_ms)
+send_all(fd, data, len)
+recv_line(fd, buf, cap, timeout_ms)
+request(path, request, reply, cap, timeout_ms)
}
class Primed {
+status_json()
+sysinfo_json()
+events_json()
+set_firewall_mode(mode)
}
Primed --> PrimeConfig : "reads/writes"
Primed --> IPC : "uses"
```

**Diagram sources**
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)

**Section sources**
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)

### prime.conf Platform Configuration
Key areas covered by prime.conf:
- Device identity and shell integration: device name and shell command path.
- Power management: balanced power save and background app quitting policy.
- Internet access: enable AOS internet through local DNS and nftables, plus timeout.
- Voice registry: default language, voice names, runtime directory, piper/sherpa binaries and versions.
- Cyberface assistant: enable flags, fusion model, media access, avatar assets, and speak-on-launch.
- Permissions and sandboxing: paths to permissions and sandbox configs, sandbox binary, encrypt binary.
- Encryption: LUKS2 root volume, cipher, key derivation, encrypted DNS flag.
- Firewall behavior: prompt mode, block app packets.
- Offline AI models: model list, default model, manifest path, per-model metadata, file paths, access levels, voice runtimes, switch command, and GGUF runner path/name.
- Prime-1 model: media generators and training data file path.

Validation notes:
- Boolean-like values accept common forms (e.g., on/off).
- Paths must exist at runtime for binaries and manifests.
- Model file paths should be present on storage for offline runners.

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### systemd Service Hardening and Ordering
- primed.service:
  - Starts after local-fs.target and before UI/firewall services.
  - Simple type with restart-on-failure and short delay.
  - Creates runtime/state directories with restricted modes.
  - Restricts read/write paths to specific runtime and config locations.
  - Applies strict system hardening: no new privileges, strict protect-system, private tmp, kernel tunables protection, cgroup protection, address family restrictions, namespace restrictions, personality lock, W^X memory deny, syscall filter with EPERM errors.
- prime-dnsguard.service:
  - Ensures resolv.conf points to local resolver; starts after network and primed.
  - Restart always with interval; restricts filesystem and syscalls similarly.
- prime-ui.service:
  - Starts after user sessions and firewall; wants firewall service.
  - Sets EGLFS platform for Qt.

Startup ordering and dependencies:
- primed is foundational; dnsguard depends on it; UI depends on firewall which is orchestrated by primed.

Failure recovery:
- Restart policies ensure resilience; primed restarts on failure with a small delay; dnsguard restarts always.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

### sysctl Security Parameters
Network stack protection:
- Default queue discipline set to fq; TCP congestion control set to bbr.
- Anti-spoofing via rp_filter enabled; redirect acceptance disabled; source routing disabled; SYN cookies enabled; RFC1337 protection enabled; IPv6 redirects and source routing disabled.

Memory security and efficiency:
- Swappiness increased to favor zRAM usage; page cluster disabled; vfs cache pressure tuned.

Exploit mitigations and filesystem restrictions:
- Kernel pointer restriction, dmesg restriction, unprivileged BPF disabled, ptrace scope tightened, sysrq disabled.
- ASLR enabled; hardlink, symlink, FIFO, and regular file protections enabled.

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Permissions and Sandbox Policy
- permissions.conf:
  - Per-app entries define storage access mode (rw/ro/scoped/none), camera/mic/location access (allow/deny/ask).
  - Used by primed to enforce device and hardware permissions.
- sandbox.conf:
  - Enables sandboxing backend selection (auto/landlock/bubblewrap/unshare).
  - Requires Play Store/APK execution only when sandbox is ON.
  - Seccomp default policy (strict/balanced), read-only root, shared/private directories, no new privileges, memory high limit, CPU weight, PID max, and environment variable stripping.

These policies complement systemd hardening by restricting app capabilities at runtime.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

### Runtime Directories and Users
- tmpfiles.d/prime.conf:
  - Creates runtime, log, app data, and voice directories with appropriate ownership and modes.
  - Ensures primed can write to /run/prime and /var/lib/prime, and that app-specific directories have correct permissions.
- sysusers.d/prime.conf:
  - Defines the prime group used by shell and user tools to communicate with primed.

**Section sources**
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [sysusers.d prime.conf:1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)

## Dependency Analysis
Service dependency graph:
- primed.service: After=local-fs.target; Before=prime-ui.service, prime-firewall.service.
- prime-dnsguard.service: After=network.target, primed.service; Wants=primed.service.
- prime-ui.service: After=systemd-user-sessions.service, prime-firewall.service; Wants=prime-firewall.service.

```mermaid
graph LR
FS["local-fs.target"] --> PRIMED["primed.service"]
NET["network.target"] --> DNSGUARD["prime-dnsguard.service"]
PRIMED --> DNSGUARD
PRIMED --> FW["prime-firewall.service"]
FW --> UI["prime-ui.service"]
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

## Performance Considerations
- Network performance:
  - TCP BBR congestion control and fq qdisc improve throughput and latency characteristics.
- Memory behavior:
  - High swappiness favors zRAM usage; tune based on available RAM and workload.
- Daemon overhead:
  - primed uses a bounded event buffer and efficient JSON assembly to minimize allocations.
  - IPC uses poll-based I/O with timeouts to avoid blocking.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- primed not starting:
  - Verify local-fs.target is reached and /run/prime exists (created by tmpfiles.d).
  - Check RestartSec and journal logs for primed.service.
  - Ensure ReadWritePaths include required directories (/run/prime, /var/lib/prime, /etc/prime-firewall).
- IPC connectivity failures:
  - Confirm socket path under /run/prime and permissions allow client access.
  - Validate libprime-ipc functions: listen/accept/connect/send/recv.
  - Use timeouts appropriately; check ETIMEDOUT handling.
- DNS guard misconfiguration:
  - Ensure resolv.conf is writable by the service (ReadWritePaths=/etc).
  - Verify primed is running before dnsguard starts.
- Permission denials:
  - Review ProtectSystem=strict and ProtectHome=yes; ensure ReadWritePaths cover necessary directories.
  - Check NoNewPrivileges and SystemCallFilter constraints.
- Sysctl errors:
  - Validate parameter names and values; apply via sysctl.d at boot.
  - Confirm kernel supports all toggles (e.g., yama.ptrace_scope).
- Permissions and sandbox:
  - Ensure permissions.conf entries match app IDs and desired access levels.
  - Validate sandbox.conf backend availability and memory/CPU/PID limits.

Validation procedures:
- prime.conf:
  - Confirm all referenced paths exist (binaries, models, voices, training data).
  - Validate boolean-like values and integer fields.
- systemd:
  - Use systemctl status and journalctl to inspect service states and logs.
  - Verify WantedBy targets and ordering directives.
- sysctl:
  - Apply and verify with sysctl -p or reboot; confirm effective values.
- IPC:
  - Test request/response cycle using a simple client that connects to the socket and sends a single-line request.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [ipc.c:1-200](file://system/lib/ipc.c#L1-L200)

## Conclusion
Prime Harmattan OS integrates a hardened primed daemon with clear IPC semantics, robust systemd service definitions, comprehensive sysctl hardening, and granular app permissions and sandbox policies. The configuration files provide a cohesive framework for secure operation, predictable startup ordering, and resilient failure recovery. Proper validation and troubleshooting steps ensure reliable deployment across devices.

[No sources needed since this section summarizes without analyzing specific files]