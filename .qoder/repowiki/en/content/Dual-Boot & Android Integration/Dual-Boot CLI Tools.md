# Dual-Boot CLI Tools

<cite>
**Referenced Files in This Document**
- [prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [setup-dualboot-any-phone.ps1](file://scripts/setup-dualboot-any-phone.ps1)
- [build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [primed.c](file://system/daemons/primed.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
- [prime.conf](file://system/etc/prime/prime.conf)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document explains the dual-boot command-line interface tools and system integration for Prime Harmattan OS. It covers the prime-dualboot workflow, including device detection, installation wizard, next boot target selection, manual boot control, current boot state inspection, and recovery procedures. It also documents how these tools integrate with the primed daemon for persistent state management, environment variable handling, and system service coordination. The guide provides command syntax, parameters, return codes, error handling patterns, scripting automation examples, startup integration, security considerations, permission requirements, and logging capabilities for troubleshooting.

## Project Structure
The dual-boot feature spans early boot code, installer scripts, and runtime daemons:

- Early boot chooser: a small C program that renders a framebuffer menu and reads environment variables to decide which OS to start.
- Installer and setup scripts: PowerShell helpers that push binaries and images to Android devices, install hooks, and set the next boot target.
- Build script: compiles the bootloader components into the initramfs used by the dual-boot image.
- Runtime daemon and client: primed exposes system state over a UNIX socket; prime-ctl is the CLI client used by higher-level tools.

```mermaid
graph TB
A["Android Device"] --> B["Prime Boot Menu<br/>prime-bootmenu.c"]
B --> C{"Selected OS"}
C --> |Prime Harmattan OS| D["Prime OS Init"]
C --> |Android| E["Android /init.android"]
D --> F["primed daemon<br/>primed.c"]
F --> G["prime-ctl client<br/>prime-ctl.c"]
H["Setup Script<br/>setup-dualboot-any-phone.ps1"] --> I["prime-dualboot binary"]
I --> J["boot.cfg / PRIME_NEXT"]
K["Build Script<br/>build-dualboot-image.sh"] --> L["Initramfs with prime-bootmenu"]
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [build-dualboot-image.sh:53-76](file://scripts/build-dualboot-image.sh#L53-L76)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [build-dualboot-image.sh:53-76](file://scripts/build-dualboot-image.sh#L53-L76)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Core Components
- prime-bootmenu: Early boot chooser that reads PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, and PRIME_FAILS from the environment, displays a selectable menu, and returns an exit code indicating the chosen OS or action.
- prime-dualboot (binary referenced by scripts): Provides commands such as detect, install, next, boot, status, and recover. It writes configuration files like boot.cfg and sets PRIME_NEXT for the next boot.
- primed: Platform state daemon exposing JSON commands over a UNIX socket (/run/prime/primed.sock). It persists status.json and primed.pid, and coordinates firewall mode changes.
- prime-ctl: Lightweight CLI client that sends requests to primed and prints JSON responses.

Key responsibilities:
- Detect hardware and device properties during setup.
- Install restart hooks and persist next boot target.
- Provide manual boot control and recovery paths.
- Expose system state and events via primed for tooling and UI.

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Architecture Overview
The dual-boot flow integrates early boot selection, installer scripts, and runtime state management:

```mermaid
sequenceDiagram
participant User as "Operator"
participant Script as "setup-dualboot-any-phone.ps1"
participant Tool as "prime-dualboot"
participant FS as "boot.cfg / PRIME_NEXT"
participant Menu as "prime-bootmenu"
participant OS as "Target OS"
participant Daemon as "primed"
participant Client as "prime-ctl"
User->>Script : Run setup on connected phone
Script->>Tool : Push binary and run "install"
Tool->>FS : Write boot.cfg and set PRIME_NEXT
User->>Tool : Run "next prime|android"
Tool->>FS : Update PRIME_NEXT
Note over Menu : On reboot, prime-bootmenu reads PRIME_NEXT
Menu-->>OS : Exit code selects OS
OS->>Daemon : Start primed
Client->>Daemon : Send JSON request (status/sysinfo/events)
Daemon-->>Client : JSON response
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Detailed Component Analysis

### prime-bootmenu (Early Boot Chooser)
Responsibilities:
- Initialize framebuffer and input devices.
- Read environment variables: PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, PRIME_FAILS.
- Render a menu with options for Prime Harmattan OS, Android, Recovery shell, and Power off.
- Support keyboard and volume key navigation.
- Return an exit code to /init to select the OS or power off.

Environment variables:
- PRIME_NEXT: "prime" or "android" determines default selection.
- PRIME_DEVICE: Display name shown in the menu title.
- PRIME_TIMEOUT: Seconds before auto-boot; defaults to 8 seconds.
- PRIME_FAILS: Count of failed Prime boots; if >= 3, safe mode forces Android.

Return codes:
- 0: Prime Harmattan OS
- 1: Android
- 2: Recovery shell
- 3: Power off

Error handling:
- If framebuffer initialization fails, it falls back to serial console output.
- Input devices are enumerated safely; missing devices do not prevent operation.
- Safe mode logic ensures a fallback to Android after repeated failures.

```mermaid
flowchart TD
Start(["Start prime-bootmenu"]) --> Env["Read PRIME_NEXT, PRIME_DEVICE,<br/>PRIME_TIMEOUT, PRIME_FAILS"]
Env --> Timeout["Compute timeout and safe_mode"]
Timeout --> FB["Initialize framebuffer and inputs"]
FB --> Loop{"Input or countdown?"}
Loop --> |Timeout| Select["Select default based on PRIME_NEXT"]
Loop --> |User Input| Navigate["Navigate menu"]
Navigate --> Loop
Select --> Boot["Exit code indicates choice"]
Boot --> End(["End"])
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

### prime-dualboot CLI Commands
Commands and behavior inferred from scripts and verification checks:
- detect: Identify device model and properties using Android properties (brand, model, release, ABI).
- install: Install restart hook and prepare directories; supports root and Termux paths.
- next: Set next boot target ("prime" or "android") by updating boot.cfg and PRIME_NEXT.
- boot: Manual boot control path invoked by the installer or user to trigger immediate boot sequence.
- status: Inspect current boot state and configuration (e.g., PRIME_NEXT, boot.cfg contents).
- recover: Restore original Android boot behavior and remove Prime hooks.

Usage patterns:
- Root path: Uses su to execute commands with elevated privileges.
- Termux path: Runs without root, relying on proot and Termux:Boot.

Examples:
- Setup and install:
  - scripts/setup-dualboot-any-phone.ps1 calls "install" and "next" automatically.
- Manual next target:
  - prime-dualboot next android
- Recovery:
  - prime-dualboot recover

Security and permissions:
- Root operations require su access; non-root uses Termux environment.
- Writes to /sdcard/PrimeOS and system locations where permitted.

Logging:
- Scripts print progress and errors; primed logs to primed.log when enabled.

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [verify-prime-os.ps1:328-343](file://tests/verify-prime-os.ps1#L328-L343)

### primed Daemon and prime-ctl Client
Responsibilities:
- primed listens on a UNIX socket and handles JSON commands.
- Exposes status, sysinfo, events, notify, firewall-mode, reload, net-check, web history, contacts, messages, mail, weather, voices.
- Persists status.json and primed.pid under the run directory.
- prime-ctl sends requests and prints JSON responses; returns non-zero on errors.

Command protocol:
- Requests are single-line JSON-like strings sent over the socket.
- Responses include ok flag and fields relevant to the command.

Common commands:
- status: Returns service info, hostname, uptime, load, firewall mode, platform config.
- sysinfo: Returns memory, swap, CPU count, network counters.
- events: Returns recent event ring entries.
- notify: Adds an event entry.
- firewall-mode: Sets strict, balanced, audit, or panic mode.
- reload: Reloads platform and firewall configs.

Return codes:
- prime-ctl returns 0 on success, 1 on failure, 2 on usage errors.

Error handling:
- Unknown commands produce an error reply.
- Invalid firewall modes are rejected.
- Socket connection failures are reported with strerror.

```mermaid
classDiagram
class Primed {
+listen(socket_path)
+handle_request(request)
+write_status_file()
+write_pidfile()
+reload_configs()
}
class PrimeCtl {
+main(argc, argv)
+send_request(command)
+print_reply(reply)
}
class Config {
+load(path)
+get(key)
+set(key, value)
+save()
}
Primed --> Config : "loads platform/firewall"
PrimeCtl --> Primed : "UNIX socket IPC"
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [test-system.sh:60-92](file://tests/test-system.sh#L60-L92)

### Build Integration and Initramfs
The build script prepares the dual-boot initramfs:
- Preserves original Android /init as /init.android.
- Compiles prime-bootmenu statically for ARM64.
- Copies busybox-static and links essential applets.
- Includes dualboot/init into the initramfs archive.

This ensures the bootloader runs before Android or Prime OS starts, enabling the interactive chooser and environment-based boot decisions.

**Section sources**
- [build-dualboot-image.sh:53-76](file://scripts/build-dualboot-image.sh#L53-L76)

## Dependency Analysis
Component relationships:
- prime-bootmenu depends on environment variables and Linux framebuffer/input interfaces.
- prime-dualboot interacts with filesystem configuration (boot.cfg) and environment variables (PRIME_NEXT).
- primed provides centralized state and events consumed by prime-ctl and potentially other tools.
- prime-ctl is a thin client that formats requests and parses JSON replies.

External dependencies:
- Android properties (ro.product.*) for device detection.
- Linux kernel interfaces for framebuffer and input events.
- UNIX sockets for IPC between prime-ctl and primed.

Potential circular dependencies:
- None observed; prime-bootmenu is isolated to early boot, while primed operates within the running OS.

```mermaid
graph LR
PM["prime-bootmenu.c"] --> ENV["PRIME_* env vars"]
PD["prime-dualboot"] --> CFG["boot.cfg"]
PD --> ENV
PRIMED["primed.c"] --> IPC["UNIX socket"]
PCTL["prime-ctl.c"] --> IPC
PCTL --> PRIMED
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Performance Considerations
- prime-bootmenu minimizes overhead by using direct framebuffer access and non-blocking input polling.
- primed batches status file writes every few seconds to reduce disk I/O.
- prime-ctl keeps request payloads bounded to avoid excessive memory usage.
- Avoid frequent calls to primed in tight loops; poll at reasonable intervals for UI updates.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- primed socket not created:
  - Ensure primed is running and has permissions to create the socket directory.
  - Check primed.log for errors during startup.
- Unknown command errors:
  - Verify command spelling and supported subcommands via prime-ctl usage.
- Invalid firewall mode:
  - Use one of the allowed modes: strict, balanced, audit, panic.
- Boot loop or safe mode:
  - PRIME_FAILS triggers safe mode; check boot logs and reset PRIME_NEXT to android temporarily.
- Permission denied during install:
  - Use root path (su) or ensure Termux environment is properly configured.

Verification steps:
- Confirm primed socket exists and responds to status.
- Validate status.json and primed.pid are written.
- Test unknown command rejection and invalid mode rejection.

**Section sources**
- [test-system.sh:60-92](file://tests/test-system.sh#L60-L92)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Conclusion
The dual-boot CLI tools provide a robust mechanism for detecting devices, installing hooks, setting next boot targets, controlling boot manually, inspecting state, and recovering to Android. Integration with primed centralizes system state and events, while prime-ctl offers a simple client interface. Security is enforced through permission checks and validated configurations. Logging and verification scripts aid in diagnosing issues and ensuring correct behavior across different environments.

[No sources needed since this section summarizes without analyzing specific files]