# Hardware Abstraction Layer

<cite>
**Referenced Files in This Document**
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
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
This document describes the Hardware Abstraction Layer (HAL) in Prime Harmattan OS that provides a unified interface for accessing system information across x86_64 desktop and ARM64 Android targets. The HAL exposes a consistent API centered on the prime_sysinfo structure, reads hardware parameters from sysfs and procfs, and integrates with a driver management daemon to verify device initialization and runtime availability. It also documents kernel configuration fragments tailored for desktop versus mobile deployments, and outlines cross-platform compatibility layers that abstract hardware-specific differences while maintaining stable APIs for higher-level components.

## Project Structure
The HAL spans several directories:
- system/include/prime: public headers defining the HAL interfaces
- system/lib: implementation of the HAL functions reading /proc and /sys
- system/daemons: prime-drivers daemon for driver and filesystem verification
- system/etc/prime: driver manifest used by prime-drivers
- config/kernel: architecture-specific kernel configuration fragments
- android-runtime/device-profiles: device profiles for ARM64 Android devices
- android-runtime: scripts for device detection and profile selection

```mermaid
graph TB
subgraph "HAL Interfaces"
H["system/include/prime/sysinfo.h"]
C["system/include/prime/common.h"]
end
subgraph "HAL Implementation"
S["system/lib/sysinfo.c"]
L["system/lib/common.c"]
end
subgraph "Driver Management"
D["system/daemons/prime-drivers.c"]
M["system/etc/prime/drivers.conf"]
end
subgraph "Kernel Config"
X86["config/kernel/prime-x86_64.fragment"]
ARM["config/kernel/prime-arm64-android.fragment"]
end
subgraph "Device Profiles"
GP["android-runtime/device-profiles/google-pixel.conf"]
GA["android-runtime/device-profiles/generic-arm64-gki.conf"]
DET["android-runtime/prime-device-detect.sh"]
end
H --> S
C --> S
C --> D
S --> |reads| P1["/proc/loadavg"]
S --> |reads| P2["/proc/meminfo"]
S --> |reads| P3["/proc/net/dev"]
S --> |reads| P4["/proc/uptime"]
S --> |reads| Y1["/sys/class/power_supply/*"]
D --> |checks| Y2["/sys/module/*"]
D --> |checks| Y3["/proc/filesystems"]
D --> |checks| Y4["/sys/class/*"]
X86 --> D
ARM --> D
DET --> GP
DET --> GA
```

**Diagram sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

## Core Components
- Unified system info API via struct prime_sysinfo and related functions for load averages, uptime, memory, CPU count, network counters, battery status, and hostname.
- Driver management daemon prime-drivers that verifies required drivers and filesystems against the manifest and kernel state.
- Kernel configuration fragments for x86_64 desktop and ARM64 Android targeting specific capabilities and optimizations.
- Device profiles and detection script for ARM64 Android devices to select appropriate drivers and runtimes.

Key responsibilities:
- Provide a single source of truth for system metrics through prime_sysinfo_read.
- Expose network I/O counters and battery status via dedicated functions.
- Validate driver presence at boot or during tests using prime-drivers.
- Configure kernel features per architecture to ensure required subsystems are available.

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Architecture Overview
The HAL sits between user-space components and the Linux kernel’s virtual filesystems (/proc and /sys). Higher-level applications call into libprime-sysinfo to obtain normalized system metrics without directly parsing kernel files. The prime-drivers daemon ensures that required kernel modules, filesystems, and device classes are present, enabling robust boot-time validation and diagnostics.

```mermaid
sequenceDiagram
participant App as "Higher-Level App"
participant HAL as "libprime-sysinfo"
participant Proc as "/proc"
participant Sys as "/sys"
App->>HAL : prime_sysinfo_read(out)
HAL->>Proc : read /proc/loadavg
HAL->>Proc : read /proc/uptime
HAL->>Proc : read /proc/meminfo
HAL->>Sys : query CPU via sysconf()
HAL-->>App : filled prime_sysinfo
App->>HAL : prime_battery_status(pct, charging)
HAL->>Sys : scan /sys/class/power_supply/BAT*
HAL-->>App : percent, charging flag
App->>HAL : prime_net_counters(iface, rx, tx)
HAL->>Proc : read /proc/net/dev
HAL-->>App : rx_bytes, tx_bytes
```

**Diagram sources**
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)

## Detailed Component Analysis

### System Information Interface (struct prime_sysinfo and helpers)
- Provides a compact, portable snapshot of system state including load averages, uptime, memory totals and availability, swap totals and free, and CPU count.
- Functions:
  - prime_sysinfo_read: populates the structure by reading /proc/loadavg, /proc/uptime, /proc/meminfo, and querying CPU count.
  - prime_net_counters: parses /proc/net/dev to return RX/TX byte counters for an interface or the first non-lo interface.
  - prime_battery_status: scans /sys/class/power_supply for BAT entries and returns percentage and charging state.
  - prime_hostname: retrieves the host name with a safe fallback.

```mermaid
flowchart TD
Start(["prime_sysinfo_read"]) --> Init["Zero out output struct"]
Init --> LoadAvg["Open /proc/loadavg<br/>parse load1/5/15"]
LoadAvg --> Uptime["Open /proc/uptime<br/>parse seconds"]
Uptime --> MemInfo["Read /proc/meminfo<br/>MemTotal/MemAvailable/SwapTotal/SwapFree"]
MemInfo --> CPUs["Query CPU count via sysconf"]
CPUs --> Done(["Return 0"])
```

**Diagram sources**
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)

Error handling:
- NULL pointer checks set errno and return -1 for invalid arguments.
- File open failures are handled gracefully; partial data may be zeroed or left uninitialized where appropriate.

Complexity:
- O(n) over lines in /proc/meminfo and /proc/net/dev; typically small constant sizes.

Optimization opportunities:
- Cache results if called frequently within short intervals.
- Avoid repeated opens by batching reads when possible.

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)

### Network Counters Parsing
- Parses /proc/net/dev line-by-line, trims whitespace, splits on colon, and extracts RX/TX fields.
- Supports optional interface filtering; defaults to the first non-loopback interface when iface is NULL.

```mermaid
flowchart TD
NStart(["prime_net_counters"]) --> CheckArgs{"rx/tx pointers valid?"}
CheckArgs --> |No| NErr["Set errno EINVAL<br/>return -1"]
CheckArgs --> |Yes| OpenDev["Open /proc/net/dev"]
OpenDev --> Loop["Iterate lines"]
Loop --> Trim["Trim whitespace"]
Trim --> Split["Split on ':'"]
Split --> Match{"Match iface or skip lo?"}
Match --> |Skip| Loop
Match --> |Match| Parse["Parse RX/TX fields"]
Parse --> SetOut["Set rx_bytes/tx_bytes"]
SetOut --> Close["Close file"]
Close --> NDone(["Return found"])
```

**Diagram sources**
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)

**Section sources**
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)

### Battery Status Detection
- Scans /sys/class/power_supply for entries starting with "BAT".
- Reads capacity and status files to determine charge percentage and charging state.
- Returns success when a battery is found; otherwise returns -1.

```mermaid
flowchart TD
BStart(["prime_battery_status"]) --> CheckArgs{"percent/charging valid?"}
CheckArgs --> |No| BErr["Set errno EINVAL<br/>return -1"]
CheckArgs --> |Yes| OpenDir["Open /sys/class/power_supply"]
OpenDir --> Iterate["Readdir entries"]
Iterate --> Filter{"Name starts with 'BAT'?"}
Filter --> |No| Iterate
Filter --> |Yes| ReadCap["Read capacity"]
ReadCap --> ReadStat["Read status"]
ReadStat --> SetOut["Set percent and charging flag"]
SetOut --> CloseDir["Close dir"]
CloseDir --> BDone(["Return 0 if found else -1"])
```

**Diagram sources**
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)

**Section sources**
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)

### Driver Management Daemon (prime-drivers)
- Reads a manifest of required and optional drivers and filesystems from /etc/prime/drivers.conf.
- Checks each entry against:
  - /sys/module for kernel modules
  - /proc/filesystems for built-in filesystems
  - /sys/class for device classes
- Supports commands:
  - list: prints JSON report of drivers and loaded module count
  - check: exits non-zero if any required driver is missing
  - modules: lists currently loaded kernel modules

```mermaid
classDiagram
class Driver {
+string kind
+string name
+bool required
+string desc
+bool present
}
class PrimeDrivers {
+load_config(path) int
+check_one(driver, module_dir, fs_file, class_dir) void
+count_loaded_modules(modules_file) int
+main(argc, argv) int
}
PrimeDrivers --> Driver : "manages array of"
```

**Diagram sources**
- [prime-drivers.c:20-29](file://system/daemons/prime-drivers.c#L20-L29)
- [prime-drivers.c:61-93](file://system/daemons/prime-drivers.c#L61-L93)
- [prime-drivers.c:95-116](file://system/daemons/prime-drivers.c#L95-L116)
- [prime-drivers.c:118-130](file://system/daemons/prime-drivers.c#L118-L130)
- [prime-drivers.c:142-250](file://system/daemons/prime-drivers.c#L142-L250)

Data flow:
- Load manifest entries into Driver structs.
- For each entry, check presence based on kind (fs, module, class).
- Aggregate counts and produce outputs for list/check/modules.

Error handling:
- Missing config file leads to error reporting for list/check modes.
- Non-zero exit code indicates missing required drivers.

**Section sources**
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### Kernel Configuration Fragments
- x86_64 fragment enables desktop-oriented features:
  - Graphics: DRM/KMS, framebuffer, Intel/AMD GPUs, VirtIO GPU
  - Storage: NVMe, SATA, USB storage, ext4, squashfs, overlay, f2fs
  - Networking: nftables, conntrack, Wi-Fi (Intel/Realtek), Bluetooth
  - Performance: preempt, zRAM, BBR, transparent huge pages
  - Security: stack protector, hardened usercopy, randomize base
- ARM64 Android fragment targets phones:
  - Display and touch: DRM, MIPI DSI panels, Goodix/Atmel/Synaptics touchscreens
  - SoC GPUs: Panfrost, Panthor, MSM, MediaTek
  - Storage: UFS, eMMC/SD, DM-Crypt, F2FS with security attributes
  - Networking: Wi-Fi (Broadcom, Qualcomm, MediaTek), Bluetooth stacks
  - Power and sensors: power supply, charger, RTC, IIO, GPIO, LEDs

These fragments ensure that required drivers and filesystems referenced in drivers.conf are compiled into the kernel or available as modules, aligning with platform-specific needs.

**Section sources**
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Cross-Platform Compatibility Layers
- Device detection script selects a profile based on brand/model/SOC/ABI, then emits profile metadata for runtime setup.
- Device profiles define:
  - Device family and SoC vendor
  - Architecture and boot header version
  - Storage driver stack
  - GPU stack selection
  - Wi-Fi and Bluetooth drivers
  - Display refresh rate
  - Android runtime backend
  - Binder device path
  - Audio and camera backends
  - AVB flags and dual-boot modes

This abstraction allows higher-level components to operate consistently across x86_64 desktop and ARM64 Android devices without hardcoding platform specifics.

```mermaid
flowchart TD
Detect["prime-device-detect.sh"] --> BrandModel["Read brand/model/SOC/ABIs"]
BrandModel --> Select{"Match known device?"}
Select --> |Pixel| PixelProfile["google-pixel.conf"]
Select --> |Motorola| MotoProfile["motorola-signature-27.conf"]
Select --> |Generic| GenericProfile["generic-arm64-gki.conf"]
PixelProfile --> Output["Emit profile variables"]
MotoProfile --> Output
GenericProfile --> Output
```

**Diagram sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

**Section sources**
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)

## Dependency Analysis
- libprime-sysinfo depends on POSIX utilities and standard I/O to read /proc and /sys.
- prime-drivers depends on directory traversal and file inspection of /sys/module, /proc/filesystems, and /sys/class.
- Kernel fragments provide the underlying subsystems that prime-drivers validates.
- Device profiles and detection script influence runtime behavior but do not alter the HAL API surface.

```mermaid
graph LR
A["sysinfo.c"] --> B["/proc/loadavg"]
A --> C["/proc/uptime"]
A --> D["/proc/meminfo"]
A --> E["/proc/net/dev"]
A --> F["/sys/class/power_supply"]
G["prime-drivers.c"] --> H["/sys/module"]
G --> I["/proc/filesystems"]
G --> J["/sys/class"]
K["kernel fragments"] --> G
L["device profiles"] --> M["runtime selection"]
```

**Diagram sources**
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [prime-drivers.c:1-250](file://system/daemons/prime-drivers.c#L1-L250)

## Performance Considerations
- Reading /proc and /sys is lightweight but can be frequent; consider caching results for short intervals in high-frequency UI updates.
- Use of zRAM and BBR in both kernel fragments improves memory efficiency and network throughput.
- Transparent huge pages and schedutil governor reduce latency and improve responsiveness on both platforms.
- Avoid unnecessary opens by batching sysinfo queries where possible.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing required drivers:
  - Run prime-drivers check to identify missing required entries.
  - Ensure kernel fragments include necessary CONFIG options for your target.
- No battery reported:
  - Verify /sys/class/power_supply contains BAT entries.
  - Confirm POWER_SUPPLY and related drivers are enabled in kernel config.
- Network counters not updating:
  - Ensure /proc/net/dev exists and the interface name matches expectations.
  - If iface is NULL, confirm there is a non-loopback interface.
- Hostname fallback:
  - If gethostname fails, the library sets a default value; verify system hostname configuration.

Operational tips:
- Use prime-drivers list to inspect current driver states and loaded module count.
- Use prime-drivers modules to enumerate loaded kernel modules.
- Validate kernel config fragments match the target platform’s requirements.

**Section sources**
- [prime-drivers.c:142-250](file://system/daemons/prime-drivers.c#L142-L250)
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)

## Conclusion
The HAL in Prime Harmattan OS provides a clean, cross-platform interface for system information and device state, backed by robust driver verification and targeted kernel configurations. The prime_sysinfo structure and associated functions abstract away differences between x86_64 desktop and ARM64 Android targets, while prime-drivers ensures that required subsystems are present. Device profiles and detection scripts further tailor runtime behavior to specific hardware, enabling consistent operation across diverse deployments.

[No sources needed since this section summarizes without analyzing specific files]