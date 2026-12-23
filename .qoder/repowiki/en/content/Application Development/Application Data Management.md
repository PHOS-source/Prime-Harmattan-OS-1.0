# Application Data Management

<cite>
**Referenced Files in This Document**
- [apps.h](file://system/include/prime/apps.h)
- [apps.c](file://system/lib/apps.c)
- [README.md](file://system/README.md)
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
This document explains the application data management system used by Prime OS built-in apps. It focuses on libprime-apps, which stores and retrieves Web history, Mail, Contacts, Messaging, and Weather data using small text files under a root directory. The library exposes a C API for creating, reading, updating, and deleting records, as well as generating JSON responses for UI consumption. Data is persisted offline in tab-separated values (TSV) or simple JSON cache files.

## Project Structure
The app data layer consists of:
- A public header defining the API and default root path
- An implementation that manages per-app directories and TSV/JSON files
- System documentation describing the file layout and command-line usage

```mermaid
graph TB
subgraph "libprime-apps"
H["apps.h<br/>Public API"]
C["apps.c<br/>Implementation"]
end
subgraph "Filesystem under PRIME_APPS_ROOT"
R["/var/lib/prime/apps"]
RC["contacts/contacts.tsv"]
RM["mail/mail.tsv"]
RT["messages/<thread>.log"]
RW["web/history.tsv"]
WR["weather/cache.json"]
end
H --> C
C --> R
R --> RC
R --> RM
R --> RT
R --> RW
R --> WR
```

**Diagram sources**
- [apps.h:11-12](file://system/include/prime/apps.h#L11-L12)
- [apps.c:30-36](file://system/lib/apps.c#L30-L36)
- [apps.c:168-169](file://system/lib/apps.c#L168-L169)
- [apps.c:528-529](file://system/lib/apps.c#L528-L529)
- [apps.c:383-384](file://system/lib/apps.c#L383-L384)
- [apps.c:802-803](file://system/lib/apps.c#L802-L803)
- [apps.c:752-753](file://system/lib/apps.c#L752-L753)

**Section sources**
- [apps.h:1-55](file://system/include/prime/apps.h#L1-L55)
- [apps.c:1-36](file://system/lib/apps.c#L1-L36)
- [README.md:71-74](file://system/README.md#L71-L74)

## Core Components
libprime-apps provides APIs grouped by feature:
- Contacts: add, remove, count, list/search as JSON
- Messaging: send messages to threads, list threads, list messages in a thread as JSON
- Mail: send mail with generated id, mark read/unread, count unread, list/search as JSON
- Weather: set and get a single-line JSON cache
- Web: append history entries and list recent history as JSON

All operations operate under an app-specific directory rooted at PRIME_APPS_ROOT unless overridden by the caller.

Key responsibilities:
- Directory creation and path resolution
- Field sanitization for TSV fields
- Line-based persistence with append or rewrite patterns
- JSON generation with escaping and size checks
- Simple validation rules per domain

**Section sources**
- [apps.h:14-53](file://system/include/prime/apps.h#L14-L53)
- [apps.c:38-140](file://system/lib/apps.c#L38-L140)

## Architecture Overview
The architecture is a thin, file-backed persistence layer:
- Callers invoke functions from apps.h
- apps.c resolves paths under PRIME_APPS_ROOT
- Data is stored as TSV lines or a single JSON cache file
- JSON output functions build strings safely with bounds checking

```mermaid
sequenceDiagram
participant App as "Caller"
participant API as "apps.h"
participant Impl as "apps.c"
participant FS as "Filesystem"
App->>API : prime_contacts_add(root, name, phone)
API-->>Impl : function call
Impl->>FS : mkdir_path(app_dir)
Impl->>FS : open contacts.tsv
Impl->>FS : read existing lines
Impl->>FS : write new line(s)
FS-->>Impl : success/failure
Impl-->>App : 0 or -1
```

**Diagram sources**
- [apps.h:16-21](file://system/include/prime/apps.h#L16-L21)
- [apps.c:14-36](file://system/lib/apps.c#L14-L36)
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)

## Detailed Component Analysis

### Filesystem Layout and Persistence Patterns
- Root directory: PRIME_APPS_ROOT defaults to /var/lib/prime/apps
- Per-app directories are created lazily when needed
- File names:
  - Contacts: contacts/contacts.tsv
  - Mail: mail/mail.tsv
  - Messaging: messages/<thread>.log
  - Weather: weather/cache.json
  - Web: web/history.tsv

Persistence patterns:
- Append-only writes for messaging and web history
- Read-modify-write for contacts and mail updates
- Single-file JSON cache for weather

```mermaid
flowchart TD
Start(["Operation Entry"]) --> Resolve["Resolve app_dir(root, name)"]
Resolve --> Create{"Directory exists?"}
Create --> |No| Mkdir["mkdir_path() recursively"]
Create --> |Yes| Open["Open target file"]
Mkdir --> Open
Open --> Mode{"Append or Rewrite?"}
Mode --> |Append| Append["append_line()"]
Mode --> |Rewrite| ReadModWrite["Read all lines<br/>Filter/Transform<br/>Write back"]
Append --> Done(["Return status"])
ReadModWrite --> Done
```

**Diagram sources**
- [apps.c:14-28](file://system/lib/apps.c#L14-L28)
- [apps.c:129-140](file://system/lib/apps.c#L129-L140)
- [apps.c:168-169](file://system/lib/apps.c#L168-L169)
- [apps.c:528-529](file://system/lib/apps.c#L528-L529)
- [apps.c:383-384](file://system/lib/apps.c#L383-L384)
- [apps.c:802-803](file://system/lib/apps.c#L802-L803)
- [apps.c:752-753](file://system/lib/apps.c#L752-L753)

**Section sources**
- [apps.h:11-12](file://system/include/prime/apps.h#L11-L12)
- [apps.c:30-36](file://system/lib/apps.c#L30-L36)
- [apps.c:129-140](file://system/lib/apps.c#L129-L140)
- [README.md:71-74](file://system/README.md#L71-L74)

### Contacts
Schema (TSV):
- Fields: name, phone
- One record per line
- Name is the unique key for add/update semantics

Validation and behavior:
- Empty name or phone returns error
- Tabs and newlines in fields are normalized to spaces
- Add removes any prior record with the same name before appending
- Remove deletes the first matching name
- Count counts valid lines containing a tab
- JSON supports optional case-insensitive query filter over name and phone

CRUD examples (conceptual):
- Create: add contact with name and phone
- Read: list contacts with optional search query
- Update: add again with same name to replace old entry
- Delete: remove by name

```mermaid
flowchart TD
A["prime_contacts_add(name, phone)"] --> V["Validate inputs"]
V --> Clean["Sanitize fields"]
Clean --> Dir["Ensure contacts dir"]
Dir --> Read["Read contacts.tsv"]
Read --> Filter["Drop existing row with same name"]
Filter --> Write["Write filtered rows + new row"]
Write --> Ret["Return 0 or -1"]
```

**Diagram sources**
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)

**Section sources**
- [apps.h:16-21](file://system/include/prime/apps.h#L16-L21)
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)
- [apps.c:207-281](file://system/lib/apps.c#L207-L281)
- [apps.c:283-354](file://system/lib/apps.c#L283-L354)

### Messaging
Schema (TSV per thread):
- File: messages/<thread>.log
- Fields per line: mine (0/1), time (HH:MM), text
- Thread id must be alphanumeric plus hyphens and underscores, max length 48

Validation and behavior:
- Thread id validation rejects invalid characters or too long ids
- Text is sanitized; tabs/newlines become spaces
- Messages are appended with current local time
- Threads listing scans .log files, counts lines, and captures last message text
- Message listing parses each line into JSON with me, time, text

Batch processing:
- Threads listing reads multiple files and aggregates results up to a limit

Concurrency:
- Append-only pattern reduces contention but does not use explicit locking

```mermaid
flowchart TD
S["prime_messages_send(thread, mine, text)"] --> TV["Validate thread id and text"]
TV --> Dir["Ensure messages dir"]
Dir --> Time["Generate HH:MM timestamp"]
Time --> Clean["Sanitize text"]
Clean --> Append["Append 'mine\\ttime\\ttext'"]
Append --> Ret["Return 0 or -1"]
```

**Diagram sources**
- [apps.c:358-389](file://system/lib/apps.c#L358-L389)

**Section sources**
- [apps.h:25-30](file://system/include/prime/apps.h#L25-L30)
- [apps.c:358-389](file://system/lib/apps.c#L358-L389)
- [apps.c:391-460](file://system/lib/apps.c#L391-L460)
- [apps.c:462-515](file://system/lib/apps.c#L462-L515)

### Mail
Schema (TSV):
- File: mail/mail.tsv
- Fields per line: id, to, subject, time, read (0/1), body
- Id format: m<timestamp>-<count>, where count is number of existing lines + 1

Validation and behavior:
- Recipient is required; subject/body can be empty
- Body may contain tabs; split logic preserves remainder in last field
- Mark read toggles the read flag by rewriting the file
- Unread count scans lines and counts non-read entries
- JSON includes unread count and optional case-insensitive search across recipient, subject, and body

CRUD examples (conceptual):
- Create: send mail with to, subject, body; returns id
- Read: list mail with optional query
- Update: mark read/unread by id
- Delete: not provided via API

```mermaid
flowchart TD
M["prime_mail_send(to, subject, body)"] --> V["Validate recipient"]
V --> Id["Compute next id"]
Id --> Dir["Ensure mail dir"]
Dir --> Clean["Sanitize fields"]
Clean --> Append["Append 'id\\tto\\tsubject\\ttime\\tread\\tbody'"]
Append --> Ret["Return 0 or -1"]
```

**Diagram sources**
- [apps.c:519-568](file://system/lib/apps.c#L519-L568)

**Section sources**
- [apps.h:34-40](file://system/include/prime/apps.h#L34-L40)
- [apps.c:519-568](file://system/lib/apps.c#L519-L568)
- [apps.c:570-622](file://system/lib/apps.c#L570-L622)
- [apps.c:624-709](file://system/lib/apps.c#L624-L709)
- [apps.c:711-733](file://system/lib/apps.c#L711-L733)

### Weather
Storage:
- File: weather/cache.json
- Content: a single-line JSON object without embedded newlines or tabs

Behavior:
- Set normalizes whitespace and writes a single line
- Get reads the file and strips trailing newline/carriage return

Use cases:
- Offline cache for weather data fetched once online

**Section sources**
- [apps.h:42-47](file://system/include/prime/apps.h#L42-L47)
- [apps.c:737-784](file://system/lib/apps.c#L737-L784)

### Web History
Schema (TSV):
- File: web/history.tsv
- Fields per line: url, title, time (HH:MM), ok (0/1)

Validation and behavior:
- URL is required
- Title may be empty
- History is appended with current time and success flag
- JSON lists up to a fixed number of recent entries

**Section sources**
- [apps.h:49-53](file://system/include/prime/apps.h#L49-L53)
- [apps.c:788-808](file://system/lib/apps.c#L788-L808)
- [apps.c:810-865](file://system/lib/apps.c#L810-L865)

## Dependency Analysis
Internal dependencies:
- apps.c depends on apps.h for API definitions and constants
- apps.c uses POSIX file I/O, string utilities, and time functions
- Path resolution and directory creation are centralized helpers

External integration points:
- The primed daemon calls some web history JSON functions to serve UI requests
- Command-line tools expose the same functionality through a socket protocol

```mermaid
graph LR
A["apps.h"] --> B["apps.c"]
B --> C["POSIX stdio/sys/stat/time"]
D["primed.c"] --> B
```

**Diagram sources**
- [apps.h:1-55](file://system/include/prime/apps.h#L1-L55)
- [apps.c:1-13](file://system/lib/apps.c#L1-L13)
- [README.md:48-69](file://system/README.md#L48-L69)

**Section sources**
- [apps.h:1-55](file://system/include/prime/apps.h#L1-L55)
- [apps.c:1-13](file://system/lib/apps.c#L1-L13)
- [README.md:48-69](file://system/README.md#L48-L69)

## Performance Considerations
- Small datasets: TSV line-by-line processing is efficient and simple
- Large datasets:
  - Contacts and mail update paths read entire files into memory buffers before rewriting; consider limits for very large files
  - Messaging and web history append only; scanning for threads or history JSON has linear cost
- Output buffering:
  - JSON builders check buffer capacity and stop early to avoid overflow
- Time formatting:
  - Local time is formatted per operation; caching timestamps is not implemented

Optimization opportunities:
- Use temporary files and atomic rename for safe rewrites
- Introduce indexes or secondary files for faster lookups by id or name
- Limit scan ranges for threads and history listings
- Batch writes with buffered I/O for high-throughput scenarios

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and recovery steps:
- Corrupted TSV lines:
  - Functions skip malformed lines during JSON generation
  - For contacts and mail, rewrites preserve valid lines; ensure backups before manual edits
- Missing directories:
  - Directories are created lazily; verify permissions on PRIME_APPS_ROOT
- Permission errors:
  - Ensure the process user can write to /var/lib/prime/apps and subdirectories
- Validation failures:
  - Empty or invalid inputs return -1 and set errno; inspect callers for proper error handling
- Concurrency:
  - No explicit locking; concurrent writers may interleave lines; serialize writes at the application level if needed

Debugging techniques:
- Inspect raw files under /var/lib/prime/apps/<app>/
- Validate JSON outputs from *_json functions
- Check return codes and errno for detailed failure reasons
- Use system logs or stderr output from calling services

Security considerations:
- Data is stored in plain text; sensitive content should be protected at the filesystem level
- OS encryption via LUKS2 protects the root volume; ensure it is enabled
- Services run with restricted capabilities and sandboxing; do not grant extra privileges to app processes

**Section sources**
- [apps.c:129-140](file://system/lib/apps.c#L129-L140)
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)
- [apps.c:570-622](file://system/lib/apps.c#L570-L622)
- [apps.c:624-709](file://system/lib/apps.c#L624-L709)
- [README.md:139-151](file://system/README.md#L139-L151)

## Conclusion
libprime-apps offers a straightforward, file-backed API for storing and retrieving app data in TSV or simple JSON formats. It emphasizes simplicity, offline availability, and predictable behavior for small to moderate datasets. For larger datasets or higher concurrency, consider adding indexes, transactional writes, and explicit locking. Security relies on OS-level encryption and service sandboxing; application-level encryption is not implemented.

[No sources needed since this section summarizes without analyzing specific files]