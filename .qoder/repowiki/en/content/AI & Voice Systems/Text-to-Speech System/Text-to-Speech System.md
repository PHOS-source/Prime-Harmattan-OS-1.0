# Text-to-Speech System

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [voices.json](file://system/share/prime/voices/voices.json)
- [en-male voice.conf](file://system/share/prime/voices/en-male/voice.conf)
- [tw-asante voice.conf](file://system/share/prime/voices/tw-asante/voice.conf)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
- [prime-voice-piper](file://system/usr/bin/prime-voice-piper)
- [prime-voice-sherpa](file://system/usr/bin/prime-voice-sherpa)
- [tw-asante README.md](file://system/share/prime/voices/tw-asante/README.md)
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
This document describes the offline text-to-speech (TTS) system integrated into Prime Harmattan OS. It supports English via the Piper engine and Asante Twi via sherpa-onnx, with all voices and runtimes installed locally for fully offline operation. The system exposes a small C API to discover and select voices, wrapper scripts to invoke each engine, and installation scripts to fetch and verify voice assets and runtimes.

## Project Structure
The TTS subsystem is organized around:
- Voice metadata and configuration files under /usr/share/prime/voices
- Engine-specific runtimes under /usr/lib/prime/voice-runtime
- Wrapper binaries that call the underlying engines
- A minimal C library for listing and selecting voices
- Scripts to download and install voices and runtimes

```mermaid
graph TB
subgraph "Voice Metadata"
VJ["voices.json"]
VC_EN["en-male/voice.conf"]
VC_TW["tw-asante/voice.conf"]
end
subgraph "Runtimes"
RJ["runtime.json"]
RT_P["piper binary + espeak-ng-data"]
RT_S["sherpa-onnx-offline-tts + libs"]
end
subgraph "Wrappers"
W_P["prime-voice-piper"]
W_S["prime-voice-sherpa"]
end
subgraph "C API"
H["tts.h"]
C["tts.c"]
end
VJ --> W_P
VJ --> W_S
VC_EN --> W_P
VC_TW --> W_S
RJ --> W_P
RJ --> W_S
RT_P --> W_P
RT_S --> W_S
H --> C
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

## Core Components
- Voice registry and selection API
  - Header defines the voice descriptor and constants.
  - Implementation scans voice directories, parses per-voice config, validates model presence, and returns JSON listings or matched voices by language/gender.
- Voice configuration files
  - Each voice directory contains a voice.conf with fields such as ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.
- Runtime registry
  - runtime.json enumerates available runtimes (Piper, sherpa-onnx), versions, binaries, wrappers, and architectures.
- Wrapper scripts
  - prime-voice-piper and prime-voice-sherpa detect architecture, set LD_LIBRARY_PATH, and invoke the corresponding engine with voice parameters.
- Installation scripts
  - fetch-voices.sh downloads voice assets and verifies checksums.
  - fetch-voice-runtimes.sh downloads and installs both x86_64 and aarch64 runtimes, including required libraries.

Key responsibilities:
- Discover and validate installed voices
- Provide a JSON index for UI or services
- Bridge application calls to engine-specific binaries
- Ensure offline operation after installation

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

## Architecture Overview
The TTS architecture separates concerns across three layers:
- Data layer: voice metadata (voices.json, voice.conf) and runtime metadata (runtime.json)
- Service layer: C API for discovery and selection; wrapper scripts for invocation
- Execution layer: Piper and sherpa-onnx binaries performing synthesis

```mermaid
sequenceDiagram
participant App as "Caller"
participant API as "tts.c"
participant Reg as "voices.json"
participant WrapP as "prime-voice-piper"
participant WrapS as "prime-voice-sherpa"
participant EngP as "piper"
participant EngS as "sherpa-onnx-offline-tts"
App->>API : "List voices / Find by lang+gender"
API-->>App : "JSON list or matched voice"
App->>WrapP : "Speak(text, out.wav)"
WrapP->>EngP : "--model --config --output_file"
EngP-->>WrapP : "WAV file"
WrapP-->>App : "Path to WAV"
App->>WrapS : "Speak(text, out.wav)"
WrapS->>EngS : "--matcha-acoustic-model --matcha-vocoder --tokens --data-dir --text --output-filename"
EngS-->>WrapS : "WAV file"
WrapS-->>App : "Path to WAV"
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-194](file://system/lib/tts.c#L152-L194)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)

## Detailed Component Analysis

### Voice Registry and Selection API
- Data model
  - A voice descriptor includes id, name, language, gender, engine, model path, directory, size, and readiness flag.
- Discovery
  - Scans the voice directory, parses each voice.conf, checks model existence and minimum size, and marks ready accordingly.
- Selection
  - Finds a voice by language and optional gender; returns the first matching ready voice.
- Listing
  - Produces a JSON array of all discovered voices with metadata and sizes.

```mermaid
flowchart TD
Start(["Start"]) --> Scan["Scan voice directories"]
Scan --> Parse["Parse voice.conf fields"]
Parse --> CheckModel{"Model exists and valid?"}
CheckModel --> |No| Skip["Skip voice"]
CheckModel --> |Yes| MarkReady["Mark ready=true"]
MarkReady --> MatchLang{"Language matches?"}
MatchLang --> |No| Next["Next voice"]
MatchLang --> |Yes| MatchGender{"Gender matches (if provided)?"}
MatchGender --> |No| Next
MatchGender --> |Yes| Return["Return matched voice"]
Next --> Scan
Return --> End(["End"])
```

**Diagram sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

### Piper Integration (English)
- Voice package
  - en-male/voice.conf declares engine=piper, model and config filenames, sample rate, and source/license.
- Runtime
  - runtime.json lists piper version, binaries for x86_64/aarch64, and wrapper path.
- Wrapper
  - prime-voice-piper detects architecture, sets LD_LIBRARY_PATH, and invokes piper with model/config and output file.

```mermaid
sequenceDiagram
participant Caller as "Caller"
participant Wrap as "prime-voice-piper"
participant Env as "Runtime env"
participant Piper as "piper"
Caller->>Wrap : "text, out.wav"
Wrap->>Env : "Set ARCH, LD_LIBRARY_PATH"
Wrap->>Piper : "--model ... --config ... --output_file ..."
Piper-->>Wrap : "WAV file"
Wrap-->>Caller : "out.wav path"
```

**Diagram sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)

### sherpa-onnx Integration (Asante Twi)
- Voice package
  - tw-asante/voice.conf declares engine=sherpa-onnx, acoustic model, vocoder, tokens, sample rate, and source/license.
- Tokens and phonemizer data
  - tokens.txt provides tokenization; espeak-ng-data provides lfn phonemes used by the phonemizer.
- Runtime
  - runtime.json lists sherpa-onnx version, binaries, and wrapper path.
- Wrapper
  - prime-voice-sherpa sets LD_LIBRARY_PATH and invokes sherpa-onnx-offline-tts with acoustic model, vocoder, tokens, data-dir, text, and output filename.

```mermaid
sequenceDiagram
participant Caller as "Caller"
participant Wrap as "prime-voice-sherpa"
participant Env as "Runtime env"
participant Sherpa as "sherpa-onnx-offline-tts"
Caller->>Wrap : "text, out.wav"
Wrap->>Env : "Set ARCH, LD_LIBRARY_PATH"
Wrap->>Sherpa : "--matcha-acoustic-model ... --matcha-vocoder ... --tokens ... --data-dir ... --text ... --output-filename ..."
Sherpa-->>Wrap : "WAV file"
Wrap-->>Caller : "out.wav path"
```

**Diagram sources**
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)
- [tw-asante README.md:1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

**Section sources**
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)
- [tw-asante README.md:1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

### Voice Package Installation Procedures
- Voices
  - Use fetch-voices.sh to download voice assets into system/share/prime/voices and verify SHA256 checksums.
- Runtimes
  - Use fetch-voice-runtimes.sh to download and install both x86_64 and aarch64 runtimes, including required shared libraries.
- Packaging
  - After fetching, install into the OS image using the provided make target.

```mermaid
flowchart TD
S(["Start"]) --> FV["Run fetch-voices.sh"]
FV --> FVR["Run fetch-voice-runtimes.sh"]
FVR --> Verify{"Checksums OK?"}
Verify --> |No| Fix["Re-run or fix network/cache"]
Verify --> |Yes| Install["make -C system install"]
Install --> Done(["Done"])
Fix --> FV
```

**Diagram sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

**Section sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

### Custom Voice Creation Guidelines
- Directory layout
  - Create a new directory under /usr/share/prime/voices/<id>.
  - Include a voice.conf with required fields: ID, NAME, LANG, GENDER, ENGINE, MODEL, and optionally VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.
- Piper-based voices
  - Provide MODEL (.onnx) and CONFIG (.onnx.json).
  - Ensure SAMPLE_RATE matches the model’s expected rate.
- sherpa-onnx-based voices
  - Provide acoustic MODEL (.onnx), VOCODER (.onnx), TOKENS (tokens.txt), and espeak-ng-data folder containing the correct phonemizer data.
- Validation
  - Confirm model files exist and are larger than the minimum threshold so the voice is marked ready.
- Registration
  - Update voices.json with id, name, lang, gender, engine, model paths, bytes, sha256, source, license, runtime paths, wrapper, and runtime_version.

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)

### Language Pack Management
- Multi-language support
  - Add a new language by creating a new voice directory and updating voices.json.
  - Set LANG appropriately; the C API can filter by language and optional gender.
- Token management
  - For sherpa-onnx, ensure tokens.txt aligns with the acoustic model and espeak-ng-data phonemizer data.
- espeak-ng data integration
  - Use the bundle’s espeak-ng-data as-is to match the trained phoneme set.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tw-asante README.md:1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)

### Audio Output Handling and Format Support
- Output format
  - Both wrappers produce WAV audio files by default.
- File naming
  - Default output paths are under /tmp unless overridden by the caller.
- Playback
  - Any standard WAV-capable player can play the generated files.

**Section sources**
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)

### Voice Selection Mechanisms
- By language
  - Use the C API to find a voice by LANG; optionally restrict by GENDER.
- By engine
  - Choose between Piper and sherpa-onnx based on the desired language and quality/performance needs.
- Readiness check
  - Only voices with valid models are considered ready.

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

## Dependency Analysis
```mermaid
graph LR
VOICES["voices.json"] --> WRAP_P["prime-voice-piper"]
VOICES --> WRAP_S["prime-voice-sherpa"]
CONF_EN["en-male/voice.conf"] --> WRAP_P
CONF_TW["tw-asante/voice.conf"] --> WRAP_S
RUNTIME["runtime.json"] --> WRAP_P
RUNTIME --> WRAP_S
RT_P["piper runtime"] --> WRAP_P
RT_S["sherpa-onnx runtime"] --> WRAP_S
API_H["tts.h"] --> API_C["tts.c"]
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)

## Performance Considerations
- Model selection
  - For Asante Twi, choose the faster model variant when speed matters more than fidelity.
- CPU usage
  - Both engines run fully on-device; prefer smaller models on resource-constrained devices.
- I/O optimization
  - Write directly to a persistent location if repeated playback is needed to avoid redundant generation.
- Library loading
  - Ensure LD_LIBRARY_PATH is correctly set by the wrappers to avoid runtime resolution overhead.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Missing runtime binaries
  - If the wrapper cannot find the runtime executable, re-run the runtime installer script and confirm the expected paths.
- Missing voice assets
  - Re-run the voice fetcher script to download missing files and verify checksums.
- Incorrect espeak-ng data
  - For sherpa-onnx voices, use the bundled espeak-ng-data exactly as provided to match the trained phonemes.
- No audio output
  - Verify the output file was created and is playable; check permissions and disk space.
- Wrong language selected
  - Ensure the requested LANG matches the installed voice; use the C API listing to inspect available voices.

**Section sources**
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [tw-asante README.md:1-29](file://system/share/prime/voices/tw-asante/README.md#L1-L29)
- [prime-voice-piper:1-28](file://system/usr/bin/prime-voice-piper#L1-L28)
- [prime-voice-sherpa:1-31](file://system/usr/bin/prime-voice-sherpa#L1-L31)

## Conclusion
The TTS system provides a clean separation between voice metadata, runtime management, and engine invocation. The C API offers simple discovery and selection, while wrapper scripts abstract engine differences. With pre-downloaded voices and runtimes, the system operates fully offline and supports multi-language expansion through well-defined packages. Proper installation and asset verification ensure reliable operation across architectures.