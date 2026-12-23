# Multi-Language Support

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [voices.json](file://system/share/prime/voices/voices.json)
- [en-male voice.conf](file://system/share/prime/voices/en-male/voice.conf)
- [tw-asante voice.conf](file://system/share/prime/voices/tw-asante/voice.conf)
- [tw-asante README.md](file://system/share/prime/voices/tw-asante/README.md)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
- [primed.c](file://system/daemons/primed.c)
- [prime.conf](file://system/etc/prime/prime.conf)
- [PrimeAOSApp.qml](file://ui/qml/apps/PrimeAOSApp.qml)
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
10. [Appendices](#appendices)

## Introduction
This document explains how multi-language support is implemented for the AI and voice systems, focusing on language detection, voice selection by locale, and integration of espeak-ng data for phonetic processing. It details the structure of language-specific voice configurations, token sets, and the mapping between language codes and available voices. It also provides a step-by-step process to add new language support, including espeak-ng data integration, voice package creation, and system configuration updates. Finally, it covers language preference handling, fallback mechanisms, and testing procedures for new language implementations.

## Project Structure
The multi-language voice system is composed of:
- Voice manifests and per-voice configuration files under /usr/share/prime/voices
- Runtime binaries and shared libraries under /usr/lib/prime/voice-runtime
- System configuration that binds default languages and runtime paths
- C library functions for discovering and selecting voices
- Daemon logic that exposes voice discovery via IPC
- UI components that display and toggle language preferences

```mermaid
graph TB
subgraph "Voice Data"
VJ["voices.json"]
VC_EN["en-male/voice.conf"]
VC_TW["tw-asante/voice.conf"]
TTS_H["tts.h"]
TTS_C["tts.c"]
end
subgraph "Runtimes"
RT_JSON["runtime.json"]
PIPER["piper (x86_64/aarch64)"]
SHERPA["sherpa-onnx (x86_64/aarch64)"]
end
subgraph "System Config"
CONF["prime.conf"]
end
subgraph "Daemon"
PRIMED["primed.c"]
end
subgraph "UI"
QML["PrimeAOSApp.qml"]
end
VJ --> PRIMED
VC_EN --> PRIMED
VC_TW --> PRIMED
TTS_H --> TTS_C
TTS_C --> PRIMED
RT_JSON --> PRIMED
CONF --> PRIMED
PRIMED --> QML
PIPER --> PRIMED
SHERPA --> PRIMED
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

## Core Components
- Voice manifest and metadata:
  - voices.json enumerates installed offline voices with engine, model, tokens, vocoder, runtime paths, and checksums.
- Per-voice configuration:
  - voice.conf defines ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.
- C API for voice discovery:
  - tts.h declares prime_voice struct and functions to find/list voices.
  - tts.c implements parsing of voice.conf, scanning directories, and JSON listing.
- Runtime registry:
  - runtime.json lists supported runtimes (Piper, sherpa-onnx), versions, binaries, wrappers, and architectures.
- System configuration:
  - prime.conf sets PRIME_VOICE_DEFAULT_LANG and runtime/bin paths.
- Daemon integration:
  - primed.c exposes commands to list voices or find a voice by language/gender using the C API.
- UI integration:
  - PrimeAOSApp.qml displays offline voice status and runtime paths.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

## Architecture Overview
The system discovers and selects voices based on language codes and optional gender, then delegates synthesis to the appropriate runtime (Piper or sherpa-onnx). espeak-ng data is bundled per voice where needed for phonemization.

```mermaid
sequenceDiagram
participant UI as "UI (PrimeAOSApp.qml)"
participant Daemon as "primed.c"
participant TTS as "tts.c"
participant FS as "Filesystem (/usr/share/prime/voices)"
participant RT as "Runtime Registry (runtime.json)"
participant Engine as "Piper / sherpa-onnx"
UI->>Daemon : Request voice list/find(lang, gender)
Daemon->>TTS : prime_voice_find(dir, lang, gender)
TTS->>FS : Read voice.conf per directory
TTS-->>Daemon : Struct with id/name/lang/gender/engine/model/bytes
Daemon-->>UI : JSON response with selected voice
UI->>RT : Resolve runtime bin/wrapper from runtime.json
UI->>Engine : Invoke wrapper with model + tokens/vocoder
Engine-->>UI : Audio output
```

**Diagram sources**
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

## Detailed Component Analysis

### Language Detection and Preference Handling
- Default language is configured centrally:
  - PRIME_VOICE_DEFAULT_LANG="en" in prime.conf.
- The daemon validates input language codes and returns errors when missing or unsupported.
- UI toggles between English and Asante Twi, updating the active language context.

Key behaviors:
- If no language is provided, an error is returned indicating the need for a language code.
- If no installed voice matches the requested language/gender, an error is returned.

**Section sources**
- [prime.conf:17-24](file://system/etc/prime/prime.conf#L17-L24)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

### Voice Selection Based on Locale Settings
- The C API scans /usr/share/prime/voices, parses each voice’s voice.conf, and filters by LANG and optional GENDER.
- Only “ready” voices (model file present and size > threshold) are considered.
- The daemon wraps this logic into an IPC command that returns a JSON object describing the selected voice.

```mermaid
flowchart TD
Start(["Start"]) --> ParseConf["Parse voice.conf fields<br/>ID, NAME, LANG, GENDER, ENGINE, MODEL"]
ParseConf --> CheckModel{"Model file exists and ready?"}
CheckModel --> |No| Skip["Skip voice"]
CheckModel --> |Yes| MatchLang{"LANG matches request?"}
MatchLang --> |No| Next["Next voice"]
MatchLang --> |Yes| MatchGender{"GENDER matches (optional)?"}
MatchGender --> |No| Next
MatchGender --> |Yes| Select["Select voice"]
Select --> End(["Return voice info"])
Next --> End
Skip --> End
```

**Diagram sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

**Section sources**
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

### Integration of espeak-ng Language Data for Phonetic Processing
- For sherpa-onnx-based voices (e.g., Asante Twi), espeak-ng data is included within the voice package:
  - Tokens and espeak-ng data files are downloaded and placed under the voice directory.
  - The README documents compatibility with embedded espeak-ng data and sherpa-onnx version requirements.
- Piper-based voices use espeak-ng internally via the runtime; the runtime includes espeak-ng libraries and data.

Key points:
- Token set path is specified in voice.conf (TOKENS=tokens.txt).
- espeak-ng data is shipped alongside the model and vocoder for phonemization.

**Section sources**
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tw-asante README.md:1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)
- [fetch-voices.sh:47-57](file://scripts/fetch-voices.sh#L47-L57)
- [fetch-voice-runtimes.sh:49-69](file://scripts/fetch-voice-runtimes.sh#L49-L69)

### Structure of Language-Specific Voice Configurations
Each voice directory contains:
- voice.conf: Declares identity, language, gender, engine, model, vocoder, tokens, sample rate, offline flag, source, license.
- Model files: .onnx acoustic models and optional vocoder files.
- Token sets: tokens.txt for phoneme vocabulary.
- Optional espeak-ng data: phonemizer resources required by the engine.

Examples:
- English (Male): Piper engine, en_US-ryan-high.onnx, config JSON, espeak voice mapping inside the Piper config.
- Asante Twi: sherpa-onnx engine, twi_ep045_steps2.onnx, vocoder, tokens.txt, and espeak-ng-data.

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Mapping Between Language Codes and Available Voices
- Language codes used:
  - "en" maps to the English (Male) voice.
  - "tw" maps to the Asante Twi voice.
- The mapping is derived from voice.conf entries and surfaced via the JSON listing and daemon responses.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Process of Adding New Language Support
Steps to add a new language:
1. Prepare voice assets:
   - Acoustic model (.onnx), optional vocoder, tokens.txt, and espeak-ng data if required.
   - Create a voice.conf with ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.
2. Add to manifest:
   - Update voices.json with new entry including bytes, sha256, runtime paths, wrapper, and runtime_version.
3. Integrate download scripts:
   - Extend fetch-voices.sh to download new assets and verify checksums.
4. Ensure runtime availability:
   - Confirm runtime binaries exist for x86_64 and aarch64; update runtime.json if adding a new engine.
5. Configure system defaults:
   - Optionally set PRIME_VOICE_DEFAULT_LANG and ensure PRIME_VOICE_* variables point to correct binaries and dirs.
6. Validate:
   - Run tests to confirm file sizes, checksums, and presence of tokens and espeak-ng data.

```mermaid
flowchart TD
A["Prepare assets<br/>model, vocoder, tokens, espeak-ng data"] --> B["Create voice.conf"]
B --> C["Update voices.json"]
C --> D["Extend fetch-voices.sh"]
D --> E["Ensure runtimes (x86_64/aarch64)"]
E --> F["Update runtime.json if needed"]
F --> G["Set PRIME_VOICE_* in prime.conf"]
G --> H["Run tests and verify"]
```

**Diagram sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:17-24](file://system/etc/prime/prime.conf#L17-L24)

**Section sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:17-24](file://system/etc/prime/prime.conf#L17-L24)

### Language Preference Handling and Fallback Mechanisms
- Default language is set in prime.conf.
- The daemon requires a language parameter; if missing, it returns an error.
- If no voice matches the requested language/gender, the daemon returns an error indicating no installed voice.
- UI can toggle between known languages; fallback behavior should be implemented at the application layer to choose a default when the preferred language is unavailable.

**Section sources**
- [prime.conf:17-24](file://system/etc/prime/prime.conf#L17-L24)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

### Testing Procedures for New Language Implementations
- Verify asset integrity:
  - Check file sizes and SHA256 checksums for models and vocoders.
- Validate configuration:
  - Ensure voice.conf contains correct LANG, ENGINE, MODEL, TOKENS, and other fields.
- Confirm runtime availability:
  - Ensure runtime binaries exist for both architectures and wrappers are set.
- Run verification script:
  - Use the existing test assertions to validate presence and correctness of voice assets and configs.

**Section sources**
- [fetch-voices.sh:29-57](file://scripts/fetch-voices.sh#L29-L57)
- [fetch-voice-runtimes.sh:32-47](file://scripts/fetch-voice-runtimes.sh#L32-L47)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

## Dependency Analysis
The following diagram shows dependencies among core components involved in multi-language voice support.

```mermaid
graph LR
TTS_H["tts.h"] --> TTS_C["tts.c"]
TTS_C --> PRIMED["primed.c"]
PRIMED --> VOICES_JSON["voices.json"]
PRIMED --> RUNTIME_JSON["runtime.json"]
PRIMED --> CONF["prime.conf"]
QML["PrimeAOSApp.qml"] --> PRIMED
FETCH_V["fetch-voices.sh"] --> VOICES_JSON
FETCH_RT["fetch-voice-runtimes.sh"] --> RUNTIME_JSON
```

**Diagram sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)

## Performance Considerations
- Offline operation: All voices and runtimes are pre-installed; synthesis runs locally without network calls.
- Model readiness: Only voices with valid model files above a size threshold are considered ready, avoiding slow or broken assets.
- Runtime selection: Choose the appropriate runtime (Piper vs sherpa-onnx) based on engine and hardware architecture.
- Phonemization overhead: espeak-ng data is bundled to minimize latency; ensure correct data versioning to avoid mismatches.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing language parameter:
  - The daemon returns an error if no language is provided. Ensure callers pass a valid language code.
- No installed voice for language:
  - The daemon returns an error if no matching voice is found. Verify voice.conf LANG field and presence of model files.
- Runtime not found:
  - Confirm runtime binaries exist for the target architecture and wrappers are correctly set in runtime.json and prime.conf.
- Asset integrity failures:
  - Use checksum verification in fetch scripts to detect corrupted downloads. Re-run fetch scripts to restore assets.

**Section sources**
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [fetch-voices.sh:29-57](file://scripts/fetch-voices.sh#L29-L57)
- [fetch-voice-runtimes.sh:32-47](file://scripts/fetch-voice-runtimes.sh#L32-L47)
- [prime.conf:17-24](file://system/etc/prime/prime.conf#L17-L24)

## Conclusion
Multi-language support in this system is built around explicit language codes, per-voice configuration, and robust runtime management. The C API and daemon provide reliable discovery and selection of voices, while scripts and manifests streamline asset acquisition and validation. By following the outlined steps, new languages can be integrated with espeak-ng data, proper token sets, and correct runtime bindings, ensuring consistent offline synthesis across devices.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Appendix A: Key File Roles
- tts.h: Declares voice struct and discovery functions.
- tts.c: Implements voice discovery, config parsing, and JSON listing.
- voices.json: Manifest of offline voices with metadata and runtime references.
- voice.conf: Per-voice configuration defining language, engine, model, tokens, etc.
- runtime.json: Registry of supported runtimes and binaries.
- prime.conf: System-level defaults and runtime/bin paths.
- primed.c: Daemon exposing voice discovery via IPC.
- PrimeAOSApp.qml: UI displaying voice status and runtime paths.
- fetch-voices.sh: Downloads voice assets and verifies checksums.
- fetch-voice-runtimes.sh: Downloads and installs runtimes for multiple architectures.

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:1210-1235](file://ui/qml/apps/PrimeAOSApp.qml#L1210-L1235)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)