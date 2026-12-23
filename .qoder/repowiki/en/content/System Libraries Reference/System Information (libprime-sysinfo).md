# System Information (libprime-sysinfo)

<cite>
**Referenced Files in This Document**
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [primed.c](file://system/daemons/primed.c)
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
This document describes the libprime-sysinfo system information APIs used across Prime OS to retrieve hardware and runtime state. It covers CPU load, uptime, memory and swap usage, CPU count, network counters, battery status, and hostname retrieval. The library reads from Linux virtual filesystems (/proc and /sys), providing a consistent interface for both x86_64 desktop and ARM64 Android targets. It also explains how platform detection is performed at runtime and how the daemon consumes these APIs to expose JSON endpoints.

## Project Structure
The sysinfo API is defined in a small header and implemented in a single C file. The daemon primed consumes the API to build status and system info responses. Platform detection logic exists as a shell script that selects device profiles based on Android properties or uname.

```mermaid
graph TB
subgraph "Library"
H["include/prime/sysinfo.h"]
L["lib/sysinfo.c"]
CH["include/prime/common.h"]
CC["lib/common.c"]
end
subgraph "Daemon"
D["daemons/primed.c"]
end
subgraph "Platform Detection"
S["android-runtime/prime-device-detect.sh"]
end
H --> L
L --> CH
CC --> CH
D --> H
D --> CH
S --> D
```

**Diagram sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)
- [prime-device-detect.sh:1-32](file://android-runtime/prime-device-detect.sh#L1-L32)

## Core Components
- prime_sysinfo_read: Reads CPU load averages, uptime, memory and swap totals/free, and CPU count.
- prime_net_counters: Retrieves RX/TX byte counters for a network interface; defaults to the first non-lo interface if none specified.
- prime_battery_status: Returns battery percentage and charging state when available.
- prime_hostname: Copies the host name into a caller-provided buffer with safe truncation.

These functions provide a stable, cross-platform abstraction over Linux kernel interfaces.

**Section sources**
- [sysinfo.h:7-31](file://system/include/prime/sysinfo.h#L7-L31)
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)

## Architecture Overview
The library exposes a minimal C API. The primed daemon uses it to construct JSON status and system info responses. Platform detection is handled by a separate shell script that inspects Android properties and uname to select a device profile.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed.c"
participant SysInfo as "sysinfo.c"
participant Proc as "/proc and /sys"
Client->>Primed : Request status/system info
Primed->>SysInfo : prime_sysinfo_read(&info)
SysInfo->>Proc : Read /proc/loadavg, /proc/uptime, /proc/meminfo
SysInfo-->>Primed : struct prime_sysinfo
Primed->>SysInfo : prime_net_counters(iface, &rx, &tx)
SysInfo->>Proc : Read /proc/net/dev
SysInfo-->>Primed : rx, tx
Primed->>SysInfo : prime_battery_status(&pct, &chg)
SysInfo->>Proc : Read /sys/class/power_supply/*
SysInfo-->>Primed : percent, charging
Primed-->>Client : JSON response
```

**Diagram sources**
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)

## Detailed Component Analysis

### API Reference

- int prime_sysinfo_read(struct prime_sysinfo *out)
  - Purpose: Populate load averages, uptime, memory/swap totals and free, and CPU count.
  - Input: Pointer to output structure.
  - Output: Populated struct; returns 0 on success, -1 on error (e.g., NULL pointer).
  - Notes: Uses /proc/loadavg, /proc/uptime, /proc/meminfo, and sysconf(_SC_NPROCESSORS_ONLN).

- int prime_net_counters(const char *iface, unsigned long long *rx_bytes, unsigned long long *tx_bytes)
  - Purpose: Get cumulative RX/TX bytes for an interface.
  - Input: iface may be NULL to pick the first non-lo interface.
  - Output: rx_bytes, tx_bytes; returns 0 if found, -1 otherwise.
  - Notes: Parses /proc/net/dev.

- int prime_battery_status(int *percent, int *charging)
  - Purpose: Retrieve battery percentage and charging state.
  - Input: Pointers for outputs.
  - Output: percent, charging; returns 0 if a battery was found, -1 otherwise.
  - Notes: Scans /sys/class/power_supply for entries starting with "BAT".

- void prime_hostname(char *buf, size_t cap)
  - Purpose: Copy the host name into buf, safely truncated.
  - Input: Buffer and capacity.
  - Output: Hostname string; falls back to a default value if gethostname fails.

Data structure:
- struct prime_sysinfo
  - Fields include load1/5/15, uptime_s, mem_total_kb, mem_avail_kb, swap_total_kb, swap_free_kb, cpu_count.

Usage examples in the ecosystem:
- primed builds a status JSON including hostname, uptime, load average, CPU count, firewall mode, and optional battery info.
- primed builds a system info JSON including load averages, uptime, memory and swap stats, CPU count, and net RX/TX bytes.

Thread safety:
- Functions are not internally synchronized. Callers should serialize access if multiple threads query concurrently.

Caching:
- No internal caching is implemented. Each call performs fresh reads from /proc and /sys.

Error handling:
- Most functions return -1 on failure and set errno where applicable.
- prime_sysinfo_read zeroes the output struct on parse failures before returning.

**Section sources**
- [sysinfo.h:7-31](file://system/include/prime/sysinfo.h#L7-L31)
- [sysinfo.c:13-194](file://system/lib/sysinfo.c#L13-L194)
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)

### Data Flow and Processing Logic

```mermaid
flowchart TD
Start(["Call prime_sysinfo_read"]) --> CheckNull{"out == NULL?"}
CheckNull --> |Yes| Err["Set errno=EINVAL<br/>Return -1"]
CheckNull --> |No| Zero["Zero out struct"]
Zero --> LoadAvg["Open /proc/loadavg<br/>Parse load1/5/15"]
LoadAvg --> Uptime["Open /proc/uptime<br/>Parse uptime_s"]
Uptime --> Meminfo["Read /proc/meminfo<br/>Populate mem/swap fields"]
Meminfo --> CPUs["sysconf(_SC_NPROCESSORS_ONLN)<br/>Set cpu_count"]
CPUs --> Done(["Return 0"])
```

**Diagram sources**
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)

### Network Counters Parsing

```mermaid
flowchart TD
NStart(["Call prime_net_counters"]) --> Validate{"rx/tx pointers valid?"}
Validate --> |No| NErr["Set errno=EINVAL<br/>Return -1"]
Validate --> Open["Open /proc/net/dev"]
Open --> Loop["Iterate lines"]
Loop --> SkipHdr{"Line index < 2?"}
SkipHdr --> |Yes| Loop
SkipHdr --> Trim["Trim line and split on ':'"]
Trim --> Match{"Match iface or skip 'lo'"}
Match --> Parse["sscanf RX/TX"]
Parse --> Found{"Parsed?"}
Found --> |No| Loop
Found --> Set["Set rx/tx and break"]
Set --> Close["Close file"]
Close --> Return(["Return 0 or -1"])
```

**Diagram sources**
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)

### Battery Status Discovery

```mermaid
flowchart TD
BStart(["Call prime_battery_status"]) --> Valid{"percent/charging valid?"}
Valid --> |No| BErr["Set errno=EINVAL<br/>Return -1"]
Valid --> Init["Init percent=-1, charging=0"]
Init --> OpenDir["opendir('/sys/class/power_supply')"]
OpenDir --> Iterate["readdir loop"]
Iterate --> Filter{"Name starts with 'BAT'?"}
Filter --> |No| Iterate
Filter --> ReadCap["Read capacity"]
ReadCap --> ReadStatus["Read status"]
ReadStatus --> SetOut["Set percent and charging"]
SetOut --> Found["found=0"]
Found --> CloseDir["closedir"]
CloseDir --> ReturnB(["Return 0 or -1"])
```

**Diagram sources**
- [sysinfo.c:138-182](file://system/lib/sysinfo.c#L138-L182)

### Daemon Integration Examples

- Status endpoint includes hostname, uptime, load average, CPU count, firewall mode, and optional battery info.
- System info endpoint includes load averages, uptime, memory and swap statistics, CPU count, and net RX/TX bytes.

```mermaid
sequenceDiagram
participant Primed as "primed.c"
participant SysInfo as "sysinfo.c"
Primed->>SysInfo : prime_sysinfo_read(&info)
Primed->>SysInfo : prime_hostname(buf, cap)
Primed->>SysInfo : prime_battery_status(&pct, &chg)
Primed->>SysInfo : prime_net_counters(NULL, &rx, &tx)
Primed-->>Primed : Build JSON payload
```

**Diagram sources**
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)

## Dependency Analysis
- Header dependencies:
  - sysinfo.h depends only on standard headers and defines the public API.
- Implementation dependencies:
  - sysinfo.c depends on common.h for helper utilities like trimming and time formatting.
  - primed.c depends on sysinfo.h and common.h to build JSON responses.

```mermaid
graph LR
SH["sysinfo.h"] --> SI["sysinfo.c"]
CH["common.h"] --> CC["common.c"]
CH --> SI
CH --> PRIMED["primed.c"]
SH --> PRIMED
```

**Diagram sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [primed.c:100-169](file://system/daemons/primed.c#L100-L169)

## Performance Considerations
- File I/O per call: Each function opens and closes files on every invocation. For high-frequency polling, consider client-side caching with appropriate staleness thresholds.
- Parsing overhead: Line-by-line parsing of /proc/meminfo and /proc/net/dev is lightweight but can be optimized by batching queries if needed.
- CPU count: Obtained via sysconf, which is fast and does not require file I/O.
- Thread safety: No internal synchronization; callers should avoid concurrent calls without external locking.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- NULL pointer errors: Passing NULL to prime_sysinfo_read or prime_net_counters sets errno to EINVAL and returns -1. Ensure all output pointers are valid.
- Missing /proc or /sys entries: If /proc/meminfo, /proc/loadavg, /proc/uptime, or /proc/net/dev are unavailable, functions will fail gracefully. Verify kernel configuration and mount points.
- No battery detected: prime_battery_status returns -1 when no power supply entry starting with "BAT" is found. This is expected on desktop systems without batteries.
- Hostname fallback: If gethostname fails, prime_hostname writes a default value. Ensure sufficient buffer capacity.

**Section sources**
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)

## Conclusion
libprime-sysinfo provides a compact, portable API to gather essential system metrics on Linux-based platforms. It abstracts differences between x86_64 desktops and ARM64 Android devices by reading standardized kernel interfaces. The primed daemon demonstrates practical usage for exposing system state via JSON. While there is no built-in caching or thread safety, the API is simple enough to integrate with application-level caching and synchronization strategies.

[No sources needed since this section summarizes without analyzing specific files]