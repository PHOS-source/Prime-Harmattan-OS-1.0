# Kernel Compilation & Fragmentation

<cite>
**Referenced Files in This Document**
- [Makefile](file://Makefile)
- [config/prime-os.conf](file://config/prime-os.conf)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [config/kernel/prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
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
This document explains how Prime Harmattan OS compiles the Linux kernel and applies architecture-specific configuration fragments for x86_64 and ARM64 targets. It covers:
- The kernel fragmentation system that composes modular kernel features per architecture
- How to download, manage, and pin kernel versions using fetch-latest-kernel.sh
- How to add new fragments, enable/disable modules, and optimize kernel size for embedded deployments
- Cross-compilation setup, debugging techniques, and troubleshooting common build issues

## Project Structure
The kernel build is orchestrated by top-level Makefile targets that call Buildroot with an external tree. Configuration fragments live under config/kernel and are selected per target via global configuration.

```mermaid
graph TB
A["Makefile<br/>Targets: build, build-android"] --> B["scripts/build-os.sh<br/>x86_64 build flow"]
A --> C["scripts/build-android.sh<br/>ARM64 Android build flow"]
B --> D["config/prime-os.conf<br/>TARGET_ARCH, KERNEL_CONFIG_FRAGMENT"]
C --> D
B --> E["config/kernel/prime-x86_64.fragment"]
C --> F["config/kernel/prime-arm64-android.fragment"]
B --> G["scripts/fetch-latest-kernel.sh<br/>Resolve & cache latest stable kernel"]
C --> G
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

## Core Components
- Kernel configuration fragments:
  - x86_64: config/kernel/prime-x86_64.fragment
  - ARM64 Android: config/kernel/prime-arm64-android.fragment
- Version management and download: scripts/fetch-latest-kernel.sh
- Build orchestration:
  - x86_64 ISO: scripts/build-os.sh
  - ARM64 Android image: scripts/build-android.sh
- Global settings: config/prime-os.conf (target arch, kernel channel, fragment path)

These components work together to select a mainline kernel version, apply architecture-specific feature sets, and produce bootable images via Buildroot.

**Section sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

## Architecture Overview
The build pipeline resolves the latest stable kernel, downloads it if needed, then uses Buildroot to compile the kernel and rootfs. For x86_64, the output is a bootable ISO; for ARM64 Android, the output is a boot-prime-os.img suitable for phones.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant MK as "Makefile"
participant BO as "build-os.sh"
participant BA as "build-android.sh"
participant FLK as "fetch-latest-kernel.sh"
participant BR as "Buildroot"
participant OUT as "out/"
Dev->>MK : make build | make build-android
MK->>BO : invoke x86_64 build
MK->>BA : invoke ARM64 Android build
BO->>FLK : resolve latest stable kernel
BA->>FLK : resolve latest stable kernel
FLK-->>OUT : write out/latest-kernel.version
BO->>BR : configure prime_os_x86_64_defconfig + inject version
BA->>BR : configure prime_os_arm64_android_defconfig + inject version
BR-->>OUT : build kernel + rootfs + image
BO-->>Dev : out/prime-os.iso
BA-->>Dev : out/android/boot-prime-os.img
```

**Diagram sources**
- [Makefile:25-44](file://Makefile#L25-L44)
- [scripts/build-os.sh:15-42](file://scripts/build-os.sh#L15-L42)
- [scripts/build-android.sh:15-36](file://scripts/build-android.sh#L15-L36)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

## Detailed Component Analysis

### Kernel Fragmentation System
Kernel features are split into small, targeted fragments that are applied on top of a base defconfig during the Buildroot kernel build. Each architecture has its own fragment:
- x86_64: Enables desktop/server-oriented drivers, graphics stacks, storage, networking, and performance tuning for VMs and bare metal.
- ARM64 Android: Enables phone SoC drivers (GPU, Wi-Fi, BT), UFS/eMMC storage, camera V4L2, USB Type-C, and Android container runtime support.

Key aspects:
- Identity and hardening flags are set per architecture (e.g., CONFIG_LOCALVERSION).
- Networking stack includes nftables, conntrack, and owner match for the Prime Firewall.
- Performance tuning enables PREEMPT, zRAM, BBR, and schedutil CPU governor.
- Filesystems include F2FS, EXT4, SquashFS, OverlayFS, and others appropriate for each target.

```mermaid
flowchart TD
Start(["Start Kernel Config"]) --> Base["Base Defconfig<br/>(per arch)"]
Base --> ApplyX86["Apply prime-x86_64.fragment"]
Base --> ApplyArm64["Apply prime-arm64-android.fragment"]
ApplyX86 --> MergeX86["Merge into final .config"]
ApplyArm64 --> MergeArm64["Merge into final .config"]
MergeX86 --> BuildX86["Build x86_64 Kernel"]
MergeArm64 --> BuildArm64["Build ARM64 Kernel"]
BuildX86 --> OutputX86["ISO / Boot Artifacts"]
BuildArm64 --> OutputArm64["Android Image"]
```

**Diagram sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Version Management and Downloading Kernel Sources
The script queries kernel.org for the latest stable release, writes the resolved version to out/latest-kernel.version, and caches the tarball in out/downloads. The build scripts read this file to pin the exact kernel version used in the Buildroot configuration.

```mermaid
flowchart TD
S(["Run fetch-latest-kernel.sh"]) --> Q["Query kernel.org releases.json"]
Q --> P{"Found 'stable' moniker?"}
P -- No --> E["Exit with error"]
P -- Yes --> V["Extract LATEST_VERSION"]
V --> W["Write out/latest-kernel.version"]
W --> T["Compute URL from major version"]
T --> C{"Tarball exists in out/downloads?"}
C -- Yes --> Done(["Done"])
C -- No --> DL["Download tarball to out/downloads"]
DL --> Done
```

**Diagram sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:15-39](file://scripts/build-os.sh#L15-L39)
- [scripts/build-android.sh:15-34](file://scripts/build-android.sh#L15-L34)

### Build Orchestration and Integration Points
- Top-level Makefile exposes targets:
  - fetch-kernel: runs the version resolution script
  - build: builds x86_64 ISO via scripts/build-os.sh
  - build-android: builds ARM64 Android image via scripts/build-android.sh
- Global configuration selects target architecture and kernel fragment path:
  - TARGET_ARCH="x86_64"
  - KERNEL_CHANNEL="latest-stable"
  - KERNEL_CONFIG_FRAGMENT points to the x86_64 fragment by default

```mermaid
graph LR
M["Makefile"] --> X["scripts/build-os.sh"]
M --> Y["scripts/build-android.sh"]
X --> Z["config/prime-os.conf"]
Y --> Z
Z --> F1["config/kernel/prime-x86_64.fragment"]
Z --> F2["config/kernel/prime-arm64-android.fragment"]
```

**Diagram sources**
- [Makefile:25-44](file://Makefile#L25-L44)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### Adding New Kernel Fragments
To add a new architecture or variant:
- Create a new fragment under config/kernel/, e.g., config/kernel/prime-<arch>.fragment.
- Organize options by category (security, networking, storage, GPU, input, filesystems, performance).
- Reference the fragment in global configuration or a dedicated defconfig entry in the Buildroot external tree.
- Ensure the fragment sets CONFIG_LOCALVERSION appropriately to identify the build.

Guidelines:
- Keep fragments focused and minimal; rely on base defconfig for defaults.
- Use comments to group related options and explain rationale.
- Validate changes by running the corresponding build target and inspecting the resulting .config.

[No sources needed since this section provides general guidance]

### Enabling and Disabling Kernel Modules
- To enable a feature, add the corresponding CONFIG_*=y line to the relevant fragment.
- To disable a feature, comment out the option or explicitly set it to not set where applicable.
- Prefer built-in drivers for critical early-boot components (storage, console, network) when targeting embedded devices.
- For optional hardware, consider enabling as modules to reduce initial footprint and allow dynamic loading.

[No sources needed since this section provides general guidance]

### Optimizing Kernel Size for Embedded Deployments
- Remove unused drivers and subsystems from the fragment.
- Disable debug symbols and profiling options unless required.
- Enable compression for initramfs and squashfs where supported.
- Use zRAM and efficient filesystems (F2FS, SquashFS) to reduce memory and storage overhead.
- Review networking and crypto options to include only what your device needs.

[No sources needed since this section provides general guidance]

### Cross-Compilation Setup
- x86_64 builds run natively on Linux/WSL2 and produce an ISO.
- ARM64 Android builds use Buildroot’s cross-toolchain to produce a boot image for phones.
- Ensure host dependencies for Buildroot and kernel compilation are installed.
- Use the provided Makefile targets to abstract toolchain selection.

[No sources needed since this section provides general guidance]

### Kernel Debugging Techniques
- Inspect the generated .config after olddefconfig to verify options.
- Use dmesg and journalctl to review boot logs and driver initialization.
- Enable temporary debug options in the fragment for diagnostics, then remove them for production builds.
- For ARM64 Android, validate device-specific drivers (SoC GPU, Wi-Fi, BT) by testing on target hardware.

[No sources needed since this section provides general guidance]

## Dependency Analysis
The build depends on:
- scripts/fetch-latest-kernel.sh for version resolution and caching
- config/prime-os.conf for target and fragment selection
- scripts/build-os.sh and scripts/build-android.sh for invoking Buildroot with correct defconfigs and injected kernel version
- Kernel fragments for feature composition

```mermaid
graph TB
FLK["fetch-latest-kernel.sh"] --> VER["out/latest-kernel.version"]
BO["build-os.sh"] --> VER
BA["build-android.sh"] --> VER
BO --> DEF1["prime_os_x86_64_defconfig"]
BA --> DEF2["prime_os_arm64_android_defconfig"]
DEF1 --> FRG1["prime-x86_64.fragment"]
DEF2 --> FRG2["prime-arm64-android.fragment"]
```

**Diagram sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:15-39](file://scripts/build-os.sh#L15-L39)
- [scripts/build-android.sh:15-34](file://scripts/build-android.sh#L15-L34)

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:15-39](file://scripts/build-os.sh#L15-L39)
- [scripts/build-android.sh:15-34](file://scripts/build-android.sh#L15-L34)

## Performance Considerations
- Both fragments enable PREEMPT, NO_HZ_IDLE, SCHED_AUTOGROUP, and zRAM with ZSTD backend for responsive systems.
- TCP congestion control is tuned to BBR for improved throughput.
- Graphics and input stacks are configured for low-latency UI interaction.
- Storage stacks include NVMe, AHCI, UFS, and SDHCI for high-performance I/O paths.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Latest kernel resolution fails:
  - Verify network access to kernel.org and ensure python3 is available for JSON parsing.
  - Check out/latest-kernel.version for the last successful version.
- Buildroot download or extraction errors:
  - Confirm BUILDROOT_VERSION matches a valid release and network connectivity.
  - Clear cached tarballs in out/ and retry.
- Kernel build failures due to missing options:
  - Ensure the correct fragment is referenced in config/prime-os.conf or the defconfig.
  - Run olddefconfig to reconcile .config with Kconfig defaults.
- ARM64 Android image not booting:
  - Validate device-specific drivers (SoC GPU, Wi-Fi, BT, UFS) in the ARM64 fragment.
  - Test on target hardware and review dmesg for driver load errors.

**Section sources**
- [scripts/fetch-latest-kernel.sh:10-22](file://scripts/fetch-latest-kernel.sh#L10-L22)
- [scripts/build-os.sh:19-39](file://scripts/build-os.sh#L19-L39)
- [scripts/build-android.sh:18-34](file://scripts/build-android.sh#L18-L34)

## Conclusion
Prime Harmattan OS uses a clean, modular approach to kernel configuration through architecture-specific fragments. The build pipeline automates version resolution, dependency fetching, and image generation for both x86_64 and ARM64 Android targets. By maintaining focused fragments and leveraging Buildroot’s external tree, you can extend support to new architectures, tune features for embedded constraints, and maintain a secure, performant kernel baseline.