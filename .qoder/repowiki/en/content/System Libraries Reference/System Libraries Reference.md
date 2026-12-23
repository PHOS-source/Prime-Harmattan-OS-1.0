# System Libraries Reference

<cite>
**Referenced Files in This Document**
- [common.h](file://system/include/prime/common.h)
- [config.h](file://system/include/prime/config.h)
- [ipc.h](file://system/include/prime/ipc.h)
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [net.h](file://system/include/prime/net.h)
- [apps.h](file://system/include/prime/apps.h)
- [tts.h](file://system/include/prime/tts.h)
- [fs.h](file://system/include/prime/fs.h)
- [common.c](file://system/lib/common.c)
- [config.c](file://system/lib/config.c)
- [ipc.c](file://system/lib/ipc.c)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [net.c](file://system/lib/net.c)
- [apps.c](file://system/lib/apps.c)
- [tts.c](file://system/lib/tts.c)
- [fs.c](file://system/lib/fs.c)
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
This document provides API reference and integration guidance for Prime Harmattan OS system libraries under system/include/prime and system/lib. It covers:
- libprime-common: logging, file helpers, JSON escaping, timestamps
- libprime-config: key=value configuration with comment preservation
- libprime-ipc: UNIX socket protocol over /run/prime/primed.sock
- libprime-sysinfo: platform state from /proc and /sys
- libprime-net: HTTP access (plain sockets) and HTTPS via curl
- libprime-apps: app data storage using TSV and JSON outputs
- libprime-tts: offline voice discovery and listing
- libprime-fs: filesystem utilities and mount information

The documentation includes function signatures, parameters, return values, error handling patterns, usage examples, and diagrams that map to actual source files.

## Project Structure
Prime OS system libraries are organized by feature:
- Headers define public APIs under system/include/prime
- Implementations live under system/lib
- Shared constants and paths are defined in headers and used across libraries

```mermaid
graph TB
subgraph "Headers"
H1["common.h"]
H2["config.h"]
H3["ipc.h"]
H4["sysinfo.h"]
H5["net.h"]
H6["apps.h"]
H7["tts.h"]
H8["fs.h"]
end
subgraph "Implementations"
L1["common.c"]
L2["config.c"]
L3["ipc.c"]
L4["sysinfo.c"]
L5["net.c"]
L6["apps.c"]
L7["tts.c"]
L8["fs.c"]
end
H1 --> L1
H2 --> L2
H3 --> L3
H4 --> L4
H5 --> L5
H6 --> L6
H7 --> L7
H8 --> L8
L2 --> L1
L4 --> L1
L5 --> L1
L6 --> L1
L7 --> L1
L8 --> L1
```

**Diagram sources**
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)

**Section sources**
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)

## Core Components
- libprime-common: Logging macros, directory creation, atomic writes, file read-all, trimming, JSON escaping, monotonic time, ISO8601 formatting.
- libprime-config: Load/save key=value config preserving comments and order; typed getters; iteration helpers.
- libprime-ipc: UNIX domain socket server/client helpers; line-based request/response protocol; one-shot request helper.
- libprime-sysinfo: Read load averages, uptime, memory, CPU count; network counters; battery status; hostname.
- libprime-net: URL parsing, online check, plain HTTP GET, HTTPS via curl, offline error tracking.
- libprime-apps: Contacts, Messaging, Mail, Weather cache, Web history; TSV storage and JSON output functions.
- libprime-tts: Voice discovery by language/gender, JSON listing of installed voices.
- libprime-fs: Existence, size, free space, stat JSON, mounts JSON.

**Section sources**
- [common.c:20-314](file://system/lib/common.c#L20-L314)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [ipc.c:47-250](file://system/lib/ipc.c#L47-L250)
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)
- [net.c:32-393](file://system/lib/net.c#L32-L393)
- [apps.c:144-865](file://system/lib/apps.c#L144-L865)
- [tts.c:32-195](file://system/lib/tts.c#L32-L195)
- [fs.c:13-198](file://system/lib/fs.c#L13-L198)

## Architecture Overview
The libraries form a layered set of utilities:
- Common utilities provide logging, file I/O, and JSON escaping used by all other libraries.
- Config reads/writes key=value files atomically.
- IPC provides the transport for primed daemon communication.
- Sysinfo and Net depend on common and kernel interfaces (/proc, /sys).
- Apps store data as TSV and expose JSON views.
- TTS enumerates local voice directories and metadata.
- FS exposes filesystem stats and mounted filesystems.

```mermaid
graph TB
A["libprime-common<br/>logging, fs helpers, json escape"]
B["libprime-config<br/>key=value parser"]
C["libprime-ipc<br/>UNIX socket protocol"]
D["libprime-sysinfo<br/>/proc,/sys queries"]
E["libprime-net<br/>HTTP/HTTPS"]
F["libprime-apps<br/>TSV + JSON"]
G["libprime-tts<br/>voice discovery"]
H["libprime-fs<br/>stat/mounts"]
B --> A
D --> A
E --> A
F --> A
G --> A
H --> A
C --> A
```

**Diagram sources**
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)

## Detailed Component Analysis

### libprime-common
Purpose: shared logging, file helpers, JSON escaping, timestamps.

Key functions and behavior:
- prime_log_open(ident, to_stderr): initialize logging to stderr or syslog.
- prime_log_close(): close syslog if used.
- prime_log_set_level(level): set minimum log level.
- prime_log_msg(level, fmt, ...): formatted logging macro wrapper.
- prime_mkdir_p(path, mode): create missing directories recursively.
- prime_write_atomic(path, data, len, mode): write via temp file and rename.
- prime_read_all(path, out, len): read entire file into malloc’d buffer.
- prime_trim(s): trim whitespace in place.
- prime_json_escape(in, out, cap): escape string for JSON value.
- prime_now_ms(): monotonic milliseconds.
- prime_iso8601(t, buf, cap): format UTC time.

Error handling:
- Many functions return -1 and set errno on failure (e.g., EINVAL, ENOMEM, ENOSPC).
- prime_write_atomic uses mkstemp, fsync, and rename for atomicity.

Usage example path:
- See [common.c:20-314](file://system/lib/common.c#L20-L314) for implementation details.

Thread safety:
- Logging uses static globals; not thread-safe without external synchronization.
- File operations are per-call and do not maintain global state beyond process context.

Memory management:
- prime_read_all allocates memory; caller must free.
- prime_json_escape requires sufficient output buffer capacity.

Performance tips:
- Use prime_write_atomic for safe updates to avoid partial reads.
- Reuse buffers where possible to reduce allocations.

**Section sources**
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [common.c:20-314](file://system/lib/common.c#L20-L314)

### libprime-config
Purpose: parse and rewrite key=value config files while preserving comments and blank lines.

API overview:
- prime_config_load(path): returns handle; missing file yields empty config.
- prime_config_free(cfg): release resources.
- prime_config_get(cfg, key): returns value or NULL.
- prime_config_get_def(cfg, key, fallback): returns value or fallback.
- prime_config_get_int(cfg, key, fallback): integer getter.
- prime_config_get_bool(cfg, key, fallback): boolean getter supporting multiple literals.
- prime_config_set(cfg, key, value): update or append key.
- prime_config_save(cfg): write back preserving order and comments.
- prime_config_count(cfg), prime_config_key_at(cfg, index), prime_config_value_at(cfg, index): iterate entries.

Format rules:
- Lines are KEY=VALUE. Values may be quoted with single or double quotes.
- Inline comments after a space-hash (" #") are stripped from values.
- Blank lines and comments are preserved on save.

Error handling:
- Returns -1 and sets errno on invalid arguments or allocation failures.
- prime_config_save uses atomic write via common helpers.

Usage example path:
- See [config.c:126-337](file://system/lib/config.c#L126-L337) for parsing, getters, setters, and saving.

Thread safety:
- Each config handle is independent; concurrent access to the same handle is not synchronized.

Memory management:
- prime_config_load allocates internal structures; prime_config_free releases them.

Performance tips:
- Avoid frequent saves; batch changes and call prime_config_save once.
- For large configs, prefer targeted updates rather than full reloads.

**Section sources**
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:126-337](file://system/lib/config.c#L126-L337)

### libprime-ipc
Purpose: UNIX socket helpers implementing a line-based request/response protocol over /run/prime/primed.sock.

Server-side:
- prime_ipc_listen(path, mode, backlog): create/bind/listen; replaces stale socket file.
- prime_ipc_accept(listen_fd, timeout_ms): accept with optional timeout.

Client-side:
- prime_ipc_connect(path, timeout_ms): connect with non-blocking connect and poll.
- prime_ipc_send_all(fd, data, len): send complete buffer.
- prime_ipc_recv_line(fd, buf, cap, timeout_ms): read one line without newline.
- prime_ipc_request(path, request, reply, cap, timeout_ms): one-shot request helper.
- prime_ipc_close(fd): close descriptor.

Protocol:
- One request line followed by one JSON reply line per connection.
- Request lines are terminated by newline; replies are read as lines.

Error handling:
- Functions return -1 and set errno on errors (e.g., ENAMETOOLONG, ETIMEDOUT, EMSGSIZE).
- Timeouts use poll; negative timeout waits indefinitely.

Usage example path:
- See [ipc.c:47-250](file://system/lib/ipc.c#L47-L250) for implementation.

Thread safety:
- Socket descriptors are per-connection; no shared state between connections.

Memory management:
- No dynamic allocation in these helpers; callers manage buffers.

Performance tips:
- Use prime_ipc_request for simple one-shot calls to minimize connection overhead.
- Reuse connections for high-frequency requests if you implement your own loop.

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:47-250](file://system/lib/ipc.c#L47-L250)

### libprime-sysinfo
Purpose: read platform state from /proc and /sys.

API overview:
- prime_sysinfo_read(out): fill struct with load averages, uptime, memory, CPU count.
- prime_net_counters(iface, rx_bytes, tx_bytes): get RX/TX bytes; NULL iface picks first non-lo interface.
- prime_battery_status(percent, charging): read battery percent and charging flag.
- prime_hostname(buf, cap): copy host name.

Data model:
- struct prime_sysinfo contains load1/5/15, uptime_s, mem_total_kb, mem_avail_kb, swap_total_kb, swap_free_kb, cpu_count.

Error handling:
- prime_sysinfo_read returns 0 on success; fields are zero-initialized.
- prime_net_counters returns found indicator; -1 when not found.
- prime_battery_status returns 0 when battery exists, else -1.

Usage example path:
- See [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194).

Thread safety:
- Reads from /proc and /sys are safe; results are written to caller-provided structs.

Memory management:
- No heap allocation; caller owns output buffers.

Performance tips:
- Batch sysinfo reads; avoid polling too frequently.

**Section sources**
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [sysinfo.c:40-194](file://system/lib/sysinfo.c#L40-L194)

### libprime-net
Purpose: internet access for apps; plain HTTP via sockets, HTTPS via curl.

API overview:
- prime_url_parse(url, host, host_cap, port, path, path_cap, tls): split URL components.
- prime_net_is_online(): check default route presence.
- prime_http_get(url, body, len, timeout_ms): GET URL; body is malloc’d; caller frees.
- prime_net_last_error_offline(): indicates last failure due to offline device.

Behavior:
- TLS detection triggers https_get which forks curl with appropriate flags.
- Non-TLS uses non-blocking connect and poll with timeouts.
- Offline checks set last_offline and return ENETUNREACH when applicable.

Error handling:
- Returns -1 and sets errno on bad URLs, DNS failures, timeouts, protocol errors, or IO errors.
- HTTPS failure maps to ENOSYS when curl is unavailable.

Usage example path:
- See [net.c:32-393](file://system/lib/net.c#L32-L393).

Thread safety:
- Uses fork/exec for HTTPS; ensure proper resource cleanup in parent.

Memory management:
- prime_http_get allocates body; caller must free.

Performance tips:
- Cache responses when appropriate; avoid repeated network calls.
- Prefer HTTPS only when required; plain HTTP avoids child process overhead.

```mermaid
sequenceDiagram
participant App as "Caller"
participant Net as "libprime-net"
participant Curl as "curl (child)"
participant Sock as "TCP Socket"
App->>Net : prime_http_get(url, body, len, timeout_ms)
Net->>Net : prime_url_parse()
alt TLS
Net->>Curl : fork + exec curl -fsSL --max-time ...
Curl-->>Net : stdout pipe with response
Net-->>App : body, len
else Plain HTTP
Net->>Sock : connect(host, port)
Net->>Sock : send("GET ... HTTP/1.0")
Sock-->>Net : headers + body
Net-->>App : body, len
end
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-393](file://system/lib/net.c#L237-L393)

**Section sources**
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [net.c:32-393](file://system/lib/net.c#L32-L393)

### libprime-apps
Purpose: stored data for built-in apps using TSV files under <root>/apps.

Storage formats:
- Contacts: contacts.tsv with name\tphone per line.
- Messages: threads named <id>.log with mine\ttime\ttext per line.
- Mail: mail.tsv with id\tto\tsubject\ttime\tread\tbody per line.
- Weather: cache.json storing a single-line JSON object.
- Web history: history.tsv with url\ttitle\ttime\tok per line.

API overview:
- Contacts: add, remove, count, JSON list with optional query filter.
- Messaging: send message, threads JSON, messages JSON for a thread.
- Mail: send, mark read/unread, unread count, JSON list with optional query filter.
- Weather: set cache JSON, get cached JSON.
- Web: add history entry, JSON list.

JSON outputs:
- All JSON functions produce compact objects with ok:true and arrays/lists.
- Strings are escaped properly; numeric fields are included where applicable.

Error handling:
- Input validation returns -1 and sets errno for invalid parameters.
- File operations return -1 on IO errors.

Usage example path:
- See [apps.c:144-865](file://system/lib/apps.c#L144-L865).

Thread safety:
- File writes are sequential per file; concurrent writers should synchronize externally.

Memory management:
- JSON outputs are written into caller-provided buffers; ensure sufficient cap.

Performance tips:
- Batch updates and minimize file rewrites.
- Use query filters to reduce JSON generation cost.

```mermaid
flowchart TD
Start(["Apps API Call"]) --> Validate["Validate inputs"]
Validate --> |Invalid| Err["Return -1, set errno"]
Validate --> |Valid| Choose{"Which app?"}
Choose --> |Contacts| CAdd["contacts_add/remove/count/json"]
Choose --> |Messages| MSend["messages_send"]
MSend --> MJson["threads_json/messages_json"]
Choose --> |Mail| MSendMail["mail_send/mark/unread/json"]
Choose --> |Weather| WSet["weather_set"]
WSet --> WJson["weather_json"]
Choose --> |Web| WHist["web_history_add/json"]
CAdd --> End(["Done"])
MJson --> End
MSendMail --> End
WJson --> End
WHist --> End
```

**Diagram sources**
- [apps.c:144-865](file://system/lib/apps.c#L144-L865)

**Section sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:144-865](file://system/lib/apps.c#L144-L865)

### libprime-tts
Purpose: discover offline voices under /usr/share/prime/voices/<id> with voice.conf metadata.

API overview:
- prime_voice_find(dir, lang, gender, out): find a ready voice by language and optional gender.
- prime_voice_list_json(dir, out, cap): list all voices with metadata and readiness.

Metadata:
- Struct prime_voice includes id, name, lang, gender, engine, model, dir, model_bytes, ready.

Error handling:
- prime_voice_find returns -1 and sets errno when no match or invalid args.
- prime_voice_list_json returns -1 on invalid args or insufficient buffer.

Usage example path:
- See [tts.c:32-195](file://system/lib/tts.c#L32-L195).

Thread safety:
- Directory traversal is per-call; no shared state.

Memory management:
- Output buffers provided by caller; no heap allocation in API.

Performance tips:
- Cache voice listings; scanning directories can be costly.

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:32-195](file://system/lib/tts.c#L32-L195)

### libprime-fs
Purpose: filesystem utilities and mount information.

API overview:
- prime_fs_exists(path): existence check.
- prime_fs_size(path): regular file size or -1.
- prime_fs_free(path, total_bytes, free_bytes): free space on filesystem holding path.
- prime_fs_stat_json(path, out, cap): JSON with path, total/free bytes, and up to 64 entries.
- prime_fs_mounts_json(proc_mounts, out, cap): JSON listing up to 64 mounts from /proc/mounts.

Error handling:
- Returns -1 and sets errno for invalid arguments or IO failures.

Usage example path:
- See [fs.c:13-198](file://system/lib/fs.c#L13-L198).

Thread safety:
- Per-call operations; no shared state.

Memory management:
- JSON outputs written into caller-provided buffers.

Performance tips:
- Limit enumeration depth and counts; defaults cap at 64 entries.

**Section sources**
- [fs.h:1-20](file://system/include/prime/fs.h#L1-L20)
- [fs.c:13-198](file://system/lib/fs.c#L13-L198)

## Dependency Analysis
Libraries depend on common utilities and kernel interfaces. The following diagram shows primary dependencies among implementations.

```mermaid
graph LR
Common["common.c"]
Config["config.c"]
IPC["ipc.c"]
Sysinfo["sysinfo.c"]
Net["net.c"]
Apps["apps.c"]
TTS["tts.c"]
FS["fs.c"]
Config --> Common
Sysinfo --> Common
Net --> Common
Apps --> Common
TTS --> Common
FS --> Common
IPC --> Common
```

**Diagram sources**
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [apps.c:1-865](file://system/lib/apps.c#L1-L865)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)

**Section sources**
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [apps.c:1-865](file://system/lib/apps.c#L1-L865)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fs.c:1-198](file://system/lib/fs.c#L1-L198)

## Performance Considerations
- Prefer batched updates for config and app data to reduce disk writes.
- Use prime_write_atomic for critical files to avoid partial reads.
- Cache results from sysinfo and fs queries where appropriate.
- Avoid excessive polling; use reasonable timeouts for network and IPC operations.
- For HTTPS, consider caching responses to minimize child process spawning.
- Keep JSON output buffers sized appropriately to prevent truncation.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Configuration not saved: ensure prime_config_save returns 0 and verify permissions on target path.
- IPC timeouts: confirm primed daemon is running and socket path matches PRIME_SOCK_PATH.
- Network offline: check prime_net_is_online and inspect /proc/net/route; last offline flag available via prime_net_last_error_offline.
- Missing voices: verify voice directories exist under PRIME_VOICE_DIR and voice.conf is present.
- Filesystem info errors: validate path and ensure statvfs succeeds.

Error patterns:
- Most functions return -1 and set errno; always check return codes and errno.
- JSON output functions require sufficient buffer capacity; otherwise they truncate or fail.

**Section sources**
- [config.c:279-317](file://system/lib/config.c#L279-L317)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [fs.c:29-45](file://system/lib/fs.c#L29-L45)

## Conclusion
Prime Harmattan OS system libraries provide a cohesive set of utilities for configuration, IPC, system information, networking, application data, text-to-speech, and filesystem operations. They emphasize simplicity, robust error handling, and efficient I/O. Consumers should follow the documented error patterns, manage memory carefully, and apply performance best practices such as batching and caching.

[No sources needed since this section summarizes without analyzing specific files]