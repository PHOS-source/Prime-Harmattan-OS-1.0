# Android Phone Deployment

<cite>
**Referenced Files in This Document**
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/flash-android.sh](file://scripts/flash-android.sh)
- [scripts/flash-infinix-smart20.ps1](file://scripts/flash-infinix-smart20.ps1)
- [scripts/build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [android-runtime/prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [android-runtime/prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [android-runtime/device-profiles/generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [android-runtime/device-profiles/google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [android-runtime/device-profiles/motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [config/kernel/prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [dualboot/prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [docs/ANDROID_AND_INFINIX_SMART_20.md](file://docs/ANDROID_AND_INFINIX_SMART_20.md)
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
This document explains how to build, deploy, and run Prime Harmattan OS on ARM64 Android phones, with a focus on the Infinix Smart 20. It covers:
- Building the ARM64 Android image using scripts/build-android.sh
- Device detection and profile selection
- Flashing procedures for generic devices and Infinix Smart 20
- Android runtime integration via Waydroid and BinderFS
- Dual-boot setup with an on-screen boot menu
- Recovery mechanisms and safe mode behavior
- Device-specific requirements, bootloader unlocking, partition layouts, and driver considerations
- Troubleshooting, performance tuning, and battery life guidance

## Project Structure
The Android phone deployment workflow spans build scripts, device profiles, kernel configuration fragments, dual-boot components, and documentation. The key areas are:
- Build pipeline for ARM64 Android images
- Device detection and profile resolution
- Flash helpers for Linux/WSL2 and Windows PowerShell
- Android runtime initialization and status reporting
- Dual-boot image repacking and framebuffer-based boot chooser
- Kernel feature flags required for networking, storage, display, and input

```mermaid
graph TB
A["scripts/build-android.sh"] --> B["out/android/* artifacts"]
C["scripts/flash-android.sh"] --> D["fastboot (Linux/WSL2)"]
E["scripts/flash-infinix-smart20.ps1"] --> F["fastboot (Windows)"]
G["android-runtime/prime-device-detect.sh"] --> H["device-profiles/*.conf"]
I["android-runtime/prime-android-setup.sh"] --> J["Waydroid + BinderFS"]
K["scripts/build-dualboot-image.sh"] --> L["boot-dualboot-prime-os.img / init_boot-dualboot-prime-os.img"]
M["dualboot/prime-bootmenu.c"] --> N["Framebuffer + Volume Keys"]
O["config/kernel/prime-arm64-android.fragment"] --> P["Kernel features"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)

## Core Components
- ARM64 Android build script: fetches latest kernel, downloads Buildroot if needed, configures and builds the ARM64 Android target, and outputs artifacts under out/android/.
- Device detection script: reads device properties and selects a matching device profile from android-runtime/device-profiles/.
- Android runtime setup script: mounts BinderFS, initializes Waydroid (GAPPS or VANILLA), and reports status.
- Flash helpers:
  - scripts/flash-android.sh for Linux/WSL2
  - scripts/flash-infinix-smart20.ps1 for Windows, including AVB patching and confirmation prompts
- Dual-boot image builder: unpacks stock boot/init_boot, preserves metadata, injects prime-bootmenu into the ramdisk, and rebuilds the image.
- Boot menu program: renders a framebuffer UI, listens to volume keys and power button, supports safe mode after repeated failures, and returns exit codes to the init script.
- Kernel fragment: enables nftables, binderfs, DRM/FB, input, storage, GPU, Wi-Fi/BT, camera, and performance options.

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Architecture Overview
The deployment architecture integrates build-time artifact generation, device-specific profile selection, runtime initialization, and flashing workflows.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Build as "build-android.sh"
participant Out as "out/android/"
participant Fastboot as "fastboot"
participant Phone as "Android Phone"
participant Runtime as "prime-android-setup.sh"
participant Profiles as "device-profiles/*.conf"
Dev->>Build : Run ARM64 Android build
Build-->>Out : Produce boot-prime-os.img and rootfs
Dev->>Fastboot : flash vbmeta (optional) and boot image
Fastboot->>Phone : Flash partitions and reboot
Phone->>Runtime : Initialize Android compatibility layer
Runtime->>Profiles : Select best profile
Runtime-->>Dev : Status (BinderFS, Waydroid, GMS mode)
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

## Detailed Component Analysis

### ARM64 Android Build Process
The build script automates fetching the latest kernel version, downloading Buildroot if missing, configuring the ARM64 Android defconfig, injecting the selected kernel version, and building the image. Outputs include the boot image and rootfs under out/android/.

```mermaid
flowchart TD
Start(["Start build-android.sh"]) --> FetchKernel["Fetch latest kernel version"]
FetchKernel --> CheckBR{"Buildroot present?"}
CheckBR --> |No| DownloadBR["Download and extract Buildroot"]
CheckBR --> |Yes| Configure["Configure prime_os_arm64_android_defconfig"]
DownloadBR --> Configure
Configure --> InjectKernel["Inject BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE"]
InjectKernel --> Olddefconfig["Run olddefconfig"]
Olddefconfig --> Build["Build with make -j$(nproc)"]
Build --> Artifacts["Artifacts in out/android/"]
Artifacts --> End(["Done"])
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)

### Device Detection and Profile Selection
Device detection gathers brand, model, SoC, and ABI information, then maps to a profile:
- Google Pixel family -> google-pixel.conf
- Motorola Signature 27 -> motorola-signature-27.conf
- Generic ARM64 GKI -> generic-arm64-gki.conf

```mermaid
flowchart TD
Detect["Read device properties"] --> BrandModel["brand + model"]
BrandModel --> Match{"Match known brands/models"}
Match --> |Pixel/Google| PixelProfile["google-pixel.conf"]
Match --> |Motorola/Signature 27| MotoProfile["motorola-signature-27.conf"]
Match --> |Other| GenericProfile["generic-arm64-gki.conf"]
PixelProfile --> Output["Print profile and path"]
MotoProfile --> Output
GenericProfile --> Output
```

**Diagram sources**
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

**Section sources**
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

### Android Runtime Integration
The runtime setup script initializes the Android compatibility layer by mounting BinderFS and initializing Waydroid with either GAPPS or VANILLA based on PRIME_GMS_MODE. It also provides a status command to report active components.

```mermaid
sequenceDiagram
participant User as "User"
participant Setup as "prime-android-setup.sh"
participant Binder as "/dev/binderfs"
participant Waydroid as "waydroid"
participant Firewall as "prime-firewall"
User->>Setup : Run init
Setup->>Binder : Mount binderfs
alt GMS Mode = gapps
Setup->>Waydroid : waydroid init -s GAPPS -f
else GMS Mode = vanilla
Setup->>Waydroid : waydroid init -s VANILLA -f
end
User->>Setup : Run enable-play-services
Setup->>Firewall : disable-company google
Setup->>Waydroid : start container service
User->>Setup : Run status
Setup-->>User : Report API range, GMS mode, BinderFS state
```

**Diagram sources**
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

### Flashing Procedures

#### Generic Devices (Linux/WSL2)
The helper checks fastboot availability, lists connected devices, optionally patches vbmeta, and attempts a temporary boot first. If fastboot boot is unsupported by the bootloader, it instructs to flash the boot partition.

```mermaid
flowchart TD
Start(["flash-android.sh"]) --> CheckFastboot{"fastboot installed?"}
CheckFastboot --> |No| ExitErr["Exit with error"]
CheckFastboot --> |Yes| ListDevices["fastboot devices"]
ListDevices --> HasVbmeta{"vbmeta provided?"}
HasVbmeta --> |Yes| PatchVbmeta["fastboot --disable-verity --disable-verification flash vbmeta"]
HasVbmeta --> |No| SkipVbmeta["Skip vbmeta patch"]
PatchVbmeta --> TryBoot["fastboot boot boot-prime-os.img"]
SkipVbmeta --> TryBoot
TryBoot --> MediaTekNote{"MediaTek limitation?"}
MediaTekNote --> |Yes| FlashBoot["Use fastboot flash boot instead"]
MediaTekNote --> |No| Reboot["Reboot into Prime OS"]
```

**Diagram sources**
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)

**Section sources**
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)

#### Infinix Smart 20 (Windows PowerShell)
The PowerShell script verifies prerequisites, performs a dry-run option, prompts for backup confirmation, patches vbmeta if available, flashes the boot image, and reboots.

```mermaid
flowchart TD
Start(["flash-infinix-smart20.ps1"]) --> CheckTools{"fastboot/adb present?"}
CheckTools --> |No| ExitErr["Install Platform Tools"]
CheckTools --> |Yes| CheckBootImg{"boot-prime-os.img exists?"}
CheckBootImg --> |No| ExitErr["Build ARM64 Android target first"]
CheckBootImg --> |Yes| DryRun{"-DryRun?"}
DryRun --> |Yes| Preview["Preview commands and exit"]
DryRun --> |No| Confirm["Prompt user to confirm backup and unlock"]
Confirm --> |No| Abort["Abort safely"]
Confirm --> |Yes| VbmetaCheck{"stock-vbmeta.img present?"}
VbmetaCheck --> |Yes| PatchVbmeta["fastboot --disable-verity --disable-verification flash vbmeta"]
VbmetaCheck --> |No| WarnVbmeta["Warn about AVB2.0 and skip patch"]
PatchVbmeta --> FlashBoot["fastboot flash boot boot-prime-os.img"]
WarnVbmeta --> FlashBoot
FlashBoot --> Reboot["fastboot reboot"]
```

**Diagram sources**
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)

**Section sources**
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)

### Dual-Boot Setup and Recovery Mechanisms
Dual-boot support repacks the stock boot or init_boot image with a custom initramfs containing prime-bootmenu. The menu provides choices for Prime OS, Android, recovery shell, and power off, with safe mode behavior after repeated failures.

```mermaid
classDiagram
class PrimeBootMenu {
+fb_init()
+fb_draw_menu()
+open_input_devices()
+main()
}
class InitScript {
+set_env(PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, PRIME_FAILS)
+launch(PrimeOS|Android|Shell|PowerOff)
}
class DualBootBuilder {
+unpack_stock_image()
+preserve_metadata()
+inject_ramdisk()
+repack_image()
}
PrimeBootMenu --> InitScript : "exit code selects OS"
DualBootBuilder --> PrimeBootMenu : "compiles and includes binary"
```

**Diagram sources**
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

Key behaviors:
- Timeout defaults to 8 seconds; configurable via PRIME_TIMEOUT
- Safe mode activates after three failed Prime OS boots, defaulting to Android
- Input handling supports keyboard shortcuts and evdev volume/power keys
- Exit codes map to OS selection for the init script

**Section sources**
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:96-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L96-L131)

### Device-Specific Requirements and Driver Considerations
- CPU architecture must be aarch64; recommended ARMv8.2-A or newer
- RAM minimum 2 GB; recommended 3–4 GB+ for Qt6/Wayland and Unbound
- Storage minimum 4 GB; recommended 8 GB+
- Display requires framebuffer or DRM-KMS panel with evdev multitouch
- Bootloader must be unlockable via fastboot; financing/MDM locks may block unlocking
- Kernel must include nftables, owner match, devtmpfs, and evdev
- For MediaTek devices without full mainline support, supply extracted stock .dtb or compile with device vendor kernel source and apply the ARM64 Android fragment

Driver notes per profile:
- Generic ARM64 GKI: Vulkan Mesa LLVMPipe, cfg80211/mac80211, btusb/hci_uart, pipewire-alsa, v4l2
- Google Pixel: Panthor/Panfrost/Angle Vulkan, brcmfmac, hci_bcm, pipewire-alsa-sof, v4l2-libcamera
- Motorola Signature 27: auto-adreno-mali-vulkan, ath11k/mt7921e, hci_qca/hci_mtk, libndk_translation/libhoudini

**Section sources**
- [docs/ANDROID_AND_INFINIX_SMART_20.md:1-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L36)
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Partition Layouts and Boot Images
- Generic ARM64 GKI uses boot header version 3 and boot partition for ramdisk
- Google Pixel uses header version 4 and init_boot partition for ramdisk (Pixel 7+)
- Motorola Signature 27 uses header version 4 and init_boot partition
- Dual-boot image builder preserves original header version, page size, OS version, patch level, and cmdline when supported

**Section sources**
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [scripts/build-dualboot-image.sh:33-97](file://scripts/build-dualboot-image.sh#L33-L97)

## Dependency Analysis
The Android phone deployment depends on external tools and system capabilities:
- fastboot and adb for device communication
- unpack_bootimg, mkbootimg, cpio, gzip for dual-boot image repacking
- aarch64-linux-gnu-gcc for compiling prime-bootmenu statically
- Waydroid for Android runtime compatibility
- BinderFS for IPC between Prime OS and Android runtime
- Kernel features for networking, storage, display, input, GPU, Wi-Fi/BT, and camera

```mermaid
graph TB
Tools["External Tools<br/>fastboot, adb, unpack_bootimg, mkbootimg, cpio, gzip, gcc"] --> Build["Build Pipeline"]
Kernel["Kernel Fragment<br/>nftables, binderfs, DRM, input, storage, GPU, Wi-Fi/BT"] --> Runtime["Runtime & Drivers"]
Profiles["Device Profiles"] --> Runtime
Runtime["Waydroid + BinderFS"] --> Apps["Android Apps"]
Build --> Artifacts["out/android/*"]
Artifacts --> Flash["Flash Helpers"]
Flash --> Device["Android Phone"]
```

**Diagram sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

## Performance Considerations
- Enable zRAM with ZSTD compression for improved memory efficiency on low-RAM devices
- Use BBR congestion control for better network throughput
- Set CPU frequency governor to schedutil for dynamic scaling
- Prefer mainline DRM/KMS drivers where available; otherwise use device vendor kernels with proper DTB
- Ensure nftables and owner match are enabled for efficient firewall filtering
- Optimize audio backend (pipewire-alsa or pipewire-alsa-sof) based on device capabilities
- Avoid unnecessary GPU stacks; select appropriate stack per profile (Mesa LLVMPipe vs Panthor/Panfrost/Angle)

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- fastboot not found: Install Android Platform Tools on Windows or android-tools-fastboot on Linux/WSL2
- Boot image missing: Build the ARM64 Android target before flashing
- MediaTek fastboot boot disabled: Use fastboot flash boot instead of fastboot boot
- AVB verity blocking boot: Provide stock vbmeta.img and patch with --disable-verity --disable-verification
- Display/Wi-Fi/modem bring-up: Supply extracted stock .dtb or compile with device vendor kernel and apply the ARM64 Android fragment
- Dual-boot fails repeatedly: Safe mode triggers after three failures; Android starts automatically; inspect logs and verify kernel features
- Waydroid not initialized: Ensure waydroid package is installed in rootfs and BinderFS is mounted
- Google Play Services blocked: Use enable-play-services to allow scoped endpoints in Prime Firewall

**Section sources**
- [scripts/flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:31-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L31-L36)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:110-112](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L110-L112)

## Conclusion
Prime Harmattan OS on ARM64 Android phones combines a robust build pipeline, device-aware profile selection, flexible flashing helpers, and a dual-boot mechanism that preserves stock Android while enabling a native Linux experience. Proper kernel configuration, device-specific drivers, and careful bootloader handling are essential for reliable deployment. With the provided scripts and documentation, users can build, flash, and operate Prime OS on supported devices such as the Infinix Smart 20, while maintaining the ability to recover or revert to stock firmware.

[No sources needed since this section summarizes without analyzing specific files]