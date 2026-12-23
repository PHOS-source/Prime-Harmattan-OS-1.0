# Dual-Boot & Android Integration

<cite>
**Referenced Files in This Document**
- [prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [README.md](file://android-runtime/README.md)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [DualBootApp.qml](file://ui/qml/apps/DualBootApp.qml)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document explains the dual-boot and Android integration features for Prime Harmattan OS on Android phones. It covers:
- The prime-bootmenu implementation that provides a framebuffer-based boot chooser between Prime Harmattan OS, Android, Recovery, and Power off.
- The Android runtime integration using Waydroid to run APKs inside Prime OS, device detection, and hardware abstraction via device profiles.
- The dual-boot installation flow, including stock boot image preservation, restart hook behavior for Magisk/KernelSU or Termux:Boot with proot, and recovery after failed boots.
- Safe mode activation after three failed Prime OS boots.
- Device-specific flashing procedures and troubleshooting guidance.
- The prime-dualboot CLI workflow (detect, install, next, boot, status, recover).

## Project Structure
The dual-boot and Android runtime features are implemented across several directories:
- dualboot: C source for the early-boot menu and initramfs entry points.
- scripts: Build-time helpers to repack stock boot/init_boot images into dual-boot images.
- buildroot: Post-build hooks that install CLI tools and services into the target rootfs.
- android-runtime: Shell scripts for device detection, runtime bootstrap, and Android compatibility initialization.
- ui/qml/apps: Qt UI app exposing dual-boot controls and logs.
- tests: Verification checks ensuring key components are wired together.

```mermaid
graph TB
subgraph "Early Boot"
BM["prime-bootmenu.c"]
INIT["initramfs init"]
end
subgraph "Build Tools"
BDI["build-dualboot-image.sh"]
PIA["post-image-android.sh"]
PBS["post-build.sh"]
end
subgraph "Runtime"
DRS["prime-runtime-setup.sh"]
DAS["prime-android-setup.sh"]
DDD["prime-device-detect.sh"]
end
subgraph "UI"
DBA["DualBootApp.qml"]
end
BM --> INIT
BDI --> BM
PIA --> BM
PBS --> DBA
DRS --> DAS
DRS --> DDD
DBA --> DRS
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [README.md:1-17](file://android-runtime/README.md#L1-L17)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

## Core Components
- prime-bootmenu: A minimal C program running in the Android initramfs before Android or Prime OS starts. It reads environment variables PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, and PRIME_FAILS to present a selectable menu over the framebuffer and serial console. It supports navigation via volume keys and power/enter, keyboard shortcuts, and a countdown timer. On selection, it returns an exit code to /init to start the chosen OS or performs a power-off sequence.
- build-dualboot-image.sh: Repacks a stock Android boot.img or init_boot.img with the Prime dual-boot menu while preserving header metadata (version, page size, OS version, patch level, command line). It extracts the original ramdisk, renames the stock /init to /init.android, compiles a static ARM64 prime-bootmenu binary, builds a new cpio.gz ramdisk, and uses mkbootimg to produce a dual-boot image.
- post-image-android.sh: Builds a Prime OS Android boot image by packaging kernel, ramdisk, optional DTB, and cmdline into out/android/boot-prime-os.img.
- post-build.sh: Installs CLI tools and services into the target rootfs, including prime-dualboot, Android runtime setup scripts, device profiles, and systemd units.
- Android runtime scripts:
  - prime-device-detect.sh: Detects brand/model/SOC/ABIs and selects a device profile (Google Pixel, Motorola Signature 27, or generic ARM64 GKI).
  - prime-android-setup.sh: Initializes Waydroid containerization with binderfs and optional Google Play Services or microG modes.
  - prime-runtime-setup.sh: Mounts binderfs, configures zRAM, ensures runtime directories, runs driver checks, applies sysctl hardening, and reports runtime status.
- DualBootApp.qml: Provides a UI to manage dual-boot state, set next boot choice, simulate boot hooks, track failures, and trigger recovery.

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

## Architecture Overview
The dual-boot architecture spans early boot, build-time image repacking, runtime initialization, and user interface control.

```mermaid
sequenceDiagram
participant User as "User"
participant Menu as "prime-bootmenu.c"
participant Init as "/init"
participant Android as "Android /init.android"
participant Prime as "Prime OS"
participant Runtime as "prime-runtime-setup.sh"
participant Setup as "prime-android-setup.sh"
User->>Menu : Select option (Volume Up/Down + Power)
Menu->>Init : Return exit code (0=Prime, 1=Android, 2=Shell, 3=Power off)
alt Selected = Android
Init->>Android : Start stock Android
else Selected = Prime
Init->>Prime : Start Prime OS
Prime->>Runtime : Run runtime setup
Runtime->>Setup : Initialize Waydroid/binderfs
Setup-->>Runtime : Status
else Selected = Power off
Menu->>Menu : Draw goodbye and call reboot(RB_POWER_OFF)
end
```

**Diagram sources**
- [prime-bootmenu.c:173-274](file://dualboot/prime-bootmenu.c#L173-L274)
- [build-dualboot-image.sh:53-109](file://scripts/build-dualboot-image.sh#L53-L109)
- [post-image-android.sh:28-42](file://buildroot/board/prime-os/post-image-android.sh#L28-L42)
- [prime-runtime-setup.sh:10-33](file://android-runtime/prime-runtime-setup.sh#L10-L33)
- [prime-android-setup.sh:8-31](file://android-runtime/prime-android-setup.sh#L8-L31)

## Detailed Component Analysis

### prime-bootmenu Implementation
The bootloader menu is a small, self-contained C program designed to run in the Android initramfs. Key behaviors:
- Reads environment variables PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, and PRIME_FAILS to determine default selection and safe mode.
- Initializes framebuffer access via /dev/fb0 or /dev/graphics/fb0, queries screen geometry, and maps memory for drawing.
- Draws a dark Harmattan-themed menu with cyan accents, highlights the selected item, and mirrors output to the serial console.
- Supports input from STDIN (keyboard/serial) and evdev devices (volume up/down, power/enter).
- Implements a countdown timer; pressing any input pauses the timer until confirmation.
- On power-off selection, draws a goodbye message, syncs filesystems, and calls reboot(RB_POWER_OFF).
- Returns an exit code to /init indicating which OS to start.

```mermaid
flowchart TD
Start(["Start prime-bootmenu"]) --> ReadEnv["Read PRIME_NEXT, PRIME_DEVICE,<br/>PRIME_TIMEOUT, PRIME_FAILS"]
ReadEnv --> InitFB["Initialize framebuffer and map memory"]
InitFB --> OpenInputs["Open input devices (evdev)"]
OpenInputs --> Loop{"Input or Timeout?"}
Loop --> |Timeout| BootSel["Proceed with selected OS"]
Loop --> |Keyboard/Serial| HandleKey["Handle key press<br/>(1-4, k/j, Enter)"]
Loop --> |Hardware Buttons| HandleBtn["Handle Volume Up/Down/Power"]
HandleKey --> UpdateSel["Update selection or break"]
HandleBtn --> UpdateSel
UpdateSel --> Loop
BootSel --> PowerOff{"Selected = Power off?"}
PowerOff --> |Yes| Goodbye["Draw goodbye, sync, reboot(RB_POWER_OFF)"]
PowerOff --> |No| ExitCode["Return exit code to /init"]
Goodbye --> End(["End"])
ExitCode --> End
```

**Diagram sources**
- [prime-bootmenu.c:60-160](file://dualboot/prime-bootmenu.c#L60-L160)
- [prime-bootmenu.c:162-274](file://dualboot/prime-bootmenu.c#L162-L274)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

### Dual-Boot Image Repacking
The repacking script preserves stock Android boot metadata and injects the Prime dual-boot menu:
- Validates required tools (unpack_bootimg, mkbootimg, cross-compiler, cpio, gzip).
- Unpacks the stock image and records header version, page size, OS version, patch level, and command line.
- Extracts the original ramdisk (gzip or lz4), renames /init to /init.android, and prepares a new ramdisk containing prime-bootmenu and busybox applets.
- Compiles a static ARM64 prime-bootmenu binary.
- Uses mkbootimg with dynamic arguments based on header version and presence of kernel/dtb/pagesize/os_version/os_patch_level/cmdline.
- Outputs either boot-dualboot-prime-os.img or init_boot-dualboot-prime-os.img depending on the input filename.

```mermaid
flowchart TD
Start(["Start build-dualboot-image.sh"]) --> Validate["Validate stock image and tools"]
Validate --> Unpack["Unpack stock boot/init_boot image"]
Unpack --> Record["Record header metadata and cmdline"]
Record --> ExtractRD["Extract ramdisk (gzip/lz4)"]
ExtractRD --> RenameInit["Rename /init to /init.android"]
RenameInit --> CompileBM["Compile static prime-bootmenu"]
CompileBM --> BuildRamdisk["Build new cpio.gz ramdisk"]
BuildRamdisk --> MkArgs["Build mkbootimg args dynamically"]
MkArgs --> Output["Write dual-boot image"]
Output --> End(["End"])
```

**Diagram sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

**Section sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

### Prime OS Android Boot Image Generation
The post-image hook packages kernel, ramdisk, optional DTB, and cmdline into a bootable Android image:
- Copies generated artifacts (kernel, ramdisk, rootfs.ext4) to out/android.
- Optionally includes a device-specific DTB via PRIME_DEVICE_DTB.
- Uses mkbootimg with configurable header version and cmdline to produce boot-prime-os.img.

**Section sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### Buildroot Installation of CLI and Services
The post-build hook installs essential binaries and services into the target rootfs:
- Installs firewall configuration, lists, and unbound DNS.
- Installs prime-shell, Android runtime setup scripts, device profiles, permissions, sandbox, encryption utilities, and sysctl hardening.
- Enables systemd units for prime-firewall, prime-ui, primed, and prime-dnsguard.
- Adds AI models to sdcard/PrimeOS/models if available.

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Android Runtime Integration
The Android runtime integrates Waydroid to run APKs within Prime OS:
- README describes API 24–37 support and scoped Google services connectivity via Prime Firewall.
- prime-device-detect.sh detects brand/model/SOC/ABIs and selects a device profile.
- prime-android-setup.sh initializes Waydroid with binderfs and optional GAPPS/microG/vanilla modes.
- prime-runtime-setup.sh mounts binderfs, configures zRAM, ensures runtime directories, runs driver checks, applies sysctl hardening, and reports runtime status.

```mermaid
classDiagram
class DeviceDetect {
+brand
+model
+soc
+abis
+profile
+profile_path
}
class AndroidSetup {
+init()
+enable_play_services()
+status()
}
class RuntimeSetup {
+setup()
+status()
+mount_binderfs()
+configure_zram()
+run_driver_check()
+apply_sysctl()
}
DeviceDetect --> RuntimeSetup : "provides profile"
RuntimeSetup --> AndroidSetup : "initializes Waydroid"
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [README.md:1-17](file://android-runtime/README.md#L1-L17)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Dual-Boot UI and Boot Hook Simulation
The DualBootApp.qml exposes controls to:
- Install dual-boot and write boot.cfg.
- Set next boot choice (Prime or Android).
- Simulate the boot hook logic, tracking failed boots and enforcing safe mode after three failures.
- Trigger recovery to Android and clear failure counters.

```mermaid
flowchart TD
Start(["Run boot hook"]) --> CheckNext{"nextOs == 'android'?"}
CheckNext --> |Yes| Normal["Android starts normally"]
CheckNext --> |No| CheckImage{"Installed and image exists?"}
CheckImage --> |No| Missing["Safe mode: image missing -> Android"]
CheckImage --> |Yes| CheckFails{"fails >= 3?"}
CheckFails --> |Yes| Safe["Safe mode: Android starts, reset fails"]
CheckFails --> |No| Prime["Increment fails, start Prime OS"]
Normal --> End(["End"])
Missing --> End
Safe --> End
Prime --> End
```

**Diagram sources**
- [DualBootApp.qml:33-52](file://ui/qml/apps/DualBootApp.qml#L33-L52)

**Section sources**
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

### CLI Workflow: prime-dualboot Commands
The project references the following CLI operations:
- detect: Identify Android phone model and ABI.
- install: Write boot.cfg and install the restart hook at /data/adb/service.d/prime-dualboot.sh.
- next: Set next boot choice (prime or android).
- boot: Execute the boot hook logic.
- status: Show current dual-boot state.
- recover: Force Android and clear failed boot counter.

Verification checks confirm wiring between the CLI, initramfs init, and the bootloader menu.

**Section sources**
- [verify-prime-os.ps1:328-343](file://tests/verify-prime-os.ps1#L328-L343)
- [post-build.sh:43-43](file://buildroot/board/prime-os/post-build.sh#L43-L43)
- [DualBootApp.qml:157-162](file://ui/qml/apps/DualBootApp.qml#L157-L162)

## Dependency Analysis
Key dependencies and relationships:
- build-dualboot-image.sh depends on unpack_bootimg, mkbootimg, aarch64-linux-gnu-gcc, cpio, gzip.
- post-image-android.sh depends on mkbootimg and generated kernel/ramdisk artifacts.
- post-build.sh installs CLI tools and enables systemd units.
- Android runtime scripts depend on getprop, mount, sysctl, and optionally waydroid and prime-drivers.
- DualBootApp.qml interacts with CLI commands and logs state changes.

```mermaid
graph TB
BDI["build-dualboot-image.sh"] --> TOOLS["unpack_bootimg, mkbootimg,<br/>aarch64-linux-gnu-gcc, cpio, gzip"]
PIA["post-image-android.sh"] --> MKIMG["mkbootimg"]
PBS["post-build.sh"] --> TARGET["Target rootfs"]
DRS["prime-runtime-setup.sh"] --> SYS["sysctl, zram, binderfs"]
DAS["prime-android-setup.sh"] --> WAY["waydroid, binderfs"]
DBA["DualBootApp.qml"] --> CLI["prime-dualboot CLI"]
```

**Diagram sources**
- [build-dualboot-image.sh:19-24](file://scripts/build-dualboot-image.sh#L19-L24)
- [post-image-android.sh:28-42](file://buildroot/board/prime-os/post-image-android.sh#L28-L42)
- [post-build.sh:34-67](file://buildroot/board/prime-os/post-build.sh#L34-L67)
- [prime-runtime-setup.sh:14-33](file://android-runtime/prime-runtime-setup.sh#L14-L33)
- [prime-android-setup.sh:10-31](file://android-runtime/prime-android-setup.sh#L10-L31)
- [DualBootApp.qml:157-162](file://ui/qml/apps/DualBootApp.qml#L157-L162)

**Section sources**
- [build-dualboot-image.sh:19-24](file://scripts/build-dualboot-image.sh#L19-L24)
- [post-image-android.sh:28-42](file://buildroot/board/prime-os/post-image-android.sh#L28-L42)
- [post-build.sh:34-67](file://buildroot/board/prime-os/post-build.sh#L34-L67)
- [prime-runtime-setup.sh:14-33](file://android-runtime/prime-runtime-setup.sh#L14-L33)
- [prime-android-setup.sh:10-31](file://android-runtime/prime-android-setup.sh#L10-L31)
- [DualBootApp.qml:157-162](file://ui/qml/apps/DualBootApp.qml#L157-L162)

## Performance Considerations
- BinderFS mounting and Waydroid initialization add startup overhead; ensure binderfs is mounted early during runtime setup.
- zRAM compression algorithm configured to zstd improves multitasking performance on 4–12GB devices.
- Sysctl hardening and BBR tuning can affect network throughput; verify settings via runtime status.
- Framebuffer drawing in prime-bootmenu is lightweight but requires 32-bit pixel format; fallback paths exist for different fb devices.
- Avoid excessive logging in early boot to reduce latency; use serial console sparingly.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Stock image not found: Ensure the correct stock boot.img or init_boot.img path is provided to build-dualboot-image.sh.
- Missing tools: Install unpack_bootimg, mkbootimg, cross-compiler, cpio, and gzip before building.
- Header version mismatch: The script auto-detects header version; override via PRIME_ANDROID_BOOT_HEADER if necessary.
- Android runtime inactive: Verify binderfs mount and Waydroid installation; run prime-android-setup status.
- Driver issues: Run prime-runtime-setup setup to check drivers and apply sysctl hardening.
- Failed Prime OS boots: After three failures, safe mode activates and Android starts; use recover to reset the counter.
- UI logs not updating: Ensure prime-dualboot CLI is installed and boot.cfg exists under /sdcard/PrimeOS.

**Section sources**
- [build-dualboot-image.sh:13-24](file://scripts/build-dualboot-image.sh#L13-L24)
- [prime-android-setup.sh:32-40](file://android-runtime/prime-android-setup.sh#L32-L40)
- [prime-runtime-setup.sh:34-44](file://android-runtime/prime-runtime-setup.sh#L34-L44)
- [DualBootApp.qml:33-52](file://ui/qml/apps/DualBootApp.qml#L33-L52)

## Conclusion
The dual-boot and Android integration provide a robust mechanism to run Prime Harmattan OS alongside Android on supported devices. The prime-bootmenu offers a reliable early-boot chooser, while the Android runtime enables APK execution through Waydroid. Build-time scripts preserve stock Android metadata, and runtime scripts ensure proper initialization of hardware abstractions. The UI and CLI streamline installation, boot selection, and recovery. Following the documented procedures and troubleshooting steps will help maintain system stability and performance across supported devices.

[No sources needed since this section summarizes without analyzing specific files]