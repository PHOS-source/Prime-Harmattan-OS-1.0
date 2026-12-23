# Runtime Setup Process

<cite>
**Referenced Files in This Document**
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [README.md](file://android-runtime/README.md)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
- [ApkRunner.qml](file://ui/qml/apps/apk/ApkRunner.qml)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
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
This document explains the Android runtime setup process for Prime Harmattan OS, focusing on how the system prepares an Android compatibility layer and runtime environment for APK execution. It covers:
- Initial compatibility layer installation and dependency resolution via `prime-android-setup.sh`.
- Runtime library configuration, sandbox preparation, and communication channel setup via `prime-runtime-setup.sh`.
- Step-by-step procedures, configuration options, environment variables, and post-installation verification.
- Common failures, permission requirements, and recovery procedures.

The Android runtime uses Waydroid to run Android 7 through Android 17 apps alongside native Linux applications. The scripts integrate with device detection, driver profiles, firewall policies, and system services to provide a consistent experience across devices such as Google Pixel and Motorola Signature 27.

## Project Structure
The Android runtime setup is implemented under `android-runtime/` and integrates with device profiles, system build steps, and UI wrappers:
- `prime-android-setup.sh`: Initializes the Android compatibility layer (Waydroid), mounts binderfs, and optionally enables Google Play Services connectivity.
- `prime-runtime-setup.sh`: Bootstraps runtime components including binderfs, zRAM tuning, shared directories, driver checks, and kernel hardening.
- `prime-device-detect.sh`: Detects device brand/model/SOC and selects the appropriate profile from `device-profiles/`.
- Device profiles (`google-pixel.conf`, `motorola-signature-27.conf`, `generic-arm64-gki.conf`) define GPU stacks, audio/camera backends, dual-boot modes, and translation hints.
- Build integration installs device profiles and related configs into the target rootfs.
- UI wrapper `ApkRunner.qml` launches APKs via Waydroid and enforces sandboxing.

```mermaid
graph TB
A["prime-android-setup.sh"] --> B["Waydroid init<br/>GAPPS or VANILLA"]
A --> C["Mount /dev/binderfs"]
A --> D["Prime Firewall policy<br/>(enable-play-services)"]
E["prime-runtime-setup.sh"] --> F["Device detection<br/>(prime-device-detect.sh)"]
E --> G["Mount /dev/binderfs"]
E --> H["zRAM tuning"]
E --> I["Create runtime dirs<br/>(PipeWire/audio/camera)"]
E --> J["Driver audit<br/>(prime-drivers check)"]
E --> K["Apply sysctl hardening"]
L["Device Profiles"] --> F
M["post-build.sh"] --> L
N["ApkRunner.qml"] --> O["waydroid app launch"]
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

## Core Components
- `prime-android-setup.sh`
  - Actions: `init`, `enable-play-services`, `status`.
  - Mounts `/dev/binderfs`, initializes Waydroid with GAPPS or VANILLA based on `PRIME_GMS_MODE`.
  - Optionally adjusts Prime Firewall to allow scoped Google Play/GMS endpoints.
- `prime-runtime-setup.sh`
  - Actions: `setup`, `status`.
  - Runs device detection, mounts binderfs, configures zRAM, creates runtime directories, audits drivers, applies sysctl hardening.
  - Reports status for kernel, binderfs, Waydroid, camera/GPU nodes, PipeWire, and translation libraries.
- Device detection and profiles
  - `prime-device-detect.sh` reads device properties and selects a profile from `device-profiles/`.
  - Profiles define GPU stack, Wi-Fi/BT drivers, audio/camera backends, dual-boot modes, and translation hints.
- Build integration
  - `post-build.sh` copies device profiles and system configs into the target rootfs and enables systemd units.
- UI integration
  - `ApkRunner.qml` enforces sandboxing and launches APKs via Waydroid.

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

## Architecture Overview
The Android runtime architecture integrates initialization, runtime bootstrapping, device profiling, and UI-driven APK execution:

```mermaid
sequenceDiagram
participant User as "User"
participant AndroidSetup as "prime-android-setup.sh"
participant RuntimeSetup as "prime-runtime-setup.sh"
participant Detect as "prime-device-detect.sh"
participant Profiles as "Device Profiles"
participant Waydroid as "Waydroid Container"
participant Firewall as "Prime Firewall"
participant System as "Linux Kernel / BinderFS"
User->>AndroidSetup : Run "init"
AndroidSetup->>System : Mount /dev/binderfs
AndroidSetup->>Waydroid : Initialize (GAPPS or VANILLA)
User->>AndroidSetup : Run "enable-play-services"
AndroidSetup->>Firewall : Allow scoped Google endpoints
AndroidSetup->>Waydroid : Start container service
User->>RuntimeSetup : Run "setup"
RuntimeSetup->>Detect : Detect hardware
Detect-->>Profiles : Select best profile
RuntimeSetup->>System : Mount /dev/binderfs
RuntimeSetup->>System : Configure zRAM
RuntimeSetup->>System : Create runtime dirs
RuntimeSetup->>System : Apply sysctl hardening
RuntimeSetup->>System : Driver audit (prime-drivers)
User->>UI : Launch APK via ApkRunner.qml
UI->>Waydroid : waydroid app launch <package>
Waydroid-->>UI : App running inside ART container
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

## Detailed Component Analysis

### prime-android-setup.sh
Purpose:
- Initializes the Android compatibility layer by mounting binderfs and initializing Waydroid with either GAPPS or VANILLA mode.
- Provides a command to enable scoped Google Play/GMS connectivity while keeping other company traffic blocked.
- Reports current status including API range, GMS mode, and binderfs state.

Key behaviors:
- Environment variable `PRIME_GMS_MODE` controls GAPPS vs VANILLA initialization.
- Uses `waydroid init` with `-f` flag to force reinitialization if needed.
- Integrates with Prime Firewall to disable blocking for Google when enabling Play Store access.

Configuration options:
- `PRIME_GMS_MODE=gapps|microg|vanilla` (default `gapps`).
- Actions: `init`, `enable-play-services`, `status`.

Post-installation verification:
- Use `status` to confirm API range, GMS mode, and binderfs mount.

Common issues:
- Missing Waydroid binary requires installing the package in rootfs.
- BinderFS mount may fail without proper kernel support; ensure kernel includes binderfs.

Recovery:
- Re-run `init` to reset Waydroid container.
- Toggle `enable-play-services` to adjust firewall policy.

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [README.md:1-17](file://android-runtime/README.md#L1-L17)

### prime-runtime-setup.sh
Purpose:
- Bootstraps runtime components required for Android apps and system stability.
- Detects hardware, mounts binderfs, tunes zRAM, ensures runtime directories exist, audits drivers, and applies kernel hardening.

Key behaviors:
- Calls `prime-device-detect.sh` to select device profile.
- Configures zRAM compression algorithm to `zstd` when writable.
- Creates shared directories for PipeWire, audio, and camera.
- Applies sysctl hardening from `/etc/sysctl.d/99-prime-hardening.conf`.

Configuration options:
- Actions: `setup`, `status`.
- Relies on presence of `prime-drivers` for hardware audit.

Post-installation verification:
- Use `status` to inspect kernel version, binderfs state, Waydroid installation, camera/GPU nodes, PipeWire availability, and translation libraries.

Common issues:
- zRAM write failure indicates missing permissions or unsupported kernel.
- Missing `prime-drivers` skips driver audit but does not block setup.

Recovery:
- Re-run `setup` after fixing permissions or installing missing tools.
- Verify sysctl file exists before applying hardening.

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

### Device Detection and Profiles
Purpose:
- Auto-selects the best driver profile based on device brand, model, SOC, and ABI list.
- Profiles define GPU stack, Wi-Fi/BT drivers, audio/camera backends, dual-boot modes, and translation hints.

Detection logic:
- Reads `ro.product.brand`, `ro.product.model`, `ro.board.platform`, and `ro.product.cpu.abilist`.
- Maps to `google-pixel.conf`, `motorola-signature-27.conf`, or `generic-arm64-gki.conf`.

Profile highlights:
- Google Pixel: Mali panthor/panfrost + Vulkan, Broadcom Wi-Fi/BT, init_boot header v4, pipewire-alsa-sof audio, v4l2-libcamera camera.
- Motorola Signature 27: Auto GPU stack, ath11k/mt7921e Wi-Fi, hci_qca/hci_mtk BT, libndk_translation/libhoudini translation, init_boot header v4.
- Generic ARM64 GKI: Mesa llvmpipe Vulkan, cfg80211/mac80211 Wi-Fi, btusb/hci_uart BT, v4l2 camera, auto boot selection.

Build integration:
- `post-build.sh` copies device profiles into `/etc/prime/devices` and installs related system configs.

**Section sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

### APK Execution Flow
Purpose:
- UI wrapper enforces sandboxing and launches APKs via Waydroid.

Flow:
- Checks if sandboxing is enabled; blocks execution otherwise.
- Constructs launch command using `waydroid app launch <package>`.
- Attempts URL-based launch via `waydroid://launch/<package>` and intent fallback.

Integration:
- Works with installed APKs and split base packages.
- Supports x86 translation detection and split APK notes.

**Section sources**
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

## Dependency Analysis
Dependencies between core components:
- `prime-android-setup.sh` depends on Waydroid binary and Prime Firewall CLI.
- `prime-runtime-setup.sh` depends on device detection script, sysctl, and optional `prime-drivers`.
- Device profiles are consumed by detection logic and inform runtime behavior.
- Build step installs profiles and system configs into rootfs.
- UI wrapper depends on Waydroid being available and sandboxing enabled.

```mermaid
graph LR
A["prime-android-setup.sh"] --> W["Waydroid"]
A --> F["Prime Firewall"]
R["prime-runtime-setup.sh"] --> D["prime-device-detect.sh"]
R --> S["sysctl"]
R --> P["prime-drivers"]
D --> Prof["Device Profiles"]
B["post-build.sh"] --> Prof
U["ApkRunner.qml"] --> W
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)

## Performance Considerations
- zRAM compression tuned to `zstd` improves multitasking on phones with 4–12 GB RAM.
- Sysctl hardening applies TCP BBR and security settings that can affect network performance and isolation.
- GPU stack selection per profile impacts graphics performance; Pixel uses Mali panthor/panfrost, Motorola uses auto-adreno-mali-vulkan, generic uses Mesa llvmpipe.
- Translation libraries (`libndk_translation`, `libhoudini`) enable 32-bit ARM apps on 64-bit-only devices; performance varies by implementation.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common setup failures and resolutions:
- Waydroid binary missing: Install the Waydroid package in rootfs before running `init`.
- BinderFS inactive: Ensure kernel supports binderfs; re-run `init` or `setup` to mount.
- zRAM write failure: Check permissions on `/sys/block/zram0/comp_algorithm`; requires root.
- Driver audit skipped: Install `prime-drivers` to perform hardware checks.
- Split APK install fails: Use `adb install-multiple` with base and split files.
- x86 APK on ARM64 phone: Provide arm64-v8a/armeabi-v7a builds or rely on translation libraries.
- Camera/Mic denied: Allow permissions in browser/app context; use `http://127.0.0.1` or HTTPS for preview.
- Dual-boot looped back to Android: Safe mode after 3 failed boots; inspect logs and recover via `prime-dualboot recover`.

Verification steps:
- Use `prime-runtime-setup status` to inspect kernel, binderfs, Waydroid, camera/GPU nodes, PipeWire, and translation libraries.
- Use `prime-android-setup status` to verify API range, GMS mode, and binderfs state.
- Follow platform-specific guides for building images and dual-booting on Pixel and Motorola devices.

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:1-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L1-L293)

## Conclusion
Prime Harmattan OS’s Android runtime setup combines initial compatibility layer installation with runtime bootstrapping to deliver a robust environment for APK execution. The scripts coordinate device detection, driver profiles, binderfs mounting, zRAM tuning, and system hardening. With clear actions, environment variables, and verification commands, users can configure GAPPS/VANILLA modes, enable scoped Google connectivity, and troubleshoot common issues. Device-specific profiles ensure optimal GPU, audio, camera, and networking configurations across Google Pixel and Motorola Signature 27 devices.

[No sources needed since this section summarizes without analyzing specific files]