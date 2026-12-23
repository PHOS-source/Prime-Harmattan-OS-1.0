# Primed Platform Daemon

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.h](file://system/include/prime/common.h)
- [common.c](file://system/lib/common.c)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [apps.h](file://system/include/prime/apps.h)
- [apps.c](file://system/lib/apps.c)
- [tts.h](file://system/include/prime/tts.h)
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
Primed is the platform state daemon for Prime Harmattan OS. It owns the UNIX socket at /run/prime/primed.sock and serves as the central orchestrator for system status, events, firewall mode management, web fetching, contacts/messages/mail APIs, weather cache, and voice discovery. Clients communicate over a simple line-based protocol where each request is one line and each reply is one JSON line. The daemon implements an event-driven loop that accepts connections, parses commands, dispatches to handlers, and writes periodic status files.

## Project Structure
The daemon lives under system/daemons with supporting libraries under system/lib and headers under system/include. Configuration is read from system/etc/prime/prime.conf and optional firewall configuration. IPC primitives are implemented in libprime-ipc, common utilities in libprime-common, configuration parsing in libprime-config, system information in libprime-sysinfo, networking in libprime-net, app data (contacts, messages, mail, weather, web history) in libprime-apps, and voice discovery in libprime-tts.

```mermaid
graph TB
subgraph "Daemon"
P["primed.c"]
end
subgraph "IPC Layer"
I["ipc.c / ipc.h"]
end
subgraph "Common"
C["common.c / common.h"]
end
subgraph "Config"
G["config.c / config.h"]
end
subgraph "Sysinfo"
S["sysinfo.c / sysinfo.h"]
end
subgraph "Network"
N["net.c / net.h"]
end
subgraph "Apps Data"
A["apps.c / apps.h"]
end
subgraph "Voices"
T["tts.h"]
end
CFG["prime.conf"]
P --> I
P --> C
P --> G
P --> S
P --> N
P --> A
P --> T
P --> CFG
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [sysinfo.c:1-194](file://system/lib/sysinfo.c#L1-L194)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [apps.c:1-865](file://system/lib/apps.c#L1-L865)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Core Components
- Event buffer: circular buffer of up to EVENT_MAX=32 entries storing timestamps and text for system notifications.
- Command dispatcher: parses the first word as command and routes to handlers for status, sysinfo, events, notify, firewall-mode, reload, net-check, web fetch/history, contacts, messages, mail, weather, and voices.
- Signal handling: SIGTERM/SIGINT trigger graceful shutdown; SIGHUP triggers configuration reload.
- Status file: periodically writes /run/prime/status.json with service metadata, hostname, uptime, load, CPU count, firewall mode, shell/power settings, and battery info when available.
- PID file: writes /run/prime/primed.pid on startup and removes it on shutdown.
- IPC layer: provides listen/accept/connect/send/recv helpers for line-based JSON protocol.

**Section sources**
- [primed.c:28-53](file://system/daemons/primed.c#L28-L53)
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:47-95](file://system/lib/ipc.c#L47-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Architecture Overview
The daemon runs a main loop that accepts client connections, reads a single-line request, dispatches to a handler, and replies with a single-line JSON response. It also periodically updates a status file and reacts to signals for reload or shutdown.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed.c"
participant IPC as "ipc.c"
participant Sys as "sysinfo.c"
participant Net as "net.c"
participant Apps as "apps.c"
participant TTS as "tts.h"
Client->>IPC : connect("/run/prime/primed.sock")
IPC-->>Primed : prime_ipc_accept()
Primed->>IPC : prime_ipc_recv_line()
Primed->>Primed : handle_request(cmd,args)
alt status/sysinfo/events
Primed->>Sys : prime_sysinfo_read()/hostname/battery
Primed-->>Client : JSON status/sysinfo/events
else web fetch
Primed->>Net : prime_http_get(url)
Primed->>Apps : prime_web_history_add()
Primed-->>Client : JSON ok/url/bytes/title/body
else contacts/messages/mail/weather/voices
Primed->>Apps : prime_*_json()/prime_*_send()
Primed->>TTS : prime_voice_find()/prime_voice_list_json()
Primed-->>Client : JSON result
else firewall-mode/reload/net-check
Primed->>Primed : set_firewall_mode()/reload_configs()/net check
Primed-->>Client : JSON ok/mode
end
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [ipc.c:83-95](file://system/lib/ipc.c#L83-L95)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [sysinfo.c:40-71](file://system/lib/sysinfo.c#L40-L71)
- [net.c:237-393](file://system/lib/net.c#L237-L393)
- [apps.c:144-354](file://system/lib/apps.c#L144-L354)
- [apps.c:371-515](file://system/lib/apps.c#L371-L515)
- [apps.c:538-733](file://system/lib/apps.c#L538-L733)
- [apps.c:737-784](file://system/lib/apps.c#L737-L784)
- [tts.h:12-30](file://system/include/prime/tts.h#L12-L30)

## Detailed Component Analysis

### Event Buffer and Notifications
- Circular buffer holds up to EVENT_MAX=32 events, each with a timestamp and text.
- push_event records the current time and text, advances the write index, and increments count until full.
- events_json returns all stored events with escaped text.
- notify command pushes an event and logs it.

```mermaid
flowchart TD
Start(["push_event(text)"]) --> Slot["Get slot at event_next"]
Slot --> Time["Record at_ms = now_ms()"]
Time --> Copy["Copy text into slot.text"]
Copy --> Advance["event_next = (event_next + 1) % EVENT_MAX"]
Advance --> Count{"event_count < EVENT_MAX?"}
Count --> |Yes| Inc["event_count++"]
Count --> |No| End(["Done"])
Inc --> End
```

**Diagram sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

**Section sources**
- [primed.c:28-41](file://system/daemons/primed.c#L28-L41)
- [primed.c:73-82](file://system/daemons/primed.c#L73-L82)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

### Command Processing System
- Commands supported: ping, version, status, sysinfo, events, notify, firewall-mode, reload, net-check, web fetch/history, contacts list/add/remove/count, messages threads/read/send, mail list/send/read/unread, weather get/set, voices list/find.
- Each command validates arguments, calls appropriate library functions, and sends a JSON reply.
- Firewall mode validation restricts modes to strict, balanced, audit, panic.
- Web fetch uses HTTP(S), extracts title if HTML, records history, and escapes body for JSON.

```mermaid
flowchart TD
Req(["Request Line"]) --> Parse["Parse cmd and args"]
Parse --> Dispatch{"Command"}
Dispatch --> |status| S1["status_json()"]
Dispatch --> |sysinfo| S2["sysinfo_json()"]
Dispatch --> |events| S3["events_json()"]
Dispatch --> |notify| S4["push_event()"]
Dispatch --> |firewall-mode| S5["set_firewall_mode() + save config"]
Dispatch --> |web fetch| S6["prime_http_get() + history"]
Dispatch --> |contacts| S7["prime_contacts_*()"]
Dispatch --> |messages| S8["prime_threads_json()/prime_messages_*()"]
Dispatch --> |mail| S9["prime_mail_*()"]
Dispatch --> |weather| S10["prime_weather_*()"]
Dispatch --> |voices| S11["prime_voice_*()"]
S1 --> Reply(["JSON Reply"])
S2 --> Reply
S3 --> Reply
S4 --> Reply
S5 --> Reply
S6 --> Reply
S7 --> Reply
S8 --> Reply
S9 --> Reply
S10 --> Reply
S11 --> Reply
```

**Diagram sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [apps.c:144-354](file://system/lib/apps.c#L144-L354)
- [apps.c:371-515](file://system/lib/apps.c#L371-L515)
- [apps.c:538-733](file://system/lib/apps.c#L538-L733)
- [apps.c:737-784](file://system/lib/apps.c#L737-L784)
- [tts.h:12-30](file://system/include/prime/tts.h#L12-L30)

**Section sources**
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)

### JSON Protocol Specification
- Transport: one request line per connection, one JSON reply line.
- Common fields:
  - ok: boolean indicating success.
  - error: string present when ok=false.
- Commands and responses:
  - ping: {"ok":true,"service":"primed"}
  - version: {"ok":true,"service":"primed","version":"..."}
  - status: includes service, version, pid, hostname, uptime_s, load1, cpu_count, firewall.mode, platform.shell, platform.power, and optional battery.percent/charging.
  - sysinfo: includes load array, uptime_s, memory_kb.total/available, swap_kb.total/free, cpu_count, net.rx_bytes/tx_bytes.
  - events: {"ok":true,"events":[{"at_ms":...,"text":"..."},...]}.
  - notify: requires message; returns {"ok":true} and stores event.
  - firewall-mode: requires valid mode; returns {"ok":true,"mode":"..."}.
  - reload: {"ok":true} after reloading configs.
  - net-check: {"ok":true,"online":true|false}.
  - web fetch: {"ok":true,"url":"...","bytes":N,"title":"...","body":"..."} or error with offline flag.
  - contacts list: {"ok":true,"contacts":[...],"count":N}.
  - contacts add: {"ok":true} or error.
  - contacts remove: {"ok":true} or error.
  - contacts count: {"ok":true,"count":N}.
  - messages threads: {"ok":true,"threads":[...],"count":N}.
  - messages read: {"ok":true,"thread":"...","messages":[...],"count":N}.
  - messages send: {"ok":true} or error.
  - mail list: {"ok":true,"mail":[...],"count":N,"unread":N}.
  - mail send: {"ok":true,"id":"..."} or error.
  - mail read: {"ok":true} or error.
  - mail unread: {"ok":true,"unread":N}.
  - weather set: {"ok":true} or error.
  - weather get: {"ok":true,...} or error if no cache.
  - voices list: {"ok":true,"voices":[...]}.
  - voices find: {"ok":true,"voice":{"id","name","lang","gender","engine","model","bytes"}} or error.

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

### Signal Handling and Graceful Shutdown
- SIGTERM/SIGINT set stop_requested; main loop exits gracefully, closes socket, unlinks PID and status files, frees configs, and closes logging.
- SIGHUP sets reload_requested; next iteration reloads platform and firewall configurations.

```mermaid
stateDiagram-v2
[*] --> Running
Running --> Stopping : "SIGTERM/SIGINT"
Running --> Reloading : "SIGHUP"
Reloading --> Running : "configs reloaded"
Stopping --> [*] : "cleanup and exit"
```

**Diagram sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-692](file://system/daemons/primed.c#L654-L692)

**Section sources**
- [primed.c:54-60](file://system/daemons/primed.c#L54-L60)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-692](file://system/daemons/primed.c#L654-L692)

### Configuration Management
- Loads platform config from PRIME_CONF_PATH and firewall config from /etc/prime-firewall/prime-firewall.conf.
- Supports key=value with comments and quoted values; preserves order and comments on save.
- Provides getters with defaults, setters, and persistence via atomic write.
- primed uses defaults for shell command, power mode, and firewall mode when keys are absent.

**Section sources**
- [primed.c:43-52](file://system/daemons/primed.c#L43-L52)
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### Logging Mechanisms
- Uses libprime-common logging with levels debug/info/warn/error.
- Daemons log to syslog; tools can log to stderr.
- primed opens logging early and closes on exit.

**Section sources**
- [common.h:16-33](file://system/include/prime/common.h#L16-L33)
- [common.c:20-69](file://system/lib/common.c#L20-L69)
- [primed.c:628-632](file://system/daemons/primed.c#L628-L632)
- [primed.c:687-690](file://system/daemons/primed.c#L687-L690)

### Process Supervision Patterns
- Creates run directory and listens on a UNIX socket with specified permissions.
- Writes PID file and status file atomically.
- Periodically updates status file every 5 seconds.
- On shutdown, closes listening socket, unlinks socket and PID file, frees resources.

**Section sources**
- [primed.c:558-581](file://system/daemons/primed.c#L558-L581)
- [primed.c:596-692](file://system/daemons/primed.c#L596-L692)
- [common.c:104-170](file://system/lib/common.c#L104-L170)

### IPC Implementation Details
- Listen binds to path, sets mode, and starts listening with backlog.
- Accept supports timeout using poll.
- Connect supports non-blocking connect with timeout and error retrieval.
- Send ensures all bytes written; recv reads until newline with timeout.
- Request helper encapsulates connect/send/recv/close.

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:47-95](file://system/lib/ipc.c#L47-L95)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

### Networking and Web Fetching
- URL parsing supports http/https with optional port and path.
- Online detection checks default route in /proc/net/route.
- HTTP GET uses raw sockets with timeouts; HTTPS delegates to curl via fork/exec.
- Returns body with size; tracks last offline error for callers.

**Section sources**
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-393](file://system/lib/net.c#L237-L393)

### App Data APIs (Contacts, Messages, Mail, Weather, Web History)
- Contacts: add/update/remove/count/list with JSON output and optional query filter.
- Messages: send to thread, list threads, read thread messages with JSON.
- Mail: send with generated id, mark read, list with unread count, unread count.
- Weather: set cache JSON, get cached JSON.
- Web history: add entry with url/title/time/ok, list history as JSON.

**Section sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:144-354](file://system/lib/apps.c#L144-L354)
- [apps.c:371-515](file://system/lib/apps.c#L371-L515)
- [apps.c:538-733](file://system/lib/apps.c#L538-L733)
- [apps.c:737-784](file://system/lib/apps.c#L737-L784)
- [apps.c:788-865](file://system/lib/apps.c#L788-L865)

### Voice System Integration
- Voices reside under PRIME_VOICE_DIR with per-voice metadata.
- List voices as JSON; find by language and optional gender, returning engine/model details and model size.

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)

## Dependency Analysis
The daemon depends on multiple subsystems through well-defined headers. Coupling is minimized by delegating responsibilities to libraries.

```mermaid
graph LR
Primed["primed.c"] --> IPC["ipc.c"]
Primed --> Common["common.c"]
Primed --> Config["config.c"]
Primed --> Sysinfo["sysinfo.c"]
Primed --> Net["net.c"]
Primed --> Apps["apps.c"]
Primed --> TTS["tts.h"]
```

**Diagram sources**
- [primed.c:1-16](file://system/daemons/primed.c#L1-L16)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [sysinfo.h:1-34](file://system/include/prime/sysinfo.h#L1-L34)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)

**Section sources**
- [primed.c:1-16](file://system/daemons/primed.c#L1-L16)

## Performance Considerations
- Event buffer is fixed-size circular array with O(1) push and O(N) enumeration bounded by EVENT_MAX=32.
- JSON assembly uses bounded buffers to avoid overflow; large bodies are truncated before escaping.
- Network operations use timeouts and non-blocking I/O to prevent blocking the main loop.
- Status file updates are throttled to every 5 seconds to reduce disk I/O.
- Atomic writes ensure readers never see partial files.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Unknown command: returns {"ok":false,"error":"unknown command","command":"..."}.
- Missing arguments: commands like notify, web fetch, contacts add, messages send, mail send, weather set return specific errors.
- Firewall mode invalid: returns error listing allowed modes.
- Web fetch failures: returns offline flag and descriptive error; check network route and DNS/firewall.
- Socket issues: listen/bind errors reported during startup; verify /run/prime exists and permissions.
- Config reload: ensure paths are correct; reload_configs logs success.

**Section sources**
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:408-414](file://system/daemons/primed.c#L408-L414)
- [primed.c:415-428](file://system/daemons/primed.c#L415-L428)
- [primed.c:429-519](file://system/daemons/primed.c#L429-L519)
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)
- [primed.c:596-644](file://system/daemons/primed.c#L596-L644)

## Conclusion
Primed provides a compact, robust platform state manager for Prime Harmattan OS. Its event-driven architecture, bounded buffers, and clear JSON protocol make it suitable for low-level orchestration across system services. The daemon integrates system information, networking, app data, and voice discovery while maintaining safe signal handling and configuration management.

[No sources needed since this section summarizes without analyzing specific files]