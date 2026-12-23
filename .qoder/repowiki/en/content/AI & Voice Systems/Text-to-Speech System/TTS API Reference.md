# TTS API Reference

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [primed.c](file://system/daemons/primed.c)
- [voice.conf (en-male)](file://system/share/prime/voices/en-male/voice.conf)
- [voice.conf (tw-asante)](file://system/share/prime/voices/tw-asante/voice.conf)
- [voices.json](file://system/share/prime/voices/voices.json)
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
This document provides detailed API reference documentation for the text-to-speech (TTS) voice discovery and selection interfaces exposed by Prime OS. It focuses on:
- Voice selection via prime_voice_find() with language and gender filtering
- Enumerating available voices via prime_voice_list_json() with JSON output formatting
- The prime_voice_t struct fields and their semantics
- Function signatures, parameter validation, error handling patterns, and return codes
- Practical usage examples for voice discovery, selection algorithms, and JSON parsing
- Memory management considerations, buffer size requirements, and thread safety aspects

The TTS subsystem is designed to work fully offline using local voice packages under /usr/share/prime/voices.

## Project Structure
The TTS API is implemented as a small C library with a public header and daemon integration:
- Public API header: system/include/prime/tts.h
- Library implementation: system/lib/tts.c
- Daemon integration: system/daemons/primed.c
- Sample voice configuration files: system/share/prime/voices/*/voice.conf
- Manifest of installed voices: system/share/prime/voices/voices.json

```mermaid
graph TB
A["Client App"] --> B["primed daemon"]
B --> C["libprime-tts<br/>tts.c"]
C --> D["Filesystem<br/>/usr/share/prime/voices/<id>/voice.conf"]
C --> E["Model files<br/>*.onnx etc."]
B --> F["JSON reply to client"]
```

**Diagram sources**
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

**Section sources**
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)

## Core Components
- Struct prime_voice: describes a discovered voice including id, name, lang, gender, engine, model, dir, model_bytes, and ready status.
- Function prime_voice_find(): scans the voice directory, parses voice.conf, filters by language and optional gender, and returns the first matching ready voice.
- Function prime_voice_list_json(): enumerates all voices and writes a JSON array into a caller-provided buffer.

Key behaviors:
- Default voice directory is PRIME_VOICE_DIR ("/usr/share/prime/voices") when dir is NULL.
- Language filter is mandatory; gender filter is optional.
- Only voices whose model file exists and is considered "ready" are returned or listed.

**Section sources**
- [tts.h:12-30](file://system/include/prime/tts.h#L12-L30)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

## Architecture Overview
The TTS API integrates with the primed daemon which exposes commands over a UNIX socket. Clients send commands like "voices list" or "voices find <lang> [gender]". The daemon calls the TTS functions and formats JSON replies.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed daemon"
participant TTS as "libprime-tts"
participant FS as "Filesystem"
Client->>Primed : "voices find en male"
Primed->>TTS : prime_voice_find(dir, "en", "male", &v)
TTS->>FS : opendir("/usr/share/prime/voices")
TTS->>FS : read voice.conf per entry
TTS-->>Primed : 0 (found) or -1 (not found)
Primed-->>Client : {"ok" : true,"voice" : {...}} or error
Client->>Primed : "voices list"
Primed->>TTS : prime_voice_list_json(dir, out, cap)
TTS->>FS : enumerate directories and parse voice.conf
TTS-->>Primed : JSON string in out
Primed-->>Client : {"ok" : true,"dir" : "...","voices" : [...]}
```

**Diagram sources**
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

## Detailed Component Analysis

### Struct prime_voice
Fields and semantics:
- id[48]: Unique identifier for the voice package directory.
- name[64]: Human-readable display name. Defaults to id if not set.
- lang[16]: Language code (e.g., "en", "tw"). Defaults to "en" if not set.
- gender[16]: Gender descriptor (e.g., "male", "none"). Defaults to "none" if not set.
- engine[24]: Engine name (e.g., "piper", "sherpa-onnx"). Defaults to "unknown" if not set.
- model[256]: Model filename relative to the voice directory.
- dir[256]: Full path to the voice directory.
- model_bytes: Size in bytes of the model file when present.
- ready: Non-zero when the model file exists and is larger than 1024 bytes.

Parsing behavior:
- Fields are parsed from voice.conf key=value pairs.
- Missing keys fall back to defaults.
- If MODEL is present, the presence and size of the model file determine model_bytes and ready.

```mermaid
classDiagram
class prime_voice {
+char id[48]
+char name[64]
+char lang[16]
+char gender[16]
+char engine[24]
+char model[256]
+char dir[256]
+unsigned long long model_bytes
+int ready
}
```

**Diagram sources**
- [tts.h:12-22](file://system/include/prime/tts.h#L12-L22)

**Section sources**
- [tts.h:12-22](file://system/include/prime/tts.h#L12-L22)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)

### Function prime_voice_find()
Signature:
- int prime_voice_find(const char *dir, const char *lang, const char *gender, struct prime_voice *out);

Parameters:
- dir: Optional base directory. If NULL, uses PRIME_VOICE_DIR.
- lang: Required language code (e.g., "en", "tw"). Must not be NULL.
- gender: Optional gender filter. May be NULL or empty to ignore gender.
- out: Pointer to a prime_voice struct to populate on success.

Validation and error handling:
- Returns -1 and sets errno = EINVAL if lang == NULL or out == NULL.
- Returns -1 and sets errno = ENOENT if no matching ready voice is found.
- On success, returns 0 and populates out.

Algorithm:
- Opens the voice directory and iterates entries.
- For each entry, parses voice.conf and checks:
  - lang matches exactly
  - gender matches if provided and non-empty
  - ready flag is true
- Returns the first match; stops early if gender was specified.

Return codes:
- 0: Found and populated out
- -1: Error or no match (check errno)

Usage example paths:
- Daemon usage: [primed.c:527-541](file://system/daemons/primed.c#L527-L541)

```mermaid
flowchart TD
Start([Entry]) --> CheckParams["Validate lang != NULL and out != NULL"]
CheckParams --> |Invalid| SetEINVAL["errno = EINVAL<br/>return -1"]
CheckParams --> OpenDir["Open voice directory"]
OpenDir --> Iterate["For each directory entry"]
Iterate --> ParseConf["Parse voice.conf into prime_voice"]
ParseConf --> MatchLang{"lang matches?"}
MatchLang --> |No| NextEntry["Next entry"]
MatchLang --> |Yes| MatchGender{"gender matches or ignored?"}
MatchGender --> |No| NextEntry
MatchGender --> |Yes| ReadyCheck{"ready == true?"}
ReadyCheck --> |No| NextEntry
ReadyCheck --> |Yes| ReturnFound["Copy to out<br/>return 0"]
NextEntry --> Iterate
Iterate --> Done{"End of entries"}
Done --> |No| Iterate
Done --> |Yes| SetENOENT["errno = ENOENT<br/>return -1"]
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [primed.c:527-541](file://system/daemons/primed.c#L527-L541)

### Function prime_voice_list_json()
Signature:
- int prime_voice_list_json(const char *dir, char *out, size_t cap);

Parameters:
- dir: Optional base directory. If NULL, uses PRIME_VOICE_DIR.
- out: Caller-provided buffer to receive the JSON string.
- cap: Size of the out buffer in bytes.

Validation and error handling:
- Returns -1 and sets errno = EINVAL if out == NULL or cap == 0.
- Writes a JSON object containing ok, dir, voices array, and count.
- Safely escapes special characters in strings and avoids buffer overflows by checking remaining capacity.

Output format:
- Top-level object includes:
  - ok: boolean
  - dir: string (base directory used)
  - voices: array of objects with id, name, lang, gender, engine, model, bytes, ready
  - count: number of voices enumerated

Buffer sizing guidance:
- Ensure cap is large enough to hold the entire JSON payload.
- The function checks snprintf return values and remaining capacity to avoid truncation.

Usage example paths:
- Daemon usage: [primed.c:522-526](file://system/daemons/primed.c#L522-L526)

```mermaid
flowchart TD
Start([Entry]) --> Validate["Validate out != NULL and cap > 0"]
Validate --> |Invalid| SetEINVAL["errno = EINVAL<br/>return -1"]
Validate --> InitOut["Initialize out with header"]
InitOut --> OpenDir["Open voice directory"]
OpenDir --> Iterate["For each directory entry"]
Iterate --> ParseConf["Parse voice.conf into prime_voice"]
ParseConf --> Append["Append escaped JSON object"]
Append --> Capacity{"Enough capacity?"}
Capacity --> |No| Break["Break loop"]
Capacity --> |Yes| NextEntry["Next entry"]
NextEntry --> Iterate
Iterate --> CloseDir["Close directory"]
CloseDir --> Finalize["Append closing bracket and count"]
Finalize --> ReturnOK["return 0"]
```

**Diagram sources**
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

**Section sources**
- [tts.c:122-150](file://system/lib/tts.c#L122-L150)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)
- [primed.c:522-526](file://system/daemons/primed.c#L522-L526)

### Voice Configuration Format
Each voice directory contains a voice.conf file with key=value pairs. The parser recognizes:
- NAME: Display name
- LANG: Language code
- GENDER: Gender descriptor
- ENGINE: Engine name
- MODEL: Model filename

Additional keys may exist but are not parsed by the core API (e.g., CONFIG, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE).

Examples:
- English male voice: [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- Asante Twi voice: [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

**Section sources**
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tts.c:46-80](file://system/lib/tts.c#L46-L80)

### Usage Examples

Voice discovery and selection algorithm:
- Enumerate voices using prime_voice_list_json() to build a UI or cache.
- Filter locally by lang and gender if needed.
- Select the first ready voice that matches criteria.
- Alternatively, call prime_voice_find() with lang and optional gender to get the best match directly.

JSON parsing guidance:
- Parse the top-level object for ok, dir, voices, and count.
- Iterate the voices array and extract id, name, lang, gender, engine, model, bytes, ready.
- Use ready to ensure the model file is present and sufficiently sized.

Daemon command flow:
- "voices list" -> prime_voice_list_json() -> JSON response
- "voices find <lang> [gender]" -> prime_voice_find() -> JSON response with selected voice

Example paths:
- List voices: [primed.c:522-526](file://system/daemons/primed.c#L522-L526)
- Find voice: [primed.c:527-541](file://system/daemons/primed.c#L527-L541)

**Section sources**
- [primed.c:522-541](file://system/daemons/primed.c#L522-L541)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)

## Dependency Analysis
The TTS library depends on POSIX filesystem APIs and standard I/O. The daemon depends on the TTS library to implement voice commands.

```mermaid
graph LR
Primed["primed.c"] --> TTS["tts.c"]
TTS --> POSIX["POSIX: dirent, stat, stdio, string"]
TTS --> Header["tts.h"]
Primed --> Header
```

**Diagram sources**
- [tts.c:1-11](file://system/lib/tts.c#L1-L11)
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)

**Section sources**
- [tts.c:1-11](file://system/lib/tts.c#L1-L11)
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [primed.c:520-544](file://system/daemons/primed.c#L520-L544)

## Performance Considerations
- prime_voice_find() performs a directory scan and per-entry file reads. Complexity is O(N) where N is the number of voice directories.
- prime_voice_list_json() also performs O(N) enumeration and JSON serialization. Buffer capacity must be sufficient to avoid truncation.
- Avoid repeated scanning in tight loops; cache results if possible.
- The ready check uses stat() and compares file size against a threshold (1024 bytes), which is lightweight.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- EINVAL: Occurs when calling prime_voice_find() with NULL lang or NULL out, or prime_voice_list_json() with NULL out or zero cap. Ensure parameters are valid before calling.
- ENOENT: Returned by prime_voice_find() when no matching ready voice is found. Verify lang/gender filters and that the model file exists and is larger than 1024 bytes.
- Truncated JSON: If prime_voice_list_json() cannot fit the output into the provided buffer, it will stop appending. Increase cap and retry.
- Daemon errors: primed returns JSON error messages for invalid commands or missing voices. Inspect the error field in the response.

Relevant code paths:
- Parameter validation and errno setting: [tts.c:91-94](file://system/lib/tts.c#L91-L94), [tts.c:160-163](file://system/lib/tts.c#L160-L163)
- No-match error: [tts.c:117-119](file://system/lib/tts.c#L117-L119)
- Daemon error responses: [primed.c:531-544](file://system/daemons/primed.c#L531-L544)

**Section sources**
- [tts.c:91-94](file://system/lib/tts.c#L91-L94)
- [tts.c:117-119](file://system/lib/tts.c#L117-L119)
- [tts.c:160-163](file://system/lib/tts.c#L160-L163)
- [primed.c:531-544](file://system/daemons/primed.c#L531-L544)

## Conclusion
The TTS API provides a simple, robust interface for discovering and selecting offline voices based on language and gender. prime_voice_find() offers targeted selection with clear error semantics, while prime_voice_list_json() enables full enumeration with safe JSON serialization. Proper parameter validation, buffer sizing, and readiness checks ensure reliable operation in offline environments. Integration with primed allows clients to use straightforward commands to interact with the TTS subsystem.

[No sources needed since this section summarizes without analyzing specific files]