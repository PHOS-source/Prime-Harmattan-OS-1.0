# Cross-Compilation & Toolchain Setup

<cite>
**Referenced Files in This Document**
- [scripts/setup-compiler.ps1](file://scripts/setup-compiler.ps1)
- [scripts/compile-all.sh](file://scripts/compile-all.sh)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/run-qemu.sh](file://scripts/run-qemu.sh)
- [scripts/run-qemu.ps1](file://scripts/run-qemu.ps1)
- [scripts/setup-wsl-and-qemu.ps1](file://scripts/setup-wsl-and-qemu.ps1)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [config/prime-os.conf](file://config/prime-os.conf)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [config/kernel/prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [Makefile](file://Makefile)
- [README.md](file://README.md)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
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
This document explains how to set up cross-compilation for Prime Harmattan OS across Windows, WSL2 (Ubuntu), and Linux hosts. It covers:
- Installing the portable Zig compiler on Windows via scripts/setup-compiler.ps1
- Building x86_64 Linux ISO images with scripts/build-os.sh
- Cross-compiling ARM64 Android images with scripts/build-android.sh
- Running built images in QEMU using scripts/run-qemu.sh and run-qemu.ps1
- Environment variables, PATH setup, and dependency management per host platform
- Common issues, toolchain compatibility, and performance tips for large kernel builds

## Project Structure
The build system centers around a small set of scripts that orchestrate Buildroot, kernel fetching, and target-specific configurations. The Makefile provides convenient targets for building, running, and cleaning artifacts.

```mermaid
graph TB
A["Windows Host"] --> B["WSL2 Ubuntu"]
B --> C["Buildroot + Kernel"]
C --> D["x86_64 ISO (out/prime-os.iso)"]
C --> E["ARM64 Android Artifacts (out/android/)"]
A --> F["QEMU (run-qemu.ps1 / run-qemu.sh)"]
D --> F
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [README.md:1-83](file://README.md#L1-L83)

## Core Components
- Portable Zig compiler installation for Windows users
- x86_64 ISO builder using Buildroot and latest mainline kernel
- ARM64 Android image builder targeting phones
- QEMU launchers for both Linux/WSL2 and Windows
- Global configuration and kernel fragments for each target

Key responsibilities:
- scripts/setup-compiler.ps1 installs Zig into a user-local directory without admin rights
- scripts/compile-all.sh compiles system libraries and daemons for both arm64 and x86_64 using Zig
- scripts/build-os.sh configures Buildroot, injects the latest kernel version, and produces out/prime-os.iso
- scripts/build-android.sh configures Buildroot for ARM64 Android and outputs artifacts under out/android/
- scripts/run-qemu.sh and run-qemu.ps1 launch QEMU with appropriate parameters for testing ISOs
- config/prime-os.conf defines global build/runtime settings including default architecture and Buildroot version
- config/kernel/* fragment files define hardened features and device support for x86_64 and ARM64 Android

**Section sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Architecture Overview
The build pipeline integrates three major stages:
1. Compiler/toolchain setup (Zig for Windows; native tools in Linux/WSL2)
2. Image construction (Buildroot + kernel) producing either an x86_64 ISO or ARM64 Android artifacts
3. Testing via QEMU

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Win as "Windows PowerShell"
participant WSL as "WSL2 Ubuntu"
participant BR as "Buildroot"
participant K as "Kernel Fetcher"
participant Q as "QEMU"
Dev->>Win : Run setup-compiler.ps1
Win-->>Dev : Zig installed locally
Dev->>WSL : make build
WSL->>K : fetch-latest-kernel.sh
K-->>WSL : Latest stable kernel version
WSL->>BR : Configure prime_os_x86_64_defconfig
BR-->>WSL : Build ISO (out/prime-os.iso)
Dev->>Win : run-qemu.ps1
Win->>Q : Launch ISO in QEMU
Q-->>Dev : Booted Prime OS
```

**Diagram sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

## Detailed Component Analysis

### Windows Compiler Setup (Zig)
Purpose:
- Install a portable Zig compiler into a user-local directory without requiring administrator privileges or rebooting
- Download a specific version from the official index, verify checksum if available, extract, and place it under LOCALAPPDATA\prime-toolchain\zig

Key behaviors:
- Detects existing installation and exits early if present
- Resolves the latest non-master version from the Zig download index
- Verifies integrity using SHA256 when provided by the index
- Moves extracted folder to a stable path and prints next steps

Environment considerations:
- Uses $env:LOCALAPPDATA for storage location
- No changes to system PATH are required; subsequent scripts detect Zig via known paths or environment variables

```mermaid
flowchart TD
Start(["Run setup-compiler.ps1"]) --> CheckExisting{"Zig already installed?"}
CheckExisting --> |Yes| ExitOK["Print version and exit"]
CheckExisting --> |No| CreateDir["Create prime-toolchain dir"]
CreateDir --> FetchIndex["Download Zig index.json"]
FetchIndex --> ResolveVer["Resolve latest non-master version"]
ResolveVer --> DownloadZip["Download tarball zip"]
DownloadZip --> VerifyHash{"Checksum provided?"}
VerifyHash --> |Yes| Validate["Validate SHA256"]
VerifyHash --> |No| SkipVerify["Skip validation"]
Validate --> Extract["Extract archive"]
SkipVerify --> Extract
Extract --> MoveInner["Move inner zig-* to zig"]
MoveInner --> Done["Print installed version and next steps"]
```

**Diagram sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)

**Section sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)

### System Libraries and Daemons Compilation (Zig)
Purpose:
- Compile shared libraries and static binaries for both arm64 and x86_64 targets using Zig’s cross-compilation capabilities
- Output organized per target under out/compiled/{arm64,x86_64}/bin and lib

Key behaviors:
- Locates Zig binary via ZIG env var, Windows LOCALAPPDATA path, or PATH
- Builds multiple shared libraries and static daemons for each target
- Produces ELF binaries and reports magic bytes for verification

Environment considerations:
- Supports ZIG environment variable override
- On Windows, uses cygpath to resolve LOCALAPPDATA path for detection
- Uses -target flags for musl-based cross-compilation

```mermaid
flowchart TD
Start(["Run compile-all.sh"]) --> FindZig["Find Zig (ZIG env, LOCALAPPDATA, PATH)"]
FindZig --> Found{"Zig found?"}
Found --> |No| Fail["Exit with instructions"]
Found --> |Yes| LoopTargets["Loop targets: aarch64-linux-musl, x86_64-linux-musl"]
LoopTargets --> BuildLibs["Build shared libs per target"]
BuildLibs --> BuildDaemons["Build static daemons per target"]
BuildDaemons --> BuildBootmenu["Build prime-bootmenu static"]
BuildBootmenu --> Report["Report results and file types"]
```

**Diagram sources**
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)

**Section sources**
- [scripts/compile-all.sh:1-107](file://scripts/compile-all.sh#L1-L107)

### x86_64 ISO Builder (Buildroot)
Purpose:
- Build a bootable x86_64 ISO containing the latest mainline Linux kernel and Prime OS rootfs

Key behaviors:
- Sources global config and resolves latest kernel version
- Downloads Buildroot if not cached
- Configures Buildroot with external tree and defconfig
- Injects resolved kernel version into .config and regenerates config
- Invokes parallel build using nproc

Environment considerations:
- Requires Linux/WSL2 environment with build dependencies
- Outputs ISO at out/prime-os.iso

```mermaid
flowchart TD
Start(["Run build-os.sh"]) --> SourceConf["Source prime-os.conf"]
SourceConf --> FetchKernel["Fetch latest kernel version"]
FetchKernel --> CacheCheck{"Buildroot cached?"}
CacheCheck --> |No| DownloadBR["Download and extract Buildroot"]
CacheCheck --> |Yes| UseCache["Use cached Buildroot"]
DownloadBR --> Configure["Configure Buildroot defconfig"]
UseCache --> Configure
Configure --> InjectVersion["Inject kernel version into .config"]
InjectVersion --> Regenerate["Regenerate config"]
Regenerate --> Build["Parallel build (nproc)"]
Build --> Output["Output ISO at out/prime-os.iso"]
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

**Section sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### ARM64 Android Image Builder (Buildroot)
Purpose:
- Build ARM64 Android phone artifacts including kernel, initramfs, and optional boot image

Key behaviors:
- Sources global config and resolves latest kernel version
- Downloads Buildroot if not cached
- Configures Buildroot with ARM64 Android defconfig
- Injects resolved kernel version and regenerates config
- Invokes parallel build and outputs artifacts under out/android/

Environment considerations:
- Requires Linux/WSL2 environment with build dependencies
- Optional PRIME_DEVICE_DTB can be supplied for device-specific DTB

```mermaid
flowchart TD
Start(["Run build-android.sh"]) --> SourceConf["Source prime-os.conf"]
SourceConf --> FetchKernel["Fetch latest kernel version"]
FetchKernel --> CacheCheck{"Buildroot cached?"}
CacheCheck --> |No| DownloadBR["Download and extract Buildroot"]
CacheCheck --> |Yes| UseCache["Use cached Buildroot"]
DownloadBR --> Configure["Configure ARM64 Android defconfig"]
UseCache --> Configure
Configure --> InjectVersion["Inject kernel version into .config"]
InjectVersion --> Regenerate["Regenerate config"]
Regenerate --> Build["Parallel build (nproc)"]
Build --> Output["Artifacts in out/android/"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### QEMU Launchers (Linux/WSL2 and Windows)
Purpose:
- Provide consistent QEMU invocation for testing built ISOs on both Linux/WSL2 and Windows hosts

Key behaviors:
- Validates ISO existence before launching
- Applies standard VM options (memory, SMP, VGA, networking)
- On Windows, auto-detects QEMU executable or falls back to common install path

Environment considerations:
- Linux/WSL2: expects qemu-system-x86_64 in PATH
- Windows: checks PATH and common Program Files location

```mermaid
sequenceDiagram
participant User as "User"
participant Script as "run-qemu.*"
participant QEMU as "qemu-system-x86_64"
participant ISO as "ISO File"
User->>Script : Invoke launcher
Script->>Script : Validate ISO path
Script->>Script : Locate QEMU binary
Script->>QEMU : Execute with VM args
QEMU->>ISO : Mount CD-ROM and boot
QEMU-->>User : Display VM console
```

**Diagram sources**
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

**Section sources**
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)

### WSL2 and QEMU Installation Helper (Windows)
Purpose:
- Simplify installing WSL2 (Ubuntu) and QEMU from elevated PowerShell

Key behaviors:
- Installs Ubuntu distribution via wsl --install
- Installs QEMU via winget
- Prints next steps including prerequisites and commands to build and run

Environment considerations:
- Requires elevated PowerShell
- After reboot, install build dependencies inside WSL2 and run make build

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)

## Dependency Analysis
Host platforms and their dependencies:
- Windows:
  - PowerShell for scripts
  - Optional QEMU installation via winget
  - Zig installed locally by setup-compiler.ps1
- WSL2 (Ubuntu):
  - build-essential, bc, bison, flex, libssl-dev, libelf-dev, cpio, unzip, rsync, curl, python3, xorriso, grub-pc-bin, grub-efi-amd64-bin
  - Additional tools for Android builds: gcc-aarch64-linux-gnu, android-sdk-libsparse-utils, mkbootimg, abootimg, busybox-static, qemu-system-x86, qemu-system-arm, squashfs-tools, cryptsetup
- Linux:
  - Same as WSL2 dependencies

Cross-compilation targets:
- x86_64: musl-based static/shared builds via Zig
- ARM64: musl-based static/shared builds via Zig; kernel and rootfs via Buildroot

```mermaid
graph TB
subgraph "Windows"
PS["PowerShell"]
Winget["winget"]
ZigLocal["Zig (LOCALAPPDATA)"]
end
subgraph "WSL2 Ubuntu"
Apt["apt packages"]
GCCA64["gcc-aarch64-linux-gnu"]
MKIMG["mkbootimg / abootimg"]
QEMU["qemu-system-*"]
end
PS --> Winget
PS --> ZigLocal
Winget --> QEMU
Apt --> GCCA64
Apt --> MKIMG
Apt --> QEMU
```

**Diagram sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)

**Section sources**
- [scripts/setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)

## Performance Considerations
- Parallel builds: Both build scripts use -j"$(nproc)" to maximize CPU utilization during kernel and rootfs compilation
- Kernel caching: fetch-latest-kernel.sh caches downloaded tarballs under out/downloads to avoid repeated downloads
- Buildroot caching: Scripts check for existing Buildroot directories to skip re-downloads and extraction
- Memory and CPU allocation in QEMU: Default VM options allocate 2048 MB RAM and 2 CPUs; adjust as needed for smoother UI experience
- zRAM and BBR: Kernel fragments enable zRAM and TCP BBR for improved memory efficiency and network throughput

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Zig not found:
  - Ensure scripts/setup-compiler.ps1 was executed and Zig is located under LOCALAPPDATA\prime-toolchain\zig
  - Set ZIG environment variable to point to the Zig binary if needed
- QEMU not found:
  - On Windows, ensure QEMU is installed via winget or placed in PATH; script also checks common Program Files path
  - On Linux/WSL2, install qemu-system-x86 and qemu-system-arm via apt
- ISO not found:
  - Run make build or scripts/build-os.sh to generate out/prime-os.iso before launching QEMU
- ARM64 Android artifacts missing:
  - Run make build-android; ensure PRIME_DEVICE_DTB is set if required by your device
- Build failures due to missing dependencies:
  - Install all prerequisites listed in docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md
- Large kernel compilation performance:
  - Increase parallel jobs (-j) based on CPU cores
  - Ensure sufficient disk space and fast storage for temporary objects
  - Use SSD-backed WSL2 virtual disks for faster I/O

**Section sources**
- [scripts/setup-compiler.ps1:1-43](file://scripts/setup-compiler.ps1#L1-L43)
- [scripts/run-qemu.ps1:1-20](file://scripts/run-qemu.ps1#L1-L20)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Conclusion
Prime Harmattan OS provides a streamlined cross-compilation workflow:
- Windows users can install Zig locally and rely on WSL2 for Linux builds
- Buildroot orchestrates kernel and rootfs assembly with minimal manual steps
- QEMU launchers simplify testing across platforms
- Global configuration and kernel fragments ensure consistent, hardened builds for both x86_64 and ARM64 Android targets

By following the documented setup and troubleshooting steps, developers can efficiently build, test, and iterate on Prime Harmattan OS across diverse host environments.

[No sources needed since this section summarizes without analyzing specific files]