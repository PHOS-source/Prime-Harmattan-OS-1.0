# Project Overview

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [system/README.md](file://system/README.md)
- [firewall/README.md](file://firewall/README.md)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
- [system/etc/prime/prime.conf](file://system/etc/prime/prime.conf)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [buildroot/board/prime-os/post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service)
- [system/daemons/primed.c](file://system/daemons/primed.c)
- [ui/qml/apps/TerminalApp.qml](file://ui/qml/apps/TerminalApp.qml)
- [ui/qml/apps/SettingsApp.qml](file://ui/qml/apps/SettingsApp.qml)
- [ui/qml/apps/PrimeAOSApp.qml](file://ui/qml/apps/PrimeAOSApp.qml)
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
Prime Harmattan OS is a privacy-first Linux operating system built around three pillars: the latest mainline Linux kernel, a faithful recreation of the MeeGo Harmattan 1.2 user interface called Prime Shell, and Prime Firewall. The project targets users who want strong local control over their device’s networking, a familiar mobile-style desktop experience, and practical dual-boot support on Android phones.

The core philosophy is to keep network traffic under explicit operator control while preserving a modern, responsive UI. DNS resolution runs through a local Unbound resolver that talks directly to ICANN root servers with DNSSEC. Kernel-level nftables rules block third-party DNS and corporate telemetry unless explicitly allowed. The UI presents a three-pane swipe home screen, edge-swipe multitasking, and a pull-down status bar showing live firewall state.

Key audiences include:
- Privacy-conscious users who want zero third-party DNS and per-packet approval.
- Developers who need a small POSIX C platform layer, a UNIX socket protocol, and predictable build outputs.
- Android phone users who want to run Prime Harmattan OS alongside Android using dual-boot tools.

**Section sources**
- [README.md:1-14](file://README.md#L1-L14)
- [firewall/README.md:1-29](file://firewall/README.md#L1-L29)

## Project Structure
The repository organizes the OS into clear layers:
- `config/` holds global OS configuration and Linux kernel fragments for x86_64 and ARM64 Android builds.
- `buildroot/` contains the Buildroot external tree, GRUB configuration, rootfs overlay, and post-build hooks that install services and enable systemd units.
- `firewall/` provides the Prime Firewall CLI, hardened Unbound configuration, nftables rules, and company blocklists.
- `ui/` implements the MeeGo Harmattan 1.2 Qt6/QML shell, including apps, components, and theme files.
- `system/` contains shared C libraries, the primed daemon, DNS guard, driver utilities, and platform configuration.
- `scripts/` includes kernel fetching, ISO building, QEMU execution, Android setup, and verification scripts.
- `tests/` contains automated checks for the firewall and system layer.
- `android-runtime/` provides Waydroid-related setup, device profiles, and APK conversion helpers.
- `dualboot/` provides the dual-boot chooser and related boot utilities.

```mermaid
graph TB
A["Buildroot<br/>post-build hook"] --> B["Root filesystem"]
B --> C["Prime Shell<br/>prime-shell"]
B --> D["primed daemon"]
B --> E["prime-dnsguard"]
B --> F["Prime Firewall<br/>unbound + nftables"]
C --> D
E --> D
C --> F
D --> G["UNIX socket<br/>/run/prime/primed.sock"]
```

**Diagram sources**
- [buildroot/board/prime-os/post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)
- [system/daemons/primed.c:36-46](file://system/daemons/primed.c#L36-L46)

**Section sources**
- [README.md:17-29](file://README.md#L17-L29)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:7-23](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L7-L23)

## Core Components
Prime Harmattan OS combines a minimal platform layer, a mobile-style shell, and strict network controls:

- **Latest Mainline Linux Kernel**: The build fetches the newest stable kernel and compiles it with hardened networking, DRM/KMS/Wayland graphics, and a minimal telemetry surface. Kernel fragments are provided for both x86_64 and ARM64 Android targets.
- **Prime Shell**: A Qt6/QML Wayland shell inspired by Nokia N9 / MeeGo 1.2 Harmattan. It exposes a three-pane swipe home screen, an applications launcher grid, an open-applications switcher, edge-swipe multitasking, and a pull-down status bar with quick toggles and live firewall status.
- **primed daemon**: The platform daemon owns `/run/prime/primed.sock`, serves system state, recent events, app APIs, and firewall mode changes, and writes `/run/prime/status.json`.
- **prime-dnsguard**: Protects `/etc/resolv.conf` by restoring the local Unbound resolver if another program changes it.
- **Prime Firewall**: Enforces zero third-party DNS, blocks known DoH resolvers, sinkholes big-company domains, drops corporate CIDR ranges, and prompts the Operator for app packets based on mode.
- **System Libraries**: Small POSIX C libraries provide common utilities, config handling, sysinfo, IPC, networking, app data, TTS, and filesystem state.

Practical examples from the repository include:
- Building the ISO with `make build` or `bash scripts/build-os.sh`.
- Running in QEMU with `make run` or `scripts/run-qemu.ps1`.
- Building Android images with `make build-android` and deploying via `prime-dualboot`.

**Section sources**
- [README.md:1-14](file://README.md#L1-L14)
- [README.md:33-72](file://README.md#L33-L72)
- [system/README.md:1-23](file://system/README.md#L1-L23)
- [system/README.md:25-33](file://system/README.md#L25-L33)
- [system/README.md:132-137](file://system/README.md#L132-L137)
- [firewall/README.md:1-29](file://firewall/README.md#L1-L29)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:43-81](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L43-L81)

## Architecture Overview
The system is layered so that every network request passes through Prime Firewall, while the UI reads platform state from primed.

```mermaid
graph TB
subgraph "User Interface"
UI["Prime Shell<br/>Qt6/QML Wayland"]
APPS["Built-in Apps<br/>Web, Mail, Weather, Terminal"]
end
subgraph "Platform Layer"
PRIMED["primed daemon<br/>/run/prime/primed.sock"]
DNSGUARD["prime-dnsguard"]
LIBS["libprime-*<br/>common, config, sysinfo, ipc, net, apps, tts, fs"]
end
subgraph "Networking"
UNBOUND["Unbound<br/>local recursive resolver"]
NFTABLES["nftables<br/>kernel packet filter"]
RESOLV["/etc/resolv.conf<br/>127.0.0.1"]
end
subgraph "Kernel"
KERNEL["Mainline Linux<br/>DRM/KMS/Wayland<br/>nftables"]
end
UI --> PRIMED
APPS --> PRIMED
PRIMED --> LIBS
DNSGUARD --> RESOLV
APPS --> NFTABLES
APPS --> UNBOUND
UNBOUND --> NFTABLES
NFTABLES --> KERNEL
```

**Diagram sources**
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)
- [system/daemons/primed.c:36-46](file://system/daemons/primed.c#L36-L46)
- [system/README.md:25-33](file://system/README.md#L25-L33)
- [firewall/README.md:5-29](file://firewall/README.md#L5-L29)

Security model highlights:
- Local Unbound resolver points `/etc/resolv.conf` to loopback and resolves through ICANN roots with DNSSEC.
- nftables blocks outbound UDP/TCP port 53, port 853, and known DoH IPs except for the unbound process.
- Company blocklists sinkhole domains and drop corporate CIDR ranges at the kernel output hook.
- The Operator prompt can allow or block each app packet and third-party DNS request depending on firewall mode.

System boundaries:
- The shell and apps communicate with primed over a UNIX socket.
- primed owns platform state, recent events, and firewall mode changes.
- prime-dnsguard enforces the local resolver policy.
- Prime Firewall sits between apps and the kernel network stack.

**Section sources**
- [firewall/README.md:5-29](file://firewall/README.md#L5-L29)
- [system/README.md:132-137](file://system/README.md#L132-L137)
- [system/etc/prime/prime.conf:49-52](file://system/etc/prime/prime.conf#L49-L52)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Detailed Component Analysis

### primed Daemon
The primed daemon is the central platform service. It listens on `/run/prime/primed.sock`, answers one request per connection, and returns JSON responses. It also writes `/run/prime/status.json` periodically and manages a small event ring used by the UI Events pane.

Key responsibilities:
- Serve `status`, `sysinfo`, `events`, `notify`, and `firewall-mode` commands.
- Reload `/etc/prime/prime.conf` and the firewall configuration on SIGHUP.
- Persist PID and status files under `/run/prime`.
- Expose app APIs such as `net-check`, `net-get`, contacts, mail, messages, weather, and voices.

```mermaid
sequenceDiagram
participant App as "Prime Shell or App"
participant Primed as "primed daemon"
participant Config as "prime.conf / firewall.conf"
participant Firewall as "prime-firewall"
App->>Primed : "status"
Primed->>Config : "read platform config"
Primed-->>App : "JSON status"
App->>Primed : "firewall-mode balanced"
Primed->>Firewall : "set mode"
Primed->>Config : "save PRIME_FW_MODE"
Primed-->>App : "acknowledgement"
App->>Primed : "notify Hello"
Primed->>Primed : "push_event()"
Primed-->>App : "ok"
```

**Diagram sources**
- [system/daemons/primed.c:36-46](file://system/daemons/primed.c#L36-L46)
- [system/daemons/primed.c:370-402](file://system/daemons/primed.c#L370-L402)
- [system/daemons/primed.c:558-580](file://system/daemons/primed.c#L558-L580)
- [system/README.md:34-46](file://system/README.md#L34-L46)

**Section sources**
- [system/README.md:25-46](file://system/README.md#L25-L46)
- [system/README.md:123-130](file://system/README.md#L123-L130)
- [system/daemons/primed.c:36-46](file://system/daemons/primed.c#L36-L46)
- [system/daemons/primed.c:370-402](file://system/daemons/primed.c#L370-L402)
- [system/daemons/primed.c:558-580](file://system/daemons/primed.c#L558-L580)

### Prime Shell and UI
Prime Shell is the MeeGo Harmattan 1.2-inspired Qt6/QML Wayland shell. It provides:
- Three-pane swipe home screen: Events feed, Applications Launcher, and Open Applications switcher.
- Edge-swipe multitasking to minimize or dismiss cards.
- Pull-down status bar with quick toggles and live Prime Firewall status.
- Built-in apps such as Web, Mail, Weather, Terminal, Settings, and Android APK wrappers.

The terminal app demonstrates real command interaction, including access to `/usr/bin/prime-shell`, `prime-ctl`, and `prime-firewall`. Settings display hardware requirements and OS details, including encryption and background app behavior.

```mermaid
flowchart TD
Start(["Boot"]) --> Shell["Start Prime Shell"]
Shell --> Home["Three-pane Swipe Home"]
Home --> Events["Events Pane"]
Home --> Apps["Applications Launcher"]
Home --> Switcher["Open Applications Switcher"]
Shell --> Status["Pull-down Status Bar"]
Status --> Firewall["Live Firewall Pill"]
Apps --> AppRun["Launch App"]
AppRun --> NetCheck["Use libprime-net"]
NetCheck --> Primed["primed daemon"]
Primed --> FirewallCtrl["Change firewall mode"]
```

**Diagram sources**
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)
- [ui/qml/apps/TerminalApp.qml:12-31](file://ui/qml/apps/TerminalApp.qml#L12-L31)
- [ui/qml/apps/SettingsApp.qml:1112-1140](file://ui/qml/apps/SettingsApp.qml#L1112-L1140)
- [ui/qml/apps/PrimeAOSApp.qml:8-28](file://ui/qml/apps/PrimeAOSApp.qml#L8-L28)

**Section sources**
- [README.md:5-14](file://README.md#L5-L14)
- [ui/qml/apps/TerminalApp.qml:12-31](file://ui/qml/apps/TerminalApp.qml#L12-L31)
- [ui/qml/apps/SettingsApp.qml:1112-1140](file://ui/qml/apps/SettingsApp.qml#L1112-L1140)
- [ui/qml/apps/PrimeAOSApp.qml:8-28](file://ui/qml/apps/PrimeAOSApp.qml#L8-L28)

### Prime Firewall
Prime Firewall operates at both the DNS layer and the kernel packet layer:
- Zero third-party DNS: `/etc/resolv.conf` points to `127.0.0.1`; Unbound queries ICANN roots with DNSSEC.
- Anti-DNS-leak enforcement: nftables blocks UDP/TCP port 53, port 853, and known DoH IPs except for the unbound process.
- Big-company and tracker blocking: domains are sinkholed in Unbound; CIDR/ASN ranges are dropped in nftables.
- Operator prompt: modes include strict, balanced, audit, and panic. In strict mode, every app packet and third-party DNS request is shown to the Operator.

```mermaid
flowchart TD
App["App Network Request"] --> CheckDNS{"Is DNS request?"}
CheckDNS --> |Yes| Unbound["Local Unbound Resolver"]
Unbound --> BlockList{"Domain in company list?"}
BlockList --> |Yes| NXDOMAIN["always_nxdomain"]
BlockList --> |No| Resolve["Resolve via ICANN roots"]
CheckDNS --> |No| Packet["Kernel Packet"]
Packet --> NFCheck{"Port 53 / 853 / DoH?"}
NFCheck --> |Blocked| Drop["Drop by nftables"]
NFCheck --> |Allowed| Mode{"Firewall Mode"}
Mode --> Strict["Strict: Ask Operator"]
Mode --> Balanced["Balanced: Open apps allowed"]
Mode --> Audit["Audit: Log open apps"]
Mode --> Panic["Panic: Block all"]
```

**Diagram sources**
- [firewall/README.md:5-29](file://firewall/README.md#L5-L29)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### System Libraries and Services
The system layer provides small, dependency-light C libraries and services:
- `libprime-common`: logging, directory creation, atomic writes, JSON escaping, time formatting.
- `libprime-config`: load and rewrite `KEY=value` configuration files.
- `libprime-sysinfo`: load average, uptime, memory, swap, CPU count, network counters, battery.
- `libprime-ipc`: UNIX socket server and client with one-line request and one-line JSON response.
- `libprime-net`: URL parsing, online check, HTTP GET, HTTPS GET via curl.
- `libprime-apps`: app data APIs for Web, Mail, Contacts, Messaging, Weather.
- `libprime-tts`: offline voice registry for Piper and sherpa-onnx voices.
- `libprime-fs`: file and directory state, free space, mounted filesystems.

Services include primed, prime-dnsguard, prime-drivers, and prime-ctl. The daemon writes `/run/prime/status.json` and `/run/prime/primed.pid`, and supports reloading configuration.

**Section sources**
- [system/README.md:1-23](file://system/README.md#L1-L23)
- [system/README.md:25-33](file://system/README.md#L25-L33)
- [system/README.md:113-124](file://system/README.md#L113-L124)
- [system/README.md:139-152](file://system/README.md#L139-L152)

### Buildroot Post-Build Hook
The post-build hook installs Prime Firewall, Prime Shell, Android runtime tools, dual-boot utilities, permissions, sandboxing, encryption, and hardening configurations. It also enables systemd units for the firewall and Prime Shell, and locks `/etc/resolv.conf` against DHCP overwrite.

```mermaid
flowchart TD
Start(["Buildroot post-build"]) --> InstallFW["Install Prime Firewall<br/>unbound + nftables + lists"]
InstallFW --> InstallShell["Install Prime Shell<br/>prime-shell + QML assets"]
InstallShell --> InstallRuntime["Install Android Runtime Tools"]
InstallRuntime --> EnableUnits["Enable systemd units<br/>prime-firewall + prime-ui"]
EnableUnits --> Harden["Install hardening configs"]
Harden --> LockResolv["Lock resolv.conf"]
LockResolv --> End(["Target rootfs ready"])
```

**Diagram sources**
- [buildroot/board/prime-os/post-build.sh:9-27](file://buildroot/board/prime-os/post-build.sh#L9-L27)
- [buildroot/board/prime-os/post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)
- [buildroot/board/prime-os/post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)
- [buildroot/board/prime-os/post-build.sh:90-92](file://buildroot/board/prime-os/post-build.sh#L90-L92)

**Section sources**
- [buildroot/board/prime-os/post-build.sh:9-27](file://buildroot/board/prime-os/post-build.sh#L9-L27)
- [buildroot/board/prime-os/post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)
- [buildroot/board/prime-os/post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)
- [buildroot/board/prime-os/post-build.sh:90-92](file://buildroot/board/prime-os/post-build.sh#L90-L92)

## Dependency Analysis
The primary dependencies flow from the UI to primed, from apps to the firewall, and from the firewall to the kernel.

```mermaid
graph LR
Shell["Prime Shell"] --> Primed["primed"]
Apps["Built-in Apps"] --> Primed
Apps --> Firewall["Prime Firewall"]
Primed --> Libs["libprime-*"]
Firewall --> Unbound["Unbound"]
Firewall --> Nftables["nftables"]
Nftables --> Kernel["Linux Kernel"]
Dnsguard["prime-dnsguard"] --> Resolv["resolv.conf"]
Resolv --> Unbound
```

**Diagram sources**
- [system/README.md:25-33](file://system/README.md#L25-L33)
- [firewall/README.md:5-29](file://firewall/README.md#L5-L29)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)

**Section sources**
- [system/README.md:25-33](file://system/README.md#L25-L33)
- [firewall/README.md:5-29](file://firewall/README.md#L5-L29)

## Performance Considerations
- Use the latest mainline kernel with PREEMPT, BBR, and zRAM tuning for responsiveness and memory efficiency.
- Keep firewall mode appropriate for workload: strict for maximum control, balanced for daily use, audit for visibility, panic for isolation.
- Avoid unnecessary app network requests; closed apps should not poll networks when not needed.
- Prefer offline voices and models where possible to reduce CPU and network overhead.
- Monitor `/run/prime/status.json` and primed logs for performance bottlenecks.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- If primed does not create its socket, inspect `primed.log` and ensure the service unit is enabled.
- If DNS leaks occur, verify `/etc/resolv.conf` is locked and prime-dnsguard is active.
- If firewall mode changes fail, confirm `prime-firewall` is installed and the configuration file exists.
- For Android dual-boot failures, check stock image backups, bootloader unlock steps, and `prime-dualboot status`.
- For preview or QML issues, serve the project root and ensure required browser features are enabled.

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)
- [system/README.md:132-137](file://system/README.md#L132-L137)
- [tests/test-system.sh:60-92](file://tests/test-system.sh#L60-L92)

## Conclusion
Prime Harmattan OS delivers a privacy-focused Linux experience by combining a modern mainline kernel, a faithful MeeGo Harmattan 1.2 UI, and strict network controls. The primed daemon centralizes platform state, Prime Shell provides a familiar mobile-style interface, and Prime Firewall ensures that DNS and packet traffic remain under explicit operator control. With clear build, run, and dual-boot workflows, the project serves privacy-conscious users, developers, and Android phone users seeking a secure alternative alongside their existing device.

[No sources needed since this section summarizes without analyzing specific files]