# Getting Started Guide

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [Makefile](file://Makefile)
- [scripts/setup-wsl-and-qemu.ps1](file://scripts/setup-wsl-and-qemu.ps1)
- [scripts/run-qemu.ps1](file://scripts/run-qemu.ps1)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
- [preview/index.html](file://preview/index.html)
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
Prime Harmattan OS is a privacy-first Linux operating system that combines a hardened mainline Linux kernel, a MeeGo Harmattan 1.2-style Qt/QML shell, and a kernel-level firewall with DNS protection. This guide helps you set up the development environment on Windows using WSL2 and QEMU, build the x86_64 desktop ISO, boot it in QEMU, preview the interactive HTML5 UI, and run the automated verification suite.

The repository provides:
- A Windows PowerShell helper to install WSL2 (Ubuntu) and QEMU.
- A Linux-side Makefile to fetch the latest kernel, build the rootfs, and produce a bootable ISO.
- A Windows script to launch the built ISO in QEMU.
- An interactive HTML5 preview of the Harmattan UI and Prime Firewall simulator.
- A comprehensive PowerShell verification suite that checks source files, configuration, firewall rules, UI wiring, voice assets, and more.

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)

## Project Structure
At a high level, the project separates concerns into clear directories:
- `config/` holds global OS configuration and Linux kernel fragments for x86_64 and ARM64 Android targets.
- `buildroot/` contains the Buildroot external tree, GRUB configuration, post-build hooks, and rootfs overlays.
- `firewall/` includes the Prime Firewall CLI, Unbound configuration, nftables rules, and per-company blocklists.
- `ui/` implements the Harmattan 1.2 Qt/QML shell and apps.
- `system/` provides shared libraries, daemons, and service units.
- `scripts/` contains build, flash, dual-boot, and Windows helpers.
- `tests/` includes automated verification scripts.
- `preview/` provides an interactive HTML5 preview of the UI and firewall simulator.

```mermaid
graph TB
A["Windows Host"] --> B["WSL2 Ubuntu"]
B --> C["Kernel + Rootfs Builder"]
C --> D["out/prime-os.iso"]
A --> E["QEMU"]
D --> E
E --> F["Prime Harmattan OS"]
A --> G["HTML5 Preview"]
G --> H["preview/index.html"]
A --> I["Verification Suite"]
I --> J["tests/verify-prime-os.ps1"]
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [preview/index.html:1-800](file://preview/index.html#L1-L800)

**Section sources**
- [README.md:17-29](file://README.md#L17-L29)

## Core Components
- Windows setup helper installs WSL2 (Ubuntu) and QEMU, then prints next steps for installing Linux build dependencies and building the ISO.
- The Linux Makefile orchestrates fetching the latest kernel, compiling firewall lists, building the x86_64 ISO, running tests, and launching QEMU.
- The Windows QEMU launcher detects QEMU, validates the ISO path, and starts a virtual machine with 2 GB RAM, 2 CPUs, virtio VGA, and user-mode networking.
- The HTML5 preview renders the Harmattan UI, status bar, three-pane swipe navigation, live app switcher, terminal, browser, and firewall simulator.
- The verification suite asserts presence and correctness of core files, OS identity, kernel fragments, DNS lock-down, Unbound configuration, nftables rules, company blocklists, QML structure, preview completeness, system services, voices, error checks, and many UI integrations.

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [preview/index.html:1-800](file://preview/index.html#L1-L800)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Architecture Overview
The end-to-end flow from Windows host to a running VM looks like this:

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Win as "Windows PowerShell"
participant WSL as "WSL2 Ubuntu"
participant MK as "Makefile"
participant ISO as "out/prime-os.iso"
participant QEMU as "QEMU"
participant OS as "Prime Harmattan OS"
Dev->>Win : Run setup-wsl-and-qemu.ps1
Win->>WSL : Install Ubuntu via WSL2
Win->>Win : Install QEMU via winget
Win-->>Dev : Print next steps
Dev->>WSL : Install build prerequisites
Dev->>MK : make build
MK->>WSL : Fetch kernel and compile rootfs
MK-->>ISO : Produce prime-os.iso
Dev->>Win : Run run-qemu.ps1 or make run
Win->>QEMU : Start VM with ISO
QEMU->>OS : Boot Prime Harmattan OS
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [Makefile:25-53](file://Makefile#L25-L53)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

## Detailed Component Analysis

### Prerequisites and Environment Setup
- Use an elevated PowerShell prompt to run the Windows helper. It installs WSL2 with Ubuntu and QEMU, then instructs you to install Linux build tools inside WSL2 and build the ISO.
- After rebooting if prompted, open Ubuntu in WSL2, install required packages, navigate to the project directory, and run the build target.

Key actions:
- Install WSL2 and QEMU from Windows PowerShell.
- Install Linux build dependencies inside WSL2 Ubuntu.
- Build the ISO with the provided Makefile target.

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [README.md:43-56](file://README.md#L43-L56)

### Building the Kernel and Bootable ISO
The Makefile defines the primary build workflow:
- `make fetch-kernel` resolves and downloads the latest stable Linux kernel.
- `make build-lists` compiles Prime Firewall domain and CIDR blocklists.
- `make build` builds the x86_64 kernel, rootfs, and bootable ISO.
- `make clean` removes artifacts under `out/`.

```mermaid
flowchart TD
Start(["Start"]) --> Fetch["Fetch latest kernel"]
Fetch --> Lists["Compile firewall lists"]
Lists --> Build["Build x86_64 kernel and rootfs"]
Build --> ISO["Generate out/prime-os.iso"]
ISO --> End(["Ready to run"])
```

**Diagram sources**
- [Makefile:25-44](file://Makefile#L25-L44)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)

### Booting in QEMU
Two options are available:
- From Windows PowerShell: run the QEMU launcher script. It locates QEMU, verifies the ISO exists, and starts the VM with appropriate parameters.
- From WSL2/Linux: use the Makefile’s `run` target, which invokes the Linux QEMU runner with the generated ISO path.

```mermaid
flowchart TD
Start(["Launch QEMU"]) --> Detect["Detect qemu-system-x86_64"]
Detect --> Found{"QEMU found?"}
Found -- No --> ErrorQEMU["Error: QEMU not found"]
Found -- Yes --> CheckISO{"ISO exists?"}
CheckISO -- No --> ErrorISO["Error: ISO not found"]
CheckISO -- Yes --> Run["Start VM with 2GB RAM, 2 CPUs, virtio VGA, user networking"]
Run --> Boot["Boot Prime Harmattan OS"]
```

**Diagram sources**
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [Makefile:52-53](file://Makefile#L52-L53)

**Section sources**
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [Makefile:52-53](file://Makefile#L52-L53)

### Testing the Interactive HTML5 Preview
Open `preview/index.html` in any modern browser to test:
- The MeeGo Harmattan 1.2 UI with three-pane swipe navigation.
- Live app switcher, terminal, browser, settings, and status bar.
- Prime Firewall simulator with allow/block prompts and company toggles.
- Assistant interactions, keyboard behavior, boot/shutdown animations, and other UI features validated by the verification suite.

This preview is useful for rapid iteration before building the full OS image.

**Section sources**
- [README.md:33-41](file://README.md#L33-L41)
- [preview/index.html:1-800](file://preview/index.html#L1-L800)

### Running the Verification Suite
Run the automated verification suite from PowerShell to validate the repository state:
- Checks existence of core files across config, buildroot, firewall, UI, system, scripts, and tests.
- Validates OS identity, kernel fragments, DNS lock-down, Unbound configuration, nftables rules, and company blocklists.
- Verifies QML structure, preview completeness, system services, voice assets, error checks, and numerous UI integrations.

Command:
- `powershell -ExecutionPolicy Bypass -File .\tests\verify-prime-os.ps1`

The suite reports pass/fail counts and exits non-zero when failures occur.

**Section sources**
- [README.md:38-41](file://README.md#L38-L41)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Dependency Analysis
The build and runtime depend on:
- Windows PowerShell for helper scripts.
- WSL2 Ubuntu for Linux toolchain and buildroot/kernel compilation.
- QEMU for virtualization during testing and development.
- Buildroot for assembling the rootfs and integrating system components.
- Firewall configs and lists for DNSSEC-resolved local resolver and network policy enforcement.
- UI assets and QML for the Harmattan shell and apps.
- System libraries and daemons packaged into the OS image.

```mermaid
graph TB
WinPS["Windows PowerShell"] --> WSL2["WSL2 Ubuntu"]
WSL2 --> Buildroot["Buildroot Tree"]
Buildroot --> Kernel["Linux Kernel"]
Buildroot --> RootFS["Root Filesystem"]
RootFS --> ISO["prime-os.iso"]
WinPS --> QEMU["QEMU"]
ISO --> QEMU
QEMU --> OS["Prime Harmattan OS"]
WinPS --> Preview["HTML5 Preview"]
WinPS --> Verify["Verification Suite"]
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)
- [preview/index.html:1-800](file://preview/index.html#L1-L800)

**Section sources**
- [README.md:17-29](file://README.md#L17-L29)
- [Makefile:1-57](file://Makefile#L1-L57)

## Performance Considerations
- Allocate sufficient resources for QEMU: the launcher uses 2 GB RAM and 2 CPUs, suitable for quick iterations but may be slow for heavy workloads.
- Prefer SSD-backed storage for WSL2 and the project directory to reduce build times.
- Keep the kernel and rootfs caches intact between builds; only rebuild when necessary.
- Use the HTML5 preview for fast UI feedback without full ISO builds.
- On ARM64 Android targets, expect longer cross-compilation times and additional toolchain requirements.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- QEMU not found: Ensure the Windows helper ran successfully and QEMU is installed. The launcher will exit with an error if QEMU is missing.
- ISO not found: Build the ISO inside WSL2 first using the Makefile target before launching QEMU.
- Missing Linux build dependencies: Install the required packages inside WSL2 Ubuntu as instructed by the setup helper.
- Permission errors: Run the Windows helper from an elevated PowerShell prompt.
- Verification failures: Review the specific assertion output and ensure referenced files exist and contain expected content.

Validation checklist:
- Confirm WSL2 Ubuntu is installed and accessible.
- Confirm QEMU is installed and discoverable by the launcher.
- Confirm `out/prime-os.iso` exists after building.
- Open `preview/index.html` and verify UI elements render.
- Run the verification suite and confirm all checks pass.

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Conclusion
You now have the essential steps to set up Prime Harmattan OS on Windows with WSL2 and QEMU, build the x86_64 desktop ISO, boot it in a virtual machine, preview the interactive UI, and validate the repository with the automated suite. For advanced targets such as ARM64 Android phones, consult the Android-specific documentation and scripts included in the repository.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Quick Validation Steps
- Run the Windows setup helper to install WSL2 and QEMU.
- Inside WSL2 Ubuntu, install build prerequisites and run the build target.
- Launch the ISO in QEMU from Windows or via the Makefile target.
- Open the HTML5 preview in a browser to interact with the UI.
- Execute the verification suite to confirm everything is wired correctly.

**Section sources**
- [README.md:33-56](file://README.md#L33-L56)
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)