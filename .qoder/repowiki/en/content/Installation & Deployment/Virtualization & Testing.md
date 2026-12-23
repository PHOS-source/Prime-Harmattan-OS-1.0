# Virtualization & Testing

<cite>
**Referenced Files in This Document**
- [scripts/run-qemu.sh](file://scripts/run-qemu.sh)
- [scripts/run-qemu.ps1](file://scripts/run-qemu.ps1)
- [scripts/setup-wsl-and-qemu.ps1](file://scripts/setup-wsl-and-qemu.ps1)
- [preview/devserver.js](file://preview/devserver.js)
- [README.md](file://README.md)
- [buildroot/board/prime-os/grub.cfg](file://buildroot/board/prime-os/grub.cfg)
- [buildroot/board/prime-os/post-image.sh](file://buildroot/board/prime-os/post-image.sh)
- [tests/test-system.sh](file://tests/test-system.sh)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document explains how to virtualize and test Prime Harmattan OS using QEMU on Linux and Windows, and how to use the HTML5 preview simulator for UI development and testing. It covers VM provisioning, memory and CPU configuration, storage setup, debugging techniques, log analysis, performance monitoring, snapshot management, templates, automated testing workflows, cross-platform setup, and continuous integration guidance.

## Project Structure
The repository provides:
- Cross-platform scripts to set up WSL2/QEMU and run the built ISO in a VM.
- A buildroot post-image hook that copies the generated ISO into the output directory.
- A GRUB configuration with both normal and verbose console boot entries.
- A lightweight HTML5 preview server for UI simulation.
- Automated tests for system services and verification checks for the preview and QML components.

```mermaid
graph TB
A["Developer"] --> B["WSL2 / Linux Host"]
B --> C["QEMU (qemu-system-x86_64)"]
C --> D["Prime OS ISO<br/>out/prime-os.iso"]
D --> E["GRUB Boot Menu"]
E --> F["Linux Kernel + Rootfs"]
A --> G["Preview Dev Server<br/>Bun serve :49345"]
G --> H["Browser UI Simulator"]
```

**Diagram sources**
- [scripts/run-qemu.sh:11-19](file://scripts/run-qemu.sh#L11-L19)
- [scripts/run-qemu.ps1:19-19](file://scripts/run-qemu.ps1#L19-L19)
- [buildroot/board/prime-os/grub.cfg:4-12](file://buildroot/board/prime-os/grub.cfg#L4-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)

**Section sources**
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)
- [README.md:33-56](file://README.md#L33-L56)

## Core Components
- QEMU launchers:
  - Linux/WSL2 launcher: validates the ISO path and starts qemu-system-x86_64 with 2048 MB RAM, 2 CPUs, CD-ROM boot, virtio VGA, GTK display with OpenGL, user-mode networking, and virtio-net PCI device.
  - Windows launcher: locates QEMU executable, verifies the ISO path, and runs the same QEMU flags.
- Build artifact handling:
  - Post-image hook copies rootfs.iso9660 to out/prime-os.iso after build.
- Boot menu:
  - GRUB defines default and verbose console entries for kernel and initrd.
- Preview server:
  - Bun-based static file server serving index.html at port 49345.

**Section sources**
- [scripts/run-qemu.sh:5-19](file://scripts/run-qemu.sh#L5-L19)
- [scripts/run-qemu.ps1:6-19](file://scripts/run-qemu.ps1#L6-L19)
- [buildroot/board/prime-os/post-image.sh:10-15](file://buildroot/board/prime-os/post-image.sh#L10-L15)
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)

## Architecture Overview
The end-to-end flow includes building the ISO, launching QEMU, booting via GRUB, and optionally running the HTML5 preview server for UI testing.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Win as "Windows PowerShell"
participant WSL as "WSL2 Ubuntu"
participant QEMU as "QEMU"
participant ISO as "ISO Image"
participant GRUB as "GRUB"
participant OS as "Prime OS"
participant Preview as "Preview Server"
participant Browser as "Browser"
Dev->>Win : Run setup script
Win->>WSL : Install WSL2 + QEMU
Dev->>WSL : make build
WSL-->>Dev : out/prime-os.iso
Dev->>Win : Run QEMU launcher
Win->>QEMU : Start with ISO, 2048MB RAM, 2 vCPUs
QEMU->>ISO : Mount CD-ROM
ISO->>GRUB : Boot entry selected
GRUB->>OS : Load kernel + initrd
Dev->>Preview : Start devserver.js
Preview->>Browser : Serve UI simulator
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)

## Detailed Component Analysis

### QEMU Launchers: Linux and Windows
Both launchers enforce preconditions and pass consistent hardware parameters to QEMU. The Linux script uses an exec call to replace the shell process with QEMU, while the Windows script resolves the QEMU binary path and invokes it directly.

Key behaviors:
- Validate ISO existence before starting QEMU.
- Allocate 2048 MB memory and 2 SMP CPUs.
- Use CD-ROM boot with virtio VGA and GTK display with OpenGL enabled.
- Provide user-mode networking with virtio-net PCI device.

```mermaid
flowchart TD
Start(["Start QEMU Launcher"]) --> CheckISO{"ISO exists?"}
CheckISO --> |No| ExitErr["Exit with error message"]
CheckISO --> |Yes| ResolveQEMU["Resolve QEMU binary"]
ResolveQEMU --> BuildArgs["Build QEMU args:<br/>-m 2048 -smp 2 -cdrom ISO -boot d<br/>-vga virtio -display gtk,gl=on<br/>-netdev user,id=net0 -device virtio-net-pci,netdev=net0"]
BuildArgs --> Launch["Launch qemu-system-x86_64"]
Launch --> End(["VM Running"])
```

**Diagram sources**
- [scripts/run-qemu.sh:5-19](file://scripts/run-qemu.sh#L5-L19)
- [scripts/run-qemu.ps1:6-19](file://scripts/run-qemu.ps1#L6-L19)

**Section sources**
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

### Buildroot Post-Image Hook and ISO Output
After the build completes, the post-image hook ensures the final ISO is copied to the output directory for easy access by the QEMU launchers.

```mermaid
flowchart TD
Build(["Buildroot image generation"]) --> Hook["post-image.sh invoked"]
Hook --> Copy["Copy rootfs.iso9660 to out/prime-os.iso"]
Copy --> Ready["ISO ready for QEMU"]
```

**Diagram sources**
- [buildroot/board/prime-os/post-image.sh:10-15](file://buildroot/board/prime-os/post-image.sh#L10-L15)

**Section sources**
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)

### GRUB Boot Configuration
GRUB exposes two entries:
- Default entry boots quietly with a ramdisk root.
- Verbose debug entry enables console output on tty0 and ttyS0 for deeper diagnostics.

```mermaid
flowchart TD
GRUBStart(["GRUB Menu"]) --> Choice{"Select Entry"}
Choice --> |Default| QuietBoot["Quiet boot<br/>linux bzImage root=/dev/ram0 rw quiet"]
Choice --> |Verbose| DebugBoot["Debug boot<br/>console=tty0 console=ttyS0,115200"]
QuietBoot --> Initrd["initrd rootfs.cpio.gz"]
DebugBoot --> Initrd
Initrd --> KernelRun["Kernel executes"]
```

**Diagram sources**
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)

**Section sources**
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)

### Preview HTML5 Simulator and Development Server
The preview server serves the HTML5 UI simulator from the preview directory. It listens on port 49345 and maps the root path to index.html.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Server as "Bun Dev Server"
participant Browser as "Browser"
Dev->>Server : Start devserver.js
Server-->>Dev : Listening on http : //127.0.0.1 : 49345
Browser->>Server : GET /index.html
Server-->>Browser : Serve index.html and assets
```

**Diagram sources**
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)

**Section sources**
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)
- [README.md:33-41](file://README.md#L33-L41)

### Automated System Tests
The system test builds the libraries and services, starts primed on a temporary socket, and validates protocol responses, status files, events, DNS guard behavior, and cleanup.

```mermaid
flowchart TD
TestStart(["Start test-system.sh"]) --> Build["Build system layer"]
Build --> StartDaemon["Start primed with config and fw.conf"]
StartDaemon --> WaitSock["Wait for socket creation"]
WaitSock --> ProtocolChecks["Check status, sysinfo, notify, events"]
ProtocolChecks --> DNSGuard["Test prime-dnsguard behavior"]
DNSGuard --> Shutdown["Stop daemon and verify cleanup"]
Shutdown --> Report["Report PASS/FAIL counts"]
```

**Diagram sources**
- [tests/test-system.sh:44-119](file://tests/test-system.sh#L44-L119)

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)

### Verification Suite for Preview and QML
The PowerShell verification script asserts presence of key UI features and API integrations across the preview HTML and QML components.

```mermaid
flowchart TD
VerifyStart(["Start verify-prime-os.ps1"]) --> ReadFiles["Read preview/index.html and QML files"]
ReadFiles --> AssertAPI["Assert PrimeAPI methods and state"]
AssertAPI --> AssertUI["Assert browser, terminal, and firewall UI elements"]
AssertUI --> Result["Output verification results"]
```

**Diagram sources**
- [tests/verify-prime-os.ps1:413-570](file://tests/verify-prime-os.ps1#L413-L570)

**Section sources**
- [tests/verify-prime-os.ps1:413-570](file://tests/verify-prime-os.ps1#L413-L570)

## Dependency Analysis
The following diagram shows how the scripts, build artifacts, and runtime components depend on each other during virtualization and testing.

```mermaid
graph LR
Setup["setup-wsl-and-qemu.ps1"] --> QEMUBin["qemu-system-x86_64"]
Build["make build"] --> ISO["out/prime-os.iso"]
PostImage["post-image.sh"] --> ISO
RunLinux["run-qemu.sh"] --> QEMUBin
RunWin["run-qemu.ps1"] --> QEMUBin
QEMUBin --> GRUB["grub.cfg"]
GRUB --> Kernel["Linux Kernel + Rootfs"]
Preview["devserver.js"] --> Browser["Browser UI Simulator"]
Tests["test-system.sh"] --> Primed["primed service"]
Verify["verify-prime-os.ps1"] --> PreviewHTML["preview/index.html"]
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [scripts/run-qemu.sh:11-19](file://scripts/run-qemu.sh#L11-L19)
- [scripts/run-qemu.ps1:19-19](file://scripts/run-qemu.ps1#L19-L19)
- [buildroot/board/prime-os/post-image.sh:10-15](file://buildroot/board/prime-os/post-image.sh#L10-L15)
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)
- [tests/test-system.sh:44-119](file://tests/test-system.sh#L44-L119)
- [tests/verify-prime-os.ps1:413-570](file://tests/verify-prime-os.ps1#L413-L570)

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-12](file://buildroot/board/prime-os/grub.cfg#L1-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/verify-prime-os.ps1:413-570](file://tests/verify-prime-os.ps1#L413-L570)

## Performance Considerations
- Memory and CPU:
  - Default allocation is 2048 MB RAM and 2 SMP CPUs. Increase these values if your host has sufficient resources to improve responsiveness during heavy operations such as package installation or UI rendering.
- Display acceleration:
  - The GTK display option enables OpenGL; ensure your host supports hardware-accelerated graphics for smoother UI interactions.
- Storage:
  - The ISO is mounted as a CD-ROM. For repeated testing, consider creating a persistent disk image and attaching it to avoid re-mounting overhead.
- Networking:
  - User-mode networking is used by default. For advanced scenarios, you can switch to bridged networking to simulate LAN conditions.
- Logging and verbosity:
  - Use the verbose GRUB entry to capture early boot logs on the serial console for diagnosing kernel or init issues.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- QEMU not found:
  - On Windows, ensure QEMU is installed and discoverable. The launcher will attempt to locate the executable and fall back to a known install path. If neither is available, run the setup script to install WSL2 and QEMU.
- ISO not found:
  - Both launchers check for the ISO path. Build the ISO first using the provided build commands inside WSL2 or Linux.
- Boot hangs or no display:
  - Switch to the verbose GRUB entry to enable console output on tty0 and ttyS0. Inspect logs for kernel or init errors.
- Network connectivity:
  - User-mode networking may restrict certain ports. Adjust network settings or use bridged mode if required by your workflow.
- Preview server conflicts:
  - The preview server binds to port 49345. Ensure no other process occupies this port before starting the server.
- System test failures:
  - The system test requires a C compiler. If missing, the test skips gracefully. When present, it validates primed socket creation, status replies, sysinfo fields, event ring, DNS guard behavior, and cleanup.

**Section sources**
- [scripts/run-qemu.ps1:6-16](file://scripts/run-qemu.ps1#L6-L16)
- [scripts/run-qemu.sh:5-9](file://scripts/run-qemu.sh#L5-L9)
- [buildroot/board/prime-os/grub.cfg:9-12](file://buildroot/board/prime-os/grub.cfg#L9-L12)
- [preview/devserver.js:1-12](file://preview/devserver.js#L1-L12)
- [tests/test-system.sh:12-15](file://tests/test-system.sh#L12-L15)
- [tests/test-system.sh:44-119](file://tests/test-system.sh#L44-L119)

## Conclusion
Prime Harmattan OS provides straightforward scripts to provision and run a virtual machine on Linux and Windows, a robust build pipeline that outputs a bootable ISO, and a preview server for rapid UI iteration. By leveraging the verbose boot entry, system tests, and verification suite, developers can diagnose issues quickly and validate functionality across platforms. For production-like testing, consider increasing memory and CPU allocations, enabling persistent storage, and configuring advanced networking options.

[No sources needed since this section summarizes without analyzing specific files]