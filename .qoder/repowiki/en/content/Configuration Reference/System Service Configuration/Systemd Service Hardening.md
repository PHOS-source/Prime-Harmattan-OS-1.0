# Systemd Service Hardening

<cite>
**Referenced Files in This Document**
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [prime.conf (sysusers)](file://system/etc/sysusers.d/prime.conf)
- [prime.conf (tmpfiles)](file://system/etc/tmpfiles.d/prime.conf)
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime.conf (runtime)](file://system/etc/prime/prime.conf)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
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
10. [Appendices](#appendices)

## Introduction
This document explains the systemd service hardening configuration for Prime Harmattan OS, focusing on:
- primed.service security contexts, resource isolation, capability restrictions, and process sandboxing
- prime-dnsguard.service DNS protection behavior, privilege separation, and network scope
- Service dependency management, startup ordering, and failure recovery
- Security best practices, audit logging guidance, and monitoring setup
- Templates and maintenance guidelines for creating hardened services across updates

The goal is to help operators understand how these units are secured by systemd, how they interact with each other, and how to extend or maintain them safely.

## Project Structure
The relevant files for this documentation live under system/etc/systemd/system, system/etc/sysctl.d, system/etc/sysusers.d, system/etc/tmpfiles.d, and system/daemons. The buildroot post-build script installs selected components and enables specific units at boot.

```mermaid
graph TB
subgraph "Systemd Units"
A["primed.service"]
B["prime-dnsguard.service"]
end
subgraph "Kernel & Runtime"
C["99-prime-hardening.conf"]
D["sysusers prime.conf"]
E["tmpfiles prime.conf"]
end
subgraph "Daemons"
F["primed.c"]
G["prime-dnsguard.c"]
end
subgraph "Build & Tests"
H["post-build.sh"]
I["test-system.sh"]
end
A --> F
B --> G
A --- C
B --- C
A --- D
A --- E
B --- E
H --> A
H --> B
I --> B
I --> F
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [test-system.sh:94-118](file://tests/test-system.sh#L94-L118)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

## Core Components
- primed.service: Platform daemon that owns a local UNIX socket, exposes status and control commands, writes runtime state, and coordinates firewall mode changes. It uses strict systemd sandboxing and restricts filesystem access to explicit paths.
- prime-dnsguard.service: DNS guard that periodically checks /etc/resolv.conf, restores loopback-only resolver settings when third-party nameservers appear, and notifies primed via IPC so events are visible in the UI. It also uses strong systemd sandboxing but only allows read/write to /etc.

Key hardening features present in both units include:
- NoNewPrivileges=yes
- ProtectSystem=strict (primed) or full (dnsguard)
- ProtectHome=yes
- PrivateTmp=yes
- ProtectKernelTunables=yes
- ProtectControlGroups=yes
- RestrictAddressFamilies (UNIX only for dnsguard; limited set for primed)
- RestrictNamespaces=yes (primed)
- LockPersonality=yes
- MemoryDenyWriteExecute=yes
- SystemCallFilter=@system-service with SystemCallErrorNumber=EPERM

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Architecture Overview
The two services form a minimal, hardened platform layer:
- primed starts early, creates a UNIX domain socket, and provides JSON-based commands for status, sysinfo, events, firewall mode, web fetch, contacts, messages, mail, weather, and voices.
- prime-dnsguard runs after networking and primed, watches resolv.conf, and enforces loopback-only DNS by restoring a canonical file and notifying primed.

```mermaid
sequenceDiagram
participant Boot as "systemd"
participant Primed as "primed.service"
participant Guard as "prime-dnsguard.service"
participant Resolv as "/etc/resolv.conf"
participant Socket as "UNIX socket"
Boot->>Primed : Start after local-fs.target
Primed->>Socket : Listen on /run/prime/primed.sock
Boot->>Guard : Start after network.target + primed.service
Guard->>Resolv : Read nameserver entries
alt Third-party nameserver found
Guard->>Resolv : Restore loopback-only resolver
Guard->>Primed : Notify event via UNIX socket
else Loopback-only or unreadable
Guard-->>Boot : Continue polling
end
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Detailed Component Analysis

### primed.service
- Startup and lifecycle
  - Type=simple, ExecStart=/usr/sbin/primed
  - Restart=on-failure with RestartSec=2
  - After=local-fs.target; Before=prime-ui.service prime-firewall.service
  - WantedBy=multi-user.target
- Filesystem and runtime isolation
  - RuntimeDirectory=prime with mode 0750
  - StateDirectory=prime with mode 0750
  - ReadWritePaths=/run/prime /var/lib/prime /etc/prime-firewall
  - PrivateTmp=yes
  - ProtectSystem=strict
  - ProtectHome=yes
- Kernel and namespace protections
  - ProtectKernelTunables=yes
  - ProtectControlGroups=yes
  - RestrictNamespaces=yes
  - LockPersonality=yes
  - MemoryDenyWriteExecute=yes
- Network and syscall restrictions
  - RestrictAddressFamilies=AF_UNIX AF_NETLINK AF_INET AF_INET6
  - SystemCallFilter=@system-service
  - SystemCallErrorNumber=EPERM

Operational notes from the daemon:
- Creates and listens on a UNIX socket under /run/prime
- Writes /run/prime/status.json every few seconds and /run/prime/primed.pid at start
- Handles commands including ping, version, status, sysinfo, events, notify, firewall-mode, reload, net-check, web fetch/history, contacts, messages, mail, weather, and voices
- On SIGHUP, reloads platform and firewall configs; on SIGTERM/SIGINT, stops cleanly and removes its socket and PID file

```mermaid
flowchart TD
Start(["Service Start"]) --> CreateDirs["Create runtime/state directories"]
CreateDirs --> Listen["Listen on UNIX socket"]
Listen --> Config["Load platform and firewall config"]
Config --> StatusLoop{"Every ~5s"}
StatusLoop --> |Yes| WriteStatus["Write /run/prime/status.json"]
StatusLoop --> |No| HandleIO["Accept client request"]
HandleIO --> Dispatch{"Command?"}
Dispatch --> |status/sysinfo/events| Respond["JSON response"]
Dispatch --> |firewall-mode| SetMode["Run prime-firewall mode"]
Dispatch --> |reload| ReloadCfg["Reload configs"]
Dispatch --> |notify| PushEvent["Push event to in-memory ring"]
Dispatch --> |web/net-check| NetOps["Network operations"]
Dispatch --> |contacts/messages/mail/weather/voices| AppOps["App data operations"]
Respond --> StatusLoop
SetMode --> StatusLoop
ReloadCfg --> StatusLoop
PushEvent --> StatusLoop
NetOps --> StatusLoop
AppOps --> StatusLoop
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### prime-dnsguard.service
- Startup and lifecycle
  - Type=simple, ExecStart=/usr/sbin/prime-dnsguard -i 5
  - Restart=always with RestartSec=5
  - After=network.target primed.service; Wants=primed.service
  - WantedBy=multi-user.target
- Filesystem and runtime isolation
  - ReadWritePaths=/etc
  - PrivateTmp=yes
  - ProtectSystem=full
  - ProtectHome=yes
- Kernel and namespace protections
  - ProtectKernelTunables=yes
  - ProtectControlGroups=yes
  - LockPersonality=yes
  - MemoryDenyWriteExecute=yes
- Network and syscall restrictions
  - RestrictAddressFamilies=AF_UNIX
  - SystemCallFilter=@system-service
  - SystemCallErrorNumber=EPERM

Operational notes from the daemon:
- Polls /etc/resolv.conf every N seconds (default 5)
- If a non-loopback nameserver is detected, restores a canonical loopback-only resolver file and sets it read-only
- Notifies primed via UNIX socket so the event appears in the UI
- Supports a one-shot test mode (-1) and configurable paths for resolv.conf, canonical file, and socket

```mermaid
flowchart TD
Start(["Service Start"]) --> Watch["Watch /etc/resolv.conf"]
Watch --> Check{"Non-loopback nameserver?"}
Check --> |Yes| Restore["Restore canonical loopback resolver"]
Restore --> Notify["Notify primed via UNIX socket"]
Notify --> Sleep["Sleep interval"]
Check --> |No| Sleep
Sleep --> Watch
```

**Diagram sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

### Kernel Hardening and Runtime Accounts
- Kernel hardening is applied via sysctl settings covering exploit mitigations, memory tuning, and network anti-spoofing protections.
- The prime group is created for privileged communication between shell tools and primed.
- tmpfiles provisions runtime, log, app data, and voice directories with appropriate ownership and modes.

```mermaid
graph LR
Sysctl["99-prime-hardening.conf"] --> Kernel["Kernel parameters"]
SysUsers["sysusers prime.conf"] --> Group["Group 'prime'"]
TmpFiles["tmpfiles prime.conf"] --> Paths["Runtime/log/app dirs"]
Paths --> Primed["primed.service"]
Group --> Primed
Sysctl --> Primed
Sysctl --> Guard["prime-dnsguard.service"]
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime.conf (sysusers):1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [prime.conf (tmpfiles):1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)

## Dependency Analysis
- primed.service
  - Starts after local-fs.target
  - Must run before prime-ui.service and prime-firewall.service
  - Provides a UNIX socket used by clients and prime-dnsguard
- prime-dnsguard.service
  - Starts after network.target and primed.service
  - Declares Wants=primed.service to ensure availability
- Build integration
  - post-build.sh installs kernel hardening and enables selected units at multi-user target

```mermaid
graph TB
LocalFS["local-fs.target"] --> Primed["primed.service"]
Network["network.target"] --> Guard["prime-dnsguard.service"]
Primed --> Guard
Primed --> UI["prime-ui.service"]
Primed --> FW["prime-firewall.service"]
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

## Performance Considerations
- primed writes status.json periodically and handles requests synchronously per connection. Keep command payloads small and avoid long-running blocking operations in handlers.
- prime-dnsguard polls at a fixed interval. Tune the interval based on responsiveness needs and CPU budget.
- Kernel sysctl includes performance-oriented defaults such as TCP congestion control and queue discipline. Validate these values on your target hardware profile.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- primed not reachable
  - Verify the UNIX socket exists under /run/prime and that primed is running
  - Check journal logs for primed and confirm ReadWritePaths allow writing to /run/prime
- DNS guard not restoring resolver
  - Ensure /etc/resolv.conf is writable by the service’s effective context
  - Confirm the canonical resolver file exists and is readable
  - Use one-shot mode to validate behavior against a temporary file
- Firewall mode changes failing
  - primed calls an external firewall binary; verify its path and permissions
  - Check that the requested mode is valid and persisted in the firewall config
- Monitoring and verification
  - Use primed’s status and sysinfo endpoints to check uptime, load, and network counters
  - Use the events endpoint to see blocks reported by prime-dnsguard
  - The test suite validates DNS restoration and event reporting

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [test-system.sh:94-118](file://tests/test-system.sh#L94-L118)

## Conclusion
Both primed.service and prime-dnsguard.service use strong systemd sandboxing to minimize privileges and attack surface. primed restricts filesystem access to explicit runtime and state paths, while prime-dnsguard limits write access to /etc and communicates only over UNIX sockets. Together with kernel hardening and careful dependency ordering, these units provide a secure foundation for platform services. Operators should keep SystemCallFilter, address family restrictions, and filesystem scoping aligned with each service’s actual needs during updates.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Security Best Practices for Service Hardening
- Always enable:
  - NoNewPrivileges=yes
  - ProtectSystem=strict (or full if necessary)
  - ProtectHome=yes
  - PrivateTmp=yes
  - ProtectKernelTunables=yes
  - ProtectControlGroups=yes
  - LockPersonality=yes
  - MemoryDenyWriteExecute=yes
  - SystemCallFilter=@system-service with SystemCallErrorNumber=EPERM
- Restrict network exposure:
  - Use RestrictAddressFamilies to allow only required families (e.g., AF_UNIX for IPC)
  - Prefer UNIX sockets over network interfaces where possible
- Limit filesystem access:
  - Use ReadWritePaths for exact paths the service must modify
  - Avoid broad AllowList or blanket access unless absolutely required
- Control namespaces and capabilities:
  - Enable RestrictNamespaces=yes unless the service requires new namespaces
  - Drop all capabilities and add back only what is strictly necessary
- Define clear dependencies:
  - Use After= and Requires/Wants= to enforce correct startup order
  - Place services behind targets like local-fs.target or network.target appropriately

[No sources needed since this section provides general guidance]

### Audit Logging Configuration
- Enable journald auditing for critical services by setting appropriate log levels in the daemons and ensuring systemd captures their output.
- For deeper auditing, consider enabling audit rules for sensitive paths and syscalls used by the services.
- Review logs regularly for denied syscalls due to SystemCallFilter and unexpected restarts.

[No sources needed since this section provides general guidance]

### Monitoring Setup
- Query primed’s status and sysinfo endpoints to track uptime, load, memory, and network counters.
- Monitor events emitted by prime-dnsguard to detect attempts to change DNS resolvers.
- Track service restart counts and failure reasons using systemd tooling.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

### Templates for Creating Hardened Services
Use the following patterns when authoring new units:
- Unit basics
  - Description, After=, Before=, Wants=, Requires=
  - WantedBy=multi-user.target
- Service hardening
  - Type=simple
  - ExecStart pointing to the hardened binary
  - Restart=on-failure or always with RestartSec tuned
  - RuntimeDirectory and StateDirectory with restrictive modes
  - ReadWritePaths restricted to minimum required paths
  - NoNewPrivileges=yes
  - ProtectSystem=strict or full
  - ProtectHome=yes
  - PrivateTmp=yes
  - ProtectKernelTunables=yes
  - ProtectControlGroups=yes
  - RestrictAddressFamilies limited to required families
  - RestrictNamespaces=yes unless needed
  - LockPersonality=yes
  - MemoryDenyWriteExecute=yes
  - SystemCallFilter=@system-service
  - SystemCallErrorNumber=EPERM

[No sources needed since this section provides general guidance]

### Guidelines for Maintaining Security Posture Across Updates
- Re-evaluate ReadWritePaths and RestrictAddressFamilies whenever binaries gain new functionality
- Keep SystemCallFilter=@system-service unless a specific syscall is required; add targeted exceptions only when justified
- Validate DNS guard behavior after updates to network managers or DHCP clients
- Run integration tests similar to the provided test suite to ensure DNS restoration and event reporting remain intact
- Keep kernel hardening sysctl values reviewed against current threat models and device profiles

**Section sources**
- [test-system.sh:94-118](file://tests/test-system.sh#L94-L118)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)