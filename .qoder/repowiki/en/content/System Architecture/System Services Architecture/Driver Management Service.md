# Driver Management Service

<cite>
**Referenced Files in This Document**
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [Makefile](file://system/Makefile)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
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
This document explains the driver management service for Prime Harmattan OS, focusing on how drivers and file systems are discovered, validated, and reported at runtime. The service reads a declarative manifest to determine required and optional kernel modules, file systems, and device classes, then checks their presence against the running kernel’s sysfs and procfs interfaces. It provides commands to list current state as JSON, check that required components are present, and enumerate loaded kernel modules. The documentation also covers integration points with Android runtime setup scripts and kernel configuration fragments for x86_64 desktops and ARM64 Android devices.

## Project Structure
The driver management capability is implemented by a small C daemon and a declarative configuration file:
- Daemon: system/daemons/prime-drivers.c
- Manifest: system/etc/prime/drivers.conf
- Build/installation: system/Makefile
- System integration: systemd unit primed.service (platform daemon), Android runtime bootstrap scripts under android-runtime/
- Kernel configuration fragments for platforms: config/kernel/prime-x86_64.fragment and prime-arm64-android.fragment

```mermaid
graph TB
A["prime-drivers.c<br/>Driver audit daemon"] --> B["drivers.conf<br/>Manifest of fs/module/class entries"]
A --> C["/sys/module<br/>Kernel module directory"]
A --> D["/proc/filesystems<br/>Supported filesystems"]
A --> E["/sys/class<br/>Device class entries"]
A --> F["/proc/modules<br/>Loaded modules listing"]
G["Android Runtime Setup<br/>prime-runtime-setup.sh"] --> A
H["Device Detect Script<br/>prime-device-detect.sh"] --> I["Device Profiles<br/>generic-arm64-gki.conf"]
J["Kernel Config Fragments<br/>x86_64 / arm64"] --> A
```

**Diagram sources**
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [generic-arm64-gki.conf:1-19](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L19)
- [prime-x86_64.fragment:1-54](file://config/kernel/prime-x86_64.fragment#L1-L54)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [prime-drivers.c:1-249](file://system/daemons/prime-drivers.c#L1-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [Makefile:67-95](file://system/Makefile#L67-L95)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [generic-arm64-gki.conf:1-19](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L19)
- [prime-x86_64.fragment:1-54](file://config/kernel/prime-x86_64.fragment#L1-L54)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Core Components
- prime-drivers daemon: Parses the manifest, inspects kernel interfaces, and reports status via three commands: list, check, modules.
- drivers.conf manifest: Declares file systems, kernel modules, and device classes with required/optional flags and descriptions.
- Build and install rules: Compile the daemon and install the manifest into the target rootfs.
- Android runtime integration: Bootstrap script invokes the driver audit during runtime setup on ARM64 Android devices.
- Kernel configuration fragments: Define required kernel features for x86_64 desktops and ARM64 Android phones.

Key responsibilities:
- Discovery: Read manifest and scan /sys/module, /proc/filesystems, /sys/class, and /proc/modules.
- Validation: Determine if required entries are present; exit non-zero when required items are missing.
- Reporting: Output JSON summary including loaded module count and per-entry presence.

**Section sources**
- [prime-drivers.c:61-130](file://system/daemons/prime-drivers.c#L61-L130)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [Makefile:67-95](file://system/Makefile#L67-L95)

## Architecture Overview
The driver management architecture centers around a lightweight audit daemon that validates the running kernel against a declarative manifest. It does not load or unload modules itself; instead, it reports whether the expected components are present. Integration occurs through:
- Boot-time or runtime scripts that invoke prime-drivers check to ensure prerequisites.
- Android runtime setup that runs the audit after mounting binderfs and configuring zRAM.
- Kernel configuration fragments that enable required features for each platform.

```mermaid
sequenceDiagram
participant User as "Operator"
participant Script as "prime-runtime-setup.sh"
participant Daemon as "prime-drivers"
participant SysFS as "/sys/module"
participant ProcFS as "/proc/filesystems"
participant ClassFS as "/sys/class"
participant Modules as "/proc/modules"
User->>Script : Run runtime setup
Script->>Daemon : prime-drivers check
Daemon->>SysFS : Check module directories
Daemon->>ProcFS : Scan supported filesystems
Daemon->>ClassFS : Check device classes
Daemon->>Modules : Count loaded modules
Daemon-->>Script : Exit code + status output
Script-->>User : Audit result
```

**Diagram sources**
- [prime-runtime-setup.sh:24-27](file://android-runtime/prime-runtime-setup.sh#L24-L27)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

## Detailed Component Analysis

### prime-drivers Daemon
The daemon implements:
- Configuration loading from drivers.conf with support for comments and DRIVER lines.
- Presence checks for three kinds:
  - fs: Checks /proc/filesystems and /sys/module/<name>.
  - class: Checks /sys/class/<name>.
  - module: Checks /sys/module/<name>.
- Commands:
  - list: Prints JSON with ok, loaded_modules, missing_required, and drivers array.
  - check: Prints per-required entry status and exits non-zero if any required item is missing.
  - modules: Lists names from /proc/modules or notes that no loadable modules are loaded.

```mermaid
flowchart TD
Start(["Start"]) --> ParseArgs["Parse CLI options and command"]
ParseArgs --> LoadConf["Load drivers.conf"]
LoadConf --> ForEach{"For each driver entry"}
ForEach --> |fs kind| CheckFS["Check /proc/filesystems and /sys/module"]
ForEach --> |class kind| CheckClass["Check /sys/class"]
ForEach --> |module kind| CheckModule["Check /sys/module"]
CheckFS --> MarkPresent["Mark present if found"]
CheckClass --> MarkPresent
CheckModule --> MarkPresent
MarkPresent --> NextEntry{"More entries?"}
NextEntry --> |Yes| ForEach
NextEntry --> |No| Command{"Command?"}
Command --> |list| PrintJSON["Print JSON with counts and entries"]
Command --> |check| PrintStatus["Print OK/MISSING and totals"]
Command --> |modules| ListModules["List /proc/modules names"]
PrintJSON --> End(["Exit"])
PrintStatus --> End
ListModules --> End
```

**Diagram sources**
- [prime-drivers.c:61-130](file://system/daemons/prime-drivers.c#L61-L130)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

**Section sources**
- [prime-drivers.c:61-130](file://system/daemons/prime-drivers.c#L61-L130)
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)

### drivers.conf Manifest
The manifest declares:
- File systems (fs): ext4, f2fs, vfat, exfat, squashfs, overlay, tmpfs, proc, sysfs, devtmpfs.
- Storage modules: virtio_blk, nvme, ahci, usb_storage, mmc_block, ufshcd_core, dm_crypt, dm_verity.
- Security and networking: wireguard, binder_linux, zram.
- Graphics: drm, virtio_gpu, i915, amdgpu, drm_msm, panfrost, panthor, mediatek_drm, simpledrm, plus drm and backlight classes.
- Input and biometrics: evdev, hid_multitouch, goodix_ts, usbhid, input class.
- Camera and media: videodev, uvcvideo, video4linux class.
- Network: virtio_net, cfg80211, mac80211, iwlwifi, rtw88_core, brcmfmac, ath11k, mt7921e, btusb, net class.
- Sound, power, sensors: snd, snd_hda_intel, snd_usb_audio, snd_soc_core, power_supply class, leds class, typec class.

Usage:
- prime-drivers list prints this manifest as JSON with presence flags.
- prime-drivers check enforces required entries and returns non-zero when missing.

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### Build and Installation
The Makefile compiles the daemon and installs the binary and drivers.conf into the target rootfs. It also installs other services and configuration files.

Key points:
- Binary name: prime-drivers
- Install path: /usr/sbin/prime-drivers
- Manifest install: /etc/prime/drivers.conf

**Section sources**
- [Makefile:67-95](file://system/Makefile#L67-L95)

### Android Runtime Integration
The Android runtime setup script performs:
- Device detection using prime-device-detect.sh.
- Mounting binderfs for Waydroid/ART.
- Configuring zRAM compression algorithm.
- Ensuring runtime directories exist.
- Invoking prime-drivers check to audit hardware drivers.
- Applying sysctl hardening settings.

Device detection selects a profile based on brand/model/SOC and outputs profile metadata.

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [generic-arm64-gki.conf:1-19](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L19)

### Kernel Configuration Fragments
- x86_64 fragment enables DRM, framebuffer, input, networking, and security features relevant to desktop VMs and QEMU.
- ARM64 Android fragment enables storage (UFS/eMMC), GPU stacks (Panfrost/Panthor/MediaTek/MSM), V4L2 camera, Wi-Fi/BT, sound, power supply, and performance tuning (zRAM, BBR).

These fragments align with the drivers.conf manifest to ensure the kernel includes necessary features for each platform.

**Section sources**
- [prime-x86_64.fragment:1-54](file://config/kernel/prime-x86_64.fragment#L1-L54)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Dependency Analysis
The daemon has minimal external dependencies:
- Reads configuration from drivers.conf.
- Inspects kernel interfaces: /sys/module, /proc/filesystems, /sys/class, /proc/modules.
- Is invoked by runtime setup scripts and can be used by boot tests.

```mermaid
graph LR
Conf["drivers.conf"] --> Daemon["prime-drivers.c"]
Daemon --> SysMod["/sys/module"]
Daemon --> ProcFS["/proc/filesystems"]
Daemon --> ClassFS["/sys/class"]
Daemon --> ProcMods["/proc/modules"]
Runtime["prime-runtime-setup.sh"] --> Daemon
KernelFrag["Kernel Fragments"] --> Daemon
```

**Diagram sources**
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-runtime-setup.sh:24-27](file://android-runtime/prime-runtime-setup.sh#L24-L27)

**Section sources**
- [prime-drivers.c:142-249](file://system/daemons/prime-drivers.c#L142-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-runtime-setup.sh:24-27](file://android-runtime/prime-runtime-setup.sh#L24-L27)

## Performance Considerations
- The daemon performs simple file existence checks and line scans; complexity is linear in the number of manifest entries and the size of /proc/filesystems and /proc/modules.
- On ARM64 Android devices, enabling zRAM and BBR improves multitasking and network throughput; these are configured by the runtime setup and kernel fragments.
- Avoid excessive repeated invocations of prime-drivers check in tight loops; batch operations where possible.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing required drivers: prime-drivers check will print MISSING entries and return non-zero. Verify kernel configuration fragments include required features and that firmware is available for optional drivers.
- Cannot read drivers.conf: Ensure the manifest is installed at /etc/prime/drivers.conf and readable by the invoking user.
- No loadable modules listed: If /proc/modules is empty, drivers may be built into the kernel; use prime-drivers list to see presence flags.
- Android runtime setup failures: Confirm binderfs is mounted and zRAM is configured; verify prime-device-detect.sh outputs the expected profile.

Operational tips:
- Use prime-drivers list to get a JSON snapshot for automation.
- Integrate prime-drivers check into CI or boot tests to catch misconfigured kernels early.
- Cross-check kernel config fragments against drivers.conf to ensure parity between build-time features and runtime expectations.

**Section sources**
- [prime-drivers.c:172-245](file://system/daemons/prime-drivers.c#L172-L245)
- [prime-runtime-setup.sh:24-31](file://android-runtime/prime-runtime-setup.sh#L24-L31)

## Conclusion
The driver management service provides a concise, reliable mechanism to validate that Prime Harmattan OS has the required file systems, kernel modules, and device classes present on the running kernel. It integrates cleanly with Android runtime setup and aligns with platform-specific kernel configuration fragments. While it does not dynamically load or unload modules, its reporting and enforcement capabilities make it a valuable tool for ensuring consistent, predictable hardware support across x86_64 desktops and ARM64 Android devices.

[No sources needed since this section summarizes without analyzing specific files]