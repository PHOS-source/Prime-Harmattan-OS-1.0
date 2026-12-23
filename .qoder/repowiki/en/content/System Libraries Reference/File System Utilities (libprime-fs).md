# File System Utilities (libprime-fs)

<cite>
**Referenced Files in This Document**
- [fs.h](file://system/include/prime/fs.h)
- [fs.c](file://system/lib/fs.c)
- [primed.c](file://system/daemons/primed.c)
- [common.h](file://system/include/prime/common.h)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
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
This document describes libprime-fs, the file system and storage helper library for Prime OS. It provides safe, minimal primitives for checking existence, retrieving sizes, querying free space, enumerating directory entries as JSON, and listing mounted file systems from /proc/mounts. The library is designed to be used by system services such as primed, which exposes platform state over a local IPC socket.

The documentation covers:
- Safe file operations and metadata retrieval
- Directory traversal with bounded enumeration
- Path manipulation helpers used by system components
- Integration points with application data directories and system configuration paths
- Security considerations for sandboxing and privilege escalation prevention
- Performance characteristics and optimization guidance
- Examples of common file system operations used by system services

[No sources needed since this section provides general guidance]

## Project Structure
libprime-fs is implemented as a small C library with a single public header and one implementation file. The daemon primed includes the header and can use these utilities when building status or system information responses. Configuration files define sandbox policies, app permissions, and platform paths that influence how applications access the filesystem.

```mermaid
graph TB
subgraph "Library"
H["include/prime/fs.h"]
L["lib/fs.c"]
end
subgraph "System Daemon"
D["daemons/primed.c"]
end
subgraph "Configuration"
C1["etc/prime/prime.conf"]
C2["etc/prime/sandbox.conf"]
C3["etc/prime/permissions.conf"]
end
H --> L
D --> H
D --> C1
D --> C2
D --> C3
```

**Diagram sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Core Components
libprime-fs exposes a focused API surface for filesystem queries and JSON serialization of results.

Public functions:
- Existence check
- File size query
- Free space query on the filesystem containing a path
- Directory listing and filesystem info as JSON
- Mount table listing as JSON

These functions are intentionally simple and avoid side effects beyond reading filesystem metadata. They return errors via negative values or errno where appropriate.

Key behaviors:
- prime_fs_exists returns true if stat succeeds for any entry type.
- prime_fs_size returns -1 for non-files or failures.
- prime_fs_free reports total and available bytes for the filesystem holding the path.
- prime_fs_stat_json returns a JSON object including path, total/free bytes, and up to 64 entries with name, dir flag, and bytes.
- prime_fs_mounts_json reads mount lines from /proc/mounts and returns device, path, type, options for up to 64 mounts.

Error handling:
- NULL inputs and zero-capacity buffers set errno to EINVAL and return -1.
- stat/statvfs failures propagate as -1.
- JSON output is truncated safely; callers should check returned status and buffer capacity.

Security posture:
- No write operations are performed by libprime-fs.
- All paths are validated before use.
- Output is escaped to prevent malformed JSON.

Integration:
- primed includes the header and can use these helpers to build status or diagnostics responses.
- Application data roots and voice directories are configured centrally and passed into higher-level services.

**Section sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:13-45](file://system/lib/fs.c#L13-L45)
- [fs.c:47-140](file://system/lib/fs.c#L47-L140)
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)

## Architecture Overview
The library sits below system daemons and tools. primed consumes it indirectly through its own logic and shared headers. Configuration files control runtime behavior such as sandboxing and permissions, while the library focuses on safe filesystem introspection.

```mermaid
sequenceDiagram
participant Client as "IPC Client"
participant Primed as "primed"
participant FS as "libprime-fs"
participant Proc as "/proc/mounts"
Client->>Primed : "sysinfo" or other request
Primed->>FS : prime_fs_stat_json(path, out, cap)
FS->>FS : stat(path)
FS->>FS : prime_fs_free(path, &total, &free)
FS->>FS : opendir + readdir (bounded)
FS-->>Primed : JSON string
Primed->>FS : prime_fs_mounts_json(proc_mounts, out, cap)
FS->>Proc : fopen("/proc/mounts")
FS-->>Primed : JSON string
Primed-->>Client : JSON response
```

**Diagram sources**
- [fs.c:85-140](file://system/lib/fs.c#L85-L140)
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Detailed Component Analysis

### API Reference

#### prime_fs_exists(const char *path)
- Purpose: Check whether a filesystem entry exists at path.
- Behavior: Calls stat; returns success if stat succeeds.
- Returns: Non-zero if exists, otherwise zero.
- Error conditions: NULL path is treated as not existing.

Use cases:
- Quick preflight checks before further operations.
- Guarding against missing config or data files.

**Section sources**
- [fs.c:13-18](file://system/lib/fs.c#L13-L18)

#### prime_fs_size(const char *path)
- Purpose: Get the size in bytes of a regular file.
- Behavior: Requires a regular file; returns -1 otherwise or on error.
- Returns: File size in bytes or -1.

Use cases:
- Validating model or voice file sizes.
- Estimating memory needs for loading large assets.

**Section sources**
- [fs.c:20-27](file://system/lib/fs.c#L20-L27)

#### prime_fs_free(const char *path, unsigned long long *total_bytes, unsigned long long *free_bytes)
- Purpose: Query free and total space on the filesystem containing path.
- Behavior: Uses statvfs; computes totals using block size.
- Returns: 0 on success, -1 on failure.
- Error conditions: NULL path sets errno to EINVAL.

Use cases:
- Checking disk space before downloading models or logs.
- Reporting storage health in system status.

**Section sources**
- [fs.c:29-45](file://system/lib/fs.c#L29-L45)

#### prime_fs_stat_json(const char *path, char *out, size_t cap)
- Purpose: Produce a JSON snapshot of a directory’s top-level contents plus filesystem totals.
- Output fields: ok, path, total_bytes, free_bytes, entries array with name, dir, bytes, and count.
- Behavior:
  - Validates inputs and calls stat on path.
  - Queries free space via prime_fs_free.
  - Opens directory and iterates up to 64 entries.
  - Escapes strings safely to avoid malformed JSON.
- Returns: 0 on success, -1 on error.

Use cases:
- Building UI listings for app data directories.
- Providing diagnostic snapshots to operators.

```mermaid
flowchart TD
Start(["Entry"]) --> Validate["Validate path, out, cap"]
Validate --> StatPath["stat(path)"]
StatPath --> StatOK{"stat OK?"}
StatOK --> |No| ReturnErr["Return -1"]
StatOK --> |Yes| FreeSpace["prime_fs_free(path, &total, &free)"]
FreeSpace --> OpenDir["opendir(path)"]
OpenDir --> Loop{"Entries < 64?"}
Loop --> |Yes| StatChild["stat(child)"]
StatChild --> AppendEntry["Append {name,dir,bytes}"]
AppendEntry --> Loop
Loop --> |No| CloseDir["closedir(d)"]
CloseDir --> Finish["Write trailing fields and return 0"]
ReturnErr --> End(["Exit"])
Finish --> End
```

**Diagram sources**
- [fs.c:85-140](file://system/lib/fs.c#L85-L140)

**Section sources**
- [fs.c:47-140](file://system/lib/fs.c#L47-L140)

#### prime_fs_mounts_json(const char *proc_mounts, char *out, size_t cap)
- Purpose: List mounted filesystems as JSON from /proc/mounts.
- Input: Optional override for proc_mounts path; defaults to "/proc/mounts".
- Output fields: ok, mounts array with device, path, type, options, and count.
- Behavior:
  - Validates out and cap.
  - Reads lines and parses device, mount point, type, options.
  - Limits to 64 entries.
  - Escapes strings safely.
- Returns: 0 on success, -1 on error.

Use cases:
- Displaying active mounts in system status.
- Detecting special filesystems for security or performance decisions.

```mermaid
flowchart TD
StartM(["Entry"]) --> ValidateM["Validate out, cap"]
ValidateM --> OpenProc["fopen(proc_mounts or /proc/mounts)"]
OpenProc --> ReadLine{"Read line"}
ReadLine --> |Parse OK| BuildObj["Build {device,path,type,options}"]
BuildObj --> CountCheck{"Count < 64?"}
CountCheck --> |Yes| ReadLine
CountCheck --> |No| CloseFile["fclose(fp)"]
ReadLine --> |EOF| CloseFile
CloseFile --> DoneM(["Return 0"])
```

**Diagram sources**
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)

**Section sources**
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)

### Path Manipulation Helpers Used by System Services
While libprime-fs itself does not expose path manipulation functions, primed uses a small helper to derive the directory portion of a path for constructing run directories and status files. This pattern is useful for ensuring consistent directory layouts under /run/prime.

- Helper purpose: Extract directory component from a full path.
- Usage: Construct run directory from socket path, then create it if missing.

Best practices:
- Always validate derived paths before creating directories.
- Use atomic writes for status files to avoid partial reads.

**Section sources**
- [primed.c:62-71](file://system/daemons/primed.c#L62-L71)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)

### Sandbox-Aware File Access and Permission Handling
Prime OS enforces sandbox policies and per-app permissions through configuration files. These settings influence how applications may access the filesystem and hardware resources.

Sandbox policy highlights:
- Enable/disable sandboxing globally.
- Choose backend (auto, landlock, bubblewrap, unshare).
- Enforce read-only root and private tmp when enabled.
- Limit memory, CPU weight, and PID counts.
- Strip dangerous environment variables.

App permission manifest:
- Per-app storage mode: rw, ro, scoped, none.
- Camera, microphone, and location access controls.

Integration with libprime-fs:
- The library performs read-only metadata operations, aligning with least-privilege principles.
- Higher-level services should enforce sandbox and permission rules before invoking filesystem operations.

```mermaid
flowchart TD
App["Application"] --> Policy["Sandbox Policy<br/>permissions.conf"]
Policy --> Runtime["Runtime Enforcement"]
Runtime --> FSOps["Filesystem Operations"]
FSOps --> LibFS["libprime-fs"]
LibFS --> Kernel["Kernel VFS"]
```

**Diagram sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)

**Section sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Virtual Filesystem Concepts
Prime OS integrates with Android runtimes and virtualized environments. The mount listing utility helps identify virtual filesystems and their options, enabling services to adapt behavior based on mount types.

Operational notes:
- prime_fs_mounts_json reads from /proc/mounts.
- Callers can filter by type or options to detect virtual mounts.
- Bounded iteration prevents excessive parsing overhead.

**Section sources**
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)

### Integration with Application Data Directories and System Configuration Paths
System services centralize configuration and data locations. primed loads platform configuration and uses paths for apps, voices, and run directories. libprime-fs complements this by providing safe metadata queries for those directories.

Key integration points:
- Platform configuration defines paths for shells, voices, models, and encryption binaries.
- primed constructs run directory from socket path and writes status/pidfiles atomically.
- Applications should reference centralized paths rather than hardcoding filesystem locations.

**Section sources**
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:43-52](file://system/daemons/primed.c#L43-L52)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)

### Security Considerations for File Access Patterns and Privilege Escalation Prevention
- Read-only design: libprime-fs only reads metadata; no writes occur within the library.
- Input validation: Functions reject NULL pointers and zero-capacity buffers.
- JSON escaping: String fields are escaped to prevent injection or malformed output.
- Bounded enumeration: Directory and mount listings are capped to limit resource usage.
- Sandbox enforcement: Global and per-app policies restrict filesystem and hardware access.
- Privilege separation: Daemons handle privileged tasks; libraries remain minimal and safe.

Recommendations:
- Always validate paths before calling libprime-fs.
- Use scoped storage modes for apps that do not need full filesystem access.
- Monitor mount types and restrict sensitive operations on virtual filesystems.
- Combine libprime-fs with sandbox policies to minimize attack surface.

[No sources needed since this section provides general guidance]

### File Watching, Change Notifications, and Metadata Operations
Current capabilities:
- Metadata: existence, size, free space, directory entries, mount listing.
- Notifications: Not provided by libprime-fs. Services like primed maintain an event queue for process-level notifications.

Guidance:
- For change notifications, integrate with kernel mechanisms (inotify) at the service layer.
- Use prime_fs_stat_json periodically for lightweight polling if necessary.
- Avoid heavy recursion; prefer bounded enumeration as implemented.

**Section sources**
- [fs.c:85-140](file://system/lib/fs.c#L85-L140)
- [primed.c:31-82](file://system/daemons/primed.c#L31-L82)

### Examples of Common File System Operations
Typical usage patterns for system services:
- Check if a configuration or data file exists before loading.
- Retrieve file size to estimate memory requirements.
- Query free space before writing logs or downloading models.
- Generate a JSON snapshot of an app’s data directory for UI display.
- Enumerate mounts to detect virtual filesystems and adjust behavior.

These patterns map directly to the documented functions and are safe to call from daemons and tools.

[No sources needed since this section provides general guidance]

## Dependency Analysis
libprime-fs depends on standard POSIX interfaces and produces JSON output without external dependencies. primed includes the header and composes higher-level functionality around it.

```mermaid
graph LR
FS_H["fs.h"] --> FS_C["fs.c"]
PRIMED["primed.c"] --> FS_H
PRIMED --> COMMON["common.h"]
PRIMED --> CONFIG["prime.conf"]
PRIMED --> SANDBOX["sandbox.conf"]
PRIMED --> PERMS["permissions.conf"]
```

**Diagram sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-39](file://system/include/prime/common.h#L1-L39)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-39](file://system/include/prime/common.h#L1-L39)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Performance Considerations
- Bounded enumeration: Both directory and mount listings cap at 64 entries to prevent excessive CPU and memory usage.
- Minimal allocations: JSON builders write into caller-provided buffers; avoid repeated malloc/free in hot paths.
- Single stat per entry: prime_fs_stat_json calls stat once per child; consider caching results if called frequently.
- I/O efficiency: prime_fs_mounts_json reads /proc/mounts line-by-line; avoid re-parsing unless necessary.
- Bulk operations: For large datasets, batch requests and reuse buffers to reduce allocation overhead.
- Memory-efficient processing: Pass sufficiently sized buffers to avoid truncation; check return codes and cap lengths.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Function returns -1:
  - Verify path validity and permissions.
  - Ensure output buffer is non-NULL and cap > 0.
  - Check errno for specific errors (e.g., EINVAL for invalid arguments).
- JSON output truncated:
  - Increase buffer capacity.
  - Inspect returned length and ensure sufficient space for all fields.
- Missing entries in directory listing:
  - Confirm path is a directory.
  - Check for permission errors on child entries.
- Mount listing empty:
  - Ensure /proc/mounts is readable.
  - Provide explicit proc_mounts path if using a custom namespace.

Operational tips:
- Log errors using the daemon’s logging facilities.
- Use prime_write_atomic for status files to avoid partial reads.
- Combine with sandbox and permission checks to isolate failures.

**Section sources**
- [fs.c:13-45](file://system/lib/fs.c#L13-L45)
- [fs.c:85-140](file://system/lib/fs.c#L85-L140)
- [fs.c:142-198](file://system/lib/fs.c#L142-L198)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)

## Conclusion
libprime-fs provides a safe, minimal interface for filesystem metadata and JSON reporting in Prime OS. Its read-only design, input validation, and bounded enumeration make it suitable for system services that require reliable, low-risk filesystem introspection. When combined with sandbox policies and per-app permissions, it supports secure operation across virtualized and Android-integrated environments. Services should leverage centralized configuration paths and atomic writes to maintain consistency and reliability.

[No sources needed since this section summarizes without analyzing specific files]