# Text-to-Speech Integration (libprime-tts)

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [primed.c](file://system/daemons/primed.c)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [en_US-ryan-high.onnx.json](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json)
- [tw-asante voice.conf](file://system/share/prime/voices/tw-asante/voice.conf)
- [tw-asante tokens.txt](file://system/share/prime/voices/tw-asante/tokens.txt)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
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
This document describes the libprime-tts text-to-speech integration for Prime OS. It explains how voices are discovered and registered, how to select a voice by language and gender, and how synthesis is performed using offline engines such as Piper and sherpa-onnx. It also documents the voice package structure, supported languages, customization options, runtime discovery, and performance considerations for real-time speech synthesis on-device.

## Project Structure
The TTS subsystem consists of:
- A C API header and implementation that discovers and lists installed voices and finds a matching voice by language and optional gender.
- Voice packages under /usr/share/prime/voices/<id>, each containing a voice.conf descriptor and model assets.
- Runtime metadata describing available synthesis engines (Piper and sherpa-onnx), their binaries, and wrappers.
- Scripts that fetch and install the runtimes for x86_64 and aarch64 architectures.

```mermaid
graph TB
subgraph "Voice Registry"
VDIR["/usr/share/prime/voices"]
VC["voice.conf per voice"]
VM["Model files (.onnx, .txt, espeak-ng-data)"]
end
subgraph "libprime-tts"
API["tts.h<br/>API surface"]
IMPL["tts.c<br/>Discovery & listing"]
end
subgraph "Runtime Metadata"
RTJSON["runtime.json<br/>Engine registry"]
RUNTIMES["x86_64/*<br/>aarch64/*<br/>binaries + libs"]
end
subgraph "Daemon"
PRIMED["primed.c<br/>Uses tts API"]
end
VDIR --> VC
VC --> VM
API --> IMPL
IMPL --> VDIR
RTJSON --> RUNTIMES
PRIMED --> API
```

**Diagram sources**
- [tts.h:10-30](file://system/include/prime/tts.h#L10-L30)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [primed.c:520-540](file://system/daemons/primed.c#L520-L540)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Core Components
- Voice descriptor struct and constants define the shape of a voice entry and the default voice directory.
- Discovery functions scan the voice directory, parse voice.conf, validate model presence, and return either a single match or a JSON list.
- The daemon integrates with this API to expose voice listing and selection to higher layers.

Key responsibilities:
- Discover voices from disk without network access.
- Parse per-voice configuration fields.
- Validate model readiness based on file existence and size.
- Provide a compact JSON representation for UI or services.

**Section sources**
- [tts.h:10-30](file://system/include/prime/tts.h#L10-L30)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

## Architecture Overview
The system separates concerns between voice discovery (libprime-tts), runtime engine registration (runtime.json), and orchestration (primed). Voices are packaged offline; synthesis is delegated to an engine binary selected by the voice’s ENGINE field.

```mermaid
sequenceDiagram
participant Caller as "Caller"
participant Daemon as "primed.c"
participant TTS as "tts.c"
participant FS as "Filesystem"
participant Engine as "piper/sherpa-onnx"
Caller->>Daemon : Request voice list
Daemon->>TTS : prime_voice_list_json(dir, out, cap)
TTS->>FS : Open /usr/share/prime/voices
FS-->>TTS : Directory entries
TTS->>FS : Read voice.conf per entry
FS-->>TTS : Config lines
TTS->>FS : Stat model file
FS-->>TTS : Size and type
TTS-->>Daemon : JSON array of voices
Daemon-->>Caller : {ok : true, dir, voices[], count}
Caller->>Daemon : Select voice by lang/gender
Daemon->>TTS : prime_voice_find(dir, lang, gender, out)
TTS->>FS : Scan and match ready voice
FS-->>TTS : Matching voice info
TTS-->>Daemon : Struct prime_voice
Daemon-->>Caller : Selected voice details
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [primed.c:520-540](file://system/daemons/primed.c#L520-L540)

## Detailed Component Analysis

### Voice Registry API
The public API exposes two primary functions:
- Finding a voice by language and optional gender.
- Listing all voices as JSON.

Behavior highlights:
- Default voice directory is defined by a constant.
- Each voice directory contains a voice.conf with key=value pairs.
- Model readiness is inferred from the presence and size of the model file referenced by MODEL.
- JSON output includes id, name, lang, gender, engine, model, bytes, and ready flags.

```mermaid
flowchart TD
Start(["Function Entry"]) --> CheckParams["Validate parameters"]
CheckParams --> OpenDir["Open voice directory"]
OpenDir --> Iterate{"More entries?"}
Iterate --> |Yes| ParseConf["Parse voice.conf"]
ParseConf --> MatchLang{"lang matches?"}
MatchLang --> |No| Iterate
MatchLang --> |Yes| CheckGender{"gender matches or not specified?"}
CheckGender --> |No| Iterate
CheckGender --> |Yes| CheckReady{"model exists and size > 1KB?"}
CheckReady --> |No| Iterate
CheckReady --> |Yes| StoreOut["Store matched voice"]
StoreOut --> ReturnFound["Return success"]
Iterate --> |No| ReturnNotFound["Return error"]
```

**Diagram sources**
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)

**Section sources**
- [tts.h:10-30](file://system/include/prime/tts.h#L10-L30)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)

### Voice Package Structure
A voice package lives under /usr/share/prime/voices/<id>. The minimal required artifact is voice.conf. Additional assets include:
- Model files referenced by MODEL (for example .onnx models).
- Optional vocoder and token files for sherpa-onnx.
- Optional phonemizer data (espeak-ng-data) for Piper.

Example English voice metadata:
- Audio sample rate and quality settings.
- Phoneme mappings and symbol counts.
- Language code and dataset attribution.

Asante Twi voice configuration:
- Engine set to sherpa-onnx.
- Acoustic model and vocoder filenames.
- Token mapping file and sample rate.
- Offline flag and source/license metadata.

Tokens file:
- Maps symbols to integer IDs used by the model.

**Section sources**
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tw-asante tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)

### Runtime Engine Registration
The runtime registry enumerates available synthesis engines and their binaries for multiple architectures. For each engine:
- id, name, version, and engine identifier.
- Paths to platform-specific binaries.
- Wrapper script path used by the system.
- Source URL and usage notes.

This enables the system to choose the correct binary for the current architecture and to invoke the appropriate wrapper when synthesizing audio.

**Section sources**
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Integration With Piper and sherpa-onnx
- Piper is used by the English male voice. Its runtime includes the piper binary, phonemize helper, and espeak-ng data.
- sherpa-onnx is used by the Asante Twi voice. Its runtime includes the sherpa-onnx-offline-tts binary and shared libraries.

Installation scripts download and verify both runtimes for x86_64 and aarch64, then place them under the runtime directory. They also fix library symlinks and permissions.

**Section sources**
- [fetch-voice-runtimes.sh:1-100](file://scripts/fetch-voice-runtimes.sh#L1-L100)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Voice Selection and Playback Flow
While libprime-tts focuses on discovery and selection, playback is orchestrated by higher layers. The typical flow is:
1. List available voices via the JSON API.
2. Select a voice by language and optional gender.
3. Use the ENGINE field to determine which runtime to invoke.
4. Invoke the corresponding wrapper/binary with the voice’s model and assets.
5. Receive synthesized audio output from the engine.

```mermaid
sequenceDiagram
participant App as "Application"
participant TTS as "tts.c"
participant Primed as "primed.c"
participant Runtime as "runtime.json"
participant Engine as "piper/sherpa-onnx"
App->>Primed : Get voice list
Primed->>TTS : prime_voice_list_json(...)
TTS-->>Primed : JSON voices
Primed-->>App : Voices
App->>Primed : Synthesize(text, lang, gender)
Primed->>TTS : prime_voice_find(lang, gender)
TTS-->>Primed : Selected voice
Primed->>Runtime : Resolve engine and binary
Runtime-->>Primed : Binary paths and wrapper
Primed->>Engine : Run synthesis with model/assets
Engine-->>Primed : Audio stream
Primed-->>App : Audio output
```

[No sources needed since this diagram shows conceptual workflow, not actual code structure]

## Dependency Analysis
- tts.c depends on POSIX filesystem APIs to enumerate directories, read config files, and stat model files.
- primed.c calls into tts.c to obtain voice listings and selections.
- runtime.json provides engine metadata consumed by the system to resolve binaries and wrappers.
- Voice packages depend on model files and optional auxiliary assets (tokens, espeak-ng-data).

```mermaid
graph LR
TTS_C["tts.c"] --> FS["POSIX FS APIs"]
PRIMED_C["primed.c"] --> TTS_C
RUNTIME_JSON["runtime.json"] --> BINARIES["Engine Binaries"]
VOICE_CONF["voice.conf"] --> MODELS["Model Assets"]
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:520-540](file://system/daemons/primed.c#L520-L540)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:520-540](file://system/daemons/primed.c#L520-L540)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Performance Considerations
- Real-time synthesis:
  - Prefer faster models when latency matters. For Asante Twi, the 2 ODE-step model offers ~11× realtime on CPU at reduced quality versus the 4 ODE-step model (~4× realtime).
  - Ensure the correct runtime binary is installed for the target architecture to avoid fallbacks or errors.
- Memory management:
  - Large ONNX models can consume significant memory. Keep only necessary voices loaded and reuse engine instances where possible.
  - Avoid repeatedly scanning large voice directories; cache results if calling frequently.
- I/O efficiency:
  - The JSON listing function builds output incrementally and escapes strings safely. Ensure sufficient buffer capacity to avoid truncation.
- Phonemization and vocoding:
  - For Piper, ensure espeak-ng data is present and consistent with the model’s expectations.
  - For sherpa-onnx, use the provided tokens.txt and espeak-ng-data bundle to maintain compatibility.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No voice found:
  - Verify the voice directory exists and contains valid voice.conf entries.
  - Ensure the model file referenced by MODEL exists and is larger than 1 KB so it is considered ready.
- Wrong language or gender:
  - Confirm LANG and GENDER values in voice.conf match your query.
  - If gender is unspecified, any voice matching LANG will be returned.
- JSON output truncated:
  - Ensure the caller passes a sufficiently large buffer for the JSON output.
- Runtime not found:
  - Install runtimes using the provided script for the target architecture.
  - Verify runtime.json points to the correct directory and binaries exist.
- Phonemizer mismatch:
  - For Piper, do not substitute espeak-ng data; use the bundled version.
  - For sherpa-onnx, ensure tokens.txt matches the model’s expected vocabulary.

Operational checks:
- Call the list function to confirm voices are discoverable.
- Call the find function with known LANG and optional GENDER to validate selection logic.
- Inspect runtime.json to confirm engine resolution and wrapper paths.

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voice-runtimes.sh:1-100](file://scripts/fetch-voice-runtimes.sh#L1-L100)

## Conclusion
libprime-tts provides a focused, offline-first voice registry and selection API. It scans /usr/share/prime/voices, parses voice descriptors, validates model readiness, and returns structured information for consumers. Combined with runtime.json and the installation scripts, the system supports both Piper and sherpa-onnx engines, enabling high-quality, on-device speech synthesis for languages such as English and Asante Twi. For production use, prioritize fast models for latency-sensitive scenarios, manage memory carefully around large models, and ensure runtimes and voice assets are correctly installed and compatible.