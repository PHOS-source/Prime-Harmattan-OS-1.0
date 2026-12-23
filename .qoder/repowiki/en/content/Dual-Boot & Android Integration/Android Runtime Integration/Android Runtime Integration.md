# Android Runtime Integration

<cite>
**Referenced Files in This Document**
- [README.md](file://android-runtime/README.md)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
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
This document explains how Prime Harmattan OS integrates an Android runtime to execute APKs alongside native Linux and Qt applications. The integration uses a containerized ART runtime over Linux binderfs and Wayland, with device detection, profile-driven configuration, sandboxed permissions, and UI-level app launching. It covers:
- Device detection and profile selection for Pixel, Motorola Signature 27, and generic ARM64 devices
- Runtime setup including binderfs mounting, zRAM tuning, PipeWire audio, V4L2 camera, and sysctl hardening
- Device profiles that define GPU stacks, drivers, ABI translation, and dual-boot hooks
- APK runner behavior, permission scoping, and isolation via the Prime application framework
- Performance optimization and compatibility testing across Android versions and architectures

## Project Structure
The Android runtime integration is primarily implemented under android-runtime, with device profiles, setup scripts, and a QML-based launcher integrated into the UI layer. Build-time installation wires these components into the root filesystem.

```mermaid
graph TB
subgraph "Android Runtime Scripts"
A["prime-device-detect.sh"]
B["prime-android-setup.sh"]
C["prime-runtime-setup.sh"]
D["device-profiles/*.conf"]
end
subgraph "UI Layer"
E["ApkRunner.qml"]
end
subgraph "Build System"
F["post-build.sh"]
end
A --> D
C --> A
B --> C
E --> B
F --> D
F --> B
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [ApkRunner.qml:1-214](file://ui/qml/apps/apk/ApkRunner.qml#L1-L214)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

**Section sources**
- [README.md:1-17](file://android-runtime/README.md#L1-L17)
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

## Core Components
- Device detection script identifies brand/model/SOC/ABI and selects a device profile from /etc/prime/devices.
- Android setup script initializes binderfs and Waydroid, supports GAPPS or VANILLA modes, and toggles scoped Google services through Prime Firewall.
- Runtime setup script mounts binderfs, configures zRAM, ensures runtime directories, audits drivers, and applies kernel hardening.
- Device profiles define GPU stack, Wi-Fi/BT drivers, display refresh rate, ABI translation, binder device, audio/camera backends, AVB flags, and dual-boot modes.
- APK runner UI inspects package metadata, enforces sandboxing, and launches the real APK via Waydroid intents and URL schemes.

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [ApkRunner.qml:1-214](file://ui/qml/apps/apk/ApkRunner.qml#L1-L214)

## Architecture Overview
Prime OS integrates Android apps by running them inside a containerized ART environment (Waydroid), using binderfs for IPC and Wayland for rendering. Device detection selects a profile that configures GPU, storage, Wi-Fi/BT, audio, camera, and translation layers. The UI launcher enforces sandboxing and issues launch commands to Waydroid.

```mermaid
sequenceDiagram
participant User as "User"
participant UI as "ApkRunner.qml"
participant Setup as "prime-android-setup.sh"
participant Runtime as "prime-runtime-setup.sh"
participant Detect as "prime-device-detect.sh"
participant Profile as "Device Profiles"
participant Waydroid as "Waydroid Container"
User->>UI : Open Android App
UI->>Setup : Initialize runtime (init/status)
Setup->>Runtime : Ensure binderfs and environment
Runtime->>Detect : Run device detection
Detect-->>Profile : Select best .conf
UI->>Waydroid : Launch APK via waydroid app launch / intent
Waydroid-->>UI : Surface attached over Wayland/binderfs
```

**Diagram sources**
- [ApkRunner.qml:37-55](file://ui/qml/apps/apk/ApkRunner.qml#L37-L55)
- [prime-android-setup.sh:9-31](file://android-runtime/prime-android-setup.sh#L9-L31)
- [prime-runtime-setup.sh:11-32](file://android-runtime/prime-runtime-setup.sh#L11-L32)
- [prime-device-detect.sh:6-32](file://android-runtime/prime-device-detect.sh#L6-L32)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

## Detailed Component Analysis

### Device Detection Mechanism
The device detection script gathers hardware properties and maps them to a device profile:
- Reads brand, model, SOC, and ABIs using getprop and uname fallbacks.
- Normalizes inputs and matches patterns for Pixel/Google and Motorola Signature 27.
- Outputs key-value pairs including selected profile and path if present.

```mermaid
flowchart TD
Start(["Start Detection"]) --> ReadProps["Read brand/model/SOC/ABIs"]
ReadProps --> Normalize["Normalize to lowercase"]
Normalize --> Match{"Match known brands/models?"}
Match --> |Pixel/Google| UsePixel["Use google-pixel.conf"]
Match --> |Motorola/Signature 27| UseMoto["Use motorola-signature-27.conf"]
Match --> |Other| UseGeneric["Use generic-arm64-gki.conf"]
UsePixel --> Output["Output profile and path"]
UseMoto --> Output
UseGeneric --> Output
Output --> End(["End"])
```

**Diagram sources**
- [prime-device-detect.sh:6-32](file://android-runtime/prime-device-detect.sh#L6-L32)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

### Runtime Setup Process
Runtime setup prepares the environment for Android execution:
- Mounts binderfs at /dev/binderfs for Android IPC.
- Configures zRAM compression algorithm for better multitasking on phones with limited RAM.
- Creates runtime directories for PipeWire, shared storage, and user sessions.
- Audits drivers and applies kernel hardening settings.

```mermaid
flowchart TD
SStart(["Runtime Setup"]) --> MountBinder["Mount binderfs"]
MountBinder --> Zram["Set zRAM compression to zstd"]
Zram --> Directories["Create runtime/shared directories"]
Directories --> Drivers["Run prime-drivers check if available"]
Drivers --> Sysctl["Apply sysctl hardening + BBR"]
Sysctl --> Complete(["Setup Complete"])
```

**Diagram sources**
- [prime-runtime-setup.sh:11-32](file://android-runtime/prime-runtime-setup.sh#L11-L32)

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Android Library Installation and Permission Configuration
Android library installation and initialization are handled by the Android setup script:
- Initializes Waydroid with GAPPS or VANILLA based on PRIME_GMS_MODE.
- Enables scoped Play Store/GMS connectivity via Prime Firewall policy changes.
- Starts the Waydroid container service when available.

Permission configuration is exposed through the APK runner UI, which toggles scoped permissions like storage, camera, microphone, location, and notifications. These map to Android permission management commands and are enforced within the sandboxed runtime.

```mermaid
sequenceDiagram
participant Admin as "Admin/User"
participant Setup as "prime-android-setup.sh"
participant Firewall as "Prime Firewall"
participant Container as "Waydroid Container"
Admin->>Setup : enable-play-services
Setup->>Firewall : Disable company block for Google
Setup->>Container : Start waydroid-container
Admin->>UI : Toggle sandbox permissions
UI->>Container : Apply pm grant/revoke per permission
```

**Diagram sources**
- [prime-android-setup.sh:25-31](file://android-runtime/prime-android-setup.sh#L25-L31)
- [ApkRunner.qml:26-32](file://ui/qml/apps/apk/ApkRunner.qml#L26-L32)
- [ApkRunner.qml:185-201](file://ui/qml/apps/apk/ApkRunner.qml#L185-L201)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [ApkRunner.qml:1-214](file://ui/qml/apps/apk/ApkRunner.qml#L1-L214)

### Device Profile System
Profiles define device-specific parameters for GPU, storage, Wi-Fi/BT, display, ABI translation, binder device, audio/camera backends, AVB flags, and dual-boot modes.

- Generic ARM64 GKI: Targets Snapdragon/Dimensity/Exynos with Vulkan Mesa LLVMPipe, cfg80211/mac80211 Wi-Fi, btusb/hci_uart BT, 60Hz display, auto ARM32 translation, and Magisk/KernelSU/Termux dual-boot modes.
- Google Pixel: Targets Tensor chips with panthor/panfrost/angle-vulkan GPU stack, brcmfmac Wi-Fi, hci_bcm BT, 120Hz display, v4l2-libcamera camera backend, and slot-ab/Magisk/KernelSu dual-boot modes.
- Motorola Signature 27: Auto-detects SoC vendor, auto-adreno-mali-vulkan GPU stack, ath11k/mt7921e Wi-Fi, hci_qca/hci_mtk BT, libndk_translation/libhoudini translation, and multiple dual-boot hooks including init_boot repack.

```mermaid
classDiagram
class GenericARM64GKI {
+DEVICE_FAMILY="generic-arm64-gki"
+SOC_VENDOR="generic"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="3"
+RAMDISK_PARTITION="boot"
+STORAGE_DRIVER="ufshcd_pltfrm,mmc_block"
+GPU_STACK="vulkan-mesa-llvmpipe"
+WIFI_DRIVER="cfg80211,mac80211"
+BT_DRIVER="btusb,hci_uart"
+DISPLAY_REFRESH_HZ="60"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="auto"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="magisk-service-d,kernelsu,termux-proot"
}
class GooglePixel {
+DEVICE_FAMILY="google-pixel"
+SOC_VENDOR="google-tensor"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+STORAGE_DRIVER="ufshcd_pltfrm"
+GPU_STACK="mali-panthor,panfrost,angle-vulkan"
+WIFI_DRIVER="brcmfmac"
+BT_DRIVER="hci_bcm"
+DISPLAY_REFRESH_HZ="120"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="auto"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa-sof"
+CAMERA_BACKEND="v4l2-libcamera"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="slot-ab,magisk-service-d,kernelsu"
}
class MotorolaSignature27 {
+DEVICE_FAMILY="motorola-signature-27"
+SOC_VENDOR="auto-detect"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+STORAGE_DRIVER="ufshcd_pltfrm"
+GPU_STACK="auto-adreno-mali-vulkan"
+WIFI_DRIVER="ath11k,mt7921e"
+BT_DRIVER="hci_qca,hci_mtk"
+DISPLAY_REFRESH_HZ="120"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="libndk_translation,libhoudini"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2-libcamera"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="magisk-service-d,kernelsu,init-boot-repack,termux-proot"
}
```

**Diagram sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

**Section sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

### APK Runner Implementation and App Isolation
The APK runner provides a UI surface to inspect and launch real APKs within the Android runtime:
- Displays app identity, ABI, API levels, size, and compatibility notes.
- Enforces sandboxing; blocks launch/install if disabled.
- Launches via Waydroid app launch and falls back to Android intent handling.
- Exposes scoped permissions mapped to Android permission management.

```mermaid
flowchart TD
RStart(["Open APK Runner"]) --> Inspect["Inspect APK metadata"]
Inspect --> SandboxCheck{"Sandbox enabled?"}
SandboxCheck --> |No| Block["Block launch/install"]
SandboxCheck --> |Yes| Launch["Launch via waydroid app launch"]
Launch --> Intent["Try waydroid://launch and intent scheme"]
Intent --> Surface["Attach Wayland surface"]
Surface --> Permissions["Toggle scoped permissions"]
Permissions --> Running["App running in isolated runtime"]
```

**Diagram sources**
- [ApkRunner.qml:37-55](file://ui/qml/apps/apk/ApkRunner.qml#L37-L55)
- [ApkRunner.qml:141-161](file://ui/qml/apps/apk/ApkRunner.qml#L141-L161)
- [ApkRunner.qml:185-201](file://ui/qml/apps/apk/ApkRunner.qml#L185-L201)

**Section sources**
- [ApkRunner.qml:1-214](file://ui/qml/apps/apk/ApkRunner.qml#L1-L214)

### Integration with Prime OS Application Framework
Build-time steps install device profiles, permissions, sandbox tools, and hardening configs into the root filesystem. They also enable Prime Firewall and Prime UI systemd units, ensuring the Android runtime integrates with system services and security policies.

```mermaid
graph TB
Build["post-build.sh"] --> Profiles["Copy device profiles to /etc/prime/devices"]
Build --> Perms["Install permissions.conf"]
Build --> Sandbox["Install sandbox.conf and prime-sandbox binary"]
Build --> Hardening["Install sysctl hardening config"]
Build --> Services["Enable prime-firewall.service and prime-ui.service"]
```

**Diagram sources**
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

**Section sources**
- [post-build.sh:45-57](file://buildroot/board/prime-os/post-build.sh#L45-L57)

## Dependency Analysis
The Android runtime depends on:
- Kernel features: binderfs mount point and modules
- Waydroid binary and container service
- Prime Firewall for network policy control
- Prime drivers utility for hardware audit
- PipeWire for audio and V4L2 for camera
- Device profiles for correct driver and GPU stack selection

```mermaid
graph TB
Kernel["Linux Kernel<br/>binderfs"] --> Runtime["prime-runtime-setup.sh"]
Waydroid["Waydroid Binary"] --> Setup["prime-android-setup.sh"]
Firewall["Prime Firewall"] --> Setup
Drivers["prime-drivers"] --> Runtime
Profiles["Device Profiles"] --> Detect["prime-device-detect.sh"]
Detect --> Runtime
Runtime --> UI["ApkRunner.qml"]
```

**Diagram sources**
- [prime-runtime-setup.sh:11-32](file://android-runtime/prime-runtime-setup.sh#L11-L32)
- [prime-android-setup.sh:9-31](file://android-runtime/prime-android-setup.sh#L9-L31)
- [prime-device-detect.sh:6-32](file://android-runtime/prime-device-detect.sh#L6-L32)
- [ApkRunner.qml:37-55](file://ui/qml/apps/apk/ApkRunner.qml#L37-L55)

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [ApkRunner.qml:1-214](file://ui/qml/apps/apk/ApkRunner.qml#L1-L214)

## Performance Considerations
- BinderFS: Ensures efficient IPC between host and Android container; verify mount status during setup.
- zRAM: Using zstd compression improves memory pressure handling on devices with 4–12GB RAM.
- GPU Stack: Select appropriate GPU backend per device profile (LLVMPipe, panthor/panfrost/angle-vulkan, auto-adreno-mali-vulkan).
- Display Refresh: Higher refresh rates (120Hz) on supported devices improve UX but increase power usage.
- Audio/Camera Backends: PipeWire ALSA and V4L2 provide robust media pipelines; ensure nodes exist and permissions are granted.
- Translation Layers: ARM32 translation via auto, libndk_translation, or libhoudini affects performance; prefer native arm64 binaries where possible.
- Kernel Hardening: Apply sysctl hardening and BBR for improved networking stability without sacrificing throughput.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- BinderFS inactive: Re-run runtime setup to mount binderfs; verify kernel module availability.
- Waydroid missing: Install Waydroid package in rootfs and re-run Android setup initialization.
- Google services blocked: Enable scoped Play Store/GMS connectivity via Android setup; confirm Prime Firewall policy change.
- Camera/audio not working: Ensure PipeWire and V4L2 nodes exist; grant required permissions in APK runner.
- Driver mismatches: Run prime-drivers check and adjust device profile if necessary.
- Dual-boot failures: Follow profile notes for boot header version and partition selection; back up init_boot/boot/vbmeta images before modifications.

**Section sources**
- [prime-runtime-setup.sh:34-44](file://android-runtime/prime-runtime-setup.sh#L34-L44)
- [prime-android-setup.sh:22-31](file://android-runtime/prime-android-setup.sh#L22-L31)
- [google-pixel.conf:18-20](file://android-runtime/device-profiles/google-pixel.conf#L18-L20)
- [motorola-signature-27.conf:18-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L18-L20)

## Conclusion
Prime Harmattan OS integrates Android apps through a well-defined pipeline: device detection selects optimal profiles, runtime setup prepares kernel and system resources, and the UI launcher enforces sandboxing while invoking Waydroid. Device profiles encapsulate hardware-specific configurations for GPU, drivers, audio, camera, and dual-boot hooks. With careful attention to binderfs, zRAM, translation layers, and firewall policies, the system delivers reliable APK execution across Android versions and device architectures.

[No sources needed since this section summarizes without analyzing specific files]