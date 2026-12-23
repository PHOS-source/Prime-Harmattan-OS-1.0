# Service Management & Configuration

<cite>
**Referenced Files in This Document**
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [prime.conf (tmpfiles)](file://system/etc/tmpfiles.d/prime.conf)
- [prime.conf (sysusers)](file://system/etc/sysusers.d/prime.conf)
- [prime.conf (runtime)](file://system/etc/prime/prime.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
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
10. [Appendices](#appendices)

## Introduction
This document explains the service management and configuration infrastructure for Prime Harmattan OS, focusing on systemd units for primed and prime-dnsguard, system hardening via sysctl.d, temporary file provisioning with tmpfiles.d, and user/group setup through sysusers.d. It also covers startup ordering, restart policies, resource isolation, logging behavior, inter-service dependencies, failure recovery, monitoring approaches, lifecycle commands, log analysis techniques, performance tuning guidelines, and security hardening best practices. The goal is to provide both a conceptual overview and precise, code-mapped details for operators and developers.

## Project Structure
Prime Harmattan OS organizes its core services under system/etc/systemd/system, kernel tunables under system/etc/sysctl.d, runtime directories under system/etc/tmpfiles.d, and user/group definitions under system/etc/sysusers.d. Runtime behavior and policy are further defined under system/etc/prime.

```mermaid
graph TB
subgraph "Systemd Units"
A["primed.service"]
B["prime-dnsguard.service"]
end
subgraph "Kernel Tunables"
C["99-prime-hardening.conf"]
end
subgraph "Runtime Directories"
D["tmpfiles.d/prime.conf"]
end
subgraph "User/Group Setup"
E["sysusers.d/prime.conf"]
end
subgraph "Runtime Policy"
F["prime/prime.conf"]
G["prime/sandbox.conf"]
H["prime/permissions.conf"]
I["prime/drivers.conf"]
end
A --> B
B --> C
A --> D
A --> E
A --> F
A --> G
A --> H
A --> I
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (runtime):1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (runtime):1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Core Components
- primed.service: The platform daemon that coordinates device capabilities, app sandboxing, permissions, encryption settings, firewall integration, and AI model runtimes. It starts early in boot, restricts privileges, and exposes runtime state via control utilities.
- prime-dnsguard.service: A lightweight DNS guard that ensures resolv.conf points to the local resolver and keeps network resolution consistent across the system.
- Kernel hardening: Centralized sysctl settings for exploit mitigations, filesystem protections, and network anti-spoofing.
- Temporary files: Provisioning of runtime, log, and application data directories with correct ownership and modes.
- User/group setup: Creation of the “prime” group used by shell and tooling to communicate with primed.

Key behaviors include strict privilege separation, minimal syscall exposure, private temporary directories, and controlled read/write paths.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (runtime):1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Architecture Overview
The service graph establishes a clear startup order and dependency chain:
- primed starts after local filesystems are available and before UI and firewall services.
- prime-dnsguard starts after network.target and primed, ensuring DNS resolution is guarded once the platform daemon is ready.

```mermaid
sequenceDiagram
participant Boot as "systemd"
participant Primed as "primed.service"
participant DNSGuard as "prime-dnsguard.service"
participant UI as "prime-ui.service"
participant FW as "prime-firewall.service"
Boot->>Primed : Start after local-fs.target
Primed-->>Boot : Ready (simple)
Boot->>UI : Start after primed
Boot->>FW : Start after primed
Boot->>DNSGuard : Start after network.target and primed
DNSGuard-->>Boot : Ready (simple)
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Detailed Component Analysis

### primed.service
- Startup dependencies: Starts after local-fs.target; ordered before prime-ui.service and prime-firewall.service.
- Restart policy: Restarts on failure with a short delay to avoid rapid restart loops.
- Resource isolation: Uses strict filesystem protection, private temp, no new privileges, restricted address families, namespace restrictions, personality lock, W^X memory policy, and a filtered syscall set.
- Paths: Provides runtime and state directories with restrictive modes; allows writes only to specific runtime, state, and firewall config paths.
- Logging: Logs to journald by default; use journalctl filters to isolate primed logs.

```mermaid
flowchart TD
Start(["Service Start"]) --> FS{"Local FS Available?"}
FS --> |No| Wait["Wait for local-fs.target"]
FS --> |Yes| Launch["Launch /usr/sbin/primed"]
Launch --> Isolate["Apply Security Profiles<br/>PrivateTmp, ProtectSystem, RestrictAddressFamilies,<br/>SystemCallFilter, LockPersonality, MemoryDenyWriteExecute"]
Isolate --> Paths["Create/Enforce RuntimeDirectory and StateDirectory"]
Paths --> Ready["Ready"]
Ready --> Monitor["Monitor Health"]
Monitor --> Failure{"Process Exited Non-Zero?"}
Failure --> |Yes| Restart["Restart after delay"]
Failure --> |No| Running["Running"]
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

### prime-dnsguard.service
- Startup dependencies: Starts after network.target and primed.service; declares Wants=primed.service to ensure it is present.
- Restart policy: Always restarts with a moderate delay to stabilize DNS resolution.
- Resource isolation: Similar to primed but with full filesystem protection and a very narrow address family scope (AF_UNIX).
- Logging: Also logged to journald; filter by unit name.

```mermaid
flowchart TD
Start(["Service Start"]) --> Net{"Network Target Available?"}
Net --> |No| Wait["Wait for network.target"]
Net --> |Yes| Primed{"primed running?"}
Primed --> |No| Ensure["Wants primed.service"]
Primed --> |Yes| Launch["Launch /usr/sbin/prime-dnsguard -i 5"]
Launch --> Isolate["Apply Security Profiles<br/>ProtectSystem=full, PrivateTmp, SystemCallFilter"]
Isolate --> Ready["Ready"]
Ready --> Monitor["Monitor Health"]
Monitor --> Failure{"Process Exited?"}
Failure --> |Yes| Restart["Restart after delay"]
Failure --> |No| Running["Running"]
```

**Diagram sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### Kernel Hardening (sysctl.d)
- Network stack: Configures congestion control and queuing discipline for low-latency throughput and robustness.
- Memory: Adjusts swappiness and cache pressure for efficient memory usage.
- Exploit mitigations: Restricts kernel pointer visibility, dmesg access, unprivileged BPF, ptrace scope, disables magic SysRq, enables ASLR, and tightens filesystem protections for hardlinks, symlinks, FIFOs, and regular files.
- Network anti-spoofing: Enables reverse path filtering, disables redirects and source routing, enables SYN cookies, and applies IPv6 equivalents.

```mermaid
flowchart TD
Apply(["sysctl apply"]) --> Net["Network Stack Tuning<br/>QDisc + Congestion Control"]
Apply --> Mem["Memory Tuning<br/>Swappiness + Cache Pressure"]
Apply --> Sec["Exploit Mitigations<br/>kptr_restrict, dmesg_restrict,<br/>unprivileged_bpf_disabled, yama.ptrace_scope,<br/>randomize_va_space, fs.protected_*"]
Apply --> AntiSpoof["Anti-Spoofing & Flood Protection<br/>rp_filter, accept_redirects=0,<br/>send_redirects=0, accept_source_route=0,<br/>tcp_syncookies, tcp_rfc1337"]
Net --> Done(["Applied"])
Mem --> Done
Sec --> Done
AntiSpoof --> Done
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Temporary File Management (tmpfiles.d)
- Creates runtime, log, and application data directories with appropriate ownership and modes.
- Ensures secure defaults for shared and per-app directories.

```mermaid
flowchart TD
Init(["tmpfiles.d processing"]) --> CreateDirs["Create directories:<br/>/run/prime, /var/log/prime,<br/>/var/lib/prime, /var/lib/prime/apps/*,<br/>/usr/share/prime/voices"]
CreateDirs --> SetPerms["Set ownership and modes:<br/>root:prime or prime:prime where needed"]
SetPerms --> Ready(["Directories Ready"])
```

**Diagram sources**
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)

**Section sources**
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)

### User Account Setup (sysusers.d)
- Defines the “prime” group used by shell and tools to communicate with primed.

```mermaid
flowchart TD
SysUsers(["sysusers.d processing"]) --> Group["Create group 'prime'"]
Group --> Ready(["Group Available"])
```

**Diagram sources**
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)

**Section sources**
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)

### Runtime Policy and Capabilities
- primed reads runtime configuration including device name, power save mode, Android runtime selection, internet access toggles, timeouts, voice runtimes, AI models, encryption options, firewall prompts, and model access levels.
- Sandbox policy controls backend selection, seccomp profile, read-only root, shared/private directories, environment stripping, and resource limits such as memory caps, CPU weight, and PID limits.
- Permissions manifest defines per-app storage, camera, microphone, and location access policies.
- Drivers manifest enumerates required and optional kernel modules and classes for storage, graphics, input, camera, networking, sound, and sensors.

```mermaid
classDiagram
class RuntimeConfig {
+device_name
+power_save_mode
+aos_internet
+net_timeout_ms
+voice_runtime_dir
+models
+encryption
+firewall_prompt
}
class SandboxPolicy {
+backend
+seccomp_default
+readonly_root
+shared_dir
+private_tmp
+no_new_privs
+memory_high_mb
+cpu_weight
+pids_max
+strip_env
}
class PermissionsManifest {
+app_storage
+app_camera
+app_mic
+app_location
}
class DriversManifest {
+fs_drivers
+modules
+classes
}
RuntimeConfig --> SandboxPolicy : "uses"
RuntimeConfig --> PermissionsManifest : "enforces"
RuntimeConfig --> DriversManifest : "validates"
```

**Diagram sources**
- [prime.conf (runtime):1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [prime.conf (runtime):1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Dependency Analysis
- primed depends on local filesystem availability and must start before UI and firewall services.
- prime-dnsguard depends on network.target and primed; it also declares Wants=primed.service to ensure primed is present.
- Both services are enabled for multi-user.target, meaning they participate in standard multi-user boot sequences.

```mermaid
graph LR
LocalFS["local-fs.target"] --> Primed["primed.service"]
Primed --> UI["prime-ui.service"]
Primed --> FW["prime-firewall.service"]
Network["network.target"] --> DNSGuard["prime-dnsguard.service"]
Primed --> DNSGuard
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Performance Considerations
- Network stack tuning uses fq qdisc and TCP BBR congestion control to improve throughput and latency characteristics.
- Memory tuning sets swappiness high and reduces page-cluster activity to favor aggressive swapping and minimize disk thrashing in constrained environments.
- VFS cache pressure is tuned to balance inode reclaim behavior.
- For workloads requiring lower swap pressure, consider adjusting vm.swappiness based on workload profiles.
- DNS guard interval is configured at service level; adjust if DNS changes occur frequently.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Service status and logs:
  - Check primed: systemctl status primed; journalctl -u primed
  - Check prime-dnsguard: systemctl status prime-dnsguard; journalctl -u prime-dnsguard
- Restart policies:
  - primed restarts on failure with a short delay; prime-dnsguard always restarts with a moderate delay.
- Common issues:
  - If prime-dnsguard fails to start, verify network.target is reached and primed is running.
  - If primed cannot write to expected paths, confirm tmpfiles created directories and permissions match ReadWritePaths.
  - If DNS resolution is inconsistent, ensure prime-dnsguard is active and resolv.conf points to the local resolver.
- Audit and compliance:
  - Use journalctl to capture service events and errors.
  - Review sysctl settings applied during boot to ensure hardening is effective.
  - Validate directory ownership and modes from tmpfiles.d provisioning.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)

## Conclusion
Prime Harmattan OS employs a tightly controlled service architecture using systemd units with strong isolation, explicit startup ordering, and conservative restart policies. Kernel hardening and tmpfiles provisioning complement these services to enforce security and operational stability. Operators should monitor service health via journald, validate sysctl and tmpfiles configurations, and tune performance parameters according to workload needs while maintaining strict privilege separation and audit trails.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Service Lifecycle Commands
- Start, stop, restart, reload, enable, disable:
  - systemctl start|stop|restart|reload|enable|disable primed
  - systemctl start|stop|restart|reload|enable|disable prime-dnsguard
- Inspect status and logs:
  - systemctl status primed; journalctl -u primed
  - systemctl status prime-dnsguard; journalctl -u prime-dnsguard

[No sources needed since this section provides general guidance]

### Log Analysis Techniques
- Filter by unit:
  - journalctl -u primed --since "today"
  - journalctl -u prime-dnsguard --since "today"
- Follow live logs:
  - journalctl -f -u primed
  - journalctl -f -u prime-dnsguard
- Correlate with system events:
  - journalctl -p err..alert --since "boot"

[No sources needed since this section provides general guidance]

### Security Hardening Best Practices
- Keep ProtectSystem, PrivateTmp, NoNewPrivileges, RestrictAddressFamilies, and SystemCallFilter enabled for all critical services.
- Enforce tmpfiles.d ownership and modes to prevent privilege escalation via world-writable directories.
- Maintain sysctl hardening settings and validate them at boot time.
- Limit app permissions via permissions.conf and sandbox policy to least privilege.
- Regularly review drivers.conf to ensure only necessary modules are loaded.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)