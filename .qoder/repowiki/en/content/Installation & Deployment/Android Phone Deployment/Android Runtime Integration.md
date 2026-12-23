# Android Runtime Integration

<cite>
**Referenced Files in This Document**
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [README.md](file://android-runtime/README.md)
- [post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime.conf](file://system/etc/prime/prime.conf)
- [ApkRunner.qml](file://ui/qml/apps/apk/ApkRunner.qml)
- [index.html](file://preview/index.html)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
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
This document explains the Android runtime integration in Prime Harmattan OS. It covers the setup scripts, device detection, runtime environment preparation, dual-boot architecture, Android compatibility layer (Waydroid + BinderFS), system service integration, device profiles, driver management, and hardware abstraction. It also provides setup procedures for different Android versions, runtime dependencies, performance tuning, and troubleshooting guidance for common runtime and device issues.

## Project Structure
The Android runtime integration is centered around:
- android-runtime/: Setup and detection scripts, device profiles, and documentation
- buildroot/board/prime-os/: Post-image hook that packages kernel, ramdisk, and optional DTB into a bootable image
- system/etc/prime/: Driver manifest and platform configuration consumed by system services
- ui/qml/apps/apk/: QML host wrappers that launch real APKs via Waydroid/ART
- preview/index.html: Browser preview mirroring QML behavior and showing runtime status

```mermaid
graph TB
subgraph "Android Runtime"
A["prime-runtime-setup.sh"]
B["prime-device-detect.sh"]
C["device-profiles/*.conf"]
D["prime-android-setup.sh"]
end
subgraph "Build & Boot"
E["post-image-android.sh"]
F["boot-prime-os.img"]
end
subgraph "System Services"
G["primed.service"]
H["drivers.conf"]
I["prime.conf"]
end
subgraph "UI Integration"
J["ApkRunner.qml"]
K["index.html"]
end
A --> B
A --> C
A --> H
D --> A
E --> F
G --> I
J --> D
K --> J
```

**Diagram sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [ApkRunner.qml:1-138](file://ui/qml/apps/apk/ApkRunner.qml#L1-L138)
- [index.html:4287-4323](file://preview/index.html#L4287-L4323)

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [ApkRunner.qml:1-138](file://ui/qml/apps/apk/ApkRunner.qml#L1-L138)
- [index.html:4287-4323](file://preview/index.html#L4287-L4323)

## Core Components
- prime-runtime-setup.sh: Detects hardware, mounts binderfs, configures zRAM swap, ensures PipeWire/audio/camera directories, audits drivers, and applies sysctl hardening.
- prime-device-detect.sh: Reads device properties to select an appropriate device profile from /etc/prime/devices.
- prime-android-setup.sh: Initializes Waydroid with GAPPS or VANILLA, manages Google Play/GMS policy via Prime Firewall, and reports runtime status.
- Device profiles: google-pixel.conf, motorola-signature-27.conf, generic-arm64-gki.conf define GPU stack, Wi-Fi/BT drivers, audio/camera backends, translation hints, and dual-boot modes.
- post-image-android.sh: Packages kernel, ramdisk, and optional DTB into a bootable image for ARM64 phones.
- drivers.conf: Declares required/optional kernel modules, filesystems, and classes used by the runtime and firewall.
- primed.service: Systemd unit for the platform daemon that starts before UI and firewall.
- prime.conf: Platform configuration including Android runtime selection and security settings.
- ApkRunner.qml and index.html: UI components that launch real APKs through Waydroid/ART and show runtime status.

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [ApkRunner.qml:1-138](file://ui/qml/apps/apk/ApkRunner.qml#L1-L138)
- [index.html:4287-4323](file://preview/index.html#L4287-L4323)

## Architecture Overview
Prime Harmattan OS integrates Android apps via Waydroid running on ART over Linux binderfs and Wayland. The runtime bootstrap prepares kernel features (binderfs, zRAM), selects device-specific drivers, and configures audio/camera backends. The UI launches real APKs through Waydroid, while Prime Firewall controls network access. Dual-boot support allows switching between Prime OS and stock Android using either initramfs chooser or Magisk/KernelSU hooks.

```mermaid
sequenceDiagram
participant User as "User"
participant UI as "ApkRunner.qml"
participant Setup as "prime-android-setup.sh"
participant Runtime as "prime-runtime-setup.sh"
participant Detect as "prime-device-detect.sh"
participant Profile as "device-profiles/*.conf"
participant Drivers as "drivers.conf"
participant Service as "primed.service"
participant Config as "prime.conf"
User->>UI : Launch Android App
UI->>Setup : Initialize Waydroid (GAPPS/VANILLA)
Setup-->>UI : Status and mode
UI->>Runtime : Run setup/status
Runtime->>Detect : Detect brand/model/SOC/ABIs
Detect-->>Profile : Select best profile
Runtime->>Drivers : Audit required modules/filesystems
Runtime->>Service : Start platform daemon
Service->>Config : Read PRIME_ANDROID_RUNTIME and policies
Runtime-->>UI : Ready (binderfs mounted, zRAM tuned, dirs created)
UI->>Setup : Launch app via waydroid : //launch/<pkg>
```

**Diagram sources**
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Detailed Component Analysis

### Android Setup Script (prime-android-setup.sh)
- Actions:
  - init: Mounts binderfs, initializes Waydroid with GAPPS or VANILLA based on PRIME_GMS_MODE.
  - enable-play-services: Adjusts Prime Firewall policy for Google domains and starts the Waydroid container.
  - status: Reports API range, GMS mode, and binderfs mount state.
- Notes:
  - Supports Android 7–17 via Waydroid/ART.
  - Requires waydroid binary present in rootfs; otherwise prints installation hint.

```mermaid
flowchart TD
Start(["Script Entry"]) --> Action{"Action?"}
Action --> |init| MountBinder["Mount binderfs"]
MountBinder --> CheckWaydroid{"waydroid installed?"}
CheckWaydroid --> |Yes| InitMode{"PRIME_GMS_MODE?"}
InitMode --> |gapps| InitGapps["waydroid init -s GAPPS -f"]
InitMode --> |vanilla| InitVanilla["waydroid init -s VANILLA -f"]
CheckWaydroid --> |No| Hint["Print install hint"]
Action --> |enable-play-services| FW["Disable company 'google' in Prime Firewall"]
FW --> StartContainer["Start waydroid-container"]
Action --> |status| Report["Report API range, GMS mode, binderfs state"]
Report --> End(["Exit"])
Hint --> End
StartContainer --> End
InitGapps --> End
InitVanilla --> End
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [README.md:1-17](file://android-runtime/README.md#L1-L17)

### Device Detection (prime-device-detect.sh)
- Reads device properties (brand, model, SOC, ABIs).
- Maps to a profile file under /etc/prime/devices:
  - google-pixel.conf for Pixel/Google devices
  - motorola-signature-27.conf for Motorola Signature 27
  - generic-arm64-gki.conf as fallback
- Outputs key/value pairs for downstream scripts.

```mermaid
flowchart TD
Start(["Device Detect"]) --> Props["Read brand/model/SOC/ABIs"]
Props --> Lower["Normalize to lowercase"]
Lower --> Match{"Match pattern?"}
Match --> |Pixel/Google| P1["profile=google-pixel.conf"]
Match --> |Motorola/Signature 27| P2["profile=motorola-signature-27.conf"]
Match --> |Else| P3["profile=generic-arm64-gki.conf"]
P1 --> Print["Print props + profile path if exists"]
P2 --> Print
P3 --> Print
Print --> End(["Exit"])
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

### Runtime Bootstrap (prime-runtime-setup.sh)
- Steps:
  - Detect hardware via prime-device-detect.sh
  - Mount binderfs for ART/Waydroid
  - Configure zRAM compression algorithm (zstd)
  - Ensure runtime directories for PipeWire/audio/camera
  - Run prime-drivers check if available
  - Apply sysctl hardening (BBR, etc.)
- Status mode reports kernel, binderfs, Waydroid presence, camera/GPU nodes, PipeWire, and translation libraries.

```mermaid
flowchart TD
S(["Runtime Setup"]) --> Detect["Run device detect"]
Detect --> Binder["Mount binderfs"]
Binder --> ZRAM["Set zRAM comp_algorithm=zstd"]
ZRAM --> Dirs["Create runtime dirs (/run/user/1000, shared)"]
Dirs --> Audit["prime-drivers check (if installed)"]
Audit --> Sysctl["Apply sysctl hardening (if conf exists)"]
Sysctl --> Done(["Setup complete"])
```

**Diagram sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Device Profiles
- google-pixel.conf:
  - GPU stack: panthor/panfrost/angle-vulkan
  - Wi-Fi/BT: brcmfmac/hci_bcm
  - Audio: pipewire-alsa-sof
  - Camera: v4l2-libcamera
  - Translation: auto
  - Dual-boot modes: slot-ab,magisk-service-d,kernelsu
- motorola-signature-27.conf:
  - GPU stack: auto-adreno-mali-vulkan
  - Wi-Fi/BT: ath11k/mt7921e,hci_qca,hci_mtk
  - Audio: pipewire-alsa
  - Camera: v4l2-libcamera
  - Translation: libndk_translation,libhoudini
  - Dual-boot modes: magisk-service-d,kernelsu,init-boot-repack,termux-proot
- generic-arm64-gki.conf:
  - GPU stack: vulkan-mesa-llvmpipe
  - Wi-Fi/BT: cfg80211,mac80211,btusb,hci_uart
  - Audio: pipewire-alsa
  - Camera: v4l2
  - Translation: auto
  - Dual-boot modes: magisk-service-d,kernelsu,termux-proot

```mermaid
classDiagram
class GooglePixel {
+DEVICE_FAMILY="google-pixel"
+SOC_VENDOR="google-tensor"
+ARCH="arm64-v8a"
+GPU_STACK="mali-panthor,panfrost,angle-vulkan"
+WIFI_DRIVER="brcmfmac"
+BT_DRIVER="hci_bcm"
+AUDIO_BACKEND="pipewire-alsa-sof"
+CAMERA_BACKEND="v4l2-libcamera"
+ARM32_TRANSLATION="auto"
+DUALBOOT_MODES="slot-ab,magisk-service-d,kernelsu"
}
class MotorolaSig27 {
+DEVICE_FAMILY="motorola-signature-27"
+SOC_VENDOR="auto-detect"
+ARCH="arm64-v8a"
+GPU_STACK="auto-adreno-mali-vulkan"
+WIFI_DRIVER="ath11k,mt7921e"
+BT_DRIVER="hci_qca,hci_mtk"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2-libcamera"
+ARM32_TRANSLATION="libndk_translation,libhoudini"
+DUALBOOT_MODES="magisk-service-d,kernelsu,init-boot-repack,termux-proot"
}
class GenericGKI {
+DEVICE_FAMILY="generic-arm64-gki"
+SOC_VENDOR="generic"
+ARCH="arm64-v8a"
+GPU_STACK="vulkan-mesa-llvmpipe"
+WIFI_DRIVER="cfg80211,mac80211"
+BT_DRIVER="btusb,hci_uart"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2"
+ARM32_TRANSLATION="auto"
+DUALBOOT_MODES="magisk-service-d,kernelsu,termux-proot"
}
```

**Diagram sources**
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

**Section sources**
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

### Build-Time Image Packaging (post-image-android.sh)
- Copies kernel, ramdisk, and optional DTB to out/android/.
- Uses mkbootimg to create boot-prime-os.img with header version and cmdline.
- Supports PRIME_DEVICE_DTB and PRIME_ANDROID_BOOT_HEADER overrides.

```mermaid
flowchart TD
Start(["Post-Image Hook"]) --> Copy["Copy kernel/ramdisk/rootfs"]
Copy --> DTB{"DTB provided?"}
DTB --> |Yes| Args["Add --dtb argument"]
DTB --> |No| NoArgs["No DTB arg"]
Args --> MkBoot["mkbootimg -> boot-prime-os.img"]
NoArgs --> MkBoot
MkBoot --> Done(["Image ready"])
```

**Diagram sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### System Services and Configuration
- primed.service: Starts the platform daemon early, restricts privileges, and sets runtime/state directories.
- prime.conf: Sets PRIME_ANDROID_RUNTIME to waydroid and other platform behaviors.
- drivers.conf: Declares required/optional modules/filesystems/classes, including binder_linux and zram.

```mermaid
graph TB
S["primed.service"] --> C["prime.conf"]
S --> D["drivers.conf"]
C --> R["Runtime Behavior"]
D --> H["Hardware Abstraction"]
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### UI Integration (ApkRunner.qml and index.html)
- ApkRunner.qml:
  - Validates sandboxing, constructs waydroid launch command, and attempts URL/intent-based launching.
  - Displays ABI, API range, and notes about split APKs or x86 translation needs.
- index.html:
  - Mirrors QML behavior, shows runtime surface attached status, and exposes install/launch actions.

```mermaid
sequenceDiagram
participant U as "User"
participant Q as "ApkRunner.qml"
participant W as "Waydroid"
participant F as "Prime Firewall"
U->>Q : Click "Launch Real APK"
Q->>Q : Validate sandboxEnabled
Q->>W : waydroid app launch <package>
W-->>Q : Surface attached
Q->>F : Network traffic gated
Q-->>U : Status updated
```

**Diagram sources**
- [ApkRunner.qml:34-60](file://ui/qml/apps/apk/ApkRunner.qml#L34-L60)
- [index.html:4287-4323](file://preview/index.html#L4287-L4323)

**Section sources**
- [ApkRunner.qml:1-138](file://ui/qml/apps/apk/ApkRunner.qml#L1-L138)
- [index.html:4287-4323](file://preview/index.html#L4287-L4323)

## Dependency Analysis
- Scripts depend on:
  - getprop/uname for device detection
  - mount/sysctl for runtime setup
  - waydroid binary for initialization and launching
  - prime-firewall CLI for Google policy control
  - prime-drivers for module/filesystem checks
- Profiles depend on:
  - Kernel modules and device classes declared in drivers.conf
  - GPU stacks and audio/camera backends per device family
- System services depend on:
  - systemd units and restrictive security profiles
  - prime.conf for runtime selection and feature flags

```mermaid
graph LR
Detect["prime-device-detect.sh"] --> Profile["device-profiles/*.conf"]
Runtime["prime-runtime-setup.sh"] --> Detect
Runtime --> Drivers["drivers.conf"]
Setup["prime-android-setup.sh"] --> Runtime
Setup --> FW["prime-firewall"]
UI["ApkRunner.qml"] --> Setup
Build["post-image-android.sh"] --> Boot["boot-prime-os.img"]
Service["primed.service"] --> Conf["prime.conf"]
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Performance Considerations
- Enable zRAM with zstd for improved multitasking on phones with 4–12 GB RAM.
- Use device-appropriate GPU stacks (panthor/panfrost for newer Pixels; adreno/mali for Motorola).
- Prefer pipewire-alsa-sof on devices with SOF audio where supported.
- Apply sysctl hardening (BBR, ASLR, kptr_restrict) via 99-prime-hardening.conf during runtime setup.
- For 32-bit ARM APKs, ensure libndk_translation or libhoudini availability on 64-bit-only ARM64 devices.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Waydroid not installed:
  - Install waydroid package in rootfs; prime-android-setup.sh will print an install hint if missing.
- Google Play sign-in blocked:
  - Run prime-android-setup enable-play-services to allow scoped Play Store/GMS endpoints via Prime Firewall.
- BinderFS inactive:
  - Ensure binderfs is mounted; prime-runtime-setup mounts it automatically when possible.
- Missing drivers/modules:
  - Run prime-drivers check; verify required entries in drivers.conf are present in the kernel.
- Split APK installation failures:
  - Use adb install-multiple with base.apk and split_config.*.apk files.
- x86 APK on ARM64 phone:
  - Provide arm64-v8a/armeabi-v7a builds or enable x86 translation (libndk_translation/libhoudini).
- Dual-boot loop to Android:
  - Safe mode after 3 failed boots; inspect logs and use recovery commands to reset fail counter.

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:197-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L197-L293)

## Conclusion
Prime Harmattan OS integrates Android apps through a robust runtime layer built on Waydroid and ART, with binderfs IPC and Wayland display integration. Device detection and profiles tailor GPU, Wi-Fi/BT, audio, and camera backends per vendor. The runtime bootstrap ensures kernel features and performance tuning are applied, while system services enforce security and isolation. With clear setup procedures and troubleshooting steps, users can run Android 7–17 apps alongside native Linux/Qt applications on a wide range of devices.

[No sources needed since this section summarizes without analyzing specific files]