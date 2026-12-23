# Dual-Boot Installation Process

<cite>
**Referenced Files in This Document**
- [setup-dualboot-any-phone.ps1](file://scripts/setup-dualboot-any-phone.ps1)
- [flash-infinix-smart20.ps1](file://scripts/flash-infinix-smart20.ps1)
- [build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [ANDROID_AND_INFINIX_SMART_20.md](file://docs/ANDROID_AND_INFINIX_SMART_20.md)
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
10. [Appendices](#appendices)

## Introduction
This document explains the dual-boot installation process for Prime Harmattan OS on supported Android devices. It covers automated Windows helper scripts, stock boot image preservation, partition layout handling, restart hooks for Magisk/KernelSU and Termux:Boot with proot environments, recovery mechanisms, device-specific requirements, pre-installation checks, backup procedures, storage management, performance considerations, and a compatibility matrix for tested devices.

## Project Structure
The dual-boot workflow is implemented through a small set of focused scripts and a C-based framebuffer menu that runs early during boot. The key artifacts are:
- A generic Windows PowerShell helper to push images and install the restart hook on any phone.
- A device-specific fastboot flasher for Infinix Smart 20.
- A build script that repacks stock boot or init_boot images while preserving metadata.
- A C program that renders an on-screen OS chooser before Android or Prime OS starts.

```mermaid
graph TB
PC["Windows Host<br/>PowerShell"] --> Helper["Generic Setup Script<br/>setup-dualboot-any-phone.ps1"]
PC --> Flasher["Device Flasher<br/>flash-infinix-smart20.ps1"]
PC --> Builder["Dual-Boot Image Builder<br/>build-dualboot-image.sh"]
Helper --> Phone["Android Device<br/>ADB / Root / Termux"]
Flasher --> Phone
Builder --> Out["out/android/<br/>boot-dualboot-prime-os.img<br/>init_boot-dualboot-prime-os.img"]
Out --> Phone
Phone --> Menu["Prime Boot Menu<br/>prime-bootmenu.c"]
Menu --> Prime["Prime Harmattan OS"]
Menu --> Android["Stock Android"]
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [ANDROID_AND_INFINIX_SMART_20.md:1-131](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L1-L131)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:1-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L1-L293)

## Core Components
- Generic dual-boot setup helper: pushes the rootfs and prime-dualboot binary, detects root, installs the restart hook, and sets the next boot target.
- Infinix Smart 20 flasher: validates prerequisites, optionally disables AVB verity via vbmeta patching, flashes the Prime OS boot image, and reboots.
- Dual-boot image builder: unpacks stock boot/init_boot, preserves header metadata and kernel/dtb/cmdline, replaces the ramdisk with a minimal initramfs containing the bootloader menu, and repacks the image.
- Framebuffer boot menu: a static ARM64 binary that draws an interactive menu using the framebuffer and evdev input, supports timeout, safe mode after repeated failures, and returns an exit code to the init script to select the OS.

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

## Architecture Overview
The dual-boot architecture combines three layers:
- Host tooling (PowerShell helpers and bash builder) to prepare images and push them to the device.
- Early boot layer (custom initramfs + prime-bootmenu.c) that intercepts the boot sequence and presents a choice between Prime OS and Android.
- Runtime integration (Magisk/KernelSU service.d hook or Termux:Boot with proot) to persist the next boot target and provide recovery.

```mermaid
sequenceDiagram
participant User as "User"
participant PC as "Windows Host"
participant ADB as "ADB/Fastboot"
participant Phone as "Android Device"
participant Init as "Initramfs /init"
participant Menu as "prime-bootmenu.c"
participant OS as "OS Target"
User->>PC : Run setup-dualboot-any-phone.ps1
PC->>Phone : Push prime-dualboot and rootfs
PC->>Phone : Install restart hook (root or Termux path)
User->>Phone : Reboot
Phone->>Init : Start custom initramfs
Init->>Menu : Launch prime-bootmenu
Menu-->>Init : Exit code selects OS
alt Prime OS selected
Init->>OS : Mount rootfs and switch_root
else Android selected
Init->>OS : Execute /init.android
end
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

## Detailed Component Analysis

### Generic Dual-Boot Setup Helper
Purpose:
- Detects ADB connectivity and enumerates connected devices.
- Pushes the prime-dualboot binary and optional rootfs image to /sdcard/PrimeOS/.
- Installs the restart hook either via root (su) or via Termux path without root.
- Sets the next boot target to Prime OS or Android.

Key behaviors:
- Requires adb; exits if not found.
- Verifies presence of rootfs image unless -SkipPush is used.
- Detects root by running su and checking uid=0; uses su when available, otherwise falls back to non-root Termux execution.
- Prints instructions to recover to Android using the installed utility.

```mermaid
flowchart TD
Start(["Start"]) --> CheckADB["Check adb availability"]
CheckADB --> |Missing| ErrorADB["Exit with error"]
CheckADB --> |Present| ListDevices["List ADB devices"]
ListDevices --> |None| ErrorNoDevice["Exit with error"]
ListDevices --> PushProgram["Push prime-dualboot to /sdcard/PrimeOS/"]
PushProgram --> CheckRootfs{"SkipPush?"}
CheckRootfs --> |Yes| SkipPush["Skip rootfs push"]
CheckRootfs --> |No| VerifyRootfs["Verify rootfs exists"]
VerifyRootfs --> |Missing| ErrorRootfs["Exit with error"]
VerifyRootfs --> PushRootfs["Push rootfs image"]
SkipPush --> InstallHook["Install restart hook"]
PushRootfs --> InstallHook
InstallHook --> HasRoot{"Has root?"}
HasRoot --> |Yes| RootPath["Run install via su"]
HasRoot --> |No| TermuxPath["Run install via Termux"]
RootPath --> SetNext["Set next boot target"]
TermuxPath --> SetNext
SetNext --> Done(["Done"])
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)

### Infinix Smart 20 Fastboot Flasher
Purpose:
- Validates fastboot and adb tools.
- Confirms presence of the built Prime OS boot image.
- Optionally performs a dry run to preview commands.
- Disables AVB verity by flashing a patched vbmeta when provided.
- Flashes the Prime OS boot image and reboots into it.

Pre-installation checks:
- fastboot must be installed.
- Boot image must exist at the expected output path.
- For AVB-enabled devices, a stock vbmeta image should be present to disable verification safely.

Recovery guidance:
- Restore stock boot and vbmeta from backups via fastboot.

```mermaid
flowchart TD
Start(["Start"]) --> CheckFastboot["Check fastboot"]
CheckFastboot --> |Missing| ErrorFB["Exit with error"]
CheckFastboot --> CheckADB["Check adb"]
CheckADB --> VerifyBootImage["Verify boot image exists"]
VerifyBootImage --> |Missing| ErrorBoot["Exit with error"]
VerifyBootImage --> DryRun{"DryRun?"}
DryRun --> |Yes| Preview["Preview commands and exit"]
DryRun --> |No| Confirm["Confirm backup and unlock"]
Confirm --> |Not YES| Abort["Abort safely"]
Confirm --> PatchVBMeta{"vbmeta provided?"}
PatchVBMeta --> |Yes| DisableAVB["Flash patched vbmeta"]
PatchVBMeta --> |No| WarnVBMeta["Warn about AVB2.0 risk"]
DisableAVB --> FlashBoot["Flash boot image"]
WarnVBMeta --> FlashBoot
FlashBoot --> Reboot["Reboot into Prime OS"]
```

**Diagram sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)

**Section sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [ANDROID_AND_INFINIX_SMART_20.md:31-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L31-L92)

### Dual-Boot Image Builder
Purpose:
- Unpacks a stock boot or init_boot image and extracts its metadata.
- Preserves header version, page size, OS version, OS patch level, and command line arguments.
- Extracts the original Android ramdisk (gzip or lz4), renames the original /init to /init.android, and injects a minimal initramfs containing the bootloader menu.
- Compiles a static ARM64 prime-bootmenu binary and includes busybox applets when available.
- Repacks the image with mkbootimg, selecting appropriate flags based on header version and presence of kernel/dtb.

Preservation details:
- Header version detection ensures compatibility across Android versions.
- Kernel inclusion only when present (GKI v4 init_boot has no kernel).
- DTB inclusion only for older headers where applicable.
- Command line preserved for older headers.

```mermaid
flowchart TD
Start(["Start"]) --> ValidateInput["Validate stock image path"]
ValidateInput --> Unpack["Unpack stock image"]
Unpack --> ReadMeta["Read header_version, pagesize, os_version,<br/>os_patch_level, cmdline"]
ReadMeta --> ExtractRamdisk["Extract ramdisk (gzip/lz4)"]
ExtractRamdisk --> RenameInit["Rename /init to /init.android"]
RenameInit --> CompileMenu["Compile prime-bootmenu (static ARM64)"]
CompileMenu --> PrepareBusybox["Prepare busybox applets"]
PrepareBusybox --> BuildCPIO["Build cpio.gz ramdisk"]
BuildCPIO --> BuildArgs["Build mkbootimg args by header version"]
BuildArgs --> OutputImg["Output dual-boot image"]
```

**Diagram sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

**Section sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:69-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L69-L84)

### Framebuffer Boot Menu
Purpose:
- Runs inside the Android initramfs before Android or Prime OS starts.
- Provides an on-screen menu selectable via volume keys and power button, plus keyboard shortcuts.
- Supports a configurable timeout and displays safe mode when Prime OS fails multiple times.
- Returns an exit code to the init script to choose the target OS.

Behavior highlights:
- Reads environment variables PRIME_NEXT, PRIME_DEVICE, PRIME_TIMEOUT, and PRIME_FAILS.
- Defaults to Prime OS unless PRIME_NEXT is android or safe mode is active.
- Draws a simple UI using framebuffer memory and mirrors text to the serial console.
- Handles power-off selection by calling reboot(RB_POWER_OFF) when available.

```mermaid
classDiagram
class FBContext {
+int fd
+uint8_t* mem
+size_t size
+uint32_t width
+uint32_t height
+uint32_t stride
+uint32_t bpp
}
class BootMenu {
+fb_init()
+fb_draw_menu()
+open_input_devices()
+main()
}
FBContext <.. BootMenu : "uses"
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

## Dependency Analysis
- Host dependencies:
  - Windows PowerShell helpers require adb and fastboot.
  - Bash builder requires unpack_bootimg, mkbootimg, aarch64-linux-gnu-gcc, cpio, gzip, and optionally lz4 and busybox-static.
- Device-side dependencies:
  - ADB connection for pushing files and executing commands.
  - Root access for installing the Magisk/KernelSU service.d hook; otherwise, Termux path is used.
  - Framebuffer and evdev input nodes for the boot menu.
- Partition/layout dependencies:
  - Stock boot or init_boot image metadata must be preserved to avoid boot failures.
  - AVB verity may need to be disabled via vbmeta patching on devices enforcing Verified Boot.

```mermaid
graph LR
PS["PowerShell Scripts"] --> ADB["adb/fastboot"]
Bash["build-dualboot-image.sh"] --> Tools["unpack_bootimg/mkbootimg/gcc/cpio/gzip"]
Tools --> Img["out/android/*-dualboot-prime-os.img"]
Img --> Phone["Android Device"]
Phone --> Menu["prime-bootmenu.c"]
Menu --> OSChoice["Prime OS or Android"]
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

## Performance Considerations
- Storage sizing:
  - Minimum free storage recommended for initramfs and rootfs; larger allocations improve stability and leave room for logs and user data.
- RAM usage:
  - Qt6/Wayland and background services like Unbound benefit from additional RAM; low-RAM devices may experience slowdowns.
- Kernel configuration:
  - When sharing the Android kernel, nftables filtering requires CONFIG_NF_TABLES=y; verify via driver checks or kernel config inspection.
- Display and drivers:
  - MediaTek SoCs often require device-specific DTB and vendor drivers for display, Wi-Fi, and modem bring-up; ensure proper DTB supply or build with device fragments.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- ADB not detected:
  - Ensure adb is installed and USB debugging is enabled; accept prompts on the device.
- Missing rootfs image:
  - Build the ARM64 Android image first; the helper will fail if the expected output file is absent.
- Bootloader locked or financing lock:
  - Unlock the bootloader following device-specific steps; financed units may block unlocking.
- AVB verity errors:
  - Provide a stock vbmeta image to disable verification; otherwise, boot may fail on AVB2.0 devices.
- No display or Wi-Fi after boot:
  - Supply the extracted stock DTB or build with the device’s kernel fragment; some MediaTek devices lack full mainline support out-of-the-box.
- Split APK installation failures:
  - Use multi-package installation commands to include all split components.
- Dual-boot looped back to Android:
  - This indicates safe mode after repeated failures; inspect logs and use recovery commands to reset the fail counter.

**Section sources**
- [ANDROID_AND_INFINIX_SMART_20.md:31-92](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L31-L92)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Conclusion
The dual-boot installation process integrates host tooling, early-boot interception, and runtime hooks to enable seamless switching between Prime Harmattan OS and Android. The generic helper streamlines setup on any phone, while the Infinix Smart 20 flasher addresses device-specific fastboot workflows. Preserving stock image metadata and providing robust recovery paths ensures safety and reliability. Proper storage allocation, kernel configuration, and device-specific DTB handling are critical for optimal performance and compatibility.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Compatibility Matrix and Tested Devices
- Google Pixel phones:
  - Clean official bootloader unlock flow; A/B slot support; GKI v4 init_boot images for newer models.
- Motorola Signature 27:
  - Companion/runtime apps may require unrestricted battery optimization; dual-boot via Magisk/KernelSU or initramfs chooser.
- Infinix Smart 20:
  - MediaTek Helio G81 Ultimate; requires careful AVB handling and possibly device-specific DTB for full bring-up.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:87-176](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L87-L176)
- [ANDROID_AND_INFINIX_SMART_20.md:22-36](file://docs/ANDROID_AND_INFINIX_SMART_20.md#L22-L36)

### Pre-Installation Checks and Backup Procedures
- Verify adb/fastboot availability and device connectivity.
- Back up stock boot.img, init_boot.img (if present), and vbmeta.img before modifying partitions.
- Unlock the bootloader only after confirming device eligibility and backing up personal data.
- For AVB-enabled devices, obtain the exact stock vbmeta image to disable verification safely.

**Section sources**
- [flash-infinix-smart20.ps1:1-61](file://scripts/flash-infinix-smart20.ps1#L1-L61)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:69-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L69-L84)

### Restart Hook Implementation Notes
- Magisk/KernelSU:
  - The generic helper installs a service.d hook when root is available; use status and next commands to manage boot targets and recover to Android.
- Termux:Boot with proot:
  - When root is unavailable, the helper executes the same install and next commands under Termux; uninstall removes everything cleanly without partition edits.

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:178-194](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L178-L194)