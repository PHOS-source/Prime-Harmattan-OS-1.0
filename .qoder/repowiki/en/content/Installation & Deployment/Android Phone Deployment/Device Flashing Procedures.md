# Device Flashing Procedures

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [flash-infinix-smart20.ps1](file://scripts/flash-infinix-smart20.ps1)
- [ANDROID_AND_INFINIX_SMART_20.md](file://docs/ANDROID_AND_INFINIX_SMART_20.md)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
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
10. [Appendices](#appendices)

## Introduction
This document provides detailed flashing procedures for Android devices running Prime Harmattan OS, with a focus on the Infinix Smart 20. It covers bootloader unlocking, partition preparation, image deployment using the provided Windows PowerShell helper script, device-specific requirements, USB debugging and recovery/fastboot access, error handling, rollback to stock firmware, and general guidelines for supporting new devices. The goal is to make the process safe, repeatable, and understandable even for users with limited technical background.

## Project Structure
The relevant parts of this repository for device flashing are:
- scripts/flash-infinix-smart20.ps1: Windows PowerShell helper that performs fastboot operations for the Infinix Smart 20.
- docs/ANDROID_AND_INFINIX_SMART_20.md: Device-specific guide for Infinix Smart 20, including hardware requirements, warnings, step-by-step instructions, and dual-boot notes.
- docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md: General setup, build, and dual-boot guidance across multiple Android devices.
- tests/verify-prime-os.ps1: Verification checks that include references to the ARM64 Android build configuration and the flash script.
- README.md: High-level project overview and pointers to the Android phone guides.

```mermaid
graph TB
A["User"] --> B["Windows PowerShell"]
B --> C["scripts/flash-infinix-smart20.ps1"]
C --> D["fastboot (Android Platform Tools)"]
C --> E["adb (Android Platform Tools)"]
D --> F["Infinix Smart 20 Bootloader"]
E --> F
F --> G["Prime OS boot image"]
```

**Diagram sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [ANDROID_AND_INFINIX_SMART_20.md:39-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L39-L92)

**Section sources**
- [README.md:76-83](file://README.md#L76-L83)
- [ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:26-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L26-L84)

## Core Components
- Flashing Script: scripts/flash-infinix-smart20.ps1 orchestrates fastboot commands to disable AVB verity on vbmeta and flash the Prime OS boot image, then reboots the device.
- Device Documentation: docs/ANDROID_AND_INFINIX_SMART_20.md explains prerequisites, warnings, unlock steps, and restore procedures for Infinix Smart 20.
- Build and Dual-Boot Guidance: docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md describes building images, dual-boot strategies, and common troubleshooting.
- Verification: tests/verify-prime-os.ps1 includes checks related to ARM64 Android kernel fragments and the presence of fastboot usage in the flash script.

Key responsibilities:
- Validate environment (fastboot availability, boot image existence).
- Optionally preview commands via DryRun.
- Prompt user confirmation before modifying partitions.
- Patch vbmeta if provided.
- Flash boot image and reboot.

**Section sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [ANDROID_AND_INFINIX_SMART_20.md:31-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L31-L92)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:57-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L57-L84)
- [verify-prime-os.ps1:234-243](file://tests/verify-prime-os.ps1#L234-L243)

## Architecture Overview
The flashing workflow integrates PC tools, the device bootloader, and Prime OS images. The script acts as a controlled interface to fastboot, ensuring safety checks and clear prompts.

```mermaid
sequenceDiagram
participant User as "User"
participant PS as "PowerShell"
participant Script as "flash-infinix-smart20.ps1"
participant ADB as "adb"
participant FB as "fastboot"
participant Dev as "Infinix Smart 20"
User->>PS : Run script (optionally -DryRun)
PS->>Script : Invoke script
Script->>ADB : Check connection (optional)
Script->>FB : Verify device list
alt DryRun
Script-->>User : Print planned commands
else Real execution
Script->>User : Confirm backup & unlock
Script->>FB : Disable AVB verity on vbmeta (if present)
Script->>FB : Flash boot image
Script->>FB : Reboot device
FB-->>Dev : Apply changes and restart
end
```

**Diagram sources**
- [flash-infinix-smart20.ps1:14-61](file://scripts/flash-infinix-smart20.ps1#L14-L61)
- [ANDROID_AND_INFINIX_SMART_20.md:73-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L73-L92)

## Detailed Component Analysis

### Flashing Script: scripts/flash-infinix-smart20.ps1
Purpose:
- Provide a safe, guided way to flash Prime OS onto Infinix Smart 20 using fastboot.
- Enforce preconditions and user confirmation.
- Support dry-run mode to preview actions without making changes.

Behavior summary:
- Validates fastboot availability and prints helpful installation guidance if missing.
- Checks for the expected boot image path; aborts if not found.
- Optionally shows adb devices output when adb is available.
- Verifies fastboot device connectivity.
- In DryRun mode, prints the exact fastboot commands it would execute and exits safely.
- Prompts the user to confirm they have backed up stock images and unlocked the bootloader; aborts unless explicitly confirmed.
- If stock-vbmeta.img exists, patches vbmeta with AVB verity disabled; otherwise warns about potential AVB2.0 boot failures.
- Flashes the Prime OS boot image to the boot partition.
- Reboots the device into Prime OS.

Error handling:
- Uses strict error behavior to stop on failures.
- Provides explicit errors for missing tools or images.
- Warns when vbmeta patch is skipped due to missing file.

Rollback procedure:
- Restore stock firmware by flashing your backed-up stock-vbmeta.img and stock boot image, then rebooting.

```mermaid
flowchart TD
Start(["Start Script"]) --> CheckFastboot["Check fastboot installed"]
CheckFastboot --> FastbootOK{"fastboot found?"}
FastbootOK --> |No| ErrorFastboot["Exit with install guidance"]
FastbootOK --> |Yes| CheckBootImage["Check boot image path"]
CheckBootImage --> ImageOK{"Image exists?"}
ImageOK --> |No| ErrorImage["Exit with build guidance"]
ImageOK --> |Yes| CheckADB["Optional: check adb devices"]
CheckADB --> VerifyFB["Verify fastboot devices"]
VerifyFB --> DryRun{"DryRun flag?"}
DryRun --> |Yes| Preview["Print planned commands and exit"]
DryRun --> |No| Confirm["Prompt user confirmation"]
Confirm --> Confirmed{"User typed YES?"}
Confirmed --> |No| Abort["Abort safely"]
Confirmed --> |Yes| VbmetaCheck{"stock-vbmeta.img exists?"}
VbmetaCheck --> |Yes| PatchVbmeta["Disable AVB verity on vbmeta"]
VbmetaCheck --> |No| WarnVbmeta["Warn about skipping vbmeta patch"]
PatchVbmeta --> FlashBoot["Flash boot image"]
WarnVbmeta --> FlashBoot
FlashBoot --> Reboot["Reboot device"]
Reboot --> End(["End"])
```

**Diagram sources**
- [flash-infinix-smart20.ps1:10-61](file://scripts/flash-infinix-smart20.ps1#L10-L61)

**Section sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)

### Device-Specific Requirements: Infinix Smart 20
Hardware and software prerequisites:
- CPU architecture: ARM64 aarch64 (MediaTek Helio G81 Ultimate meets requirement).
- RAM: 3 GB or 4 GB (meets and exceeds minimum).
- Storage: 64 GB or 128 GB plus microSD (meets requirement).
- Display: 6.78" IPS LCD at 720×1576, 120 Hz.
- OS/Bootloader: Android 16 (XOS 16) with MediaTek Verified Boot (AVB 2.0).

Critical warnings:
- Always back up stock boot.img and vbmeta.img before flashing.
- Financing or MDM locks can block fastboot flashing unlock.
- Many MediaTek bootloaders disable temporary fastboot boot; flashing boot + patching vbmeta is required.
- Display/Wi-Fi/modem bring-up may require a device-specific DTB or vendor kernel source with the ARM64 Android fragment.

USB debugging and recovery/fastboot access:
- Enable Developer Options by tapping Build Number seven times.
- Enable USB Debugging and OEM Unlocking in Developer Options.
- Use adb to verify connection and reboot to bootloader.
- Use fastboot to verify device visibility and perform unlock.

**Section sources**
- [ANDROID_AND_INFINIX_SMART_20.md:22-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L22-L36)
- [ANDROID_AND_INFINIX_SMART_20.md:57-71](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L57-L71)

### Partition Preparation and Image Deployment
Partition preparation:
- Ensure the device is in fastboot mode.
- Back up stock boot.img and vbmeta.img.
- Place stock-vbmeta.img at out/android/stock-vbmeta.img for the script to use.

Image deployment:
- Build the ARM64 Android target to produce boot-prime-os.img.
- Optionally run the script with -DryRun to preview commands.
- Execute the script to disable AVB verity on vbmeta (if provided), flash boot-prime-os.img, and reboot.

Restore to stock:
- Reboot to fastboot.
- Flash stock-vbmeta.img and stock boot image.
- Reboot to return to XOS/Android.

**Section sources**
- [ANDROID_AND_INFINIX_SMART_20.md:39-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L39-L92)

### General Guidelines for Supporting New Devices
Guidelines derived from the repository’s broader documentation:
- Hardware baseline: ARM64 aarch64 CPU, sufficient RAM and storage, unlockable bootloader, and kernel features like nftables and evdev support.
- Device tree and drivers: For MediaTek SoCs, supply an extracted stock .dtb or compile with the ARM64 Android fragment to ensure display, Wi-Fi, and modem functionality.
- Dual-boot options: Use Magisk/KernelSU service.d hooks, initramfs chooser, A/B slot switching, or non-root Termux/proot depending on device capabilities and risk tolerance.
- Firewall considerations: Shared-kernel dual-boot requires CONFIG_NF_TABLES=y in the stock kernel.

Compatibility matrices:
- Qualcomm Snapdragon: drm_msm (Adreno), ath11k Wi-Fi, hci_qca, ufshcd_pltfrm.
- MediaTek Dimensity/Helio: mediatek_drm, mt7921e/mt76, hci_mtk, mmc_block/ufshcd_pltfrm; note fastboot boot limitations and need for vbmeta patching.
- Samsung Exynos/Snapdragon: Odin Download Mode preferred; consider non-root routes or Magisk repack.

**Section sources**
- [ANDROID_AND_INFINIX_SMART_20.md:1-20](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L20)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:178-194](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L178-L194)

## Dependency Analysis
The flashing process depends on external tools and outputs from the build system:
- fastboot and adb must be installed and discoverable in PATH.
- The script expects boot-prime-os.img in out/android/.
- Optional stock-vbmeta.img in out/android/ enables AVB verity disabling.
- Verification script references ARM64 Android kernel fragments and confirms fastboot usage in the flash script.

```mermaid
graph LR
Build["Build System<br/>out/android/boot-prime-os.img"] --> Script["flash-infinix-smart20.ps1"]
StockVB["Stock VBMeta<br/>out/android/stock-vbmeta.img"] --> Script
Script --> FB["fastboot"]
Script --> ADB["adb"]
FB --> Device["Infinix Smart 20"]
ADB --> Device
```

**Diagram sources**
- [flash-infinix-smart20.ps1:14-61](file://scripts/flash-infinix-smart20.ps1#L14-L61)
- [verify-prime-os.ps1:234-243](file://tests/verify-prime-os.ps1#L234-L243)

**Section sources**
- [flash-infinix-smart20.ps1:14-61](file://scripts/flash-infinix-smart20.ps1#L14-L61)
- [verify-prime-os.ps1:234-243](file://tests/verify-prime-os.ps1#L234-L243)

## Performance Considerations
- Keep fastboot and adb updated to avoid compatibility issues with newer bootloaders.
- Avoid unnecessary repeated flashes; use DryRun to validate commands first.
- Ensure stable USB connections and adequate power during flashing to prevent interruptions.
- On MediaTek devices, expect longer boot times until proper drivers and DTB are configured.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- fastboot not found: Install Android Platform Tools and ensure they are in PATH.
- Boot image not found: Build the ARM64 Android target to generate boot-prime-os.img.
- No device detected: Use a data-capable USB cable, enable USB debugging, accept the prompt on the phone, and verify adb/fastboot visibility.
- Boot failure after custom boot/vbmeta: Re-flash stock-vbmeta.img and stock boot image, then reboot.
- Split APK installation failures: Use install-multiple with base and split_config files.
- Dual-boot looped back to Android: Safe mode triggers after failed boots; inspect logs and use recovery commands.

Device-specific notes:
- Financing/MDM locks may block bootloader unlock; obtain official unlock keys where supported.
- MediaTek fastboot boot limitation: Flash boot and patch vbmeta instead of temporary boot.
- Display/Wi-Fi/modem bring-up: Supply device-specific DTB or build with vendor kernel source and ARM64 Android fragment.

**Section sources**
- [flash-infinix-smart20.ps1:17-25](file://scripts/flash-infinix-smart20.ps1#L17-L25)
- [ANDROID_AND_INFINIX_SMART_20.md:31-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L31-L36)
- [ANDROID_AND_INFINIX_SMART_20.md:86-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L86-L92)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:284-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L284-L293)

## Conclusion
Flashing Prime Harmattan OS onto the Infinix Smart 20 involves careful preparation, validated tooling, and adherence to device-specific constraints. The provided PowerShell script streamlines the process with safety checks, dry-run previews, and explicit user confirmation. By backing up stock firmware, understanding MediaTek limitations, and following the documented restore procedures, users can safely deploy Prime OS and recover to stock Android at any time. For new devices, follow the general guidelines on hardware baselines, device trees, and dual-boot strategies to ensure compatibility and minimize risk.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Quick Reference: Infinix Smart 20 Flashing Steps
- Install Android Platform Tools (adb/fastboot).
- Build ARM64 Android target to produce boot-prime-os.img.
- Back up stock boot.img and vbmeta.img.
- Enable USB Debugging and OEM Unlocking; reboot to bootloader.
- Unlock bootloader using fastboot flashing unlock.
- Place stock-vbmeta.img at out/android/stock-vbmeta.img.
- Run scripts/flash-infinix-smart20.ps1 -DryRun to preview.
- Run scripts/flash-infinix-smart20.ps1 to flash and reboot.
- To restore: flash stock-vbmeta.img and stock boot image, then reboot.

**Section sources**
- [ANDROID_AND_INFINIX_SMART_20.md:39-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L39-L92)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)