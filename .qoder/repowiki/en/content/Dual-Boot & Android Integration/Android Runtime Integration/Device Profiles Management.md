# Device Profiles Management

<cite>
**Referenced Files in This Document**
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [config.c](file://system/lib/config.c)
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

## Introduction
This document explains the device profile management system used by Prime Harmattan OS to apply hardware-specific configurations for Android runtime and drivers. It focuses on the profile file format and structure used in generic-arm64-gki.conf, google-pixel.conf, and motorola-signature-27.conf, and how profiles define hardware capabilities, driver requirements, memory limits, and performance tuning parameters. It also provides guidelines for creating custom profiles, testing compatibility, debugging issues, and understanding inheritance and override behavior.

## Project Structure
Device profiles are plain key=value configuration files located under android-runtime/device-profiles/. A detection script selects a profile based on device brand/model/SOC information, and runtime setup scripts use those values to configure the environment. The shared configuration loader parses key=value lines and exposes typed getters for numeric and boolean values.

```mermaid
graph TB
subgraph "Android Runtime"
DET["prime-device-detect.sh"]
RUN["prime-runtime-setup.sh"]
PROF["device-profiles/*.conf"]
end
subgraph "System Library"
CFG["system/lib/config.c<br/>Key=Value parser + getters"]
end
DET --> |Selects profile name| PROF
RUN --> |Uses detected profile path| PROF
CFG --> |Parses .conf files| PROF
```

**Diagram sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

**Section sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

## Core Components
- Profile files: Define per-device settings such as architecture, GPU stack, Wi-Fi/BT drivers, display refresh rate, Android runtime selection, binder device, audio/camera backends, AVB flags, dual-boot modes, and notes.
- Detection script: Reads device properties and chooses a profile filename.
- Runtime setup script: Mounts binderfs, configures zRAM, ensures runtime directories, runs driver checks, applies sysctl hardening, and prints status.
- Configuration loader: Parses key=value lines, supports comments, quoted values, and provides typed accessors (string, int, bool).

Key responsibilities:
- Profile files: Hardware capability declarations and driver hints.
- Detection: Map device identity to a profile filename.
- Runtime setup: Apply environment-level changes and verify components.
- Config loader: Provide robust parsing and retrieval utilities.

**Section sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

## Architecture Overview
The profile system is a lightweight, declarative configuration layer that informs runtime setup and driver selection.

```mermaid
sequenceDiagram
participant User as "User"
participant Detect as "prime-device-detect.sh"
participant Profiles as "device-profiles/*.conf"
participant Runtime as "prime-runtime-setup.sh"
participant Loader as "config.c"
User->>Detect : Run detection
Detect->>Profiles : Select profile by brand/model/SOC
Detect-->>Runtime : Output profile name/path
Runtime->>Loader : Load selected profile
Loader-->>Runtime : Parsed key/value entries
Runtime->>Runtime : Configure binderfs, zRAM, dirs, sysctl
Runtime-->>User : Status and readiness info
```

**Diagram sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

## Detailed Component Analysis

### Profile File Format and Structure
Profile files are simple key=value text files with optional comments. Each line defines a setting used by runtime setup or higher-level tools.

Common keys across profiles:
- DEVICE_FAMILY: Logical family identifier for grouping devices.
- SOC_VENDOR: SoC vendor hint; may be auto-detected.
- ARCH: CPU architecture ABI string.
- BOOT_HEADER_VERSION: Boot image header version used during boot repack/dual-boot operations.
- RAMDISK_PARTITION: Partition containing the ramdisk (boot or init_boot).
- STORAGE_DRIVER: Comma-separated storage driver list.
- GPU_STACK: Comma-separated GPU stack candidates.
- WIFI_DRIVER: Comma-separated Wi-Fi driver list.
- BT_DRIVER: Comma-separated Bluetooth driver list.
- DISPLAY_REFRESH_HZ: Target display refresh rate in Hz.
- ANDROID_RUNTIME: Android runtime variant (e.g., Waydroid flavor).
- ARM32_TRANSLATION: Translation libraries for 32-bit apps.
- BINDER_DEV: BinderFS device path for Android IPC.
- AUDIO_BACKEND: Audio backend selection.
- CAMERA_BACKEND: Camera backend selection.
- AVB_FLAGS: Verity/verification flags for boot images.
- DUALBOOT_MODES: Supported dual-boot strategies.
- NOTES: Human-readable guidance and caveats.

Parsing rules:
- Lines beginning with # are comments.
- Key=value pairs are parsed; values can be quoted.
- Numeric and boolean helpers exist for safe retrieval.

Example references:
- Generic ARM64 GKI profile demonstrates default choices for broad compatibility.
- Google Pixel profile sets specific GPU stacks, audio/camera backends, and init_boot usage.
- Motorola Signature 27 profile enables auto-detection for GPU and multiple translation libraries.

**Section sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

### Profile Selection and Inheritance Mechanism
Selection:
- The detection script reads device properties (brand, model, platform, ABIs) and maps them to a profile filename.
- If no explicit match is found, it falls back to the generic ARM64 GKI profile.

Inheritance and overrides:
- There is no explicit multi-file inheritance mechanism in the provided code.
- Override strategy: Create a new profile file and extend the detection logic to select it for your device family.
- For fine-grained overrides without changing detection, add a user-level profile directory and adjust PRIME_DEVICE_PROFILES to point to your overrides.

```mermaid
flowchart TD
Start(["Start"]) --> ReadProps["Read brand/model/SOC/ABIs"]
ReadProps --> Match{"Match known pattern?"}
Match --> |Yes| UseSpecific["Use device-specific profile"]
Match --> |No| UseGeneric["Use generic-arm64-gki.conf"]
UseSpecific --> End(["End"])
UseGeneric --> End
```

**Diagram sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

**Section sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

### Runtime Integration and Performance Tuning
Runtime setup performs essential initialization steps:
- Ensures binderfs is mounted for Android ART/Waydroid.
- Configures zRAM compression algorithm for better multitasking on phones with limited RAM.
- Creates required runtime directories and permissions.
- Runs driver audit if available.
- Applies kernel hardening and BBR via sysctl.

These steps complement profile settings like GPU stack, audio/camera backends, and display refresh rate.

```mermaid
flowchart TD
S(["Setup Entry"]) --> Binder["Mount binderfs"]
Binder --> ZRAM["Set zRAM compression"]
ZRAM --> Dirs["Create runtime dirs & perms"]
Dirs --> Audit["Run prime-drivers check"]
Audit --> Sysctl["Apply sysctl hardening + BBR"]
Sysctl --> Done(["Done"])
```

**Diagram sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Android Runtime Notes
The Android compatibility layer uses Waydroid over Linux binderfs and Wayland to run Android 7–17 apps alongside native Linux/Qt6 applications. Google services can be enabled through a dedicated command that adjusts firewall policies for scoped Play Store/GMS connectivity.

**Section sources**
- [README.md:1-17](file://android-runtime/README.md#L1-L17)

## Dependency Analysis
- Detection depends on device properties and maps to a profile filename.
- Runtime setup depends on the presence of binaries (waydroid, prime-drivers, sysctl) and filesystem paths.
- Configuration loader provides reusable parsing utilities for any key=value-based config.

```mermaid
graph LR
DET["prime-device-detect.sh"] --> PROF["device-profiles/*.conf"]
RUN["prime-runtime-setup.sh"] --> DET
RUN --> SYS["sysctl /dev/binderfs /run/user/1000"]
CFG["config.c"] --> PROF
```

**Diagram sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

**Section sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

## Performance Considerations
- GPU stack ordering: Place the most compatible GPU stack first in GPU_STACK to improve fallback behavior.
- Display refresh rate: Higher DISPLAY_REFRESH_HZ improves responsiveness but increases power usage; ensure the panel and drivers support it.
- zRAM compression: Using zstd balances CPU overhead and memory savings; tune only if you understand workload characteristics.
- Driver lists: Keep STORAGE_DRIVER, WIFI_DRIVER, and BT_DRIVER concise and ordered by preference to reduce probe time.
- AVB flags: Disabling verity/verification simplifies dual-boot workflows but reduces security guarantees; use cautiously.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Wrong profile selected:
  - Verify brand/model/SOC values printed by detection.
  - Adjust detection patterns or add a new profile and update detection mapping.
- Missing binderfs:
  - Ensure binderfs is mounted; runtime setup attempts to mount it automatically.
- Waydroid not installed:
  - Install the waydroid package and initialize it according to your GMS mode.
- Camera/audio not working:
  - Confirm camera_backend and audio_backend match your system’s V4L2 and PipeWire setup.
- Dual-boot failures:
  - Check AVB_FLAGS and RAMDISK_PARTITION; follow device-specific NOTES for backup and repack instructions.

Diagnostic commands:
- Run runtime status to inspect kernel, binderfs, waydroid, camera nodes, GPU nodes, pipewire, and translation libraries.
- Use detection output to confirm profile selection and path.

**Section sources**
- [prime-runtime-setup.sh:34-49](file://android-runtime/prime-runtime-setup.sh#L34-L49)
- [prime-device-detect.sh:25-32](file://android-runtime/prime-device-detect.sh#L25-L32)

## Conclusion
The device profile system provides a clear, declarative way to tailor Prime Harmattan OS for different Android devices. Profiles define hardware capabilities, driver preferences, and runtime tuning parameters. Detection maps device identity to a profile, while runtime setup applies environment changes and verifies components. To maintain device-specific optimizations, create targeted profiles, keep driver lists concise, and validate with runtime status and detection logs.

[No sources needed since this section summarizes without analyzing specific files]