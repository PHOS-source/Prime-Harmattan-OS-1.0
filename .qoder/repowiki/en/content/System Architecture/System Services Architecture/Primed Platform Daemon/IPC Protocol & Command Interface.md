# IPC Protocol & Command Interface

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [common.c](file://system/lib/common.c)
- [common.h](file://system/include/prime/common.h)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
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
This document describes the primed daemon’s inter-process communication (IPC) protocol and command interface. The daemon listens on a UNIX domain socket at /run/prime/primed.sock and implements a simple, line-oriented protocol: one request line per connection, followed by exactly one JSON response line. Clients can query system state, manage firewall mode, fetch web content through the platform firewall, and interact with contacts, messages, mail, weather, and voice data.

The documentation covers:
- The transport and framing details for the UNIX socket protocol
- All supported commands, their parameters, and JSON responses
- Argument parsing helpers used by the daemon
- JSON escaping and buffer management patterns
- Error handling conventions and examples

## Project Structure
The IPC implementation is split across three main areas:
- Daemon logic and command dispatch: primed.c
- UNIX socket helpers: ipc.h and ipc.c
- Common utilities including JSON escaping and trimming: common.h and common.c
- A small CLI client that demonstrates usage: prime-ctl.c

```mermaid
graph TB
Client["Client Process"] --> Sock["UNIX Socket<br/>/run/prime/primed.sock"]
Sock --> Primed["primed daemon<br/>Command dispatcher"]
Primed --> Net["Network helpers"]
Primed --> FS["Filesystem helpers"]
Primed --> Config["Config loader"]
Primed --> SysInfo["System info"]
Primed --> TTS["Voice runtime"]
Primed --> Firewall["prime-firewall process"]
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:47-243](file://system/lib/ipc.c#L47-L243)
- [common.c:230-291](file://system/lib/common.c#L230-L291)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [common.c:1-314](file://system/lib/common.c#L1-L314)
- [common.h:41-56](file://system/include/prime/common.h#L41-L56)
- [prime-ctl.c:1-38](file://system/daemons/prime-ctl.c#L1-L38)

## Core Components
- primed daemon: Accepts connections on the UNIX socket, reads one request line, parses the command and arguments, executes the requested operation, and sends back a single JSON line. It also manages events, config reloads, and writes status files.
- IPC layer: Provides functions to listen, accept, connect, send all bytes, receive one line, and perform a one-shot request/response.
- Common utilities: Provide string trimming, JSON escaping, monotonic time, and file I/O helpers used throughout the protocol implementation.

Key responsibilities:
- Transport: UNIX domain sockets with line-based framing
- Parsing: Space-separated tokens and pipe-delimited fields
- Output: Single-line JSON responses with consistent error fields
- Safety: Buffer bounds checking, JSON escaping, and controlled subprocess execution

**Section sources**
- [primed.c:232-243](file://system/daemons/primed.c#L232-L243)
- [primed.c:245-282](file://system/daemons/primed.c#L245-L282)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [ipc.c:47-243](file://system/lib/ipc.c#L47-L243)
- [common.c:230-291](file://system/lib/common.c#L230-L291)

## Architecture Overview
The protocol is intentionally minimal:
- Request: One line containing the command and optional arguments
- Response: One JSON line ending with a newline character
- Connection lifecycle: Each request uses its own connection; the server accepts, reads one line, responds, and closes the connection

```mermaid
sequenceDiagram
participant C as "Client"
participant U as "UNIX Socket"
participant D as "primed daemon"
participant H as "Helpers"
C->>U : Connect to /run/prime/primed.sock
U-->>D : Accept connection
C->>D : Send "command args\\n"
D->>D : Parse command and args
D->>H : Call helper functions (net/fs/config/sysinfo/tts)
H-->>D : Return results or errors
D->>C : Send JSON line "\\n"
D-->>U : Close connection
```

**Diagram sources**
- [ipc.c:97-143](file://system/lib/ipc.c#L97-L143)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [primed.c:654-670](file://system/daemons/primed.c#L654-L670)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

## Detailed Component Analysis

### Transport and Framing
- Socket path: /run/prime/primed.sock
- Mode: Created and bound by the daemon; clients connect via the same path
- Framing: One request line terminated by a newline; one JSON response line terminated by a newline
- Timeouts: Receive operations use timeouts to avoid blocking indefinitely

```mermaid
flowchart TD
Start(["Connection accepted"]) --> ReadLine["Read one line from client"]
ReadLine --> HasLine{"Line received?"}
HasLine --> |No| End(["Close connection"])
HasLine --> |Yes| Parse["Parse command and arguments"]
Parse --> Dispatch{"Known command?"}
Dispatch --> |No| ErrUnknown["Send error JSON"]
Dispatch --> |Yes| Exec["Execute command logic"]
Exec --> Reply["Build JSON reply"]
Reply --> Send["Send one JSON line"]
Send --> End
ErrUnknown --> End
```

**Diagram sources**
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [ipc.h:9-27](file://system/include/prime/ipc.h#L9-L27)
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:97-143](file://system/lib/ipc.c#L97-L143)
- [ipc.c:167-206](file://system/lib/ipc.c#L167-L206)
- [primed.c:654-670](file://system/daemons/primed.c#L654-L670)

### Argument Parsing Helpers
- next_word(): Extracts the next space/tab-delimited token and advances the cursor. Used to parse subcommands like web fetch, contacts list, etc.
- split_bars(): Splits arguments on '|' into an array of trimmed fields. Used for multi-field values that may contain spaces, such as contact Name|Phone or mail to|subject|body.

```mermaid
flowchart TD
A["Input string"] --> B["Trim leading/trailing whitespace"]
B --> C{"Split on '|' ?"}
C --> |Yes| D["Iterate fields until max_fields"]
D --> E["Trim each field"]
E --> F["Return count and fields[]"]
C --> |No| G["Use next_word() to get first token"]
G --> H["Advance cursor past spaces"]
```

**Diagram sources**
- [primed.c:245-282](file://system/daemons/primed.c#L245-L282)
- [common.c:230-244](file://system/lib/common.c#L230-L244)

**Section sources**
- [primed.c:245-282](file://system/daemons/primed.c#L245-L282)
- [common.c:230-244](file://system/lib/common.c#L230-L244)

### JSON Escaping and Buffer Management
- prime_json_escape(): Escapes quotes, backslashes, newlines, carriage returns, tabs, and control characters to produce valid JSON strings. Returns -1 if the output buffer is too small.
- jadd(): Appends formatted text to a JSON buffer without overflowing it, tracking the number of bytes written.
- send_reply(): Ensures the final JSON line fits within a fixed-size buffer, truncates safely, appends a newline, and sends the complete line.

```mermaid
flowchart TD
In["Raw string"] --> Esc["Escape special chars"]
Esc --> Out["Valid JSON string"]
Out --> Build["Append to JSON buffer using jadd()"]
Build --> Check{"Buffer size OK?"}
Check --> |Yes| Final["Finalize JSON line"]
Check --> |No| Trunc["Truncate safely"]
Final --> Send["send_reply() with newline"]
Trunc --> Send
```

**Diagram sources**
- [common.c:246-291](file://system/lib/common.c#L246-L291)
- [primed.c:84-101](file://system/daemons/primed.c#L84-L101)
- [primed.c:232-243](file://system/daemons/primed.c#L232-L243)

**Section sources**
- [common.c:246-291](file://system/lib/common.c#L246-L291)
- [primed.c:84-101](file://system/daemons/primed.c#L84-L101)
- [primed.c:232-243](file://system/daemons/primed.c#L232-L243)

### Command Reference

General notes:
- Requests are sent as a single line ending with a newline
- Responses are single-line JSON objects
- Errors include an "ok": false and an "error" message
- Some commands return additional fields depending on success

#### ping
- Purpose: Health check
- Request format: `ping`
- Response schema:
  - ok: boolean
  - service: string
- Example:
  - Request: `ping\n`
  - Response: `{"ok":true,"service":"primed"}`

**Section sources**
- [primed.c:370-371](file://system/daemons/primed.c#L370-L371)

#### version
- Purpose: Report daemon version
- Request format: `version`
- Response schema:
  - ok: boolean
  - service: string
  - version: string
- Example:
  - Request: `version\n`
  - Response: `{"ok":true,"service":"primed","version":"<PRIME_VERSION>"}`

**Section sources**
- [primed.c:372-373](file://system/daemons/primed.c#L372-L373)

#### status
- Purpose: Platform and firewall status
- Request format: `status`
- Response schema:
  - ok: boolean
  - service: string
  - version: string
  - pid: number
  - hostname: string
  - uptime_s: number
  - load1: number
  - cpu_count: number
  - firewall.mode: string
  - firewall.dns: string
  - platform.shell: string
  - platform.power: string
  - battery.percent: number (optional)
  - battery.charging: boolean (optional)
  - battery: null when unavailable
- Example:
  - Request: `status\n`
  - Response: `{"ok":true,"service":"primed",...}`

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:374-376](file://system/daemons/primed.c#L374-L376)

#### sysinfo
- Purpose: System metrics
- Request format: `sysinfo`
- Response schema:
  - ok: boolean
  - load: array of three numbers
  - uptime_s: number
  - memory_kb.total: number
  - memory_kb.available: number
  - swap_kb.total: number
  - swap_kb.free: number
  - cpu_count: number
  - net.rx_bytes: number
  - net.tx_bytes: number
- Example:
  - Request: `sysinfo\n`
  - Response: `{"ok":true,"load":[...],...}`

**Section sources**
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)
- [primed.c:377-379](file://system/daemons/primed.c#L377-L379)

#### events
- Purpose: Recent system events
- Request format: `events`
- Response schema:
  - ok: boolean
  - events: array of objects with at_ms and text
- Example:
  - Request: `events\n`
  - Response: `{"ok":true,"events":[...]}`

**Section sources**
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [primed.c:380-382](file://system/daemons/primed.c#L380-L382)

#### notify
- Purpose: Add an event visible in the Events pane
- Request format: `notify <message>`
- Parameters:
  - message: free-form text
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `notify Hello world\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:383-390](file://system/daemons/primed.c#L383-L390)

#### firewall-mode
- Purpose: Change firewall enforcement mode
- Request format: `firewall-mode <mode>`
- Parameters:
  - mode: strict | balanced | audit | panic
- Behavior:
  - Validates mode
  - Executes external prime-firewall process
  - Persists configuration
  - Emits an event
- Response schema:
  - ok: boolean
  - mode: string (on success)
  - error: string (on failure)
- Example:
  - Request: `firewall-mode balanced\n`
  - Response: `{"ok":true,"mode":"balanced"}`

**Section sources**
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)

#### reload
- Purpose: Reload platform and firewall configuration files
- Request format: `reload`
- Response schema:
  - ok: boolean
- Example:
  - Request: `reload\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:408-410](file://system/daemons/primed.c#L408-L410)

#### net-check
- Purpose: Check network connectivity
- Request format: `net-check`
- Response schema:
  - ok: boolean
  - online: boolean
- Example:
  - Request: `net-check\n`
  - Response: `{"ok":true,"online":true}`

**Section sources**
- [primed.c:411-414](file://system/daemons/primed.c#L411-L414)

#### net-get
- Purpose: Fetch a URL through Prime Firewall
- Request format: `net-get <url>`
- Parameters:
  - url: HTTP(S) URL
- Response schema:
  - ok: boolean
  - offline: boolean (when applicable)
  - error: string (when applicable)
  - url: string (on success)
  - bytes: number (on success)
  - title: string (on success)
  - body: string (on success, truncated and escaped)
- Notes:
  - On failure, records history entry with error reason
  - HTML titles are extracted and sanitized
- Example:
  - Request: `net-get https://example.com\n`
  - Response: `{"ok":true,"url":"https://example.com","bytes":1234,"title":"Example","body":"..."}`

**Section sources**
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [primed.c:415-416](file://system/daemons/primed.c#L415-L416)

#### web fetch
- Purpose: Fetch a page and save it in Web history
- Request format: `web fetch <url>`
- Parameters:
  - url: HTTP(S) URL
- Response schema: Same as net-get
- Example:
  - Request: `web fetch https://example.com\n`
  - Response: `{"ok":true,"url":"https://example.com","bytes":1234,"title":"Example","body":"..."}`

**Section sources**
- [primed.c:417-428](file://system/daemons/primed.c#L417-L428)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)

#### web history
- Purpose: Retrieve recent Web history
- Request format: `web history`
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - history: array (on success)
- Example:
  - Request: `web history\n`
  - Response: `{"ok":true,"history":[...]}`

**Section sources**
- [primed.c:421-425](file://system/daemons/primed.c#L421-L425)

#### contacts list
- Purpose: List or search contacts
- Request format: `contacts list [query]`
- Parameters:
  - query: optional search term
- Response schema:
  - ok: boolean
  - contacts: array (on success)
- Example:
  - Request: `contacts list Alice\n`
  - Response: `{"ok":true,"contacts":[...]}`

**Section sources**
- [primed.c:429-433](file://system/daemons/primed.c#L429-L433)

#### contacts add
- Purpose: Add a contact
- Request format: `contacts add <Name>|<Phone>`
- Parameters:
  - Name: string
  - Phone: string
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `contacts add Alice|+1234567890\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:434-441](file://system/daemons/primed.c#L434-L441)

#### contacts remove
- Purpose: Remove a contact by name
- Request format: `contacts remove <Name>`
- Parameters:
  - Name: string
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `contacts remove Alice\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:442-446](file://system/daemons/primed.c#L442-L446)

#### contacts count
- Purpose: Count contacts
- Request format: `contacts count`
- Response schema:
  - ok: boolean
  - count: number
- Example:
  - Request: `contacts count\n`
  - Response: `{"ok":true,"count":12}`

**Section sources**
- [primed.c:447-450](file://system/daemons/primed.c#L447-L450)

#### messages threads
- Purpose: List message threads
- Request format: `messages threads`
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - threads: array (on success)
- Example:
  - Request: `messages threads\n`
  - Response: `{"ok":true,"threads":[...]}`

**Section sources**
- [primed.c:454-460](file://system/daemons/primed.c#L454-L460)

#### messages read
- Purpose: Read a specific thread
- Request format: `messages read <thread>`
- Parameters:
  - thread: identifier or name
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - messages: array (on success)
- Example:
  - Request: `messages read Alice\n`
  - Response: `{"ok":true,"messages":[...]}`

**Section sources**
- [primed.c:461-466](file://system/daemons/primed.c#L461-L466)

#### messages send
- Purpose: Send a message to a thread
- Request format: `messages send <thread>|<text>`
- Parameters:
  - thread: identifier or name
  - text: message body
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `messages send Alice|Hello there\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:467-473](file://system/daemons/primed.c#L467-L473)

#### mail list
- Purpose: List inbox or search emails
- Request format: `mail list [query]`
- Parameters:
  - query: optional search term
- Response schema:
  - ok: boolean
  - mail: array (on success)
- Example:
  - Request: `mail list invoice\n`
  - Response: `{"ok":true,"mail":[...]}`

**Section sources**
- [primed.c:477-481](file://system/daemons/primed.c#L477-L481)

#### mail send
- Purpose: Send an email
- Request format: `mail send <to>|<subject>|<body>`
- Parameters:
  - to: recipient address
  - subject: email subject
  - body: email body
- Response schema:
  - ok: boolean
  - id: string (on success)
  - error: string (on failure)
- Example:
  - Request: `mail send alice@example.com|Hi|Hello there\n`
  - Response: `{"ok":true,"id":"msg-123"}`

**Section sources**
- [primed.c:482-491](file://system/daemons/primed.c#L482-L491)

#### mail read
- Purpose: Mark an email as read
- Request format: `mail read <id>`
- Parameters:
  - id: email identifier
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `mail read msg-123\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:492-497](file://system/daemons/primed.c#L492-L497)

#### mail unread
- Purpose: Get unread email count
- Request format: `mail unread`
- Response schema:
  - ok: boolean
  - unread: number
- Example:
  - Request: `mail unread\n`
  - Response: `{"ok":true,"unread":5}`

**Section sources**
- [primed.c:498-501](file://system/daemons/primed.c#L498-L501)

#### weather set
- Purpose: Set weather cache value
- Request format: `weather set <json_value>`
- Parameters:
  - json_value: JSON object string
- Response schema:
  - ok: boolean
  - error: string (on failure)
- Example:
  - Request: `weather set {"temp":22,"unit":"C"}\n`
  - Response: `{"ok":true}`

**Section sources**
- [primed.c:505-511](file://system/daemons/primed.c#L505-L511)

#### weather get
- Purpose: Retrieve cached weather data
- Request format: `weather get`
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - weather: object (on success)
- Example:
  - Request: `weather get\n`
  - Response: `{"ok":true,"weather":{"temp":22,"unit":"C"}}`

**Section sources**
- [primed.c:512-516](file://system/daemons/primed.c#L512-L516)

#### voices list
- Purpose: List available voices
- Request format: `voices list`
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - voices: array (on success)
- Example:
  - Request: `voices list\n`
  - Response: `{"ok":true,"voices":[...]}`

**Section sources**
- [primed.c:520-526](file://system/daemons/primed.c#L520-L526)

#### voices find
- Purpose: Find a voice by language and optional gender
- Request format: `voices find <lang> [gender]`
- Parameters:
  - lang: language code (e.g., en, tw)
  - gender: optional gender filter
- Response schema:
  - ok: boolean
  - error: string (on failure)
  - voice.id: string
  - voice.name: string
  - voice.lang: string
  - voice.gender: string
  - voice.engine: string
  - voice.model: string
  - voice.bytes: number
- Example:
  - Request: `voices find en male\n`
  - Response: `{"ok":true,"voice":{"id":"v1","name":"Ryan","lang":"en","gender":"male","engine":"piper","model":"en_US-ryan-high.onnx","bytes":123456}}`

**Section sources**
- [primed.c:527-544](file://system/daemons/primed.c#L527-L544)

### Error Handling Conventions
- Unknown commands return:
  - ok: false
  - error: string
  - command: string (escaped)
- Missing parameters return:
  - ok: false
  - error: descriptive message
- External tool failures (e.g., prime-firewall) return:
  - ok: false
  - error: descriptive message
- Network failures return:
  - ok: false
  - offline: boolean
  - error: descriptive message

**Section sources**
- [primed.c:545-555](file://system/daemons/primed.c#L545-L555)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:297-305](file://system/daemons/primed.c#L297-L305)

## Dependency Analysis
The command dispatcher depends on several subsystems:
- Network helpers for connectivity checks and HTTP fetching
- Filesystem helpers for contacts, messages, mail, web history, and weather cache
- Configuration loader for platform and firewall settings
- System info provider for load averages, memory, CPU, and uptime
- Voice runtime for listing and finding TTS voices

```mermaid
graph TB
D["primed dispatcher"] --> N["Net helpers"]
D --> F["FS helpers"]
D --> C["Config loader"]
D --> S["Sysinfo"]
D --> V["Voices"]
D --> FW["Firewall process"]
```

**Diagram sources**
- [primed.c:1-16](file://system/daemons/primed.c#L1-L16)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [primed.c:429-544](file://system/daemons/primed.c#L429-L544)

**Section sources**
- [primed.c:1-16](file://system/daemons/primed.c#L1-L16)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [primed.c:429-544](file://system/daemons/primed.c#L429-L544)

## Performance Considerations
- Line-based protocol minimizes overhead and simplifies client implementations
- Fixed-size buffers protect against oversized requests and responses
- JSON escaping is bounded and safe; large bodies are truncated before inclusion in responses
- Event queue is circular and limited in size to prevent unbounded growth
- Status file updates are throttled to every few seconds to reduce disk I/O

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Empty request: Ensure the request line ends with a newline and contains a valid command
- Unknown command: Verify spelling and supported commands
- Missing parameters: Include required fields; for multi-field values, use pipe delimiters
- Firewall mode change failed: Confirm the external prime-firewall binary exists and is executable
- Network fetch failed: Check device connectivity and firewall rules; inspect offline flag and error message
- Contacts/messages/mail operations failed: Validate field order and non-empty values

**Section sources**
- [primed.c:383-390](file://system/daemons/primed.c#L383-L390)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:429-544](file://system/daemons/primed.c#L429-L544)
- [primed.c:545-555](file://system/daemons/primed.c#L545-L555)

## Conclusion
The primed daemon provides a compact, robust IPC protocol over UNIX sockets with clear request/response semantics. Commands cover system diagnostics, firewall management, web access through the platform firewall, and integration points for contacts, messages, mail, weather, and voices. The implementation emphasizes safety with bounded buffers, JSON escaping, and explicit error reporting. Clients should construct single-line requests, handle JSON responses, and follow the documented parameter formats for reliable operation.

[No sources needed since this section summarizes without analyzing specific files]