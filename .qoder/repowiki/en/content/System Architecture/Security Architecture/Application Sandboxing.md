# Application Sandboxing

<cite>
**Referenced Files in This Document**
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
- [apps.h](file://system/include/prime/apps.h)
- [ipc.h](file://system/include/prime/ipc.h)
- [config.h](file://system/include/prime/config.h)
- [common.h](file://system/include/prime/common.h)
- [apps.c](file://system/lib/apps.c)
- [ipc.c](file://system/lib/ipc.c)
- [config.c](file://system/lib/config.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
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
This document explains the application sandboxing mechanism that isolates applications from system resources and other apps. It covers the sandbox configuration file format, security boundaries for filesystem access, network permissions, resource limits, isolated app data management, secure IPC channels, the permission model, runtime enforcement, and examples for different application types. It also provides troubleshooting guidance for common sandbox violations.

## Project Structure
The sandboxing subsystem spans configuration files, a platform daemon, shared libraries, and firewall policy:
- Configuration:
  - Sandbox policy: [sandbox.conf](file://system/etc/prime/sandbox.conf)
  - App permissions manifest: [permissions.conf](file://system/etc/prime/permissions.conf)
  - Platform config (paths to sandbox and permissions): [prime.conf](file://system/etc/prime/prime.conf)
  - Firewall policy: [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- Core libraries:
  - App data API: [apps.h](file://system/include/prime/apps.h), [apps.c](file://system/lib/apps.c)
  - IPC helpers: [ipc.h](file://system/include/prime/ipc.h), [ipc.c](file://system/lib/ipc.c)
  - Config parser: [config.h](file://system/include/prime/config.h), [config.c](file://system/lib/config.c)
  - Common utilities: [common.h](file://system/include/prime/common.h)
- Daemon:
  - Platform state and request handling: [primed.c](file://system/daemons/primed.c)

```mermaid
graph TB
subgraph "Configuration"
SC["sandbox.conf"]
PC["permissions.conf"]
PRIME["prime.conf"]
FW["prime-firewall.conf"]
end
subgraph "Runtime"
PRIMED["primed daemon"]
LIBS["libprime (apps, ipc, config, common)"]
end
subgraph "App Data"
APPDIR["/var/lib/prime/apps/<app>"]
SHARED["/sdcard/PrimeOS/shared"]
end
SC --> PRIMED
PC --> PRIMED
PRIME --> PRIMED
FW --> PRIMED
PRIMED --> LIBS
LIBS --> APPDIR
LIBS --> SHARED
```

**Diagram sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:43-52](file://system/daemons/primed.c#L43-L52)
- [apps.h:11-12](file://system/include/prime/apps.h#L11-L12)

**Section sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:43-52](file://system/daemons/primed.c#L43-L52)
- [apps.h:11-12](file://system/include/prime/apps.h#L11-L12)

## Core Components
- Sandbox policy engine: Reads [sandbox.conf](file://system/etc/prime/sandbox.conf) to enable sandboxing, select backend, set seccomp mode, enforce read-only root, configure shared directory, private tmp, no-new-privs, memory/CPU/PID limits, and environment stripping.
- Permission model: [permissions.conf](file://system/etc/prime/permissions.conf) declares per-app storage modes and sensor/network prompts.
- App data isolation: [apps.h](file://system/include/prime/apps.h) and [apps.c](file://system/lib/apps.c) manage per-app directories under [PRIME_APPS_ROOT:11-12](file://system/include/prime/apps.h#L11-L12).
- Secure IPC: [ipc.h](file://system/include/prime/ipc.h) and [ipc.c](file://system/lib/ipc.c) provide UNIX socket-based request/response with timeouts and line framing.
- Platform daemon: [primed.c](file://system/daemons/primed.c) loads configs, exposes commands over IPC, and integrates with firewall and app data APIs.
- Firewall policy: [prime-firewall.conf](file://firewall/etc/prime-firewall.conf) defines network access modes and DNS controls.

**Section sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
The sandboxing architecture enforces isolation at multiple layers:
- Policy layer: [sandbox.conf](file://system/etc/prime/sandbox.conf) and [permissions.conf](file://system/etc/prime/permissions.conf) define capabilities and constraints.
- Runtime enforcement: The platform daemon [primed.c](file://system/daemons/primed.c) orchestrates IPC, app data, and firewall integration.
- Isolation primitives: Kernel-level mechanisms referenced by sandbox policy include seccomp, no-new-privs, cgroups-like limits (memory, CPU weight, PID count), and mount/namespace options (read-only root, private tmp).
- Network boundary: [prime-firewall.conf](file://firewall/etc/prime-firewall.conf) controls DNS and packet policies.

```mermaid
sequenceDiagram
participant App as "Application"
participant Primed as "primed daemon"
participant LibApps as "libprime apps"
participant FS as "Filesystem"
participant FW as "Firewall"
App->>Primed : "IPC request (line)"
Primed->>LibApps : "Call app data API"
LibApps->>FS : "Read/Write under /var/lib/prime/apps/<app>"
Primed->>FW : "Apply network policy"
FW-->>Primed : "Allow/Deny"
Primed-->>App : "JSON response"
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Detailed Component Analysis

### Sandbox Configuration Format and Enforcement
- File: [sandbox.conf](file://system/etc/prime/sandbox.conf)
- Key fields:
  - SANDBOX_ENABLED: Enable/disable sandboxing globally.
  - SANDBOX_BACKEND: Select backend implementation (auto | landlock | bubblewrap | unshare).
  - SANDBOX_PLAYSTORE_REQUIRED: Require sandbox for Play Store/Android APKs.
  - SANDBOX_SECCOMP_DEFAULT: Default seccomp profile (strict | balanced).
  - SANDBOX_READONLY_ROOT: Mount root read-only.
  - SANDBOX_SHARED_DIR: Path for controlled sharing between apps.
  - SANDBOX_PRIVATE_TMP: Private temporary namespace.
  - SANDBOX_NO_NEW_PRIVS: Prevent privilege escalation via new privileges.
  - SANDBOX_MEMORY_HIGH_MB: Per-app memory limit.
  - SANDBOX_CPU_WEIGHT: Relative CPU scheduling weight.
  - SANDBOX_PIDS_MAX: Maximum number of processes per app.
  - SANDBOX_STRIP_ENV: Environment variables stripped before launch.

Enforcement is driven by the platform daemon and kernel facilities:
- Seccomp profiles are applied according to SANDBOX_SECCOMP_DEFAULT.
- Resource limits (memory, CPU, PIDs) are enforced per process group.
- Read-only root and private tmp restrict filesystem exposure.
- Environment stripping prevents leaking sensitive variables into app context.

```mermaid
flowchart TD
Start(["Launch App"]) --> LoadConf["Load sandbox.conf"]
LoadConf --> CheckEnabled{"SANDBOX_ENABLED?"}
CheckEnabled --> |No| RunUnconfined["Run without sandbox"]
CheckEnabled --> |Yes| ApplyBackend["Select backend"]
ApplyBackend --> ApplySeccomp["Apply seccomp profile"]
ApplySeccomp --> ApplyLimits["Set memory/CPU/PID limits"]
ApplyLimits --> ApplyMounts["Mount read-only root<br/>Private tmp"]
ApplyMounts --> StripEnv["Strip env vars"]
StripEnv --> Launch["Start app process"]
Launch --> End(["App running in sandbox"])
```

**Diagram sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)

**Section sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)

### Permission Model and Security Boundaries
- File: [permissions.conf](file://system/etc/prime/permissions.conf)
- Declares per-app capabilities:
  - storage: rw | ro | scoped | none
  - camera: allow | deny | ask
  - mic: allow | deny | ask
  - location: ask | allow | deny

Security boundaries:
- Storage access is constrained by the storage mode; scoped storage limits visibility to app-specific areas.
- Sensor access (camera/mic) requires explicit allow or user prompt depending on mode.
- Location access can be prompted or denied per app.

These policies integrate with the platform daemon and UI to present prompts and enforce decisions.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Application Data Management System
- Root path: [PRIME_APPS_ROOT:11-12](file://system/include/prime/apps.h#L11-L12)
- Per-app directories:
  - contacts, messages, mail, weather cache, web history
- Data formats:
  - TSV lines for contacts/messages/mail
  - JSON for queries and responses
- Shared area:
  - Controlled sharing via SANDBOX_SHARED_DIR from [sandbox.conf:7-7](file://system/etc/prime/sandbox.conf#L7-L7)

Key behaviors:
- Directory creation is automatic per app.
- Fields are sanitized to prevent injection.
- JSON output is escaped and bounded.
- Unread counters and thread listings are computed efficiently.

```mermaid
classDiagram
class AppsAPI {
+contacts_add(root, name, phone) int
+contacts_remove(root, name) int
+contacts_count(root) int
+contacts_json(root, query, out, cap) int
+messages_send(root, thread, mine, text) int
+threads_json(root, out, cap) int
+messages_json(root, thread, out, cap) int
+mail_send(root, to, subject, body, id_out, id_cap) int
+mail_mark(root, id, read) int
+mail_unread(root) int
+mail_json(root, query, out, cap) int
+weather_set(root, json) int
+weather_json(root, out, cap) int
+web_history_add(root, url, title, ok) int
+web_history_json(root, out, cap) int
}
```

**Diagram sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)

**Section sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [sandbox.conf:7-7](file://system/etc/prime/sandbox.conf#L7-L7)

### IPC Communication Channels
- Protocol: One request line in, one JSON reply line out per connection.
- Socket lifecycle: listen/bind/listen, accept with timeout, connect with timeout, send/receive line framing.
- Security:
  - Socket file permissions are set explicitly.
  - Timeouts prevent indefinite blocking.
  - Line-based framing avoids buffer overflows.

```mermaid
sequenceDiagram
participant Client as "Client"
participant IPC as "prime_ipc_*"
participant Server as "primed daemon"
Client->>IPC : "connect(path, timeout)"
IPC->>Server : "send(request\\n)"
Server->>Server : "handle_request()"
Server-->>IPC : "reply JSON line"
IPC-->>Client : "recv_line(timeout)"
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:47-249](file://system/lib/ipc.c#L47-L249)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Permission Model Integration and Runtime Enforcement
- Platform config points to sandbox and permissions files:
  - [PRIME_PERMISSIONS_CONF:37-37](file://system/etc/prime/prime.conf#L37-L37)
  - [PRIME_SANDBOX_CONF:38-38](file://system/etc/prime/prime.conf#L38-L38)
- The daemon loads these configs and applies them when handling requests and launching apps.
- Firewall integration:
  - Mode changes are applied via a subprocess call to the firewall tool.
  - Modes: strict, balanced, audit, panic.

```mermaid
flowchart TD
A["Load prime.conf"] --> B["Load sandbox.conf"]
A --> C["Load permissions.conf"]
B --> D["Apply sandbox settings"]
C --> E["Apply per-app permissions"]
D --> F["Launch app with limits and mounts"]
E --> F
F --> G["IPC handles requests"]
G --> H["Firewall policy applied"]
```

**Diagram sources**
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

### Security Context Switching and Privilege Escalation Prevention
- No-new-privs: Enforced via SANDBOX_NO_NEW_PRIVS to prevent gaining additional privileges after launch.
- Environment stripping: Sensitive variables removed before app execution.
- Read-only root: Limits write access to critical system paths.
- Private tmp: Isolates temporary files per app.
- Seccomp default: Restricts syscalls based on SANDBOX_SECCOMP_DEFAULT.

These measures collectively reduce the attack surface and mitigate privilege escalation attempts.

**Section sources**
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)

### Examples of Sandbox Configurations for Different Application Types
- Browser:
  - storage=scoped, camera=ask, mic=ask, location=ask
  - Rationale: Limit filesystem scope and require prompts for sensors/location.
- Camera:
  - storage=rw, camera=allow, mic=allow, location=ask
  - Rationale: Allow direct camera/mic access while prompting for location if needed.
- Vault:
  - storage=scoped, camera=deny, mic=deny, location=deny
  - Rationale: Restrict all sensors and confine storage to app-scoped area.
- System monitor:
  - storage=ro, camera=deny, mic=deny, location=deny
  - Rationale: Read-only storage to prevent tampering with logs.

These examples derive directly from [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16).

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Dependency Analysis
- primed depends on:
  - libprime-config for loading key=value files
  - libprime-apps for per-app data operations
  - libprime-ipc for UNIX socket communication
  - libprime-common for logging and atomic writes
- Configuration dependencies:
  - prime.conf references paths to sandbox and permissions configs
  - sandbox.conf defines runtime enforcement parameters
  - permissions.conf defines per-app capability matrix
  - prime-firewall.conf defines network policy

```mermaid
graph LR
PRIMED["primed.c"] --> CFG["config.c"]
PRIMED --> APPS["apps.c"]
PRIMED --> IPC["ipc.c"]
PRIMED --> COMMON["common.h"]
PRIMED --> PRIMECONF["prime.conf"]
PRIMED --> SANDBOX["sandbox.conf"]
PRIMED --> PERM["permissions.conf"]
PRIMED --> FIREWALL["prime-firewall.conf"]
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [prime.conf:36-40](file://system/etc/prime/prime.conf#L36-L40)
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Performance Considerations
- IPC timeouts prevent long hangs during high load or unresponsive services.
- Line-based framing reduces memory pressure compared to streaming large payloads.
- App data operations use bounded buffers and escape sequences to avoid excessive allocations.
- Firewall modes impact throughput; strict mode may increase latency due to operator prompts.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- App cannot write to expected directory:
  - Verify storage mode in [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16) and ensure SANDBOX_SHARED_DIR is accessible if scoped storage is used.
- Network requests blocked:
  - Check [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38) mode and third-party DNS blocking toggles.
  - Use primed’s firewall-mode command to switch modes temporarily for diagnostics.
- App crashes due to missing environment:
  - Review SANDBOX_STRIP_ENV in [sandbox.conf:13-13](file://system/etc/prime/sandbox.conf#L13-L13); adjust only if necessary.
- Excessive memory usage:
  - Increase SANDBOX_MEMORY_HIGH_MB cautiously; monitor via primed sysinfo.
- Too many child processes:
  - Adjust SANDBOX_PIDS_MAX in [sandbox.conf:12-12](file://system/etc/prime/sandbox.conf#L12-L12) to match app behavior.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [sandbox.conf:1-13](file://system/etc/prime/sandbox.conf#L1-L13)

## Conclusion
The sandboxing mechanism combines declarative policy files with runtime enforcement to isolate applications. Sandbox configuration controls kernel-level protections, resource limits, and environment hygiene. The permission model constrains filesystem and sensor access per app. App data is stored in isolated directories with controlled sharing. Secure IPC ensures safe inter-process communication. Together, these components establish strong security boundaries and prevent privilege escalation.