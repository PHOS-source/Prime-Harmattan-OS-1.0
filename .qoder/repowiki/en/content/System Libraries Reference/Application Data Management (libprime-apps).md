# Application Data Management (libprime-apps)

<cite>
**Referenced Files in This Document**
- [apps.h](file://system/include/prime/apps.h)
- [apps.c](file://system/lib/apps.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
- [system README](file://system/README.md)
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

`libprime-apps` is the small POSIX C library that stores and reads application data for the built-in Prime Harmattan OS apps. It supports Web history, Mail, Contacts, Messaging, and Weather cache data. The library writes plain text files under a root directory, defaulting to `/var/lib/prime/apps`. Most app records use one line per record with tab-separated fields. Weather uses a single-line JSON cache file.

The public API is declared in `apps.h`, implemented in `apps.c`, and exposed through the platform daemon `primed` and the command-line client `prime-ctl`. Apps do not directly manipulate filesystem paths; they call libprime-apps functions or send commands to the daemon.

This document explains:

- TSV storage layout and field rules.
- Create, read, update, and delete operations for each app type.
- Field validation and data integrity behavior.
- Filesystem mapping under `/var/lib/prime/apps`.
- Concurrency model, version migration expectations, and backup guidance.
- How applications register their data schemas through the header and how isolation works.

## Project Structure

The relevant source tree for this subsystem is:

| Role | Path | Purpose |
|---|---|---|
| Public API | `system/include/prime/apps.h` | Declares contacts, messaging, mail, weather, and web history functions. |
| Implementation | `system/lib/apps.c` | Implements TSV parsing, JSON output, directory creation, and file I/O. |
| Daemon interface | `system/daemons/primed.c` | Parses `contacts`, `messages`, `mail`, and `weather` commands and calls libprime-apps. |
| CLI client | `system/daemons/prime-ctl.c` | Builds request strings and prints daemon replies. |
| System documentation | `system/README.md` | Documents installed libraries, socket commands, and filesystem layout. |

```mermaid
graph TB
Client["prime-ctl or App"] --> IPC["primed UNIX socket"]
IPC --> Commands["Command parser in primed.c"]
Commands --> Contacts["Contacts API"]
Commands --> Messages["Messaging API"]
Commands --> Mail["Mail API"]
Commands --> Weather["Weather API"]
Commands --> Web["Web History API"]
Contacts --> FS["/var/lib/prime/apps/contacts/contacts.tsv"]
Messages --> FS2["/var/lib/prime/apps/messages/<thread>.log"]
Mail --> FS3["/var/lib/prime/apps/mail/mail.tsv"]
Weather --> FS4["/var/lib/prime/apps/weather/cache.json"]
Web --> FS5["/var/lib/prime/apps/web/history.tsv"]
```

**Diagram sources**
- [primed.c:430-507](file://system/daemons/primed.c#L430-L507)
- [apps.c:14-36](file://system/lib/apps.c#L14-L36)
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)
- [apps.c:371-389](file://system/lib/apps.c#L371-L389)
- [apps.c:538-568](file://system/lib/apps.c#L538-L568)
- [apps.c:737-759](file://system/lib/apps.c#L737-L759)
- [apps.c:788-808](file://system/lib/apps.c#L788-L808)

**Section sources**
- [apps.h:1-55](file://system/include/prime/apps.h#L1-L55)
- [apps.c:1-36](file://system/lib/apps.c#L1-L36)
- [system README:8-23](file://system/README.md#L8-L23)
- [system README:48-81](file://system/README.md#L48-L81)

## Core Components

### Public API surface

The header defines five functional groups:

| Group | Main operations | Storage file | Notes |
|---|---|---|---|
| Contacts | Add, remove, count, list as JSON | `contacts/contacts.tsv` | Name is used as the unique key for add/update. |
| Messaging | Send message, list threads, list messages | `messages/<thread>.log` | Thread names are validated. |
| Mail | Send, mark read, unread count, list as JSON | `mail/mail.tsv` | ID is generated from time and row count. |
| Weather | Set cache, get cached JSON | `weather/cache.json` | Newlines and tabs are normalized to spaces. |
| Web | Add history entry, list recent history as JSON | `web/history.tsv` | Only up to 16 entries are returned by JSON. |

All functions accept an optional `root` parameter. When `root` is `NULL`, the default root `/var/lib/prime/apps` is used.

**Section sources**
- [apps.h:11-55](file://system/include/prime/apps.h#L11-L55)

### Directory and path helper

Every operation first resolves an app directory under the chosen root. The helper creates missing directories with mode `0755`. This means calling any function can create its app folder even if it does not exist yet.

**Section sources**
- [apps.c:14-36](file://system/lib/apps.c#L14-L36)

### Text cleaning and JSON escaping

Field values are sanitized before being written to TSV files. Tabs, carriage returns, and newlines become spaces. A separate JSON string helper escapes quotes, backslashes, and control characters so output remains valid JSON.

**Section sources**
- [apps.c:38-53](file://system/lib/apps.c#L38-L53)
- [apps.c:55-88](file://system/lib/apps.c#L55-L88)

### Line splitting

TSV lines are split into fields by tab. The last field takes the remainder of the line, which allows message bodies and mail bodies to contain additional tabs safely.

**Section sources**
- [apps.c:90-108](file://system/lib/apps.c#L90-L108)

## Architecture Overview

The system has three layers:

1. **Client layer**: `prime-ctl` or an app builds a command string.
2. **Daemon layer**: `primed` parses the command, validates arguments, and calls libprime-apps.
3. **Storage layer**: `apps.c` opens, reads, rewrites, or appends to TSV or JSON files under `/var/lib/prime/apps`.

```mermaid
sequenceDiagram
participant CLI as "prime-ctl"
participant Daemon as "primed"
participant Lib as "libprime-apps"
participant FS as "Filesystem"
CLI->>Daemon : "contacts add Name|Phone"
Daemon->>Lib : prime_contacts_add(root, name, phone)
Lib->>FS : Read contacts/contacts.tsv
FS-->>Lib : Existing rows
Lib->>FS : Write cleaned rows plus new contact
Lib-->>Daemon : 0 on success
Daemon-->>CLI : {"ok" : true}
```

**Diagram sources**
- [prime-ctl.c:71-93](file://system/daemons/prime-ctl.c#L71-L93)
- [primed.c:430-453](file://system/daemons/primed.c#L430-L453)
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)

## Detailed Component Analysis

### Contacts

#### Data schema

| Field | Position | Meaning | Validation |
|---|---:|---|---|
| Name | First column | Contact name | Not empty after cleaning. Used as unique key. |
| Phone | Second column | Contact phone number | Not empty after cleaning. |

Each line is `name\tphone\n`.

#### Operations

| Operation | Function | Behavior |
|---|---|---|
| Create or update | `prime_contacts_add` | Removes any existing row with the same name, then appends the cleaned name and phone. |
| Delete | `prime_contacts_remove` | Rewrites the file without the matching name. Returns error if no row matches. |
| Count | `prime_contacts_count` | Counts lines containing at least one tab. |
| List | `prime_contacts_json` | Reads all rows, optionally filters by lowercase query, and outputs JSON. |

#### Field validation and integrity

- Empty name or phone returns `EINVAL`.
- Tabs and newlines in inputs become spaces.
- Duplicate names are replaced by the newest value.
- Query filtering is case-insensitive across name and phone.

```mermaid
flowchart TD
Start(["prime_contacts_add"]) --> Validate["Validate name and phone"]
Validate --> Valid{"Valid?"}
Valid --> |No| Error["Return -1 with errno = EINVAL"]
Valid --> |Yes| Read["Read contacts.tsv"]
Read --> Filter["Drop old row with same name"]
Filter --> Write["Write filtered rows plus new row"]
Write --> End(["Return 0"])
```

**Diagram sources**
- [apps.c:144-205](file://system/lib/apps.c#L144-L205)

**Section sources**
- [apps.h:14-21](file://system/include/prime/apps.h#L14-L21)
- [apps.c:144-354](file://system/lib/apps.c#L144-L354)

### Messaging

#### Data schema

Each thread is stored in its own log file named `<thread>.log`. Each message line has three tab-separated fields:

| Field | Position | Meaning | Validation |
|---|---:|---|---|
| Mine | First column | `1` for outgoing, `0` for incoming. | Integer string. |
| Time | Second column | Local time formatted as `HH:MM`. | Generated by the library. |
| Text | Third column | Message body. | Must not be empty. Last field may contain extra tabs. |

Thread identifiers must be alphanumeric except for `-` and `_`, and must be at most 48 characters long.

#### Operations

| Operation | Function | Behavior |
|---|---|---|
| Send | `prime_messages_send` | Validates thread and text, generates time, cleans text, and appends one line. |
| Threads list | `prime_threads_json` | Scans `.log` files, counts lines, and reports last message text. |
| Messages list | `prime_messages_json` | Reads one thread file and returns messages as JSON. |

```mermaid
flowchart TD
Start(["prime_messages_send"]) --> ValidateThread["Validate thread id"]
ValidateThread --> ValidThread{"Valid?"}
ValidThread --> |No| Error["Return -1 with errno = EINVAL"]
ValidThread --> |Yes| ValidateText["Validate text not empty"]
ValidateText --> Clean["Clean text"]
Clean --> Append["Append mine, time, text to thread.log"]
Append --> End(["Return 0 or -1"])
```

**Diagram sources**
- [apps.c:358-389](file://system/lib/apps.c#L358-L389)

**Section sources**
- [apps.h:23-30](file://system/include/prime/apps.h#L23-L30)
- [apps.c:358-515](file://system/lib/apps.c#L358-L515)

### Mail

#### Data schema

Mail records live in `mail/mail.tsv`. Each line has six tab-separated fields:

| Field | Position | Meaning | Validation |
|---|---:|---|---|
| ID | First column | Unique message ID. | Generated as `m<unix-time>-<count>`. |
| From | Second column | Recipient address. | Required and cleaned. |
| Subject | Third column | Email subject. | Defaults to `(no subject)` when empty. |
| Time | Fourth column | Local time as `HH:MM`. | Generated by the library. |
| Read | Fifth column | `0` for unread, `1` for read. | Updated by mark operation. |
| Body | Sixth column | Email body. | Last field; may contain tabs. |

#### Operations

| Operation | Function | Behavior |
|---|---|---|
| Send | `prime_mail_send` | Generates ID, cleans fields, appends row, and optionally returns the ID. |
| Mark read | `prime_mail_mark` | Rewrites the file with updated read flag for the given ID. |
| Unread count | `prime_mail_unread` | Counts rows where the read field is not `1`. |
| List | `prime_mail_json` | Reads all rows, filters by lowercase query, and outputs JSON including unread count. |

```mermaid
flowchart TD
Start(["prime_mail_send"]) --> ValidateTo["Validate recipient"]
ValidateTo --> Valid{"Valid?"}
Valid --> |No| Error["Return -1 with errno = EINVAL"]
Valid --> |Yes| GenerateID["Generate m<time>-<count>"]
GenerateID --> CleanFields["Clean to, subject, body"]
CleanFields --> Append["Append six-field row"]
Append --> ReturnID["Optionally write id_out"]
ReturnID --> End(["Return 0"])
```

**Diagram sources**
- [apps.c:519-568](file://system/lib/apps.c#L519-L568)

**Section sources**
- [apps.h:32-40](file://system/include/prime/apps.h#L32-L40)
- [apps.c:519-733](file://system/lib/apps.c#L519-L733)

### Weather

#### Data schema

Weather data is not TSV. It is stored as a single JSON object in `weather/cache.json`. Newlines, carriage returns, and tabs are converted to spaces before writing. Reading returns the cached content without trailing newline characters.

#### Operations

| Operation | Function | Behavior |
|---|---|---|
| Set cache | `prime_weather_set` | Normalizes whitespace and writes one-line JSON. |
| Get cache | `prime_weather_json` | Reads cached JSON or returns `-1` when absent. |

```mermaid
flowchart TD
Start(["prime_weather_set"]) --> Validate["Validate json pointer"]
Validate --> Valid{"Valid?"}
Valid --> |No| Error["Return -1 with errno = EINVAL"]
Valid --> |Yes| Normalize["Replace newline, CR, tab with space"]
Normalize --> Write["Write cache.json"]
Write --> End(["Return 0"])
```

**Diagram sources**
- [apps.c:737-759](file://system/lib/apps.c#L737-L759)

**Section sources**
- [apps.h:42-47](file://system/include/prime/apps.h#L42-L47)
- [apps.c:737-784](file://system/lib/apps.c#L737-L784)

### Web history

#### Data schema

Web history lives in `web/history.tsv`. Each line has four tab-separated fields:

| Field | Position | Meaning | Validation |
|---|---:|---|---|
| URL | First column | Visited URL. | Required and cleaned. |
| Title | Second column | Page title. | Optional; cleaned. |
| Time | Third column | Local time as `HH:MM`. | Generated by the library. |
| OK | Fourth column | `1` for success, `0` otherwise. | Boolean integer. |

#### Operations

| Operation | Function | Behavior |
|---|---|---|
| Add | `prime_web_history_add` | Validates URL, cleans fields, and appends one row. |
| List | `prime_web_history_json` | Reads rows and returns up to 16 entries as JSON. |

```mermaid
flowchart TD
Start(["prime_web_history_add"]) --> ValidateURL["Validate URL"]
ValidateURL --> Valid{"Valid?"}
Valid --> |No| Error["Return -1 with errno = EINVAL"]
Valid --> |Yes| Clean["Clean URL and title"]
Clean --> Append["Append url, title, time, ok"]
Append --> End(["Return 0 or -1"])
```

**Diagram sources**
- [apps.c:788-808](file://system/lib/apps.c#L788-L808)

**Section sources**
- [apps.h:49-53](file://system/include/prime/apps.h#L49-L53)
- [apps.c:788-865](file://system/lib/apps.c#L788-L865)

## Dependency Analysis

The library depends only on standard POSIX C facilities:

- File I/O with `fopen`, `fgets`, `fputs`, `fwrite`, `fclose`.
- Directory traversal with `opendir` and `readdir`.
- Time formatting with `localtime_r` and `strftime`.
- String handling with `strlen`, `strcmp`, `strchr`, `snprintf`, and `tolower`.
- Process state via `errno`.

There is no database, no external JSON library, and no network access inside `apps.c`. Network access belongs to `libprime-net`; the daemon routes HTTP requests separately from app data operations.

```mermaid
graph LR
Header["apps.h"] --> Impl["apps.c"]
Impl --> Stdio["stdio.h"]
Impl --> Dir["dirent.h"]
Impl --> Time["time.h"]
Impl --> Strings["string.h"]
Impl --> Errno["errno.h"]
Impl --> Stat["sys/stat.h"]
Primed["primed.c"] --> Impl
CTL["prime-ctl.c"] --> Primed
```

**Diagram sources**
- [apps.c:1-13](file://system/lib/apps.c#L1-L13)
- [primed.c:430-507](file://system/daemons/primed.c#L430-L507)
- [prime-ctl.c:37-94](file://system/daemons/prime-ctl.c#L37-L94)

**Section sources**
- [apps.c:1-13](file://system/lib/apps.c#L1-L13)
- [system README:8-23](file://system/README.md#L8-L23)

## Performance Considerations

The implementation favors simplicity over high-throughput concurrency:

- **Contacts, mail, and mark operations rewrite entire files.** They read the whole file into memory, filter or modify rows, then write it back. This is safe for small datasets but scales poorly with large mailboxes or contact lists.
- **Messaging appends to per-thread files.** Append-only logs avoid full-file rewrites for normal message sending.
- **JSON readers scan files linearly.** There is no index, search index, or cursor.
- **Web history JSON limits output to 16 entries.** This bounds response size even if history grows.
- **Message threads are limited to 32 entries in the threads listing.** This bounds directory scanning cost.

For larger datasets, consider:

- Keeping frequently modified files small.
- Using the daemon’s JSON endpoints instead of raw TSV inspection.
- Avoiding frequent full-list queries on very large mail files.
- Implementing application-level pagination if needed.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide

### Common errors

| Symptom | Likely cause | Where handled |
|---|---|---|
| `EINVAL` on contacts add | Empty name or phone after cleaning | `prime_contacts_add` |
| `EINVAL` on messages send | Invalid thread name or empty text | `prime_messages_send` |
| `EINVAL` on mail send | Missing recipient | `prime_mail_send` |
| `EINVAL` on weather set | NULL JSON pointer | `prime_weather_set` |
| `EINVAL` on JSON getters | NULL output buffer or zero capacity | All `*_json` functions |
| Remove returns error | No matching contact or mail ID | `prime_contacts_remove`, `prime_mail_mark` |
| Weather JSON returns `-1` | No cache file exists | `prime_weather_json` |
| Mail mark returns `-1` | File missing or ID not found | `prime_mail_mark` |

### Validation checklist

- Ensure the caller passes a non-empty, non-NULL input where required.
- Ensure JSON output buffers have capacity greater than zero.
- For messaging, ensure thread names contain only letters, digits, `-`, or `_`, and are at most 48 characters.
- For mail, ensure the ID was returned by `prime_mail_send`.
- For contacts, remember that adding a duplicate name replaces the previous row.

### Backup and restore guidance

The library does not implement backup or restore. Because data is plain text, a safe manual workflow is:

1. Stop or pause apps that write to `/var/lib/prime/apps`.
2. Copy the entire `/var/lib/prime/apps` directory tree.
3. Restore by copying the saved tree back into place.
4. Restart apps.

Because some operations rewrite entire files, concurrent writes during backup can produce inconsistent snapshots. Prefer stopping writers or using a filesystem snapshot tool if available.

### Migration between versions

The current code does not include a versioned schema table or automatic migration. If a future version changes TSV columns, callers should:

- Keep a backup before upgrading.
- Test migration scripts against copies of `mail.tsv`, `contacts.tsv`, and `history.tsv`.
- Preserve the expected column order and field count.
- Treat malformed lines as invalid and skip them, similar to how existing parsers handle unexpected splits.

**Section sources**
- [apps.c:157-166](file://system/lib/apps.c#L157-L166)
- [apps.c:379-382](file://system/lib/apps.c#L379-L382)
- [apps.c:550-553](file://system/lib/apps.c#L550-L553)
- [apps.c:745-748](file://system/lib/apps.c#L745-L748)
- [apps.c:293-296](file://system/lib/apps.c#L293-L296)
- [apps.c:399-402](file://system/lib/apps.c#L399-L402)
- [apps.c:635-638](file://system/lib/apps.c#L635-L638)
- [apps.c:769-772](file://system/lib/apps.c#L769-L772)

## Conclusion

`libprime-apps` provides a minimal, offline-friendly data store for five built-in apps. It uses simple TSV files for structured app data and a single-line JSON cache for weather. The API enforces basic field validation, sanitizes dangerous characters, and exposes JSON views for UI consumption.

It is best suited for small, local app data. It does not provide transactional guarantees, locking, indexes, or automatic schema migration. Applications should treat the filesystem as authoritative, back up `/var/lib/prime/apps` carefully, and rely on the documented column layouts when reading or migrating data.

[No sources needed since this section summarizes without analyzing specific files]