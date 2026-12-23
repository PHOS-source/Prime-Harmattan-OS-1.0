# Boot Menu System

<cite>
**Referenced Files in This Document**
- [prime-bootmenu.c](file://dualboot/prime-bootmenu.c)
- [init](file://dualboot/init)
- [build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [grub.cfg](file://buildroot/board/prime-os/grub.cfg)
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
The prime-bootmenu system is a minimal, framebuffer-based dual-boot chooser that runs early during Android’s initramfs before either Prime Harmattan OS or stock Android starts. It provides a Harmattan-style UI to select between:
- Prime Harmattan OS
- Android
- Recovery shell
- Power off

It reads configuration from environment variables set by the init script, supports hardware buttons and keyboard input, renders a simple menu on the framebuffer, mirrors output to the serial console for debugging, and communicates the user’s choice back to the init script via an exit code.

## Project Structure
The boot menu is implemented as a small C program compiled into the initramfs and invoked by a shell init script. The build script compiles the C source and packages it alongside the init script into the ramdisk image.

```mermaid
graph TB
A["Build Script<br/>scripts/build-dualboot-image.sh"] --> B["Compiled Binary<br/>bin/prime-bootmenu"]
A --> C["Initramfs Entry<br/>dualboot/init"]
C --> D["Framebuffer Chooser<br/>dualboot/prime-bootmenu.c"]
D --> E["Boot Choice Exit Code"]
E --> C
C --> F["Prime Harmattan OS Image"]
C --> G["Stock Android /init.android"]
C --> H["Emergency Shell"]
C --> I["Power Off"]
```

**Diagram sources**
- [build-dualboot-image.sh:59-75](file://scripts/build-dualboot-image.sh#L59-L75)
- [init:97-103](file://dualboot/init#L97-L103)
- [prime-bootmenu.c:173-274](file://dualboot/prime-bootmenu.c#L173-L274)

**Section sources**
- [build-dualboot-image.sh:59-75](file://scripts/build-dualboot-image.sh#L59-L75)
- [init:1-164](file://dualboot/init#L1-L164)

## Core Components
- Framebuffer chooser (C): Initializes the framebuffer, opens evdev input devices, renders a Harmattan-style menu, handles timeout countdown, and returns an exit code representing the selected boot option.
- Initramfs entry (shell): Mounts filesystems, locates the Prime OS image, reads configuration, sets environment variables, invokes the chooser, interprets its exit code, and boots the chosen target or falls back to safe mode after repeated failures.

Key responsibilities:
- Framebuffer initialization and drawing
- Input handling via evdev and stdin
- Timeout countdown with pause-on-input behavior
- Safe mode activation after 3 failed Prime OS boots
- Environment variable configuration
- Exit code mechanism to communicate selection to init

**Section sources**
- [prime-bootmenu.c:50-151](file://dualboot/prime-bootmenu.c#L50-L151)
- [prime-bootmenu.c:162-274](file://dualboot/prime-bootmenu.c#L162-L274)
- [init:14-95](file://dualboot/init#L14-L95)
- [init:97-164](file://dualboot/init#L97-L164)

## Architecture Overview
The boot flow begins with the initramfs entry script, which prepares the environment and launches the chooser. The chooser displays the menu, accepts input, and exits with a code. The init script then acts on that code to start the appropriate target.

```mermaid
sequenceDiagram
participant Kernel as "Kernel"
participant Init as "Initramfs /init"
participant Menu as "prime-bootmenu"
participant FB as "/dev/fb0"
participant EV as "evdev inputs"
participant Target as "Target OS / Shell / Power Off"
Kernel->>Init : Start initramfs
Init->>Init : Mount proc/sys/dev, find Prime dir
Init->>Init : Read boot.cfg, set PRIME_* env
Init->>Menu : Execute /bin/prime-bootmenu
Menu->>FB : Open and mmap framebuffer
Menu->>EV : Scan /dev/input/event*
loop Until timeout or input
Menu->>FB : Draw menu and status
Menu->>EV : Wait for key events
Menu->>Menu : Update selection and countdown
end
Menu-->>Init : Exit code (0=Prime, 1=Android, 2=Shell, 3=Power off)
alt Choice 0
Init->>Init : Validate image, increment fails
Init->>Target : switch_root to Prime OS
else Choice 1
Init->>Target : exec /init.android
else Choice 2
Init->>Target : exec /bin/sh
else Choice 3
Init->>Target : poweroff/reboot -f
end
```

**Diagram sources**
- [init:97-164](file://dualboot/init#L97-L164)
- [prime-bootmenu.c:173-274](file://dualboot/prime-bootmenu.c#L173-L274)

## Detailed Component Analysis

### Framebuffer Chooser (prime-bootmenu.c)
The chooser implements:
- Framebuffer access via /dev/fb0 (with fallback to /dev/graphics/fb0), querying screen info, and memory-mapping the framebuffer buffer.
- Simple rectangle drawing for background, accent bars, and menu items using 32-bit ARGB pixels.
- Menu rendering with Harmattan-style colors and layout, including a top cyan bar and optional safe-mode warning banner.
- Serial console mirroring by printing the same menu text to stdout for debugging over a serial console.
- Input handling:
  - Keyboard/stdin: Enter to confirm, 1–4 to jump to options, k/A and j/B to navigate up/down.
  - evdev: Volume Up/Down to navigate, Power/Enter to confirm.
- Countdown timer based on PRIME_TIMEOUT; any input pauses the countdown.
- Exit codes: 0 Prime Harmattan OS, 1 Android, 2 Recovery shell, 3 Power off.

```mermaid
flowchart TD
Start(["Start"]) --> Env["Read PRIME_NEXT, PRIME_DEVICE,<br/>PRIME_TIMEOUT, PRIME_FAILS"]
Env --> Mode{"Safe mode?"}
Mode --> |Yes| SelectAndroid["Select Android"]
Mode --> |No| SelectDefault["Select default from PRIME_NEXT"]
SelectDefault --> InitFB["Initialize framebuffer"]
SelectAndroid --> InitFB
InitFB --> OpenInputs["Open evdev event files"]
OpenInputs --> Loop["Render menu and wait for input"]
Loop --> Timeout{"Timeout reached?"}
Timeout --> |Yes| ExitCode["Return selected exit code"]
Timeout --> |No| Input{"Input received?"}
Input --> |Keyboard| HandleKB["Update selection or confirm"]
Input --> |evdev| HandleEV["Navigate or confirm"]
HandleKB --> Loop
HandleEV --> Loop
ExitCode --> End(["End"])
```

**Diagram sources**
- [prime-bootmenu.c:173-274](file://dualboot/prime-bootmenu.c#L173-L274)

**Section sources**
- [prime-bootmenu.c:60-92](file://dualboot/prime-bootmenu.c#L60-L92)
- [prime-bootmenu.c:94-151](file://dualboot/prime-bootmenu.c#L94-L151)
- [prime-bootmenu.c:162-171](file://dualboot/prime-bootmenu.c#L162-L171)
- [prime-bootmenu.c:173-274](file://dualboot/prime-bootmenu.c#L173-L274)

### Initramfs Entry (init)
The init script:
- Mounts essential filesystems and creates directories needed for the chooser and root switching.
- Locates the Prime OS directory on userdata partitions and reads boot.cfg for next OS, failure count, and timeout.
- Enforces safe mode when failures reach the threshold, resetting the counter and forcing Android.
- Exports PRIME_NEXT, PRIME_FAILS, PRIME_TIMEOUT, and PRIME_DEVICE to the chooser.
- Invokes the chooser and interprets its exit code:
  - 0: Attempt to mount and switch_root to Prime OS image; increments failure count if not successful.
  - 1: Boot stock Android via /init.android.
  - 2: Drop to emergency shell.
  - 3: Power off device.

```mermaid
flowchart TD
S(["Init Start"]) --> Prep["Mount proc/sys/dev, create dirs"]
Prep --> FindDir["Find Prime OS directory"]
FindDir --> ReadCfg["Read boot.cfg values"]
ReadCfg --> SafeCheck{"Failures >= 3?"}
SafeCheck --> |Yes| ForceAndroid["Set next=android, reset fails"]
SafeCheck --> |No| KeepCfg["Keep current config"]
ForceAndroid --> ExportEnv["Export PRIME_* env vars"]
KeepCfg --> ExportEnv
ExportEnv --> RunMenu["Run prime-bootmenu"]
RunMenu --> Choice{"Exit code"}
Choice --> |0| TryPrime["Validate image, mount, switch_root"]
Choice --> |1| BootAndroid["exec /init.android"]
Choice --> |2| Shell["exec /bin/sh"]
Choice --> |3| PowerOff["poweroff/reboot -f"]
TryPrime --> Done(["Done"])
BootAndroid --> Done
Shell --> Done
PowerOff --> Done
```

**Diagram sources**
- [init:1-164](file://dualboot/init#L1-L164)

**Section sources**
- [init:1-95](file://dualboot/init#L1-L95)
- [init:97-164](file://dualboot/init#L97-L164)

### Build Integration
The build script compiles the chooser statically for ARM64 and includes it in the initramfs alongside busybox applets and the init script.

```mermaid
graph LR
Src["dualboot/prime-bootmenu.c"] --> Bin["bin/prime-bootmenu"]
Scripts["scripts/build-dualboot-image.sh"] --> Bin
Scripts --> Ramdisk["ramdisk-dualboot.cpio.gz"]
Ramdisk --> Kernel["Kernel loads initramfs"]
```

**Diagram sources**
- [build-dualboot-image.sh:59-75](file://scripts/build-dualboot-image.sh#L59-L75)

**Section sources**
- [build-dualboot-image.sh:59-75](file://scripts/build-dualboot-image.sh#L59-L75)

## Dependency Analysis
- prime-bootmenu.c depends on:
  - Linux framebuffer API (/dev/fb0)
  - Linux input subsystem (/dev/input/event*)
  - Standard C library functions for time, select, ioctls, mmap
- init depends on:
  - Busybox utilities (mount, grep, sed, cat, wc, switch_root)
  - Filesystem drivers for userdata partitions (ext4/f2fs)
  - Device tree model string or USB product name for PRIME_DEVICE

```mermaid
graph TB
PBM["prime-bootmenu.c"] --> FB["/dev/fb0"]
PBM --> EV["/dev/input/event*"]
INIT["dualboot/init"] --> BB["Busybox utilities"]
INIT --> FS["userdata partitions"]
INIT --> DTB["/proc/device-tree/model"]
INIT --> PBM
```

**Diagram sources**
- [prime-bootmenu.c:60-92](file://dualboot/prime-bootmenu.c#L60-L92)
- [prime-bootmenu.c:162-171](file://dualboot/prime-bootmenu.c#L162-L171)
- [init:37-59](file://dualboot/init#L37-L59)
- [init:92-95](file://dualboot/init#L92-L95)

**Section sources**
- [prime-bootmenu.c:60-92](file://dualboot/prime-bootmenu.c#L60-L92)
- [prime-bootmenu.c:162-171](file://dualboot/prime-bootmenu.c#L162-L171)
- [init:37-59](file://dualboot/init#L37-L59)
- [init:92-95](file://dualboot/init#L92-L95)

## Performance Considerations
- Framebuffer drawing uses simple rectangle fills; avoid excessive redraws by only updating changed regions where possible.
- Input polling uses select with a one-second timeout; this balances responsiveness and CPU usage.
- Static linking ensures the chooser runs without dynamic dependencies in the minimal initramfs.
- Avoid blocking operations inside the input loop; keep read loops non-blocking and drain events efficiently.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No framebuffer output:
  - Verify /dev/fb0 exists; the chooser tries /dev/graphics/fb0 as a fallback.
  - Ensure the kernel exposes the framebuffer and the process has read/write access.
  - Check that the framebuffer reports 32-bit pixel format; drawing is optimized for 32bpp.
- Input devices not detected:
  - Confirm /dev/input/event* nodes exist and are readable.
  - Ensure volume keys and power button generate KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_POWER events.
  - If using a keyboard, verify stdin receives characters and arrow keys map to UP/DOWN.
- Serial console mirroring:
  - The chooser prints the menu to stdout; ensure a serial console is configured and connected.
  - For verbose debug builds, use the GRUB entry that enables ttyS0 console output.
- Safe mode activation:
  - After three failed Prime OS boots, the init script forces Android and resets the failure counter.
  - Check boot.cfg for fails and next values; correct them if necessary.
- Exit code interpretation:
  - 0 = Prime Harmattan OS, 1 = Android, 2 = Recovery shell, 3 = Power off.
  - If the wrong target boots, inspect the chooser’s selection logic and PRIME_NEXT value.

**Section sources**
- [prime-bootmenu.c:60-92](file://dualboot/prime-bootmenu.c#L60-L92)
- [prime-bootmenu.c:162-171](file://dualboot/prime-bootmenu.c#L162-L171)
- [prime-bootmenu.c:129-151](file://dualboot/prime-bootmenu.c#L129-L151)
- [init:85-95](file://dualboot/init#L85-L95)
- [init:97-164](file://dualboot/init#L97-L164)
- [grub.cfg:9-12](file://buildroot/board/prime-os/grub.cfg#L9-L12)

## Conclusion
The prime-bootmenu system provides a lightweight, hardware-friendly dual-boot chooser that integrates tightly with Android’s initramfs. It offers a clear Harmattan-style UI, robust input handling, configurable timeouts, and a reliable exit code mechanism. The init script complements this by enforcing safe mode after repeated failures and managing the transition to the selected target. With proper framebuffer and input device support, the system delivers a predictable and debuggable boot experience across compatible devices.

[No sources needed since this section summarizes without analyzing specific files]