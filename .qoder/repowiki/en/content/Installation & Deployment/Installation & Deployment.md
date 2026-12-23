# Installation & Deployment

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [Makefile](file://Makefile)
- [config/prime-os.conf](file://config/prime-os.conf)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [scripts/flash-infinix-smart20.ps1](file://scripts/flash-infinix-smart20.ps1)
- [scripts/sign-os.sh](file://scripts/sign-os.sh)
- [buildroot/board/prime-os/post-image.sh](file://buildroot/board/prime-os/post-image.sh)
- [dualboot/prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [android-runtime/prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [android-runtime/device-profiles/google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [docs/ANDROID_AND_INFINIX_SMART_20.md](file://docs/ANDROID_AND_INFINIX_SMART_20.md)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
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
10. [Appendices](#appendices)

## Introduction
This document provides comprehensive installation and deployment guidance for Prime Harmattan OS across x86_64 desktop systems, ARM64 Android phones (including Infinix Smart 20), and virtual machines via QEMU. It covers building from source (kernel compilation, Buildroot rootfs generation, ISO creation), Android device detection and flashing, dual-boot setup, signing procedures, update mechanisms, recovery options, hardware requirements, driver considerations, post-installation configuration, troubleshooting, performance tuning, and validation steps.

## Project Structure
Prime Harmattan OS is organized into clearly separated layers:
- Build orchestration and targets are defined at the top-level Makefile.
- Global build/runtime settings live in config/prime-os.conf.
- Kernel configuration fragments enable hardening, networking, graphics, storage, and Android runtime features per target.
- Buildroot external tree integrates the OS packages, overlays, and post-build hooks to produce ISOs or Android images.
- Scripts automate kernel fetching, image building, dual-boot repacking, device detection, flashing, and verification.
- Dual-boot components provide a framebuffer-based chooser and initramfs switcher.
- Documentation and tests validate correctness and guide users.

```mermaid
graph TB
A["Top-level Makefile"] --> B["scripts/build-os.sh"]
A --> C["scripts/build-android.sh"]
A --> D["scripts/build-dualboot-image.sh"]
B --> E["config/prime-os.conf"]
C --> E
B --> F["buildroot/board/prime-os/post-image.sh"]
C --> G["out/android/*"]
D --> H["dualboot/prime-bootmenu.c"]
I["android-runtime/prime-device-detect.sh"] --> J["device profiles"]
K["config/kernel/prime-x86_64.fragment"] --> B
L["docs/ANDROID_AND_INFINIX_SMART_20.md"] --> C
M["tests/verify-prime-os.ps1"] --> A
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

## Core Components
- Top-level build targets: fetch-kernel, build-lists, build, build-android, build-dualboot, system, install-system, test-system, test-firewall, run, clean.
- Global configuration: OS identity, kernel channel, kernel fragment selection, Buildroot version, firewall defaults, UI shell and style.
- x86_64 ISO builder: resolves latest stable kernel, downloads Buildroot if missing, configures defconfig, injects kernel version, builds kernel + rootfs, and produces prime-os.iso.
- ARM64 Android builder: same flow as x86_64 but targets ARM64 Android with outputs under out/android/.
- Dual-boot image repacker: unpacks stock boot/init_boot, preserves header metadata, compiles static prime-bootmenu, packs new ramdisk, and rebuilds image for v2/v3/v4 headers.
- Device detection: selects best profile based on brand/model/SOC/ABIs; supports Pixel, Motorola Signature 27, and generic ARM64 GKI.
- Flashing helper: validates tools, checks fastboot device, optionally patches vbmeta, flashes boot image, and reboots.
- Signing utility: creates RSA-4096 SHA-256 detached signatures using configured key/cert paths.

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [scripts/sign-os.sh:1-30](file://scripts/sign-os.sh#L1-L30)

## Architecture Overview
The build pipeline integrates kernel resolution, Buildroot configuration, rootfs assembly, and image packaging. For Android targets, it additionally repacks boot/init_boot images and supports dual-boot menu integration.

```mermaid
flowchart TD
Start(["Start"]) --> FetchKernel["Fetch latest stable kernel"]
FetchKernel --> GetBuildroot["Download/Cache Buildroot"]
GetBuildroot --> ConfigureDefconfig["Configure defconfig<br/>x86_64 or arm64-android"]
ConfigureDefconfig --> InjectKernelVersion["Inject BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE"]
InjectKernelVersion --> BuildRootfs["Build kernel + rootfs"]
BuildRootfs --> PostImageHook{"Target type?"}
PostImageHook --> |x86_64| CopyISO["Copy rootfs.iso9660 -> out/prime-os.iso"]
PostImageHook --> |Android| PackageAndroid["Package out/android/*"]
CopyISO --> Done(["Done"])
PackageAndroid --> Done
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)

## Detailed Component Analysis

### x86_64 Desktop and VM Build (ISO)
- Prerequisites: Linux or WSL2 Ubuntu with required toolchain and utilities.
- Steps:
  - Install dependencies and optional WSL2/QEMU setup scripts.
  - Run make build to compile the latest mainline kernel and Buildroot rootfs, producing out/prime-os.iso.
  - Boot in QEMU via scripts/run-qemu.ps1 or make run.
- Kernel fragment enables nftables, DRM/KMS, virtio, storage, sound, USB, Wi-Fi/BT, and performance features like zRAM and BBR.

```mermaid
sequenceDiagram
participant User as "User"
participant Make as "Makefile"
participant Script as "scripts/build-os.sh"
participant BR as "Buildroot"
participant Hook as "post-image.sh"
User->>Make : make build
Make->>Script : invoke build-os.sh
Script->>Script : fetch-latest-kernel.sh
Script->>BR : configure defconfig + inject kernel version
BR-->>Script : build kernel + rootfs
Script->>Hook : post-image hook
Hook-->>User : out/prime-os.iso ready
```

**Diagram sources**
- [Makefile:40-42](file://Makefile#L40-L42)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)

### ARM64 Android Phone Build and Flashing (Infinix Smart 20)
- Hardware requirements include aarch64 CPU, sufficient RAM/storage, unlockable bootloader, and mainline kernel support or vendor DTB.
- Build steps:
  - Install Android Platform Tools and build ARM64 image with make build-android.
  - Optionally supply PRIME_DEVICE_DTB for device-specific DTB.
  - Outputs include boot-prime-os.img and prime-os-rootfs.img under out/android/.
- Flashing workflow:
  - Unlock bootloader and back up stock boot.img and vbmeta.img.
  - Use scripts/flash-infinix-smart20.ps1 with -DryRun first, then flash vbmeta and boot image.
  - Reboot into Prime OS.

```mermaid
flowchart TD
A["make build-android"] --> B["Resolve kernel + Buildroot"]
B --> C["Configure arm64-android defconfig"]
C --> D["Build kernel + rootfs"]
D --> E["Produce out/android/*"]
E --> F["Unlock bootloader"]
F --> G["Flash vbmeta (optional)"]
G --> H["Flash boot-prime-os.img"]
H --> I["Reboot into Prime OS"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [docs/ANDROID_AND_INFINIX_SMART_20.md:22-93](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L22-L93)

**Section sources**
- [docs/ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)

### Dual-Boot Setup and Chooser
- The dual-boot manager uses a small static binary (prime-bootmenu.c) compiled into an initramfs that presents a framebuffer menu with Volume Up/Down and Power controls.
- build-dualboot-image.sh unpacks stock boot/init_boot, preserves header_version, page size, os_version, os_patch_level, and cmdline, and repacks with a new ramdisk containing the chooser and init script.
- On devices, copy prime-os-rootfs.img to /sdcard/PrimeOS and use push-and-setup-dualboot.ps1 to install the hook and chooser.

```mermaid
classDiagram
class BuildDualboot {
+unpack_stock_image()
+preserve_header_metadata()
+compile_prime_bootmenu()
+pack_ramdisk()
+repack_mkbootimg()
}
class PrimeBootmenu {
+draw_menu()
+read_input()
+select_os()
+exit_code()
}
class InitRamdisk {
+init()
+switch_root()
+run_android_init()
}
BuildDualboot --> PrimeBootmenu : "compiles"
BuildDualboot --> InitRamdisk : "packages"
```

**Diagram sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [dualboot/prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:69-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L69-L84)

### Device Detection and Profiles
- prime-device-detect.sh reads brand, model, SOC, and ABIs to select the best profile: google-pixel.conf, motorola-signature-27.conf, or generic-arm64-gki.conf.
- Profiles define architecture, boot header version, storage/GPU/Wi-Fi/BT drivers, audio/camera backends, AVB flags, and dual-boot modes.

```mermaid
flowchart TD
Detect["Detect brand/model/SOC/ABIs"] --> Match{"Match known device?"}
Match --> |Pixel| ProfileA["google-pixel.conf"]
Match --> |Motorola| ProfileB["motorola-signature-27.conf"]
Match --> |Other| ProfileC["generic-arm64-gki.conf"]
ProfileA --> Apply["Apply drivers/backends/flags"]
ProfileB --> Apply
ProfileC --> Apply
```

**Diagram sources**
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)

**Section sources**
- [android-runtime/prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)

### Signing Procedures for Distribution
- scripts/sign-os.sh signs an image file with RSA-4096 SHA-256 using a private key and certificate path.
- Usage: provide image path and optional signature output path; verify with openssl using the public key extracted from the certificate.

```mermaid
flowchart TD
Start(["sign-os.sh"]) --> CheckArgs["Validate arguments"]
CheckArgs --> LocateKey["Locate KEY and CERT"]
LocateKey --> Sign["openssl dgst -sha256 -sign KEY -out SIG IMAGE"]
Sign --> VerifyHint["Print verification command"]
VerifyHint --> End(["Done"])
```

**Diagram sources**
- [scripts/sign-os.sh:1-30](file://scripts/sign-os.sh#L1-L30)

**Section sources**
- [scripts/sign-os.sh:1-30](file://scripts/sign-os.sh#L1-L30)

### Update Mechanisms and Recovery Options
- Updates can be applied by rebuilding images and flashing partitions (vbmeta/boot/init_boot) or by replacing rootfs images on device storage for dual-boot scenarios.
- Recovery options include:
  - Re-flashing stock firmware backups (boot.img/init_boot.img and vbmeta.img).
  - Using the dual-boot menu’s Recovery option for emergency shell access.
  - Safe mode behavior after three failed Prime OS boots automatically starts Android.

**Section sources**
- [docs/ANDROID_AND_INFINIX_SMART_20.md:86-93](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L86-L93)
- [dualboot/prime-bootmenu.c:104-151](file://dualboot/prime-bootmenu.c#L104-L151)

## Dependency Analysis
- Buildroot integration:
  - External tree defines package inclusion and board hooks.
  - post-image.sh copies generated ISO to out/prime-os.iso.
- Kernel configuration:
  - x86_64 fragment enables nftables, DRM/KMS, virtio, storage, sound, USB, Wi-Fi/BT, and performance features.
- Android build:
  - Uses arm64-android defconfig and outputs artifacts under out/android/.
- Verification:
  - tests/verify-prime-os.ps1 asserts presence and correctness of core files, configs, and behaviors.

```mermaid
graph TB
BRExt["buildroot external tree"] --> Defcfg["defconfigs"]
BRExt --> Hooks["board hooks"]
Hooks --> ISO["out/prime-os.iso"]
KernelFrag["kernel fragments"] --> BRBuild["Buildroot kernel build"]
BRBuild --> Rootfs["rootfs image"]
Rootfs --> ISO
AndroidDefcfg["arm64-android defconfig"] --> AndroidOut["out/android/*"]
Verify["tests/verify-prime-os.ps1"] --> Checks["File/config assertions"]
```

**Diagram sources**
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

**Section sources**
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)

## Performance Considerations
- Kernel-level optimizations:
  - Preemptible kernel, NO_HZ_IDLE, autogroup scheduling, transparent huge pages, zRAM with ZSTD compression, TCP BBR default congestion control.
- Storage and filesystems:
  - ext4, f2fs, overlayfs, exfat, btrfs, squashfs, iso9660, tmpfs, devtmpfs.
- Graphics and input:
  - DRM/KMS, fbdev emulation, virtio GPU, Bochs, simpledrm, evdev multitouch.
- Networking:
  - nftables, netfilter, connection tracking, owner match for DNS guard enforcement.
- System hardening:
  - Stack protector strong, strict kernel/module RWX, ASLR, hardened usercopy, fortify source.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- adb/fastboot connectivity:
  - Ensure data cable, enable USB debugging, accept prompts on device.
- Preview issues:
  - Serve project root folder, not preview/, to load assets correctly.
- Camera/mic permissions:
  - Allow permissions in browser and use http://127.0.0.1 or https.
- Phone won’t boot after custom boot/init_boot:
  - Re-flash backed-up stock vbmeta.img and boot/init_boot.img.
- Split APK failures:
  - Use adb install-multiple base.apk split_config.*.apk.
- Minecraft x86 APK on ARM64 phones:
  - Provide arm64-v8a/armeabi-v7a build; bundled file only has lib/x86/.
- Dual-boot looped back to Android:
  - Safe mode after 3 failed boots; check logs and status with prime-dualboot.

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Conclusion
Prime Harmattan OS provides a complete, privacy-focused Linux distribution with a modern Harmattan UI and robust firewall. The build system supports x86_64 ISO creation, ARM64 Android image generation, and dual-boot integration. With clear flashing workflows, device detection, signing utilities, and comprehensive verification, deployments across desktops, phones, and VMs are streamlined. Follow hardware requirements, driver notes, and troubleshooting steps to ensure successful installations and reliable operation.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Hardware Requirements Summary
- x86_64 desktop/VM:
  - Standard PC hardware; QEMU requires virtio GPU, storage, and network drivers enabled in kernel fragment.
- ARM64 Android phones:
  - aarch64 CPU, minimum 2 GB RAM (recommended 3–4 GB+), 4 GB free storage (recommended 8 GB+), unlockable bootloader, mainline kernel support or vendor DTB.
- Infinix Smart 20 specifics:
  - MediaTek Helio G81 Ultimate; display/Wi-Fi/modem may require stock DTB or vendor kernel source with kernel fragment applied.

**Section sources**
- [docs/ANDROID_AND_INFINIX_SMART_20.md:3-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L3-L36)

### Post-Installation Configuration
- Set next boot target with prime-dualboot (next prime|android).
- Check drivers and mounts with prime-drivers check and review /etc/fstab.
- Configure firewall policy and company toggles in firewall/etc/prime-firewall.conf and allowlist.
- Customize UI theme/layout in ui/qml/theme/HarmattanTheme.qml and ui/qml/main.qml.

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:153-175](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L153-L175)
- [README.md:76-83](file://README.md#L76-L83)

### Validation Steps
- Run PowerShell verification suite: tests/verify-prime-os.ps1.
- Inside Linux/WSL2:
  - bash scripts/check-errors.sh
  - make test-firewall
  - make test-system

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-282](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L282)
- [tests/verify-prime-os.ps1:1-790](file://tests/verify-prime-os.ps1#L1-L790)