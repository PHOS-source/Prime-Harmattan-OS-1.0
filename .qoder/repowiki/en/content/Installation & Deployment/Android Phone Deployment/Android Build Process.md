# Android Build Process

<cite>
**Referenced Files in This Document**
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [config/prime-os.conf](file://config/prime-os.conf)
- [buildroot/configs/prime_os_arm64_android_defconfig](file://buildroot/configs/prime_os_arm64_android_defconfig)
- [buildroot/board/prime-os/post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [android-runtime/prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [android-runtime/prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [android-runtime/device-profiles/generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [android-runtime/device-profiles/google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [android-runtime/device-profiles/motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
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
This document explains the Android build process for Prime Harmattan OS on ARM64 devices. It focuses on the end-to-end workflow driven by scripts/build-android.sh, including kernel fetching, Buildroot setup, image compilation, and output artifacts. It also documents the configuration system, dependency management, cross-compilation requirements, customization points, and troubleshooting guidance for large-scale builds.

## Project Structure
The Android build is orchestrated by a small set of scripts and configuration files:
- scripts/build-android.sh: Main entry point that fetches the latest kernel, prepares Buildroot, applies the ARM64 Android defconfig, and compiles the image.
- scripts/fetch-latest-kernel.sh: Queries kernel.org for the latest stable Linux kernel version and downloads it.
- config/prime-os.conf: Global build/runtime settings such as Buildroot version and default channels.
- buildroot/configs/prime_os_arm64_android_defconfig: Buildroot configuration for ARM64 Android targets.
- buildroot/board/prime-os/post-image-android.sh: Post-image hook that packages kernel, initramfs, and optional DTB into an Android boot image.
- android-runtime/*: Runtime and device profile helpers used after boot to initialize Android compatibility layers and hardware drivers.

```mermaid
graph TB
A["scripts/build-android.sh"] --> B["scripts/fetch-latest-kernel.sh"]
A --> C["config/prime-os.conf"]
A --> D["buildroot/configs/prime_os_arm64_android_defconfig"]
A --> E["buildroot/board/prime-os/post-image-android.sh"]
E --> F["out/android/boot-prime-os.img"]
E --> G["out/android/kernel-Image.gz"]
E --> H["out/android/initramfs.cpio.gz"]
E --> I["out/android/prime-os-rootfs.img"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Core Components
- Build orchestrator: scripts/build-android.sh sets up directories, sources global config, fetches the latest kernel, initializes Buildroot if needed, applies the ARM64 Android defconfig, updates the kernel version, and runs the full Buildroot build with parallel jobs.
- Kernel manager: scripts/fetch-latest-kernel.sh resolves the latest stable kernel from kernel.org and caches the tarball under out/downloads.
- Defconfig: buildroot/configs/prime_os_arm64_android_defconfig defines target architecture (ARM64), toolchain (glibc + C++), systemd init, kernel options, prime-system package, networking stack, graphics/UI components, rootfs formats, overlays, and post-build hooks.
- Post-image packaging: buildroot/board/prime-os/post-image-android.sh copies outputs and optionally creates boot-prime-os.img using mkbootimg with configurable header version and cmdline.
- Runtime helpers: android-runtime/prime-android-setup.sh and prime-runtime-setup.sh manage binderfs, Waydroid initialization, zRAM, PipeWire, camera nodes, sysctl hardening, and device detection.

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

## Architecture Overview
The ARM64 Android build pipeline integrates kernel selection, Buildroot configuration, and image packaging. The flow ensures reproducible builds with a consistent Buildroot release and dynamically selected kernel version.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant BO as "scripts/build-android.sh"
participant KF as "scripts/fetch-latest-kernel.sh"
participant BR as "Buildroot"
participant PI as "post-image-android.sh"
participant OUT as "out/android/"
Dev->>BO : Run ARM64 Android build
BO->>KF : Fetch latest stable kernel
KF-->>BO : Latest kernel version + tarball
BO->>BR : Initialize Buildroot (if missing)
BO->>BR : Apply prime_os_arm64_android_defconfig
BO->>BR : Update kernel version and olddefconfig
BO->>BR : Compile with -j$(nproc)
BR-->>PI : Generate Image.gz, rootfs.cpio.gz, rootfs.ext4
PI->>OUT : Copy artifacts and create boot-prime-os.img
OUT-->>Dev : Artifacts ready
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Detailed Component Analysis

### Build Orchestrator: scripts/build-android.sh
- Sets environment variables for output and build directories.
- Sources global configuration to obtain BUILDROOT_VERSION and other defaults.
- Invokes scripts/fetch-latest-kernel.sh to determine and cache the latest stable kernel.
- Downloads and extracts Buildroot if not present.
- Applies prime_os_arm64_android_defconfig and updates BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE to the fetched kernel version.
- Runs Buildroot with parallel jobs and prints artifact location.

```mermaid
flowchart TD
Start(["Start"]) --> Env["Set ROOT_DIR, OUT_DIR, BR_DIR, BUILD_DIR"]
Env --> SourceCfg["Source config/prime-os.conf"]
SourceCfg --> FetchKernel["Run fetch-latest-kernel.sh"]
FetchKernel --> ReadVersion["Read latest-kernel.version"]
ReadVersion --> CheckBR{"Buildroot exists?"}
CheckBR --> |No| DownloadBR["Download and extract Buildroot"]
CheckBR --> |Yes| ApplyDefconfig["Apply prime_os_arm64_android_defconfig"]
DownloadBR --> ApplyDefconfig
ApplyDefconfig --> UpdateKernel["Update kernel version in .config"]
UpdateKernel --> OldDefconfig["Run olddefconfig"]
OldDefconfig --> Build["make -j$(nproc)"]
Build --> Done(["Artifacts in out/android/"])
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### Kernel Version Management: scripts/fetch-latest-kernel.sh
- Queries kernel.org releases.json for the latest stable moniker.
- Writes the resolved version to out/latest-kernel.version.
- Downloads the corresponding tarball into out/downloads if missing.

```mermaid
flowchart TD
Start(["Start"]) --> Query["Fetch https://www.kernel.org/releases.json"]
Query --> Parse["Parse JSON for 'stable' moniker"]
Parse --> Valid{"Version found?"}
Valid --> |No| Error["Exit with error"]
Valid --> |Yes| WriteVer["Write out/latest-kernel.version"]
WriteVer --> URL["Construct CDN URL"]
URL --> Cache{"Tarball exists?"}
Cache --> |No| Download["Download tarball to out/downloads"]
Cache --> |Yes| End(["Done"])
Download --> End
```

**Diagram sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)

### Buildroot Configuration: buildroot/configs/prime_os_arm64_android_defconfig
Key aspects:
- Target: ARM64 with Cortex-A75/A55 tuning.
- Init: systemd-based rootfs.
- Toolchain: glibc with C++ support; locale purge enabled.
- Kernel: Custom version enabled, uses arch default config, produces Image.gz, includes prime-arm64-android.fragment.
- Packages: prime-system, nftables, unbound, curl, iproute2, wpa_supplicant, iw, mesa3d, qt6, fonts.
- RootFS: cpio.gz and ext4 (1536M).
- Overlays and hooks: rootfs overlay and post-build/post-image scripts.

```mermaid
classDiagram
class Defconfig {
+BR2_aarch64
+BR2_cortex_a75_a55
+BR2_INIT_SYSTEMD
+BR2_TOOLCHAIN_BUILDROOT_GLIBC
+BR2_LINUX_KERNEL
+BR2_LINUX_KERNEL_CUSTOM_VERSION
+BR2_LINUX_KERNEL_IMAGEGZ
+BR2_PACKAGE_PRIME_SYSTEM
+BR2_TARGET_ROOTFS_CPIO_GZIP
+BR2_TARGET_ROOTFS_EXT2_4
+BR2_ROOTFS_OVERLAY
+BR2_ROOTFS_POST_IMAGE_SCRIPT
}
```

**Diagram sources**
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)

**Section sources**
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)

### Post-Image Packaging: buildroot/board/prime-os/post-image-android.sh
- Copies kernel, initramfs, and rootfs images to out/android/.
- Optionally includes a device-specific DTB via PRIME_DEVICE_DTB.
- Uses mkbootimg to produce boot-prime-os.img with configurable header version and cmdline.
- Falls back to raw artifacts if mkbootimg is unavailable.

```mermaid
flowchart TD
Start(["Post-Image Hook"]) --> Locate["Locate Image.gz/Image, rootfs.cpio.gz, rootfs.ext4"]
Locate --> Copy["Copy to out/android/"]
Copy --> DTB{"DTB provided?"}
DTB --> |Yes| AddDTB["Add --dtb flag"]
DTB --> |No| SkipDTB["Skip DTB"]
AddDTB --> MKBOOTIMG{"mkbootimg available?"}
SkipDTB --> MKBOOTIMG
MKBOOTIMG --> |Yes| CreateImg["Create boot-prime-os.img"]
MKBOOTIMG --> |No| RawOnly["Leave raw artifacts"]
CreateImg --> End(["Done"])
RawOnly --> End
```

**Diagram sources**
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### Android Runtime and Device Profiles
- prime-android-setup.sh: Initializes binderfs, installs Waydroid with GAPPS or VANILLA mode, and manages Play Services firewall rules.
- prime-runtime-setup.sh: Detects hardware, mounts binderfs, configures zRAM, ensures runtime directories, audits drivers, applies sysctl hardening, and reports status.
- Device profiles define GPU stacks, Wi-Fi/BT drivers, audio/camera backends, AVB flags, dual-boot modes, and notes for specific devices.

```mermaid
graph TB
subgraph "Runtime Setup"
PAS["prime-android-setup.sh"]
PRS["prime-runtime-setup.sh"]
end
subgraph "Device Profiles"
GAP["generic-arm64-gki.conf"]
GPX["google-pixel.conf"]
MOTO["motorola-signature-27.conf"]
end
PAS --> PRS
PRS --> GAP
PRS --> GPX
PRS --> MOTO
```

**Diagram sources**
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

**Section sources**
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

## Dependency Analysis
- scripts/build-android.sh depends on:
  - scripts/fetch-latest-kernel.sh for kernel resolution and caching.
  - config/prime-os.conf for BUILDROOT_VERSION and defaults.
  - buildroot/configs/prime_os_arm64_android_defconfig for target configuration.
  - buildroot/board/prime-os/post-image-android.sh for final packaging.
- buildroot dependencies include:
  - Linux kernel source (custom version).
  - System packages: prime-system, nftables, unbound, curl, iproute2, wpa_supplicant, iw, mesa3d, qt6, fonts.
  - RootFS formats: cpio.gz and ext4.
- Runtime dependencies:
  - binderfs mount.
  - Waydroid binary and container service.
  - Hardware drivers and firmware (GPU, Wi-Fi/BT, camera).
  - PipeWire audio backend and sysctl hardening.

```mermaid
graph TB
BO["scripts/build-android.sh"] --> KF["scripts/fetch-latest-kernel.sh"]
BO --> CFG["config/prime-os.conf"]
BO --> DEF["buildroot/configs/prime_os_arm64_android_defconfig"]
BO --> PI["buildroot/board/prime-os/post-image-android.sh"]
DEF --> KRN["Linux Kernel"]
DEF --> PKGS["System Packages"]
PI --> ART["out/android artifacts"]
RT["android-runtime/*"] --> HW["Hardware Drivers & Firmware"]
RT --> WAY["Waydroid Runtime"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

## Performance Considerations
- Parallel builds: scripts/build-android.sh uses -j$(nproc) to maximize CPU utilization during the Buildroot compile step.
- Kernel caching: scripts/fetch-latest-kernel.sh caches tarballs in out/downloads to avoid repeated network transfers.
- Buildroot reuse: If the Buildroot directory already exists, subsequent builds skip download and extraction.
- Minimal rootfs: The defconfig enables locale purge and selects only required packages to reduce build time and image size.
- Post-image optimization: post-image-android.sh avoids unnecessary work when mkbootimg is missing and relies on raw artifacts.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Network failures while fetching kernel or Buildroot:
  - Ensure internet access to kernel.org and buildroot.org.
  - Verify proxy settings if behind corporate networks.
  - Check out/downloads for cached tarballs and retry failed downloads.
- mkbootimg not installed:
  - Install mkbootimg to generate boot-prime-os.img; otherwise, raw artifacts will be copied to out/android/.
- Missing binderfs or Waydroid:
  - Run android-runtime/prime-android-setup.sh init to mount binderfs and initialize Waydroid.
  - Use enable-play-services to allow Google services through the firewall and start the Waydroid container.
- Driver or hardware issues:
  - Run android-runtime/prime-runtime-setup.sh setup to audit drivers, configure zRAM, apply sysctl hardening, and ensure runtime directories exist.
  - Review device profiles for correct GPU, Wi-Fi/BT, and camera backends.
- Kernel version mismatch:
  - scripts/build-android.sh updates BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE automatically; verify out/latest-kernel.version and re-run olddefconfig if needed.

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [android-runtime/prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [android-runtime/prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

## Conclusion
The ARM64 Android build for Prime Harmattan OS is streamlined through a focused set of scripts and configurations. The orchestrator coordinates kernel fetching, Buildroot initialization, and image packaging, while device profiles and runtime helpers ensure proper hardware integration and Android compatibility. By leveraging parallel builds, kernel caching, and minimal rootfs selections, the pipeline remains efficient for large-scale development.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Environment Setup Prerequisites
- Required tools:
  - bash, curl, python3, tar, make.
  - mkbootimg for creating boot-prime-os.img.
- Network access:
  - kernel.org and buildroot.org for downloading sources.
- Disk space:
  - Sufficient space for Buildroot, kernel sources, and output artifacts.

[No sources needed since this section provides general guidance]

### Customizing the Build Process
- Change Buildroot version:
  - Edit config/prime-os.conf to update BUILDROOT_VERSION.
- Adjust kernel channel or fragment:
  - Modify config/prime-os.conf KERNEL_CHANNEL and KERNEL_CONFIG_FRAGMENT.
- Override boot image parameters:
  - Set PRIME_ANDROID_BOOT_HEADER and PRIME_ANDROID_CMDLINE before running scripts/build-android.sh.
- Include device-specific DTB:
  - Export PRIME_DEVICE_DTB pointing to a valid DTB file.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/board/prime-os/post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### Adding Device-Specific Configurations
- Create a new device profile under android-runtime/device-profiles/ following existing patterns.
- Define fields such as DEVICE_FAMILY, SOC_VENDOR, ARCH, BOOT_HEADER_VERSION, RAMDISK_PARTITION, STORAGE_DRIVER, GPU_STACK, WIFI_DRIVER, BT_DRIVER, DISPLAY_REFRESH_HZ, ANDROID_RUNTIME, ARM32_TRANSLATION, BINDER_DEV, AUDIO_BACKEND, CAMERA_BACKEND, AVB_FLAGS, DUALBOOT_MODES, and NOTES.
- Reference the profile in runtime setup workflows to select appropriate drivers and backends.

**Section sources**
- [android-runtime/device-profiles/generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [android-runtime/device-profiles/google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [android-runtime/device-profiles/motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)