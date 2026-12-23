# Common Utilities (libprime-common)

<cite>
**Referenced Files in This Document**
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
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
This document provides API documentation for the libprime-common utilities used across Prime OS system daemons and tools. It covers logging, file system helpers, string manipulation, and time utilities. Each function includes its signature, parameters, return values, error handling patterns, thread-safety notes, and memory management guidance. Practical usage examples are referenced from the codebase via section sources.

## Project Structure
The common utilities are defined in a single header and implementation pair:
- Header: system/include/prime/common.h
- Implementation: system/lib/common.c

```mermaid
graph TB
A["system/include/prime/common.h"] --> B["system/lib/common.c"]
subgraph "Public API"
H1["Logging"]
H2["Filesystem"]
H3["String"]
H4["Time"]
end
B --> H1
B --> H2
B --> H3
B --> H4
```

**Diagram sources**
- [common.h:1-56](file://system/include/prime/common.h#L1-L56)
- [common.c:1-314](file://system/lib/common.c#L1-L314)

**Section sources**
- [common.h:1-56](file://system/include/prime/common.h#L1-L56)
- [common.c:1-314](file://system/lib/common.c#L1-L314)

## Core Components
- Logging: prime_log_open(), prime_log_close(), prime_log_set_level(), prime_log_msg() with levels PRIME_LOG_DEBUG, PRIME_LOG_INFO, PRIME_LOG_WARN, PRIME_LOG_ERROR. Convenience macros prime_debug(), prime_info(), prime_warn(), prime_error().
- Filesystem: prime_mkdir_p() for recursive directory creation; prime_write_atomic() for atomic writes using temporary files; prime_read_all() to read entire files into a caller-owned buffer.
- String: prime_trim() for in-place whitespace removal; prime_json_escape() for JSON-safe escaping.
- Time: prime_now_ms() for monotonic clock milliseconds; prime_iso8601() for UTC ISO 8601 formatting.

**Section sources**
- [common.h:16-54](file://system/include/prime/common.h#L16-L54)
- [common.c:16-313](file://system/lib/common.c#L16-L313)

## Architecture Overview
The library exposes a small, focused C API. Logging can target stderr or syslog depending on initialization. File operations use safe defaults (e.g., O_CLOEXEC), handle partial writes, and ensure atomicity where required. String helpers operate in place or write into caller-provided buffers. Time functions rely on POSIX interfaces for portable behavior.

```mermaid
flowchart TD
Start(["Application"]) --> LogOpen["prime_log_open(ident, to_stderr)"]
LogOpen --> SetLevel["prime_log_set_level(level)"]
SetLevel --> UseLog{"Use logging?"}
UseLog --> |Yes| Msg["prime_log_msg(level, fmt, ...)"]
UseLog --> |No| FS["Filesystem ops"]
Msg --> End(["Exit"])
FS --> Mkdir["prime_mkdir_p(path, mode)"]
FS --> Write["prime_write_atomic(path, data, len, mode)"]
FS --> Read["prime_read_all(path, out, len)"]
FS --> Str["String helpers<br/>prime_trim / prime_json_escape"]
FS --> Time["Time helpers<br/>prime_now_ms / prime_iso8601"]
Mkdir --> End
Write --> End
Read --> End
Str --> End
Time --> End
```

[No sources needed since this diagram shows conceptual workflow, not actual code structure]

## Detailed Component Analysis

### Logging API
- Functions
  - void prime_log_open(const char *ident, int to_stderr);
  - void prime_log_close(void);
  - void prime_log_set_level(enum prime_log_level level);
  - void prime_log_msg(enum prime_log_level level, const char *fmt, ...);
- Levels
  - PRIME_LOG_DEBUG = 0
  - PRIME_LOG_INFO
  - PRIME_LOG_WARN
  - PRIME_LOG_ERROR
- Behavior
  - prime_log_open sets identity and whether logs go to stderr or syslog. When not writing to stderr, it opens syslog with LOG_PID | LOG_NDELAY and LOG_DAEMON facility.
  - prime_log_msg formats messages, filters by current log level, and prints to stderr with an ISO timestamp or forwards to syslog.
  - prime_log_close closes syslog when applicable.
- Return values
  - None (void).
- Error handling
  - Invalid format strings are handled by vsnprintf bounds.
  - If to_stderr is false, syslog handles output; otherwise stderr is flushed after each message.
- Thread safety
  - Uses static global state (log_level, log_to_stderr, log_ident). Not thread-safe without external synchronization.
- Memory management
  - No dynamic allocation for messages; uses a fixed-size stack buffer.

```mermaid
sequenceDiagram
participant App as "Application"
participant Lib as "libprime-common"
App->>Lib : prime_log_open(ident, to_stderr)
App->>Lib : prime_log_set_level(level)
App->>Lib : prime_log_msg(level, fmt, ...)
alt to_stderr == true
Lib->>Lib : prime_iso8601(time(NULL), stamp, cap)
Lib-->>App : print to stderr with timestamp
else to_stderr == false
Lib-->>App : syslog(priority, msg)
end
App->>Lib : prime_log_close()
```

**Diagram sources**
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:302-313](file://system/lib/common.c#L302-L313)

**Section sources**
- [common.h:16-33](file://system/include/prime/common.h#L16-L33)
- [common.c:16-69](file://system/lib/common.c#L16-L69)

### Filesystem Utilities
- Recursive directory creation
  - int prime_mkdir_p(const char *path, unsigned int mode);
  - Creates all missing directories up to path. Returns 0 on success, -1 on error and sets errno.
  - Validates input length and handles trailing slashes. Ignores EEXIST.
- Atomic file writes
  - int prime_write_atomic(const char *path, const char *data, size_t len, int mode);
  - Writes to a temp file created with mkstemp, applies requested mode, fsyncs, closes, then renames atomically. On failure, cleans up temp file.
  - Handles partial writes and EINTR. Returns 0 on success, -1 on error.
- Read entire file
  - int prime_read_all(const char *path, char **out, size_t *len);
  - Opens file with O_RDONLY | O_CLOEXEC, reads into a growing buffer, NUL-terminates, and returns pointer and length. Caller must free the returned buffer.
  - Returns 0 on success, -1 on error and sets errno.

```mermaid
flowchart TD
A["prime_write_atomic(path, data, len, mode)"] --> B["Extract dir from path"]
B --> C["mkstemp(dir/.prime-tmp-XXXXXX)"]
C --> D{"fd >= 0?"}
D --> |No| F["fail -> unlink tmp, return -1"]
D --> |Yes| E["fchmod(fd, mode)"]
E --> G["write loop (handle EINTR)"]
G --> H["fsync(fd)"]
H --> I["close(fd)"]
I --> J["rename(tmp, path)"]
J --> K{"rename ok?"}
K --> |Yes| L["return 0"]
K --> |No| F
```

**Diagram sources**
- [common.c:104-170](file://system/lib/common.c#L104-L170)

```mermaid
flowchart TD
R["prime_read_all(path, out, len)"] --> S["open(path, O_RDONLY|O_CLOEXEC)"]
S --> T{"fd >= 0?"}
T --> |No| U["return -1"]
T --> |Yes| V["malloc(cap=4096)"]
V --> W["read loop with realloc growth"]
W --> X["close(fd)"]
X --> Y["buf[used]='\\0'"]
Y --> Z["*out=buf, *len=used, return 0"]
```

**Diagram sources**
- [common.c:172-228](file://system/lib/common.c#L172-L228)

**Section sources**
- [common.h:35-42](file://system/include/prime/common.h#L35-L42)
- [common.c:71-228](file://system/lib/common.c#L71-L228)

### String Manipulation
- In-place trimming
  - char *prime_trim(char *s);
  - Removes leading and trailing whitespace characters (space, tab, newline, carriage return, vertical tab, form feed). Returns pointer to new start of string. Modifies input in place.
- JSON escaping
  - int prime_json_escape(const char *in, char *out, size_t cap);
  - Escapes quotes, backslash, newline, carriage return, tab, and control characters (< 0x20) to \uXXXX. Returns 0 on success, -1 if output buffer too small (sets errno to ENOSPC).

```mermaid
flowchart TD
T["prime_trim(s)"] --> A{"s == NULL?"}
A --> |Yes| B["return NULL"]
A --> |No| C["advance past leading whitespace"]
C --> D["find end of string"]
D --> E["move end back over trailing whitespace"]
E --> F["terminate at '\\0'"]
F --> G["return s"]
```

**Diagram sources**
- [common.c:230-244](file://system/lib/common.c#L230-L244)

```mermaid
flowchart TD
J["prime_json_escape(in, out, cap)"] --> K{"in/out valid and cap > 0?"}
K --> |No| L["errno=EINVAL, return -1"]
K --> |Yes| M["iterate bytes"]
M --> N{"char type"}
N --> |"\" or \\ or newline| O["escape sequence (2 chars)"]
N --> |CR or TAB| P["escape sequence (2 chars)"]
N --> |control < 0x20| Q["\\uXXXX (6 chars)"]
N --> |other| R["copy as-is (1 char)"]
O --> S{"used+n+1 <= cap?"}
P --> S
Q --> S
R --> S
S --> |No| T["out[used]='\\0', errno=ENOSPC, return -1"]
S --> |Yes| U["append esc, used+=n"]
U --> M
M --> V["out[used]='\\0', return 0"]
```

**Diagram sources**
- [common.c:246-291](file://system/lib/common.c#L246-L291)

**Section sources**
- [common.h:44-48](file://system/include/prime/common.h#L44-L48)
- [common.c:230-291](file://system/lib/common.c#L230-L291)

### Time Utilities
- Monotonic milliseconds
  - long long prime_now_ms(void);
  - Returns milliseconds since unspecified epoch using CLOCK_MONOTONIC. Returns 0 on failure.
- ISO 8601 formatting
  - void prime_iso8601(time_t t, char *buf, size_t cap);
  - Formats UTC time as YYYY-MM-DDTHH:MM:SSZ into provided buffer. Does not allocate.

```mermaid
flowchart TD
N["prime_now_ms()"] --> O["clock_gettime(CLOCK_MONOTONIC, &ts)"]
O --> P{"success?"}
P --> |No| Q["return 0"]
P --> |Yes| R["ms = ts.tv_sec*1000 + ts.tv_nsec/1e6"]
R --> S["return ms"]
```

**Diagram sources**
- [common.c:293-300](file://system/lib/common.c#L293-L300)

```mermaid
flowchart TD
I["prime_iso8601(t, buf, cap)"] --> J{"buf != NULL and cap > 0?"}
J --> |No| K["return"]
J --> |Yes| L["gmtime_r(&t, &tm)"]
L --> M{"success?"}
M --> |No| N["buf[0]='\\0'"]
M --> |Yes| O["strftime(buf, cap, '%Y-%m-%dT%H:%M:%SZ', &tm)"]
O --> P["return"]
```

**Diagram sources**
- [common.c:302-313](file://system/lib/common.c#L302-L313)

**Section sources**
- [common.h:50-54](file://system/include/prime/common.h#L50-L54)
- [common.c:293-313](file://system/lib/common.c#L293-L313)

## Dependency Analysis
- Internal dependencies
  - Logging depends on time formatting for timestamps when writing to stderr.
  - prime_write_atomic uses mkstemp, fchmod, fsync, rename.
  - prime_read_all uses open with O_CLOEXEC, malloc/realloc, read.
  - prime_json_escape uses snprintf for control character escapes.
- External dependencies
  - POSIX: stdio, stdlib, string, sys/stat, sys/types, syslog, unistd, errno, time.

```mermaid
graph LR
common_h["common.h"] --> common_c["common.c"]
common_c --> syslog["syslog(3)"]
common_c --> time["time(3)"]
common_c --> stat["stat/mkdir/fchmod/fsync/rename"]
common_c --> io["open/read/write/close/mkstemp"]
common_c --> alloc["malloc/realloc/free"]
```

**Diagram sources**
- [common.h:1-56](file://system/include/prime/common.h#L1-L56)
- [common.c:1-314](file://system/lib/common.c#L1-L314)

**Section sources**
- [common.c:1-314](file://system/lib/common.c#L1-L314)

## Performance Considerations
- Logging
  - Messages are formatted into a fixed-size buffer; avoid excessively long messages to prevent truncation.
  - Syslog path avoids per-message timestamp formatting overhead compared to stderr path.
- Filesystem
  - prime_write_atomic performs fsync before rename; consider batching updates if latency-sensitive.
  - prime_read_all grows buffer geometrically; large files will allocate proportionally and copy once.
- String
  - prime_trim is O(n) and in-place; efficient for line processing.
  - prime_json_escape may expand control characters up to 6x; ensure sufficient output capacity.
- Time
  - prime_now_ms uses a single clock_gettime call; negligible overhead.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Logging
  - If logs do not appear, verify prime_log_open was called with correct to_stderr flag and that syslog is configured for daemons when to_stderr is false.
  - Ensure prime_log_set_level is set below desired verbosity; messages below threshold are dropped.
- Filesystem
  - prime_mkdir_p returns -1 with errno set on invalid paths or permission errors. Check ENAMETOOLONG and EACCES.
  - prime_write_atomic failures leave no partial file due to atomic rename; inspect errno for underlying causes (EINTR handled internally).
  - prime_read_all returns -1 on open/read errors; check errno for ENOENT, EACCES, etc. Caller must free returned buffer.
- String
  - prime_json_escape returns -1 with errno=ENOSPACE if output buffer is too small; precompute max size or pass larger buffer.
- Time
  - prime_now_ms returns 0 on clock_gettime failure; treat as unavailable rather than zero-time.
  - prime_iso8601 leaves empty string on gmtime_r failure; always validate non-empty output.

**Section sources**
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [common.c:71-228](file://system/lib/common.c#L71-L228)
- [common.c:230-313](file://system/lib/common.c#L230-L313)

## Conclusion
libprime-common provides a compact, robust set of utilities for logging, filesystem operations, string handling, and time formatting. The API emphasizes safety (atomic writes, bounded buffers, explicit error codes) and portability (POSIX APIs). When integrating, initialize logging early, manage returned buffers carefully, and respect thread-safety constraints around shared logging state.

[No sources needed since this section summarizes without analyzing specific files]