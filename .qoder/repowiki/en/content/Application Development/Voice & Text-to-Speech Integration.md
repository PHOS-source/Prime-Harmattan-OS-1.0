# Voice & Text-to-Speech Integration

<cite>
**Referenced Files in This Document**
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [voices.json](file://system/share/prime/voices/voices.json)
- [voice.conf](file://system/share/prime/voices/en-male/voice.conf)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [Makefile](file://system/Makefile)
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

## Introduction
This document explains how Prime OS integrates text-to-speech (TTS) for applications through the libprime-tts library and offline voice packages. It covers:
- The libprime-tts API for discovering and selecting voices
- Voice package management, language support, and audio output configuration
- The TTS pipeline from text input to audio playback using Piper and sherpa-onnx engines
- Prosody control, speech rate adjustment, and volume management
- Examples for basic synthesis, multi-language support, and real-time streaming
- Voice customization options, accent selection, and pronunciation dictionaries
- Guidelines for integrating voice feedback, accessibility compliance, and performance optimization
- Troubleshooting common voice issues, debugging audio problems, and optimizing memory usage

## Project Structure
The voice system is composed of:
- A C library interface for voice discovery and listing
- Offline voice packages with metadata and model files
- Prebuilt runtimes for Piper and sherpa-onnx
- Scripts to fetch and install voices and runtimes
- Build rules that install voices, runtimes, and wrapper binaries

```mermaid
graph TB
subgraph "Voice Packages"
VJ["voices.json"]
VC["en-male/voice.conf"]
VM["en-male/*.onnx<br/>tw-asante/*.onnx"]
end
subgraph "Runtimes"
RJ["runtime.json"]
RP["x86_64/piper/piper"]
RA["aarch64/piper/piper"]
RSX["x86_64/sherpa-onnx/sherpa-onnx-offline-tts"]
RSA["aarch64/sherpa-onnx/sherpa-onnx-offline-tts"]
end
subgraph "Library"
H["include/prime/tts.h"]
C["lib/tts.c"]
end
subgraph "Build & Install"
M["system/Makefile"]
FV["scripts/fetch-voices.sh"]
FR["scripts/fetch-voice-runtimes.sh"]
end
VJ --> C
VC --> C
VM --> C
RJ --> C
RP --> C
RA --> C
RSX --> C
RSA --> C
M --> VJ
M --> VC
M --> RJ
FV --> VM
FR --> RP
FR --> RSX
```

**Diagram sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)

## Core Components
- libprime-tts API
  - Discovers installed voices by scanning a directory and parsing per-voice configuration files
  - Returns structured voice metadata and a JSON list suitable for UI or service layers
- Voice packages
  - Each voice lives under /usr/share/prime/voices/<id> with a voice.conf and model assets
  - Metadata includes engine type (piper or sherpa-onnx), language, gender, model paths, and sizes
- Runtimes
  - Piper and sherpa-onnx binaries are provided for x86_64 and aarch64
  - Wrapper binaries are referenced by voice entries and runtime manifest

Key responsibilities:
- Voice discovery and filtering by language and gender
- JSON enumeration for application menus and settings
- Model readiness checks based on file presence and size

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Architecture Overview
The TTS architecture combines a lightweight discovery layer with offline runtimes:

```mermaid
sequenceDiagram
participant App as "Application"
participant Lib as "libprime-tts"
participant FS as "Filesystem"
participant Runtime as "Piper / sherpa-onnx"
participant Audio as "Audio Output"
App->>Lib : prime_voice_list_json(dir, out, cap)
Lib->>FS : read /usr/share/prime/voices/*
FS-->>Lib : voice.conf + model files
Lib-->>App : JSON list of voices
App->>Lib : prime_voice_find(dir, lang, gender, out)
Lib->>FS : parse voice.conf, check model ready
FS-->>Lib : metadata + readiness
Lib-->>App : selected voice struct
App->>Runtime : invoke wrapper with voice config
Runtime->>FS : load model/config
Runtime-->>App : PCM stream (bytes)
App->>Audio : play PCM at configured sample rate
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

## Detailed Component Analysis

### libprime-tts API
The library exposes two primary functions:
- Voice discovery and filtering
- JSON enumeration for UI integration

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
class libprime_tts {
+prime_voice_find(dir, lang, gender, out) int
+prime_voice_list_json(dir, out, cap) int
}
libprime_tts --> prime_voice : "populates"
```

**Diagram sources**
- [tts.h:12-30](file://system/include/prime/tts.h#L12-L30)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

Implementation highlights:
- Parsing logic reads key=value pairs from voice.conf, including NAME, LANG, GENDER, ENGINE, MODEL
- Readiness is determined by checking if the model file exists and exceeds a minimal size threshold
- JSON builder escapes special characters and appends each discovered voice entry

Error handling:
- Invalid parameters return an error code and set errno
- Missing directories or no matching voices return failure codes

Complexity:
- Discovery scans all voice directories once; complexity is O(V) where V is number of voice folders
- JSON generation is linear in total output size

**Section sources**
- [tts.c:12-30](file://system/lib/tts.c#L12-L30)
- [tts.c:32-81](file://system/lib/tts.c#L32-L81)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:122-150](file://system/lib/tts.c#L122-L150)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

### Voice Package Management
Voice packages are organized under /usr/share/prime/voices/<id>:
- voice.conf defines metadata such as ID, NAME, LANG, GENDER, ENGINE, MODEL, SAMPLE_RATE, OFFLINE flag, SOURCE, LICENSE
- models and optional vocoder/token files reside alongside the config
- voices.json provides a consolidated registry with checksums, runtime paths, wrappers, and version info

Installation and fetching:
- scripts/fetch-voices.sh downloads model artifacts and verifies SHA256 checksums
- scripts/fetch-voice-runtimes.sh downloads prebuilt runtimes for both architectures and installs them under /usr/lib/prime/voice-runtime
- system/Makefile copies voices and runtimes into the image and marks wrapper binaries executable

```mermaid
flowchart TD
Start(["Start"]) --> FetchVoices["Run fetch-voices.sh"]
FetchVoices --> DownloadModels["Download .onnx and configs"]
DownloadModels --> VerifySHA{"SHA256 OK?"}
VerifySHA --> |No| Fail["Abort with mismatch"]
VerifySHA --> |Yes| InstallVoices["Install to /usr/share/prime/voices"]
Start --> FetchRuntimes["Run fetch-voice-runtimes.sh"]
FetchRuntimes --> DownloadBins["Download Piper and sherpa-onnx bins"]
DownloadBins --> VerifyBinSHA{"SHA256 OK?"}
VerifyBinSHA --> |No| Fail
VerifyBinSHA --> |Yes| InstallBins["Install to /usr/lib/prime/voice-runtime"]
InstallVoices --> MakeInstall["make -C system install"]
InstallBins --> MakeInstall
MakeInstall --> Done(["Ready"])
```

**Diagram sources**
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:99-127](file://system/Makefile#L99-L127)

**Section sources**
- [voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [fetch-voices.sh:1-62](file://scripts/fetch-voices.sh#L1-L62)
- [fetch-voice-runtimes.sh:1-101](file://scripts/fetch-voice-runtimes.sh#L1-L101)
- [Makefile:99-127](file://system/Makefile#L99-L127)

### TTS Pipeline: From Text to Audio Playback
End-to-end flow:
1. Application enumerates available voices via libprime-tts
2. Application selects a voice by language/gender and obtains its metadata
3. Application invokes the appropriate runtime wrapper (Piper or sherpa-onnx) with the voice’s model and config
4. Runtime synthesizes PCM audio using the model and vocoder (if applicable)
5. Application plays PCM through the system audio output at the configured sample rate

```mermaid
sequenceDiagram
participant App as "Application"
participant TTS as "libprime-tts"
participant Reg as "voices.json"
participant Run as "Runtime Wrapper"
participant Out as "Audio Output"
App->>TTS : prime_voice_list_json()
TTS-->>App : JSON list
App->>Reg : read selected voice entry
App->>Run : invoke wrapper with model/config
Run-->>App : PCM bytes
App->>Out : play PCM at SAMPLE_RATE
```

**Diagram sources**
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)

### Multi-Language Support
Supported languages in the current package set:
- English (en): Piper-based male voice
- Asante Twi (tw): sherpa-onnx-based voice with vocoder and tokens

Language selection:
- Use prime_voice_find with lang="en" or lang="tw"
- Optionally filter by gender when supported by the voice

Accent and dialect:
- Accent/dialect is encoded in the voice package itself (e.g., en_US-ryan-high for US English)
- For sherpa-onnx, additional phonemizer data may be included for non-Latin scripts

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)

### Real-Time Streaming
Real-time streaming is achieved by:
- Sending short text segments to the runtime wrapper incrementally
- Consuming PCM chunks as they arrive and feeding them to the audio output buffer
- Maintaining low latency by avoiding large intermediate buffers

Guidelines:
- Keep segment sizes small to reduce latency
- Preload the runtime once and reuse it across segments
- Ensure the audio output can keep up with incoming PCM to avoid underruns

[No sources needed since this section provides general guidance]

### Prosody Control, Speech Rate, and Volume
- Prosody and speech rate are typically controlled by the runtime wrapper and/or the voice configuration
- Piper and sherpa-onnx accept prosody-related parameters through their command-line interfaces or configuration files
- Volume is managed at the application level by scaling PCM samples before sending to the audio output

Recommendations:
- Expose user-facing controls for rate and pitch where the underlying runtime supports them
- Apply volume normalization to avoid clipping and ensure consistent loudness

[No sources needed since this section provides general guidance]

### Voice Customization Options
- Engine selection: piper vs sherpa-onnx
- Language and gender filters
- Model selection per voice package
- Optional vocoder and token files for sherpa-onnx
- Pronunciation dictionaries: espeak-ng data bundled with some voices enables custom phonemization

Customization workflow:
- Add a new voice directory under /usr/share/prime/voices/<id>
- Provide voice.conf with required fields
- Include model files and any supporting data (vocoder, tokens, espeak-ng data)
- Update voices.json with checksums and runtime references

**Section sources**
- [voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Audio Output Configuration
- Sample rate is specified in voice.conf (e.g., SAMPLE_RATE=22050)
- Applications should configure the audio device to match the runtime’s expected format
- Buffer sizes should be tuned to balance latency and stability

Best practices:
- Detect and report unsupported formats gracefully
- Provide fallbacks to resample if necessary

[No sources needed since this section provides general guidance]

## Dependency Analysis
High-level dependencies:
- libprime-tts depends on filesystem access to voice directories and config files
- Voice packages depend on runtimes (Piper or sherpa-onnx) for synthesis
- Build/install process wires together voices, runtimes, and wrapper binaries

```mermaid
graph LR
Lib["libprime-tts (tts.c)"] --> FS["/usr/share/prime/voices"]
Lib --> Conf["voice.conf"]
Voices["voices.json"] --> Lib
Runtimes["runtime.json"] --> Lib
Runtimes --> Piper["piper binary"]
Runtimes --> Sherpa["sherpa-onnx binary"]
Build["system/Makefile"] --> Voices
Build --> Runtimes
```

**Diagram sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [Makefile:99-127](file://system/Makefile#L99-L127)

**Section sources**
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [Makefile:99-127](file://system/Makefile#L99-L127)

## Performance Considerations
- Prefer reusing a single runtime instance for multiple utterances to avoid repeated initialization overhead
- Stream PCM in small chunks to minimize latency while keeping audio buffers stable
- Avoid unnecessary copying of PCM data; pass pointers or use zero-copy where possible
- Monitor memory usage during synthesis; release resources promptly after playback
- Choose smaller models for devices with constrained RAM; larger models improve quality but increase memory footprint

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- No voices found
  - Ensure /usr/share/prime/voices contains valid voice directories and voice.conf files
  - Verify that model files exist and exceed the minimal size threshold used by the library
- Voice not ready
  - Check that the model path in voice.conf points to an existing file
  - Confirm that the file size is greater than the readiness threshold
- Wrong language or gender
  - Validate LANG and GENDER fields in voice.conf
  - Use prime_voice_find with correct lang and optional gender
- Runtime missing or incompatible
  - Confirm that the correct runtime binary exists for the target architecture
  - Re-run fetch-voice-runtimes.sh to reinstall runtimes
- Audio playback issues
  - Match the audio device’s sample rate to SAMPLE_RATE in voice.conf
  - Check for buffer underruns and adjust buffer sizes
- Memory pressure
  - Reduce concurrent synthesis tasks
  - Stream PCM instead of buffering entire outputs
  - Unload unused voices and close runtime instances when idle

Debugging steps:
- List voices via prime_voice_list_json and inspect the returned JSON for errors or missing fields
- Validate voice.conf keys and values against expected fields
- Verify SHA256 checksums for downloaded models and runtimes
- Inspect runtime logs if available to identify synthesis failures

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)
- [fetch-voices.sh:29-40](file://scripts/fetch-voices.sh#L29-L40)
- [fetch-voice-runtimes.sh:32-47](file://scripts/fetch-voice-runtimes.sh#L32-L47)

## Conclusion
Prime OS provides a compact, offline-first TTS stack built around libprime-tts, packaged voices, and prebuilt runtimes for Piper and sherpa-onnx. The library offers straightforward APIs for voice discovery and JSON enumeration, while voice packages encapsulate metadata, models, and optional pronunciation data. Applications can integrate voice feedback by selecting voices by language and gender, invoking the appropriate runtime wrapper, and playing PCM output at the configured sample rate. With careful attention to streaming, resource reuse, and audio configuration, developers can deliver responsive, accessible voice features optimized for mobile and embedded devices.