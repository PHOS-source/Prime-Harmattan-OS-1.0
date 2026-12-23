# Systemd Service Integration

<cite>
**Referenced Files in This Document**
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [prime-ui.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [prime-system.mk](file://buildroot/package/prime-system/prime-system.mk)
- [prime.conf](file://system/etc/prime/prime.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [sysusers.d prime.conf](file://system/etc/sysusers.d/prime.conf)
- [tmpfiles.d prime.conf](file://system/etc/tmpfiles.d/prime.conf)
- [common.c](file://system/lib/common.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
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
This document explains the systemd integration layer for Prime Harmattan OS services. It covers service unit files, startup ordering, restart policies, environment configuration, resource and security restrictions, inter-service dependencies, logging with journald, monitoring, automated recovery, buildroot installation, and post-build customization hooks. The central coordinator is primed; other services provide specialized functionality such as DNS guard, firewall setup, and the UI shell.

## Project Structure
The systemd units are split between the system package and the Buildroot overlay:
- System package units: primed.service and prime-dnsguard.service under system/etc/systemd/system.
- Overlay units: prime-firewall.service and prime-ui.service under buildroot/board/prime-os/rootfs-overlay/etc/systemd/system.
- Post-build hook installs binaries, configs, enables units, and prepares runtime directories.
- Buildroot package definition builds and installs the shared libraries and daemons.

```mermaid
graph TB
subgraph "Buildroot Overlay"
FW["prime-firewall.service"]
UI["prime-ui.service"]
PB["post-build.sh"]
end
subgraph "System Package"
PRIMED["primed.service"]
DNSG["prime-dnsguard.service"]
PKG["prime-system.mk"]
end
PB --> FW
PB --> UI
PB --> PRIMED
PB --> DNSG
PKG --> PRIMED
PKG --> DNSG
```

**Diagram sources**
- [post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)
- [prime-system.mk:15-28](file://buildroot/package/prime-system/prime-system.mk#L15-L28)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)

## Core Components
- primed.service: Central platform daemon that listens on a local socket, serves status and control commands, and coordinates firewall mode and platform settings.
- prime-dnsguard.service: Ensures /etc/resolv.conf points to the local resolver by restoring it from a canonical file when changed.
- prime-firewall.service: One-shot nftables reload that configures packet filtering and DNS enforcement before network.target.
- prime-ui.service: Launches the Prime Shell UI after firewall is ready.

Key behaviors:
- Startup ordering ensures firewall runs before networking, primed starts before UI and firewall consumers, and DNS guard depends on primed.
- Restart policies vary: primed and prime-dnsguard use on-failure or always with delays; prime-firewall is one-shot; prime-ui uses always with short delay.
- Security hardening includes NoNewPrivileges, ProtectSystem, PrivateTmp, restricted address families, syscall filters, and capability scoping for the firewall.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

## Architecture Overview
The boot sequence establishes a secure base, then initializes core services, and finally launches the UI.

```mermaid
sequenceDiagram
participant Boot as "systemd"
participant FW as "prime-firewall.service"
participant NET as "network-pre.target"
participant PRIMED as "primed.service"
participant DNSG as "prime-dnsguard.service"
participant UI as "prime-ui.service"
Boot->>FW : Start (After=network-pre.target unbound.service)
FW-->>Boot : Reload nftables rules
Boot->>NET : Activate network-pre.target
Boot->>PRIMED : Start (Before=prime-ui prime-firewall consumers)
PRIMED-->>Boot : Listen on /run/prime socket
Boot->>DNSG : Start (After=network.target primed.service)
DNSG-->>Boot : Watch resolv.conf every N seconds
Boot->>UI : Start (After=prime-firewall.service)
UI-->>Boot : Launch prime-shell
```

**Diagram sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

## Detailed Component Analysis

### primed.service
- Purpose: Platform daemon providing IPC, status, sysinfo, events, and coordination with firewall and UI.
- Lifecycle: Simple process, restarts on failure with a 2-second delay. Creates runtime and state directories with restrictive modes.
- Security: Strict sandboxing via ProtectSystem=strict, ProtectHome=yes, PrivateTmp=yes, kernel tunable protection, namespace restriction, personality lock, memory deny write-execute, and a system call filter set to @system-service with EPERM errors.
- Paths: ReadWritePaths allows access to /run/prime, /var/lib/prime, and /etc/prime-firewall.
- Ordering: Starts after local filesystems and before prime-ui and prime-firewall consumers.

Runtime behavior:
- Opens logs to stderr when invoked directly; otherwise uses syslog via openlog(LOG_DAEMON).
- Listens on a Unix domain socket under /run/prime with restricted permissions.
- Periodically writes a JSON status file and responds to control requests.

Environment and configuration:
- Reads platform configuration from /etc/prime/prime.conf and firewall configuration from /etc/prime-firewall/prime-firewall.conf.
- Reports device name, shell command, power save mode, firewall mode, and battery info through its status endpoint.

```mermaid
flowchart TD
Start(["Service start"]) --> CreateDirs["Create /run/prime and /var/lib/prime"]
CreateDirs --> OpenLog["Open log channel"]
OpenLog --> ListenSocket["Listen on /run/prime socket"]
ListenSocket --> LoadCfg["Load prime.conf and firewall config"]
LoadCfg --> WritePID["Write PID file"]
WritePID --> EventLoop["Accept clients and handle requests"]
EventLoop --> StatusTimer{"Every 5s?"}
StatusTimer --> |Yes| WriteStatus["Write status.json"]
StatusTimer --> |No| EventLoop
WriteStatus --> EventLoop
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [primed.c:628-682](file://system/daemons/primed.c#L628-L682)
- [common.c:20-68](file://system/lib/common.c#L20-L68)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [primed.c:116-145](file://system/daemons/primed.c#L116-L145)
- [primed.c:628-682](file://system/daemons/primed.c#L628-L682)
- [common.c:20-68](file://system/lib/common.c#L20-L68)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### prime-dnsguard.service
- Purpose: Keeps /etc/resolv.conf pointing to the local resolver by periodically checking and restoring it from a canonical file.
- Lifecycle: Simple process, restarts always with a 5-second delay. Watches resolv.conf at an interval passed via -i.
- Security: Restrictive sandboxing similar to primed but with ProtectSystem=full and only AF_UNIX allowed.
- Dependencies: After network.target and primed.service; Wants primed.service.

Behavior:
- Logs to stderr by default; can increase verbosity with -v.
- Detects foreign nameservers and restores the canonical resolv.conf if needed.

```mermaid
flowchart TD
Start(["Service start"]) --> ParseArgs["Parse interval and paths"]
ParseArgs --> LogOpen["Open log channel"]
LogOpen --> Loop["Check resolv.conf every N seconds"]
Loop --> Foreign{"Foreign nameserver found?"}
Foreign --> |Yes| Restore["Restore canonical resolv.conf"]
Foreign --> |No| Sleep["Sleep until next check"]
Restore --> Sleep
Sleep --> Loop
```

**Diagram sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

### prime-firewall.service
- Purpose: One-shot service that reloads nftables rules and flushes ruleset on stop. Runs before network.target to enforce policy early.
- Lifecycle: Type=oneshot with RemainAfterExit=yes. Uses specific capabilities CAP_NET_ADMIN, CAP_NET_RAW, CAP_SYS_MODULE.
- Security: Restricts address families to AF_UNIX, AF_INET, AF_INET6, AF_NETLINK; enables PrivateTmp and ProtectHome.
- Dependencies: After network-pre.target and unbound.service; Wants both; Before network.target.

Configuration:
- Mode selection (strict, balanced, audit, panic), third-party DNS blocking, per-company toggles, prompt behavior, encryption flags, and logging prefixes.

```mermaid
flowchart TD
Start(["Service start"]) --> InstallRules["Install nftables rules"]
InstallRules --> Wait["RemainAfterExit keeps unit active"]
Wait --> Stop(["Service stop"])
Stop --> Flush["Flush nftables ruleset"]
```

**Diagram sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### prime-ui.service
- Purpose: Launches the Prime Shell UI after firewall is ready.
- Lifecycle: Simple process, restarts always with a 2-second delay. Sets QT_QPA_PLATFORM=eglfs for headless GPU output.
- Dependencies: After systemd-user-sessions.service and prime-firewall.service; Wants prime-firewall.service.

Environment:
- Environment variable QT_QPA_PLATFORM=eglfs ensures Qt uses the EGLFS platform plugin suitable for embedded displays.

**Section sources**
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

## Dependency Analysis
Ordering and relationships:
- prime-firewall.service runs before network.target and depends on network-pre.target and unbound.service.
- primed.service starts after local-fs.target and before prime-ui.service and prime-firewall.service consumers.
- prime-dnsguard.service starts after network.target and primed.service and wants primed.service.
- prime-ui.service starts after prime-firewall.service and systemd-user-sessions.service.

```mermaid
graph LR
NETPRE["network-pre.target"] --> FW["prime-firewall.service"]
UNBOUND["unbound.service"] --> FW
FW --> NET["network.target"]
LOCALFS["local-fs.target"] --> PRIMED["primed.service"]
PRIMED --> UI["prime-ui.service"]
PRIMED --> CONSUMERS["prime-firewall consumers"]
NET --> DNSG["prime-dnsguard.service"]
PRIMED -.Wants.-> DNSG
```

**Diagram sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

**Section sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)

## Performance Considerations
- Restart delays: primed uses RestartSec=2; prime-dnsguard uses RestartSec=5; prime-ui uses RestartSec=2. These values balance quick recovery against avoiding restart storms.
- Logging overhead: Services log to stderr when run directly; systemd captures this into journald. Avoid excessive debug logging in production to reduce I/O.
- Filesystem access: primed restricts read/write paths to necessary directories, minimizing disk contention.
- Firewall one-shot: prime-firewall sets rules once and remains active; avoid frequent reloads unless policy changes.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common systemctl operations:
- Check status: systemctl status primed.service, prime-dnsguard.service, prime-firewall.service, prime-ui.service.
- View logs: journalctl -u primed.service, journalctl -u prime-dnsguard.service, journalctl -u prime-firewall.service, journalctl -u prime-ui.service.
- Restart services: systemctl restart <service>.
- Inspect unit properties: systemctl show <service> --property=Restart,RestartSec,ExecStart,ProtectSystem,RestrictAddressFamilies.
- Verify dependencies: systemctl list-dependencies <service>.
- Test primed IPC: Run the test script to build and validate primed’s socket, status, sysinfo, and event ring.

Logging and debugging:
- primed and prime-dnsguard open syslog channels when not writing to stderr; systemd forwards these to journald. Use journalctl to view entries.
- Increase verbosity for prime-dnsguard using -v where applicable.
- For firewall issues, inspect nftables rules and logs prefixed according to prime-firewall.conf.

Environment and runtime directories:
- Ensure /run/prime and /var/lib/prime exist with correct ownership; tmpfiles.d creates them.
- Group “prime” is created by sysusers.d for controlled access.

Buildroot installation checks:
- Confirm units are enabled in multi-user.target.wants by post-build.sh.
- Verify binaries and configs installed under /usr/bin and /etc/prime-firewall.

**Section sources**
- [test-system.sh:44-92](file://tests/test-system.sh#L44-L92)
- [common.c:20-68](file://system/lib/common.c#L20-L68)
- [sysusers.d prime.conf:1-4](file://system/etc/sysusers.d/prime.conf#L1-L4)
- [tmpfiles.d prime.conf:1-12](file://system/etc/tmpfiles.d/prime.conf#L1-L12)
- [post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)

## Conclusion
Prime Harmattan OS uses systemd to orchestrate a secure, ordered startup: firewall first, then the central primed daemon, followed by DNS guard and the UI shell. Units apply strong sandboxing, minimal privileges, and targeted restart policies. Configuration is centralized in /etc/prime/prime.conf and /etc/prime-firewall/prime-firewall.conf. Buildroot integrates services during image creation, enabling units and preparing runtime assets. Monitoring and troubleshooting rely on journald and standard systemctl commands.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Environment Variables and Configuration
- primed reads PRIME_* keys from /etc/prime/prime.conf and firewall mode from /etc/prime-firewall/prime-firewall.conf.
- prime-ui sets QT_QPA_PLATFORM=eglfs for headless display.
- prime-dnsguard accepts -i for interval and -c for canonical resolv path.

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

### Resource Limits and Security Restrictions
- NoNewPrivileges=yes across all services.
- ProtectSystem=strict for primed; full for prime-dnsguard; private temp and home protections applied broadly.
- Address family restrictions limit network sockets to required families.
- Syscall filters (@system-service) and MemoryDenyWriteExecute for primed and prime-dnsguard.
- CapabilityBoundingSet limited to CAP_NET_ADMIN, CAP_NET_RAW, CAP_SYS_MODULE for prime-firewall.

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

### Buildroot Integration and Post-Build Hooks
- prime-system.mk builds and installs shared libraries and daemons into TARGET_DIR with PREFIX=/usr.
- post-build.sh installs firewall binaries and configs, compiles blocklists, downloads root hints, installs UI assets, enables units, and locks resolv.conf.

**Section sources**
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)