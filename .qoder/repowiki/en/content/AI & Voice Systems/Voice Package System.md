# Voice Package System

<cite>
**Referenced Files in This Document**
- [voices.json](file://system/share/prime/voices/voices.json)
- [voice.conf (en-male)](file://system/share/prime/voices/en-male/voice.conf)
- [en_US-ryan-high.onnx.json](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json)
- [voice.conf (tw-asante)](file://system/share/prime/voices/tw-asante/voice.conf)
- [tokens.txt](file://system/share/prime/voices/tw-asante/tokens.txt)
- [README.md (tw-asante)](file://system/share/prime/voices/tw-asante/README.md)
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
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
10. [Appendices](#appendices)

## Introduction
This document explains the voice package system used by Prime OS for offline text-to-speech. It covers the JSON-based registry, per-voice configuration files, token management, runtime integration with Piper and sherpa-onnx, discovery and loading mechanisms, metadata handling, versioning, directory conventions, and guidelines for adding new voices and languages. The goal is to make the system understandable for both developers and maintainers.

## Project Structure
The voice system is organized around a central registry and per-voice directories:
- Registry: system/share/prime/voices/voices.json lists available voices and their metadata.
- Per-voice directories: system/share/prime/voices/<id>/ contain voice.conf and model assets.
- Runtime registry: system/usr/lib/prime/voice-runtime/runtime.json describes supported runtimes and wrappers.
- Discovery and listing API: C library functions in system/lib/tts.c expose discovery and JSON listing.
- Fetch scripts: scripts/fetch-voices.sh and scripts/fetch-voice-runtimes.sh download and verify assets.

```mermaid
graph TB
subgraph "Voice Packages"
REG["voices.json"]
EN_DIR["en-male/"]
TW_DIR["tw-asante/"]
end
subgraph "Runtimes"
RT_REG["runtime.json"]
PIPER_BIN["piper binary + espeak-ng-data"]
SHERPA_BIN["sherpa-onnx-offline-tts + libs"]
end
subgraph "Discovery API"
TTS_LIB["tts.c / tts.h"]
end
subgraph "Fetch Scripts"
FV["fetch-voices.sh"]
FR["fetch-voice-runtimes.sh"]
end
REG --> EN_DIR
REG --> TW_DIR
RT_REG --> PIPER_BIN
RT_REG --> SHERPA_BIN
TTS_LIB --> REG
TTS_LIB --> RT_REG
FV --> REG
FR --> RT_REG
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

## Core Components
- Voice registry (JSON): Declares installed/offline voices, engines, models, checksums, and runtime bindings.
- Per-voice configuration (voice.conf): Human-readable key-value file describing each voice’s engine, model, language, gender, sample rate, and source/license.
- Engine-specific metadata:
  - Piper: onnx.json contains audio settings, inference parameters, phoneme mappings, language info, and dataset details.
  - sherpa-onnx: tokens.txt defines symbol-to-ID mapping; README documents model variants and compatibility.
- Runtime registry (JSON): Lists supported runtimes (Piper, sherpa-onnx), versions, binaries per architecture, and wrapper executables.
- Discovery and listing API: C functions scan voice directories, parse voice.conf, validate model presence, and produce JSON listings.
- Fetch scripts: Download and verify voice assets and runtimes with SHA256 checks.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [README.md (tw-asante):1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

## Architecture Overview
The system uses a layered approach:
- Registry layer: voices.json and runtime.json provide declarative metadata.
- Asset layer: per-voice directories hold models, vocoders, tokens, and engine configs.
- Discovery layer: tts.c scans directories and validates assets, exposing list/find APIs.
- Execution layer: wrapper executables invoke the appropriate runtime binary with the selected voice’s assets.

```mermaid
sequenceDiagram
participant App as "Caller"
participant TTS as "tts.c"
participant Reg as "voices.json"
participant RT as "runtime.json"
participant Wrapper as "prime-voice-*"
participant Engine as "Piper / sherpa-onnx"
App->>TTS : prime_voice_list_json(dir)
TTS->>Reg : read registry
TTS-->>App : JSON list of voices
App->>TTS : prime_voice_find(dir, lang, gender)
TTS->>TTS : parse voice.conf, check model exists
TTS-->>App : prime_voice struct
App->>Wrapper : invoke wrapper with voice id
Wrapper->>RT : resolve runtime bin path
Wrapper->>Engine : run with model/assets
Engine-->>App : synthesized audio
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Detailed Component Analysis

### Voice Registry Format (voices.json)
- Top-level fields: ok, offline, dir, voices[].
- Each voice entry includes:
  - id, name, lang, gender
  - engine (piper or sherpa-onnx)
  - model and optional vocoder paths
  - bytes and sha256 for integrity
  - source URL and license
  - runtime and runtime_aarch64 binary paths
  - wrapper executable path
  - runtime_version
  - used_by description

This registry acts as the authoritative manifest for available offline voices and their runtime bindings.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Per-Voice Configuration (voice.conf)
- Key-value pairs: ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER (optional), TOKENS (optional), SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.
- Comments are supported; lines starting with # are ignored.
- The discovery code parses these fields to populate the prime_voice structure and determine readiness based on model file existence and size.

For Piper:
- Additional engine metadata resides in en_US-ryan-high.onnx.json (audio settings, inference params, phoneme maps, language info).

For sherpa-onnx:
- tokens.txt provides symbol-to-ID mapping required by the acoustic model.
- README documents model variants and compatibility constraints.

**Section sources**
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [README.md (tw-asante):1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

### Token Management (sherpa-onnx)
- tokens.txt enumerates symbols and integer IDs used by the acoustic model.
- The discovery process does not parse tokens.txt but ensures its presence via voice.conf and runtime expectations.
- Compatibility notes indicate the need for matching espeak-ng data and sherpa-onnx versions.

**Section sources**
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [README.md (tw-asante):1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

### Runtime Integration (Piper and sherpa-onnx)
- runtime.json declares supported runtimes, versions, per-architecture binaries, and wrapper executables.
- Each voice entry in voices.json references the corresponding runtime binaries and wrapper.
- The wrapper executables (e.g., prime-voice-piper, prime-voice-sherpa) bridge application calls to the correct runtime binary using the resolved paths.

```mermaid
classDiagram
class VoiceRegistry {
+ok : bool
+offline : bool
+dir : string
+voices : Voice[]
}
class Voice {
+id : string
+name : string
+lang : string
+gender : string
+engine : string
+model : string
+vocoder : string?
+bytes : int64
+sha256 : string
+source : string
+runtime : string
+runtime_aarch64 : string
+wrapper : string
+runtime_version : string
+used_by : string
}
class RuntimeRegistry {
+ok : bool
+offline : bool
+dir : string
+architectures : string[]
+runtimes : Runtime[]
}
class Runtime {
+id : string
+name : string
+version : string
+engine : string
+bin : string
+bin_aarch64 : string
+wrapper : string
+source : string
+used_by : string
}
VoiceRegistry --> Voice : "contains"
RuntimeRegistry --> Runtime : "contains"
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Discovery and Loading Mechanisms
- prime_voice_find(dir, lang, gender, out):
  - Scans PRIME_VOICE_DIR (default /usr/share/prime/voices).
  - Parses voice.conf for each candidate directory.
  - Filters by language and optional gender.
  - Validates model file presence and minimum size to set ready flag.
  - Returns first match or error.
- prime_voice_list_json(dir, out, cap):
  - Produces a JSON array of discovered voices with id, name, lang, gender, engine, model, bytes, ready.
  - Escapes strings safely and appends count.

```mermaid
flowchart TD
Start([Entry]) --> Scan["Open voice directory"]
Scan --> ForEach{"For each entry"}
ForEach --> |Skip dotfiles| Next["Next entry"]
ForEach --> |Parse| ParseConf["Parse voice.conf"]
ParseConf --> ValidateModel{"Model file exists<br/>and size > threshold?"}
ValidateModel --> |No| Next
ValidateModel --> |Yes| MatchLang{"lang matches?"}
MatchLang --> |No| Next
MatchLang --> |Yes| GenderCheck{"gender specified and matches?"}
GenderCheck --> |No| Next
GenderCheck --> |Yes| SetReady["Set ready=true"]
SetReady --> ReturnOut["Return prime_voice"]
Next --> ForEach
ReturnOut --> End([Exit])
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)

**Section sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)

### Version Management and Integrity
- voices.json stores runtime_version per voice and sha256 for model/vocoder integrity.
- fetch-voices.sh verifies downloaded assets against expected SHA256 values.
- fetch-voice-runtimes.sh downloads prebuilt runtimes and verifies SHA256 before installation.
- runtime.json records runtime versions and source URLs for traceability.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Directory Structure Conventions
- Base directory: /usr/share/prime/voices (as defined in tts.h and used by discovery).
- Per-voice directory: <id>/ containing:
  - voice.conf (required)
  - Model file(s) referenced by MODEL (and VOCODER if applicable)
  - tokens.txt for sherpa-onnx voices
  - Optional README.md documenting model variants and compatibility
- Runtimes base: /usr/lib/prime/voice-runtime/<arch>/<engine>/...
  - piper: binary plus espeak-ng-data
  - sherpa-onnx: binary plus shared libraries

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Integration with the TTS System
- Applications call into tts.c to discover and select voices.
- Selected voice metadata points to a wrapper executable that invokes the appropriate runtime binary with the voice’s assets.
- The runtime binaries perform synthesis offline using the provided models and vocoders.

```mermaid
sequenceDiagram
participant App as "Application"
participant TTS as "tts.c"
participant FS as "Filesystem"
participant WR as "Wrapper Executable"
participant RUN as "Runtime Binary"
App->>TTS : prime_voice_find(lang, gender)
TTS->>FS : open /usr/share/prime/voices
TTS->>FS : read voice.conf and model files
TTS-->>App : prime_voice struct
App->>WR : invoke wrapper with voice id
WR->>RUN : execute with model/vocoder/tokens
RUN-->>App : audio output
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Dependency Analysis
- voices.json depends on per-voice directories and runtime binaries.
- runtime.json depends on per-architecture runtime packages.
- tts.c depends on filesystem layout and voice.conf parsing.
- fetch scripts depend on external URLs and SHA256 verification.

```mermaid
graph LR
VJ["voices.json"] --> VC["voice.conf"]
VJ --> MOD["Model/Vocoder/Tokens"]
VJ --> RTREF["runtime paths"]
RJ["runtime.json"] --> BINX["x86_64 binaries"]
RJ --> BINA["aarch64 binaries"]
TTS["tts.c"] --> VJ
TTS --> RJ
FV["fetch-voices.sh"] --> VJ
FR["fetch-voice-runtimes.sh"] --> RJ
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

## Performance Considerations
- Offline operation: All synthesis occurs locally; no network is required after installation.
- Model selection: sherpa-onnx README documents faster vs higher-quality model variants; choose based on latency vs fidelity needs.
- Sample rate consistency: voice.conf specifies sample_rate; ensure runtime and model agree to avoid resampling overhead.
- Readiness check: Discovery sets ready only when model file exists and exceeds a minimal size threshold, preventing wasted initialization attempts.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Missing model files:
  - Ensure MODEL (and VOCODER if present) exist under the voice directory.
  - Verify voice.conf keys match actual filenames.
- Language/gender mismatch:
  - Confirm LANG and GENDER in voice.conf align with search criteria.
- Runtime resolution:
  - Check runtime.json entries for correct bin/bin_aarch64 paths and wrapper paths.
  - Ensure wrapper executables are present and executable.
- Integrity failures:
  - Re-run fetch scripts to re-download and verify SHA256 checksums.
- Compatibility issues:
  - For sherpa-onnx, ensure tokens.txt and espeak-ng-data match the bundle’s documented requirements and runtime version.

**Section sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [README.md (tw-asante):1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

## Conclusion
The voice package system provides a robust, offline-first TTS framework with clear separation between registry metadata, per-voice assets, and runtime execution. The JSON registries and voice.conf files standardize discovery and loading, while fetch scripts ensure reproducible builds with integrity checks. Following the conventions and guidelines below will help maintain compatibility across updates and simplify adding new voices and languages.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Guidelines for Creating Custom Voice Packages
- Create a new directory under /usr/share/prime/voices/<id>.
- Add voice.conf with required keys: ID, NAME, LANG, GENDER, ENGINE, MODEL, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE. Include VOCODER and TOKENS if applicable.
- Place model files (and vocoder/tokens) in the same directory.
- Update voices.json with the new voice entry, including engine, model paths, bytes, sha256, runtime paths, wrapper, runtime_version, and used_by.
- Ensure runtime binaries and wrappers are installed and referenced correctly in runtime.json and voices.json.
- Run fetch-voices.sh to download and verify assets; update SHA256 values as needed.

**Section sources**
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)

### Adding New Languages
- Choose an appropriate engine (piper or sherpa-onnx) based on model availability and quality/performance needs.
- For sherpa-onnx, prepare tokens.txt aligned with the acoustic model’s symbol set and ensure espeak-ng-data compatibility.
- Update voice.conf and voices.json accordingly; include accurate metadata and checksums.
- Verify discovery works via prime_voice_find and prime_voice_list_json.

**Section sources**
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [README.md (tw-asante):1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

### Maintaining Compatibility Across Updates
- Keep runtime_version in sync with runtime.json and fetched binaries.
- Update SHA256 checksums whenever model or runtime files change.
- Preserve backward-compatible keys in voice.conf; avoid renaming existing keys.
- Test discovery and synthesis on both x86_64 and aarch64 architectures.

**Section sources**
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)