# Device Detection System

<cite>
**Referenced Files in This Document**
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [README.md](file://android-runtime/README.md)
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
This document explains the Android device detection system used by Prime Harmattan OS to automatically identify phone models and select appropriate runtime and driver profiles. The core script collects hardware properties from Android system properties, falls back to DMI information when needed, and matches device characteristics to one of three built-in profiles: Google Pixel, Motorola Signature 27, or a generic ARM64 GKI profile. It also documents how the detected profile is consumed by the runtime bootstrap, what outputs are produced, how to troubleshoot common issues, and how to extend the system with custom device profiles.

## Project Structure
The device detection logic lives under android-runtime and is installed into the target rootfs during build. Profiles are stored alongside the detector script and referenced at runtime.

```mermaid
graph TB
subgraph "Android Runtime"
DET["prime-device-detect.sh"]
RUNTIME["prime-runtime-setup.sh"]
PROFILES["device-profiles/*.conf"]
end
subgraph "Build Integration"
BUILD["buildroot post-build.sh"]
end
BUILD --> RUNTIME
BUILD --> DET
RUNTIME --> DET
DET --> PROFILES
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)
- [post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)
- [post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)

## Core Components
- Device detection script: Collects brand, model, SOC, and ABI list, then selects a profile file.
- Device profiles: Configuration files that define drivers, GPU stack, audio/camera backends, AVB flags, dual-boot modes, and notes for specific devices.
- Runtime bootstrap: Invokes the detector and performs environment setup such as binderfs, zRAM, PipeWire directories, sysctl hardening, and optional driver checks.

Key responsibilities:
- Hardware property extraction using getprop with fallbacks to DMI and uname.
- Case-insensitive matching of brand/model strings to known device families.
- Outputting structured key=value lines for downstream consumers.
- Providing a safe default profile when no match is found.

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

## Architecture Overview
The detection flow is simple and robust:
1. The runtime bootstrap calls the detection script.
2. The script reads Android properties via getprop; if unavailable, it reads DMI files; otherwise it uses uname.
3. Brand and model are lowercased and matched against patterns for known devices.
4. A profile name is selected and printed; if present, the full path is also printed.
5. Downstream components can parse the output to apply the chosen profile.

```mermaid
sequenceDiagram
participant Boot as "Runtime Bootstrap"
participant Detect as "Device Detector"
participant Props as "getprop / DMI / uname"
participant FS as "Profile Files"
Boot->>Detect : Execute prime-device-detect.sh
Detect->>Props : Read brand, model, soc, abis
Props-->>Detect : Values or fallbacks
Detect->>Detect : Normalize and match patterns
Detect->>FS : Check profile existence
Detect-->>Boot : Print brand/model/soc/abis/profile[+profile_path]
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

## Detailed Component Analysis

### Device Detection Script
The script implements:
- Strict error handling with set -eu.
- Environment variable override for the profile directory.
- Property acquisition with graceful fallbacks:
  - Android properties via getprop (brand, model, board platform, CPU ABIs).
  - DMI vendor/product fields when getprop is not available.
  - uname machine architecture as final fallback.
- Pattern matching for device families:
  - Google Pixel family: pixel or google.
  - Motorola Signature 27 family: motorola, signature 27, moto.
  - Generic ARM64 GKI fallback for all other cases.
- Output format:
  - brand, model, soc, abis, profile.
  - Optional profile_path when the file exists.

```mermaid
flowchart TD
Start(["Start"]) --> GetProps["Read brand/model/soc/abis<br/>via getprop, DMI, uname"]
GetProps --> Normalize["Normalize brand+model to lowercase"]
Normalize --> Match{"Match pattern?"}
Match --> |pixel or google| Pixel["Select google-pixel.conf"]
Match --> |motorola, signature 27, moto| Moto["Select motorola-signature-27.conf"]
Match --> |none| Generic["Select generic-arm64-gki.conf"]
Pixel --> Print["Print brand/model/soc/abis/profile"]
Moto --> Print
Generic --> Print
Print --> CheckPath{"Profile file exists?"}
CheckPath --> |Yes| Path["Print profile_path"]
CheckPath --> |No| End(["End"])
Path --> End
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

### Device Profiles
Profiles define device-specific settings for boot header version, RAMDISK partition, storage/GPU/WiFi/BT drivers, display refresh rate, Android runtime, ARM32 translation, BinderFS device, audio/camera backends, AVB flags, and dual-boot modes.

- Google Pixel profile:
  - Targets Tensor SoCs, init_boot support on newer Pixels, Mali/Panthor GPU stack, brcmfmac WiFi, hci_bcm BT, high refresh display, and Pixel-specific dual-boot modes.
- Motorola Signature 27 profile:
  - Auto-detects SoC vendor, supports multiple GPU stacks, ath11k/mt7921e WiFi, Qualcomm/MediaTek BT, and includes bootloader unlock and shared-kernel dual-boot notes.
- Generic ARM64 GKI profile:
  - Broad compatibility for Snapdragon/Dimensity/Exynos GKI devices, generic GPU stack, cfg80211/mac80211 WiFi, btusb/hci_uart BT, and auto-selection between boot.img and init_boot.img.

```mermaid
classDiagram
class Profile {
+string DEVICE_FAMILY
+string SOC_VENDOR
+string ARCH
+string BOOT_HEADER_VERSION
+string RAMDISK_PARTITION
+string STORAGE_DRIVER
+string GPU_STACK
+string WIFI_DRIVER
+string BT_DRIVER
+string DISPLAY_REFRESH_HZ
+string ANDROID_RUNTIME
+string ARM32_TRANSLATION
+string BINDER_DEV
+string AUDIO_BACKEND
+string CAMERA_BACKEND
+string AVB_FLAGS
+string DUALBOOT_MODES
+string NOTES
}
class GooglePixel {
+DEVICE_FAMILY="google-pixel"
+SOC_VENDOR="google-tensor"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+GPU_STACK="mali-panthor,panfrost,angle-vulkan"
+WIFI_DRIVER="brcmfmac"
+BT_DRIVER="hci_bcm"
+DISPLAY_REFRESH_HZ="120"
+ARM32_TRANSLATION="auto"
+AUDIO_BACKEND="pipewire-alsa-sof"
+CAMERA_BACKEND="v4l2-libcamera"
+DUALBOOT_MODES="slot-ab,magisk-service-d,kernelsu"
}
class MotorolaSignature27 {
+DEVICE_FAMILY="motorola-signature-27"
+SOC_VENDOR="auto-detect"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+GPU_STACK="auto-adreno-mali-vulkan"
+WIFI_DRIVER="ath11k,mt7921e"
+BT_DRIVER="hci_qca,hci_mtk"
+DISPLAY_REFRESH_HZ="120"
+ARM32_TRANSLATION="libndk_translation,libhoudini"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2-libcamera"
+DUALBOOT_MODES="magisk-service-d,kernelsu,init-boot-repack,termux-proot"
}
class GenericArm64GKI {
+DEVICE_FAMILY="generic-arm64-gki"
+SOC_VENDOR="generic"
+BOOT_HEADER_VERSION="3"
+RAMDISK_PARTITION="boot"
+STORAGE_DRIVER="ufshcd_pltfrm,mmc_block"
+GPU_STACK="vulkan-mesa-llvmpipe"
+WIFI_DRIVER="cfg80211,mac80211"
+BT_DRIVER="btusb,hci_uart"
+DISPLAY_REFRESH_HZ="60"
+ARM32_TRANSLATION="auto"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2"
+DUALBOOT_MODES="magisk-service-d,kernelsu,termux-proot"
}
GooglePixel --|> Profile
MotorolaSignature27 --|> Profile
GenericArm64GKI --|> Profile
```

**Diagram sources**
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

**Section sources**
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

### Runtime Bootstrap Integration
The runtime bootstrap:
- Locates the detection script relative to its own path.
- Executes the detector during setup and status actions.
- Performs additional runtime tasks: mounting binderfs, configuring zRAM, ensuring PipeWire/shared directories, running optional driver checks, and applying sysctl hardening.

```mermaid
sequenceDiagram
participant User as "User/Service"
participant Runtime as "prime-runtime-setup.sh"
participant Detect as "prime-device-detect.sh"
participant Kernel as "Kernel/Firmware"
User->>Runtime : Run setup/status
Runtime->>Detect : Execute detector
Detect-->>Runtime : Print device info and profile
Runtime->>Kernel : Mount binderfs, configure zRAM
Runtime->>Kernel : Apply sysctl hardening
Runtime-->>User : Report runtime state
```

**Diagram sources**
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)

**Section sources**
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

## Dependency Analysis
- Build-time integration:
  - The post-build script installs the detection script and runtime bootstrap into the target rootfs.
- Runtime dependencies:
  - getprop availability determines whether Android properties can be read directly.
  - DMI files provide fallback brand/model values.
  - uname provides architecture fallback.
  - Profile files must exist under PRIME_DEVICE_PROFILES or the default location for profile_path to be emitted.

```mermaid
graph LR
POSTBUILD["post-build.sh"] --> INSTALL["Install scripts to rootfs"]
INSTALL --> DETECT["prime-device-detect.sh"]
INSTALL --> RUNTIME["prime-runtime-setup.sh"]
RUNTIME --> DETECT
DETECT --> GETPROP["getprop"]
DETECT --> DMI["/sys/class/dmi/id/*"]
DETECT --> UNAME["uname -m"]
DETECT --> PROFILES["device-profiles/*.conf"]
```

**Diagram sources**
- [post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

**Section sources**
- [post-build.sh:34-43](file://buildroot/board/prime-os/post-build.sh#L34-L43)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

## Performance Considerations
- Property retrieval is lightweight: getprop calls are fast and guarded by redirections to suppress errors.
- Fallbacks avoid expensive operations; they only run when primary sources fail.
- Pattern matching is O(1) due to fixed case branches.
- Profile existence check is a single filesystem test.
- Overall detection cost is minimal and suitable for early boot or runtime initialization.

## Troubleshooting Guide
Common issues and resolutions:
- getprop not available:
  - Cause: Running outside Android context or without property service.
  - Resolution: Ensure getprop is installed or rely on DMI fallbacks. Verify /sys/class/dmi/id/sys_vendor and product_name exist.
- Incorrect brand/model detection:
  - Cause: Missing or empty getprop values.
  - Resolution: Confirm DMI entries are populated; otherwise expect unknown values and generic profile selection.
- Wrong profile selected:
  - Cause: Brand/model does not match known patterns.
  - Resolution: Add a new profile and extend the case statement to include your device family.
- Missing profile_path:
  - Cause: Profile file not present under PRIME_DEVICE_PROFILES or default directory.
  - Resolution: Place the .conf file in the expected directory or set PRIME_DEVICE_PROFILES accordingly.
- Runtime setup failures:
  - Cause: binderfs not mounted, missing directories, or sysctl hardening errors.
  - Resolution: Run the runtime setup again; verify mount points and permissions; ensure required binaries are present.

Operational tips:
- Inspect output keys: brand, model, soc, abis, profile, and optional profile_path.
- Validate profile contents for your device’s GPU, WiFi, BT, and camera backends.
- Use the Notes field in profiles for device-specific guidance (e.g., bootloader unlock requirements, init_boot vs boot.img).

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-runtime-setup.sh:1-36](file://android-runtime/prime-runtime-setup.sh#L1-L36)

## Conclusion
The device detection system provides a concise, resilient mechanism to identify Android phones and choose appropriate runtime and driver profiles. By combining Android properties, DMI fallbacks, and simple pattern matching, it ensures broad coverage across Pixel, Motorola Signature 27, and generic ARM64 GKI devices. The modular profile design allows easy extension for new devices while maintaining predictable behavior through explicit defaults and clear output for downstream consumers.

## Appendices

### Example Device Property Outputs
Typical outputs you may see after running the detector:
- brand=Google
- model=Pixel 7
- soc=tensor
- abis=arm64-v8a,armeabi-v7a,armeabi
- profile=google-pixel.conf
- profile_path=/etc/prime/devices/google-pixel.conf

For Motorola Signature 27:
- brand=Motorola
- model=signature 27
- soc=auto-detect
- abis=arm64-v8a,armeabi-v7a,armeabi
- profile=motorola-signature-27.conf
- profile_path=/etc/prime/devices/motorola-signature-27.conf

For generic ARM64 GKI:
- brand=unknown
- model=unknown
- soc=aarch64
- abis=aarch64
- profile=generic-arm64-gki.conf
- profile_path=/etc/prime/devices/generic-arm64-gki.conf

These examples illustrate how fallbacks produce consistent key=value lines even when Android properties are unavailable.

### Extending the System With Custom Device Profiles
To add support for a new device:
- Create a new .conf file under device-profiles with the desired settings (DEVICE_FAMILY, SOC_VENDOR, ARCH, BOOT_HEADER_VERSION, RAMDISK_PARTITION, STORAGE_DRIVER, GPU_STACK, WIFI_DRIVER, BT_DRIVER, DISPLAY_REFRESH_HZ, ANDROID_RUNTIME, ARM32_TRANSLATION, BINDER_DEV, AUDIO_BACKEND, CAMERA_BACKEND, AVB_FLAGS, DUALBOOT_MODES, NOTES).
- Extend the case statement in the detection script to match your device’s brand/model patterns and select the new profile.
- Ensure the profile file exists under PRIME_DEVICE_PROFILES or the default directory so profile_path is emitted.
- Test by running the detector and verifying the correct profile is selected and the path is printed.

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)