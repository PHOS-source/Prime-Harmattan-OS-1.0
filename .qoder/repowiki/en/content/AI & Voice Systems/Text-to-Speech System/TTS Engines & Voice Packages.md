# TTS Engines & Voice Packages

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [voices.json](file://system/share/prime/voices/voices.json)
- [en-male voice.conf](file://system/share/prime/voices/en-male/voice.conf)
- [tw-asante voice.conf](file://system/share/prime/voices/tw-asante/voice.conf)
- [en_US-ryan-high.onnx.json](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json)
- [tokens.txt](file://system/share/prime/voices/tw-asante/tokens.txt)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
- [Makefile](file://system/Makefile)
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
This document explains the text-to-speech (TTS) engines and voice package architecture used by Prime OS for offline speech synthesis. It covers:
- Piper engine integration for English voices with ONNX model support
- sherpa-onnx implementation for Asante Twi language synthesis
- Voice package structure, configuration files, token management, espeak-ng data integration, and model organization
- Voice discovery, language detection, gender filtering, and engine selection logic
- Practical guidance for creating custom voice packages, installing new languages, and configuring voice parameters
- Performance optimization across hardware platforms and troubleshooting common voice loading issues

## Project Structure
The TTS subsystem is composed of:
- A C library that discovers and describes installed voices
- JSON manifests describing available voices and runtimes
- Per-voice directories containing configuration, models, tokens, and phonemizer data
- Scripts to fetch and install voices and runtimes
- Build rules to install everything into the target rootfs

```mermaid
graph TB
subgraph "Voice Discovery"
H["tts.h"]
C["tts.c"]
end
subgraph "Voice Packages"
VJ["voices.json"]
EM["en-male/voice.conf"]
TW["tw-asante/voice.conf"]
ENJSON["en_US-ryan-high.onnx.json"]
TOK["tokens.txt"]
end
subgraph "Runtimes"
RJ["runtime.json"]
PRX["x86_64/piper/piper"]
PRA["aarch64/piper/piper"]
SRX["x86_64/sherpa-onnx/sherpa-onnx-offline-tts"]
SRA["aarch64/sherpa-onnx/sherpa-onnx-offline-tts"]
end
subgraph "Scripts"
FV["fetch-voices.sh"]
FR["fetch-voice-runtimes.sh"]
MK["system/Makefile"]
end
H --> C
C --> VJ
C --> EM
C --> TW
VJ --> RJ
EM --> ENJSON
TW --> TOK
RJ --> PRX
RJ --> PRA
RJ --> SRX
RJ --> SRA
FV --> VJ
FR --> RJ
MK --> VJ
MK --> RJ
```

**Diagram sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-100](file://scripts/fetch-voice-runtimes.sh#L1-L100)
- [Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-100](file://scripts/fetch-voice-runtimes.sh#L1-L100)
- [Makefile:1-128](file://system/Makefile#L1-L128)

## Core Components
- Voice discovery API:
  - Header defines the voice descriptor and constants
  - Implementation scans voice directories, parses per-voice configuration, validates model presence, and exposes JSON listing
- Voice manifests:
  - Global registry of available voices with metadata, runtime bindings, and checksums
  - Per-voice configuration files define language, gender, engine, model paths, and optional extras like vocoder or tokens
- Runtime registry:
  - Declares supported architectures and binaries for each engine
- Installation scripts:
  - Download and verify voice assets and runtimes
  - Install wrappers and binaries into the target rootfs

Key responsibilities:
- Discover voices by scanning directories and parsing configuration
- Filter by language and optional gender
- Validate readiness by checking model file existence and size
- Provide a JSON view for clients
- Bind voices to appropriate runtimes and wrappers

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Architecture Overview
The system separates concerns between discovery/configuration and execution:
- Discovery layer reads voice directories and produces structured metadata
- Manifests describe available voices and their runtime bindings
- Runtimes provide platform-specific binaries for each engine
- Scripts automate fetching and installation

```mermaid
sequenceDiagram
participant App as "Caller"
participant Lib as "libprime-tts (tts.c)"
participant FS as "Filesystem"
participant Reg as "voices.json / runtime.json"
participant Eng as "Engine Binary"
App->>Lib : prime_voice_find(dir, lang, gender)
Lib->>FS : opendir(PRIME_VOICE_DIR)
loop For each voice dir
Lib->>FS : read voice.conf
Lib->>FS : stat(model path)
Lib-->>App : struct prime_voice if match
end
App->>Reg : resolve engine runtime from manifest
Reg-->>App : runtime bin paths + wrapper
App->>Eng : invoke wrapper with model/config
Eng-->>App : audio output
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Detailed Component Analysis

### Voice Discovery and Selection Logic
- The discovery function iterates over directories under the voice base path, parses each voice’s configuration, checks model readiness, and filters by language and optional gender.
- If no matching voice is found, it returns an error; otherwise, it returns a populated descriptor including model size and readiness flag.
- A JSON listing function serializes all discovered voices for UI or client consumption.

```mermaid
flowchart TD
Start([Entry]) --> OpenDir["Open voice directory"]
OpenDir --> Loop{"More entries?"}
Loop --> |Yes| ParseConf["Parse voice.conf"]
ParseConf --> CheckLang{"lang matches?"}
CheckLang --> |No| Loop
CheckLang --> |Yes| CheckGender{"gender matches or not specified?"}
CheckGender --> |No| Loop
CheckGender --> |Yes| CheckReady{"model exists and ready?"}
CheckReady --> |No| Loop
CheckReady --> |Yes| ReturnVoice["Return voice descriptor"]
Loop --> |No| NotFound["Return error"]
ReturnVoice --> End([Exit])
NotFound --> End
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)

**Section sources**
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

### Piper Engine Integration (English)
- Voice package:
  - ID and metadata defined in voice.conf
  - Model file and inference config provided via ONNX JSON
  - Uses eSpeak NG for phonemization through the Piper runtime
- Runtime:
  - Platform-specific binary installed for x86_64 and aarch64
  - Wrapper script exposed at a standard path
- Configuration highlights:
  - Audio sample rate and quality
  - Inference parameters such as noise scale and length scale
  - Phoneme mapping and symbol counts

```mermaid
classDiagram
class VoiceDescriptor {
+string id
+string name
+string lang
+string gender
+string engine
+string model
+string dir
+unsigned long long model_bytes
+bool ready
}
class PiperConfig {
+audio.sample_rate
+audio.quality
+espeak.voice
+inference.noise_scale
+inference.length_scale
+inference.noise_w
+phoneme_id_map
+num_symbols
+language.code
}
class RuntimeRegistry {
+string id
+string name
+string version
+string bin
+string bin_aarch64
+string wrapper
}
VoiceDescriptor --> PiperConfig : "uses"
VoiceDescriptor --> RuntimeRegistry : "binds"
```

**Diagram sources**
- [tts.h:12-22](file://system/include/prime/tts.h#L12-L22)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### sherpa-onnx Engine Integration (Asante Twi)
- Voice package:
  - Acoustic model and vocoder ONNX files
  - Token table mapping symbols to IDs
  - Embedded eSpeak NG data for phonemization
- Runtime:
  - Platform-specific binary for x86_64 and aarch64
  - Wrapper script exposed at a standard path
- Configuration highlights:
  - Model and vocoder filenames
  - Token table filename
  - Sample rate and offline flag

```mermaid
classDiagram
class SherpaVoice {
+string id
+string name
+string lang
+string gender
+string engine
+string model
+string vocoder
+string tokens
+string dir
+unsigned long long bytes
+unsigned long long vocoder_bytes
+bool ready
}
class TokensTable {
+symbol_to_id map
}
class ESDATA {
+phondata
+phonindex
+phontab
+lfn_dict
+intonations
+lang/art/lfn
}
SherpaVoice --> TokensTable : "uses"
SherpaVoice --> ESDATA : "uses"
```

**Diagram sources**
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Voice Package Structure and Configuration
- Each voice lives in a dedicated directory under the voice base path
- voice.conf provides key-value metadata:
  - NAME, LANG, GENDER, ENGINE, MODEL, and optional fields like VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE
- Additional files:
  - ONNX model(s), optional vocoder, token tables, and espeak-ng data
  - Optional JSON config for engine-specific parameters

```mermaid
flowchart LR
Base["/usr/share/prime/voices/<id>"] --> Conf["voice.conf"]
Base --> Model["MODEL file(s)"]
Base --> Extra["Optional: VOCODER, TOKENS, espeak-ng-data"]
Base --> Meta["Optional: *.onnx.json or README"]
```

**Diagram sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Token Management System
- Token tables map symbols to integer IDs required by the acoustic model
- The Twi bundle includes a comprehensive token set covering punctuation, IPA symbols, and prosody markers
- The Piper bundle uses an internal phoneme ID map within its ONNX JSON

```mermaid
flowchart TD
Input["Input Text"] --> Phonemize["Phonemize (eSpeak NG)"]
Phonemize --> Tokens["Tokenize to IDs"]
Tokens --> Model["Acoustic Model (ONNX)"]
Model --> Vocoder["Vocoder (optional)"]
Vocoder --> Audio["Audio Output"]
```

**Diagram sources**
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)

**Section sources**
- [tokens.txt:1-181](file://system/share/prime/voices/tw-asante/tokens.txt#L1-L181)
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)

### espeak-ng Data Integration
- Piper relies on eSpeak NG for phonemization; the runtime bundles necessary libraries and data
- sherpa-onnx bundle includes a curated eSpeak NG dataset compatible with the trained phonemes
- Do not substitute another eSpeak NG dataset; use the bundled data to ensure compatibility

**Section sources**
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Model File Organization
- Piper:
  - Single ONNX model plus an ONNX JSON config with audio, inference, and language metadata
- sherpa-onnx:
  - Separate acoustic model and vocoder ONNX files
  - Token table and embedded eSpeak NG data

**Section sources**
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Voice Discovery Mechanism, Language Detection, Gender Filtering, and Engine Selection
- Discovery:
  - Scans voice directories and parses voice.conf
  - Validates model presence and sets readiness based on file size threshold
- Language detection:
  - Matches the LANG field against the requested language code
- Gender filtering:
  - Optionally filters by GENDER when specified
- Engine selection:
  - Resolved from the global voice registry and runtime manifest, which bind each voice to an engine and platform-specific binaries

```mermaid
sequenceDiagram
participant Caller as "Caller"
participant TTS as "tts.c"
participant Registry as "voices.json"
participant Runtime as "runtime.json"
Caller->>TTS : find(lang, gender)
TTS-->>Caller : voice descriptor
Caller->>Registry : lookup engine for voice
Registry-->>Caller : engine id + wrapper
Caller->>Runtime : select bin for arch
Runtime-->>Caller : bin path
Caller->>Wrapper : invoke with model/config
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Practical Examples

#### Creating a Custom Voice Package
- Create a new directory under the voice base path with a unique ID
- Add a voice.conf with required fields:
  - NAME, LANG, GENDER, ENGINE, MODEL
  - Optional: VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE
- Place model files referenced by MODEL (and VOCODER if applicable) in the same directory
- Ensure tokens and espeak-ng data are present if required by the engine
- Update the global voice registry with metadata and runtime bindings
- Install wrappers and runtimes using the build/install process

**Section sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [Makefile:102-124](file://system/Makefile#L102-L124)

#### Installing New Languages
- Use the fetch scripts to download voice assets and runtimes
- Verify checksums for integrity
- Install into the target rootfs using the Makefile install target

**Section sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-100](file://scripts/fetch-voice-runtimes.sh#L1-L100)
- [Makefile:102-124](file://system/Makefile#L102-L124)

#### Configuring Voice Parameters
- Adjust audio settings and inference parameters in the engine-specific JSON (Piper)
- Set sample rate and flags in voice.conf
- Choose faster or higher-quality models where available (sherpa-onnx)

**Section sources**
- [en_US-ryan-high.onnx.json:1-420](file://system/share/prime/voices/en-male/en_US-ryan-high.onnx.json#L1-L420)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

## Dependency Analysis
- The discovery library depends on filesystem access and simple config parsing
- Voices depend on their respective runtimes and data (models, tokens, phonemizer data)
- Runtimes are architecture-specific and selected via the runtime manifest
- Scripts orchestrate downloads and installation, ensuring consistent state

```mermaid
graph TB
Lib["tts.c"] --> FS["Filesystem"]
Lib --> VOI["voices.json"]
VOI --> RT["runtime.json"]
RT --> BINX["x86_64 binaries"]
RT --> BINA["aarch64 binaries"]
VOI --> PKG["Voice Packages"]
PKG --> MOD["Models"]
PKG --> TOK["Tokens"]
PKG --> ESP["espeak-ng-data"]
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

**Section sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Performance Considerations
- Hardware platforms:
  - Runtimes are provided for both x86_64 and aarch64; select the correct binary via the runtime manifest
- Model variants:
  - sherpa-onnx offers multiple acoustic models balancing speed and quality; choose accordingly
- Phonemization:
  - Piper uses eSpeak NG; ensure the bundled data is intact for optimal performance
- I/O and memory:
  - Ensure model files are present and readable; readiness is determined by file existence and size
- Build optimizations:
  - The build uses compiler flags suitable for performance; ensure proper toolchain setup

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Voice not found:
  - Verify LANG and GENDER fields in voice.conf match your request
  - Ensure the model file exists and meets the readiness threshold
- Incorrect engine or runtime:
  - Confirm the engine field in voice.conf matches the runtime entry in runtime.json
  - Ensure the correct architecture binary is installed
- Missing dependencies:
  - For Piper, ensure eSpeak NG data and libraries are present in the runtime
  - For sherpa-onnx, ensure tokens and espeak-ng data are included
- Integrity problems:
  - Re-run fetch scripts to re-download and verify checksums
- Installation issues:
  - Run the install target to copy voices, wrappers, and runtimes into the target rootfs

**Section sources**
- [tts.c:72-81](file://system/lib/tts.c#L72-L81)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [fetch-voices.sh:29-40](file://scripts/fetch-voices.sh#L29-L40)
- [fetch-voice-runtimes.sh:32-47](file://scripts/fetch-voice-runtimes.sh#L32-L47)
- [Makefile:102-124](file://system/Makefile#L102-L124)

## Conclusion
Prime OS implements a modular, offline-first TTS architecture:
- A lightweight discovery layer reads voice packages and exposes structured metadata
- Voices are organized with clear configuration and model files
- Runtimes are decoupled and architecture-aware
- Scripts simplify provisioning and maintenance
This design enables flexible addition of new languages and engines while maintaining reliable offline operation across platforms.

[No sources needed since this section summarizes without analyzing specific files]