# Dual-Boot Configuration

<cite>
**Referenced Files in This Document**
- [prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [setup-dualboot-any-phone.ps1](file://scripts/setup-dualboot-any-phone.ps1)
- [build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [DualBootApp.qml](file://ui/qml/apps/DualBootApp.qml)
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
9. [Security and Data Isolation](#security-and-data-isolation)
10. [Migration Strategies](#migration-strategies)
11. [Conclusion](#conclusion)

## Introduction
This document explains how Prime Harmattan OS dual-boots with Android on ARM64 phones. It covers the dual-boot menu, boot selection mechanisms, partition and image handling, setup procedures using the Windows helper script, post-image Android integration, recovery behavior, troubleshooting, security considerations, data isolation, and migration strategies. The goal is to make dual-booting safe, predictable, and recoverable even when a custom kernel or initramfs fails.

## Project Structure
The dual-boot feature spans several directories:
- `dualboot/` contains the framebuffer-based boot chooser used by the initramfs menu.
- `scripts/` contains helpers for building images, repacking stock boot images, and installing the dual-boot hook on any phone.
- `buildroot/board/prime-os/` contains the Android post-image hook that packages the kernel, initramfs, and optional DTB into an Android boot image.
- `android-runtime/` provides Android compatibility runtime initialization via Waydroid and binderfs.
- `ui/qml/apps/DualBootApp.qml` exposes dual-boot controls inside the Prime UI.
- `docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md` documents supported devices, boot paths, and recovery steps.

```mermaid
graph TB
A["scripts/setup-dualboot-any-phone.ps1"] --> B["Phone /sdcard/PrimeOS"]
C["scripts/build-dualboot-image.sh"] --> D["out/android/boot-dualboot-prime-os.img"]
E["buildroot/board/prime-os/post-image-android.sh"] --> F["out/android/boot-prime-os.img"]
G["dualboot/prime-bootmenu.c"] --> H["Initramfs menu"]
I["ui/qml/apps/DualBootApp.qml"] --> J["prime-dualboot CLI"]
K["android-runtime/prime-android-setup.sh"] --> L["Waydroid + binderfs"]
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:26-84](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L26-L84)

## Core Components
- Initramfs bootloader chooser: A small static binary that renders a framebuffer menu and reads environment variables to decide which OS to start. It supports Volume Up/Down and Power/Enter input, keyboard shortcuts, and a countdown timer. On failure thresholds, it forces Android into safe mode.
- Image builder: Repacks a stock `boot.img` or `init_boot.img`, preserving header version, page size, OS version, patch level, and command line. It compiles the chooser into the ramdisk and rebuilds the image.
- Android post-image hook: Copies kernel, initramfs, and rootfs into the Android output directory and optionally builds a standalone boot image using `mkbootimg`.
- Setup helper: Detects the device, pushes the dual-boot program and rootfs image, installs the restart hook (rooted or Termux), and sets the next boot target.
- Android runtime setup: Initializes binderfs and Waydroid, optionally enabling Google Play Services through the firewall.
- UI app: Provides install, next-boot selection, recovery, and logging inside the Prime UI.

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

## Architecture Overview
The dual-boot architecture has two primary paths:
- Shared-kernel path: Uses Magisk or KernelSU to install a restart hook (`prime-dualboot`) that starts Prime Harmattan OS from `/sdcard/PrimeOS/prime-os-rootfs.img` without modifying the stock boot image.
- Initramfs path: Repacks the stock `boot.img` or `init_boot.img` with a new ramdisk containing the chooser binary and init logic. The chooser runs before Android or Prime OS and lets you select the next system.

```mermaid
sequenceDiagram
participant User as "User"
participant Script as "setup-dualboot-any-phone.ps1"
participant Phone as "Android Phone"
participant Hook as "prime-dualboot"
participant Menu as "prime-bootmenu"
participant OS as "Prime OS / Android"
User->>Script : Run with -Next prime
Script->>Phone : Push prime-dualboot and rootfs
Script->>Phone : Install hook (root or Termux)
Phone-->>Script : Status OK
User->>Phone : Reboot
Phone->>Menu : Start if initramfs path
Menu->>Hook : Read PRIME_NEXT, PRIME_FAILS
alt Safe mode or timeout
Menu->>OS : Boot Android
else Selected Prime
Menu->>OS : Boot Prime Harmattan OS
end
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

## Detailed Component Analysis

### Initramfs Boot Menu (prime-bootmenu.c)
The chooser runs early in the boot process. It:
- Opens the framebuffer and serial console.
- Reads environment variables: `PRIME_NEXT`, `PRIME_DEVICE`, `PRIME_TIMEOUT`, `PRIME_FAILS`.
- Displays options: Prime Harmattan OS, Android, Recovery shell, Power off.
- Supports hardware buttons (Volume Up/Down, Power/Enter) and keyboard keys (1–4, arrow keys).
- Enforces safe mode after three failed Prime boots by defaulting to Android.
- Exits with a code indicating the selected option; the parent init uses this to start the chosen system.

```mermaid
flowchart TD
Start(["Start prime-bootmenu"]) --> Env["Read PRIME_NEXT, PRIME_DEVICE,<br/>PRIME_TIMEOUT, PRIME_FAILS"]
Env --> Mode{"Safe mode?"}
Mode --> |Yes| SelectAndroid["Select Android"]
Mode --> |No| SelectDefault["Select saved or Prime"]
SelectAndroid --> Loop["Render menu and wait for input"]
SelectDefault --> Loop
Loop --> Input{"Input received?"}
Input --> |Timeout| BootSelected["Boot selected OS"]
Input --> |Power/Enter| BootSelected
Input --> |Volume/Keys| UpdateSelection["Update selection"]
UpdateSelection --> Loop
BootSelected --> ExitCode["Return exit code to init"]
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)

### Dual-Boot Image Builder (build-dualboot-image.sh)
This script:
- Unpacks the stock `boot.img` or `init_boot.img`.
- Preserves header version, page size, OS version, patch level, and command line.
- Extracts the original Android ramdisk (gzip or lz4), renames `/init` to `/init.android`, and adds the compiled chooser and minimal busybox utilities.
- Rebuilds the image with `mkbootimg`, including optional kernel and DTB arguments depending on header version.
- Outputs either `boot-dualboot-prime-os.img` or `init_boot-dualboot-prime-os.img`.

```mermaid
flowchart TD
Start(["Start build-dualboot-image.sh"]) --> CheckStock["Check stock image exists"]
CheckStock --> Unpack["Unpack stock image"]
Unpack --> Preserve["Preserve header metadata<br/>and cmdline"]
Preserve --> Ramdisk["Extract ramdisk (gzip/lz4)"]
Ramdisk --> Rename["Rename /init to /init.android"]
Rename --> Compile["Compile prime-bootmenu"]
Compile --> Busybox["Add busybox applets"]
Busybox --> Pack["Pack new ramdisk"]
Pack --> BuildImg["Build mkbootimg args based on header"]
BuildImg --> Output["Write out/android/*-dualboot-prime-os.img"]
```

**Diagram sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

**Section sources**
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

### Android Post-Image Hook (post-image-android.sh)
This hook:
- Copies the kernel, initramfs, and rootfs into `out/android/`.
- Optionally includes a device-specific DTB via `PRIME_DEVICE_DTB`.
- Builds a standalone Android boot image using `mkbootimg` with a default command line and configurable header version.

```mermaid
flowchart TD
Start(["post-image-android.sh"]) --> CopyKernel["Copy kernel-Image.gz"]
CopyKernel --> CopyRamdisk["Copy initramfs.cpio.gz"]
CopyRamdisk --> CopyRootfs["Copy prime-os-rootfs.img"]
CopyRootfs --> DTB{"DTB provided?"}
DTB --> |Yes| AddDTB["Add --dtb argument"]
DTB --> |No| SkipDTB["Skip DTB"]
AddDTB --> Mkbootimg["Run mkbootimg"]
SkipDTB --> Mkbootimg
Mkbootimg --> Output["Produce boot-prime-os.img"]
```

**Diagram sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### Setup Helper (setup-dualboot-any-phone.ps1)
This PowerShell helper:
- Requires `adb` and detects connected devices.
- Pushes `prime-dualboot` and the rootfs image to `/sdcard/PrimeOS/`.
- Installs the restart hook using root (`su`) when available, otherwise falls back to Termux execution.
- Sets the next boot target to `prime` or `android`.

```mermaid
sequenceDiagram
participant Dev as "Developer PC"
participant ADB as "ADB"
participant Phone as "Android Phone"
participant Hook as "prime-dualboot"
Dev->>ADB : scripts/setup-dualboot-any-phone.ps1
ADB->>Phone : mkdir /sdcard/PrimeOS
ADB->>Phone : push prime-dualboot
ADB->>Phone : push prime-os-rootfs.img
ADB->>Phone : su -c 'sh /sdcard/PrimeOS/prime-dualboot install'
ADB->>Phone : su -c 'sh /sdcard/PrimeOS/prime-dualboot next prime'
Phone-->>Dev : Done message
```

**Diagram sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)

**Section sources**
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)

### Android Runtime Integration (prime-android-setup.sh)
This script initializes the Android compatibility layer:
- Mounts binderfs for Android 7–17 support.
- Initializes Waydroid with GAPPS or VANILLA profiles.
- Enables scoped Play Store/GMS endpoints via the Prime Firewall.
- Reports status of the runtime and binderfs mount.

```mermaid
flowchart TD
Start(["prime-android-setup.sh"]) --> Action{"Action"}
Action --> |init| Binder["Mount binderfs"]
Binder --> Waydroid["Initialize Waydroid (GAPPS/VANILLA)"]
Action --> |enable-play-services| Firewall["Disable company block for Google"]
Firewall --> Service["Start waydroid-container"]
Action --> |status| Report["Print API range, GMS mode, binderfs state"]
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

### UI Controls (DualBootApp.qml)
The QML app exposes:
- Install/reinstall actions.
- Next-boot selection between Prime Harmattan OS and Android.
- Recovery to Android and reset of the fail counter.
- Logging of last boot and failure count.

```mermaid
classDiagram
class DualBootApp {
+string nextOs
+bool installed
+int fails
+string lastBoot
+var logLines
+runBootHook()
+addLog(text)
}
class Buttons {
+Install/Reinstall
+Run boot hook
+Next : Prime / Android
+Recover to Android
}
DualBootApp --> Buttons : "UI controls"
```

**Diagram sources**
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

**Section sources**
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

## Dependency Analysis
- The initramfs menu depends on environment variables set by the parent init and the presence of framebuffer and input devices.
- The image builder depends on `unpack_bootimg`, `mkbootimg`, cross-compiler, `cpio`, and `gzip`/`lz4`.
- The Android post-image hook depends on `mkbootimg` and optional DTB file.
- The setup helper depends on `adb` and either root access or Termux environment.
- The Android runtime setup depends on Waydroid and binderfs availability.

```mermaid
graph LR
Menu["prime-bootmenu.c"] --> Env["Environment Variables"]
Builder["build-dualboot-image.sh"] --> Tools["unpack_bootimg/mkbootimg/cross-gcc"]
PostImg["post-image-android.sh"] --> Mkb["mkbootimg"]
Setup["setup-dualboot-any-phone.ps1"] --> ADB["adb"]
Runtime["prime-android-setup.sh"] --> Waydroid["Waydroid"]
UI["DualBootApp.qml"] --> CLI["prime-dualboot CLI"]
```

**Diagram sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

**Section sources**
- [prime-bootmenu.c:1-275](file://dualboot/prime-bootmenu.c#L1-L275)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [DualBootApp.qml:1-191](file://ui/qml/apps/DualBootApp.qml#L1-L191)

## Performance Considerations
- Keep the initramfs minimal: only include necessary busybox applets and the chooser binary to reduce boot time.
- Prefer shared-kernel dual-boot (Magisk/KernelsU) when possible to avoid repacking boot images and reduce flashing overhead.
- Use A/B slot switching for native kernel testing to avoid repeated flashing and minimize risk.
- Ensure binderfs is mounted efficiently and Waydroid containers are pre-initialized to reduce first-run latency.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No ADB connection: Verify USB debugging, use a data cable, and accept the pairing prompt on the phone.
- Custom boot image prevents boot: Re-flash backed-up `stock-vbmeta.img` plus `stock-init_boot.img` or `stock-boot.img` via fastboot.
- Split APK installation failures: Use `adb install-multiple` with base and split files.
- Dual-boot loop to Android: This indicates safe mode after three failed Prime boots. Inspect logs and run recovery commands.
- Missing rootfs image: Ensure `/sdcard/PrimeOS/prime-os-rootfs.img` exists before running the boot hook.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)
- [prime-bootmenu.c:178-190](file://dualboot/prime-bootmenu.c#L178-L190)
- [DualBootApp.qml:33-52](file://ui/qml/apps/DualBootApp.qml#L33-L52)

## Security and Data Isolation
- Safe mode: After three failed Prime boots, the chooser defaults to Android to prevent bricking.
- Firewall integration: Scoped Play Store/GMS endpoints can be allowed via the Prime Firewall while keeping other company blocks intact.
- Sandboxing: Untrusted apps and Android runtimes can be isolated using namespaces and cgroups.
- Hardening: System hardening applies TCP BBR, zRAM tuning, ASLR, pointer restrictions, and anti-spoofing settings.
- Encryption: LUKS2 and Android fscrypt can manage encrypted storage for sensitive data.

**Section sources**
- [prime-android-setup.sh:25-31](file://android-runtime/prime-android-setup.sh#L25-L31)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:253-269](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L253-L269)

## Migration Strategies
- From shared-kernel to initramfs: If you want a true pre-Android chooser, repack your stock `boot.img` or `init_boot.img` using the dual-boot image builder and flash via fastboot.
- From initramfs to shared-kernel: Remove the custom boot image and rely on the Magisk/KernelsU restart hook to keep stock partitions untouched.
- A/B slot migration: Test Prime OS on slot B while keeping Android on slot A; switch slots with fastboot commands.
- Non-root trial: Use Termux + proot + Qt/QML for locked phones; uninstall removes everything cleanly without partition edits.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:178-194](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L178-L194)
- [build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [setup-dualboot-any-phone.ps1:1-58](file://scripts/setup-dualboot-any-phone.ps1#L1-L58)

## Conclusion
Prime Harmattan OS dual-booting on Android phones offers multiple safe paths: a shared-kernel restart hook, an initramfs chooser, A/B slot switching, and non-root trials. The initramfs menu enforces safe mode after repeated failures, while the setup helper streamlines installation across rooted and Termux environments. Post-image hooks and Android runtime setup integrate seamlessly with Waydroid and binderfs. With careful backups, proper image repacking, and recovery procedures, users can safely experiment with Prime OS alongside Android.

[No sources needed since this section summarizes without analyzing specific files]