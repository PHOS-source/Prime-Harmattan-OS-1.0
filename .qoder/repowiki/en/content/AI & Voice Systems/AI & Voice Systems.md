# AI & Voice Systems

<cite>
**Referenced Files in This Document**
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [models.json](file://system/share/prime/models/models.json)
- [voices.json](file://system/share/prime/voices/voices.json)
- [en-male voice.conf](file://system/share/prime/voices/en-male/voice.conf)
- [tw-asante voice.conf](file://system/share/prime/voices/tw-asante/voice.conf)
- [runtime.json](file://system/usr/lib/prime/voice-runtime/runtime.json)
- [system Makefile](file://system/Makefile)
- [fetch-voice-runtimes.sh](file://scripts/fetch-voice-runtimes.sh)
- [fetch-voices.sh](file://scripts/fetch-voices.sh)
- [PrimeAOSApp.qml](file://ui/qml/apps/PrimeAOSApp.qml)
- [primed.c](file://system/daemons/primed.c)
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
This document explains the AI and voice subsystems in Prime Harmattan OS with a focus on:
- The offline GGUF model runner daemon that executes Phi-4-mini-instruct and Ministral-3-3B-Instruct models without external libraries or network access.
- The offline text-to-speech system using Piper for English voices and sherpa-onnx for Asante Twi language support.
- The voice package architecture, multi-language support, model registry, and precomputed RoPE tables for inference optimization.
- Model loading procedures, voice registry management, speech synthesis APIs, integration patterns with applications, supported formats, configuration files, language packs, performance considerations, updates, customization, and troubleshooting.

## Project Structure
The AI and voice features span daemons, shared libraries, configuration registries, runtime binaries, scripts, and UI integration points.

```mermaid
graph TB
subgraph "System"
A["gguf-ai-model-runner.c<br/>GGUF CPU inference"]
B["tts.h / tts.c<br/>Voice registry API"]
C["models.json<br/>Model registry"]
D["voices.json<br/>Voice manifest"]
E["runtime.json<br/>Runtime registry"]
F["en-male voice.conf<br/>English voice config"]
G["tw-asante voice.conf<br/>Twi voice config"]
H["system Makefile<br/>Install rules"]
I["fetch-voice-runtimes.sh<br/>Download runtimes"]
J["fetch-voices.sh<br/>Download voices"]
end
subgraph "UI"
K["PrimeAOSApp.qml<br/>Model switcher + TTS paths"]
end
subgraph "Daemons"
L["primed.c<br/>IPC voice lookup"]
end
A --> C
B --> D
B --> F
B --> G
D --> E
H --> E
H --> D
I --> E
J --> D
K --> A
K --> B
L --> B
```

**Diagram sources**
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

**Section sources**
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

## Core Components
- GGUF AI model runner: A standalone daemon that loads GGUF files, parses metadata, tokenizes input, runs transformer inference on CPU, and streams output tokens. It supports phi3 and mistral3 architectures and quantized tensor types used by the included models.
- Voice registry library: Discovers installed voices under a base directory, parses per-voice configuration, validates model presence, and exposes JSON listing and language-based selection.
- Model registry: Declares available local models, their parameters, file locations, quantization, context size, RAM usage, and associated audio-visual modules.
- Voice manifest and runtime registry: Declares voice packages, engines (Piper, sherpa-onnx), binary paths per architecture, wrapper commands, versions, and checksums.
- UI integration: QML app exposes voice paths, runtime paths, model switching, and signals to trigger speech synthesis.
- System packaging: Build rules install voice data, runtimes, and wrappers; helper scripts download runtimes and voice assets.

**Section sources**
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

## Architecture Overview
The system combines an offline GGUF inference daemon with an offline TTS pipeline. Models are declared in a JSON registry; voices are discovered via a library that reads per-voice configuration and checks model availability. Runtimes are selected by architecture and invoked through wrapper commands. The UI coordinates model switching and triggers TTS with explicit engine-specific paths.

```mermaid
sequenceDiagram
participant App as "PrimeAOSApp.qml"
participant Runner as "gguf-ai-model-runner.c"
participant Registry as "models.json"
participant TTS as "tts.c"
participant Manifest as "voices.json"
participant Runtime as "runtime.json"
participant IPC as "primed.c"
App->>Registry : Read active model metadata
App->>Runner : Invoke with model path and prompt
Runner-->>App : Stream generated tokens
App->>TTS : Request voice by language
TTS->>Manifest : List voices and engines
TTS->>Runtime : Resolve runtime binary by arch
IPC->>TTS : IPC voice find by lang/gender
TTS-->>App : Selected voice info
App->>Runtime : Execute wrapper for TTS
Runtime-->>App : Audio output
```

**Diagram sources**
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

## Detailed Component Analysis

### GGUF AI Model Runner
The GGUF runner implements:
- GGUF v2/v3 parsing, tensor binding, tokenizer setup, and architecture detection for phi3 and mistral3.
- Quantized tensor dequantization and fused dot-product kernels for Q4_K, Q5_K, Q6_K.
- Persistent worker pool for parallel matrix-vector operations.
- Tokenizer based on GPT-2 byte-level BPE with special token handling for Mistral prompts.
- Inference loop with RMS normalization, attention, feed-forward, KV cache, sampling, and generation control.
- Precomputed RoPE tables to avoid repeated trigonometric computations.

```mermaid
flowchart TD
Start(["Load GGUF"]) --> ParseHeader["Parse header and tensors"]
ParseHeader --> DetectArch{"phi3 or mistral3?"}
DetectArch --> |phi3| SetupPhi["Setup phi3 params"]
DetectArch --> |mistral3| SetupMistral["Setup mistral3 params"]
SetupPhi --> Tokenize["Tokenize prompt"]
SetupMistral --> Tokenize
Tokenize --> BuildRoPE["Build RoPE cos/sin table"]
BuildRoPE --> LoopTokens["For each token:<br/>forward layers, update KV, sample"]
LoopTokens --> Output{"EOS or stop?"}
Output --> |No| LoopTokens
Output --> |Yes| End(["Stream tokens"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1393](file://system/daemons/gguf-ai-model-runner.c#L1219-L1393)
- [gguf-ai-model-runner.c:1599-1633](file://system/daemons/gguf-ai-model-runner.c#L1599-L1633)

Key implementation highlights:
- Default model paths and CLI usage are documented at the top of the source.
- Tensor shapes and quantization types are validated during load.
- Attention supports fused qkv or separate q/k/v depending on architecture.
- Sampling includes temperature scaling, repeat penalty, and top-p filtering.
- Generation stops at EOS or turn markers appropriate for each architecture.

**Section sources**
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1393](file://system/daemons/gguf-ai-model-runner.c#L1219-L1393)
- [gguf-ai-model-runner.c:1599-1633](file://system/daemons/gguf-ai-model-runner.c#L1599-L1633)

### Offline Text-to-Speech System
The TTS system provides:
- Voice discovery and selection by language and optional gender.
- Parsing of per-voice configuration files to determine engine, model, vocoder, tokens, and sample rate.
- JSON listing of all installed voices with metadata and readiness status.
- Integration with Piper for English and sherpa-onnx for Asante Twi.

```mermaid
classDiagram
class PrimeVoice {
+string id
+string name
+string lang
+string gender
+string engine
+string model
+string dir
+ulonglong model_bytes
+bool ready
}
class TTSLib {
+find(dir, lang, gender) PrimeVoice
+list_json(dir) string
}
class VoiceConfig {
+ID
+NAME
+LANG
+GENDER
+ENGINE
+MODEL
+VOCODER
+TOKENS
+SAMPLE_RATE
+OFFLINE
+SOURCE
+LICENSE
}
TTSLib --> PrimeVoice : "returns"
TTSLib --> VoiceConfig : "parses"
```

**Diagram sources**
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

API behavior:
- `prime_voice_find` scans the voice directory, parses `voice.conf`, verifies model presence, filters by language and gender, and returns the first matching ready voice.
- `prime_voice_list_json` builds a JSON array of all discovered voices with fields such as id, name, lang, gender, engine, model, bytes, and ready flag.

Integration points:
- The system daemon exposes an IPC command to find a voice by language and optionally gender, returning structured JSON.
- The UI references explicit paths for Piper and sherpa-onnx runtimes and voice model files.

**Section sources**
- [tts.h:1-32](file://system/include/prime/tts.h#L1-L32)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

### Voice Package System Architecture
The voice package system is composed of:
- Per-voice directories containing `voice.conf` and model artifacts.
- A global manifest (`voices.json`) describing engines, binaries, wrappers, versions, and checksums.
- A runtime registry (`runtime.json`) mapping engine IDs to architecture-specific binaries and wrapper commands.
- Build rules that install voice data, runtimes, and wrappers into the OS image.
- Helper scripts that download runtimes and voice assets from official sources.

```mermaid
graph LR
VConf["en-male voice.conf"] --> VReg["voices.json"]
TConf["tw-asante voice.conf"] --> VReg
VReg --> RT["runtime.json"]
RT --> Binaries["x86_64/aarch64 binaries"]
MK["system Makefile"] --> Install["Install voices + runtimes + wrappers"]
FetchR["fetch-voice-runtimes.sh"] --> Binaries
FetchV["fetch-voices.sh"] --> VReg
```

**Diagram sources**
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)

Supported model formats and configurations:
- GGUF models for AI inference, including phi3 and mistral3 architectures with quantized tensor types.
- ONNX models for TTS acoustic models and vocoders, plus token lists where applicable.
- Configuration files define engine type, model filenames, vocoder, tokens, sample rate, and metadata.

Multi-language support:
- Language codes include English ("en") and Asante Twi ("tw").
- Voice discovery filters by language and optional gender.
- Manifest entries specify which engine and runtime handle each language.

**Section sources**
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)

### Model Loading Procedures
Model loading for GGUF involves:
- Opening and memory-mapping the GGUF file.
- Validating the header and version.
- Parsing metadata keys for architecture, dimensions, context length, rope parameters, and tokenizer settings.
- Binding tensor names to offsets and computing data alignment.
- Detecting architecture (phi3 vs mistral3) and validating required tensors.
- Building vocabulary and merge tables for the GPT-2 byte-level BPE tokenizer.
- Caching layer tensors once at load time.

```mermaid
flowchart TD
Open["Open GGUF"] --> Map["Memory-map file"]
Map --> Validate["Validate header/version"]
Validate --> Meta["Parse metadata keys"]
Meta --> Bind["Bind tensor offsets"]
Bind --> Arch{"phi3 or mistral3?"}
Arch --> |phi3| Phi["Set phi3 params"]
Arch --> |mistral3| Mist["Set mistral3 params"]
Phi --> Vocab["Build vocab + merges"]
Mist --> Vocab
Vocab --> Layers["Cache layer tensors"]
Layers --> Ready["Model ready for inference"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

### Voice Registry Management
Voice registry management includes:
- Scanning the voice directory for subdirectories representing voice IDs.
- Parsing `voice.conf` key-value pairs to populate voice metadata.
- Checking model file existence and size to mark readiness.
- Filtering by language and gender when searching.
- Generating a JSON list of all voices with metadata.

```mermaid
flowchart TD
Scan["Scan voice directory"] --> Parse["Parse voice.conf"]
Parse --> Check["Check model file exists"]
Check --> Ready{"Ready?"}
Ready --> |Yes| Select["Select by lang/gender"]
Ready --> |No| Skip["Skip voice"]
Select --> JSON["Build JSON list"]
Skip --> JSON
```

**Diagram sources**
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

**Section sources**
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [tts.c:152-195](file://system/lib/tts.c#L152-L195)

### Speech Synthesis APIs
Speech synthesis is exposed through:
- Library functions for finding and listing voices.
- IPC command in the system daemon to resolve a voice by language and gender.
- UI properties referencing runtime binaries and voice model paths.
- Wrapper commands defined in manifests to invoke the correct runtime per architecture.

```mermaid
sequenceDiagram
participant App as "PrimeAOSApp.qml"
participant Lib as "tts.c"
participant Daemon as "primed.c"
participant Manifest as "voices.json"
participant Runtime as "runtime.json"
App->>Lib : prime_voice_find(lang, gender)
Lib-->>App : PrimeVoice struct
App->>Daemon : IPC voices find <lang> [gender]
Daemon->>Lib : Call find()
Lib-->>Daemon : Struct result
Daemon-->>App : JSON reply
App->>Manifest : Resolve engine and wrapper
App->>Runtime : Execute wrapper with model paths
Runtime-->>App : Audio stream
```

**Diagram sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

### Integration Patterns with Applications
Applications integrate with the AI and voice systems by:
- Reading the model registry to select an active model and display metadata.
- Invoking the GGUF runner with the model path and user prompt.
- Using the TTS library or IPC to resolve a voice by language and gender.
- Referencing explicit runtime paths for Piper and sherpa-onnx.
- Triggering speech synthesis after receiving model responses.

**Section sources**
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

### Supported Model Formats and Voice Configuration Files
- GGUF format for AI models, supporting phi3 and mistral3 architectures and quantized tensor types used by the provided models.
- ONNX models for TTS acoustic models and vocoders.
- Voice configuration files define ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE, SOURCE, LICENSE.

**Section sources**
- [gguf-ai-model-runner.c:1-100](file://system/daemons/gguf-ai-model-runner.c#L1-L100)
- [en-male voice.conf:1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [tw-asante voice.conf:1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Multi-Language Support Implementation
- Language codes "en" and "tw" are recognized by the voice registry.
- Voices are filtered by language and optional gender.
- Manifest entries map languages to engines and runtimes.

**Section sources**
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

### Precomputed RoPE Tables for AI Model Optimization
- The runner builds cosine and sine tables once per state, using model-provided short and long factors.
- The fast RoPE function indexes these tables per position and head dimension, avoiding repeated trigonometric calls.
- For mistral3, YARN scaling factors are applied beyond the original context length.

**Section sources**
- [gguf-ai-model-runner.c:1219-1266](file://system/daemons/gguf-ai-model-runner.c#L1219-L1266)
- [gguf-ai-model-runner.c:1599-1633](file://system/daemons/gguf-ai-model-runner.c#L1599-L1633)

## Dependency Analysis
The components depend on each other as follows:
- The GGUF runner depends on GGUF metadata and tokenizer data embedded in the model file.
- The TTS library depends on voice directories and configuration files.
- The voice manifest depends on runtime registry for binary resolution.
- The build system installs voice data, runtimes, and wrappers.
- Scripts fetch runtimes and voice assets.
- The UI references model registry and runtime paths.

```mermaid
graph TB
Runner["GGUF Runner"] --> GGUF["GGUF File"]
TTS["TTS Library"] --> VDir["Voice Directory"]
VDir --> VConf["voice.conf"]
Manifest["voices.json"] --> Runtime["runtime.json"]
Build["system Makefile"] --> Install["Install Data"]
FetchR["fetch-voice-runtimes.sh"] --> Runtime
FetchV["fetch-voices.sh"] --> Manifest
UI["PrimeAOSApp.qml"] --> Runner
UI --> TTS
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [runtime.json:1-31](file://system/usr/lib/prime/voice-runtime/runtime.json#L1-L31)
- [system Makefile:99-127](file://system/Makefile#L99-L127)
- [fetch-voice-runtimes.sh:1-23](file://scripts/fetch-voice-runtimes.sh#L1-L23)
- [fetch-voices.sh:42-61](file://scripts/fetch-voices.sh#L42-L61)
- [PrimeAOSApp.qml:83-98](file://ui/qml/apps/PrimeAOSApp.qml#L83-L98)

## Performance Considerations
- GGUF runner uses persistent worker pools to reduce thread creation overhead and fused dequant-and-dot kernels to minimize memory traffic.
- RoPE tables are computed once and reused across tokens and layers, removing repeated trigonometric calculations.
- Quantized tensor types (Q4_K, Q5_K, Q6_K) reduce memory footprint and improve throughput on resource-constrained devices.
- Context length caps RoPE table size to prevent excessive memory usage.
- TTS runtimes are downloaded per architecture to ensure optimal execution speed.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- GGUF model not found or invalid: Verify the model path and GGUF header; ensure the file matches the expected architecture and contains required tensors.
- Missing tokenizer vocabulary: Ensure the GGUF file includes tokenizer.ggml.tokens and tokenizer.ggml.merges arrays.
- Embedding or FFN size not divisible by block size: Models must have embedding and FFN sizes divisible by 256 for quantized types.
- Voice not found: Confirm the voice directory exists, `voice.conf` is present, and the model file is valid and larger than the readiness threshold.
- Runtime missing: Ensure the correct architecture binary is installed and executable; verify wrapper paths in the manifest.
- IPC voice lookup fails: Provide a valid language code ("en" or "tw"); check that the voice is marked ready.

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [tts.c:83-120](file://system/lib/tts.c#L83-L120)
- [primed.c:531-548](file://system/daemons/primed.c#L531-L548)

## Conclusion
Prime Harmattan OS integrates an offline GGUF model runner with an offline TTS system tailored for English and Asante Twi. The design emphasizes self-contained operation, efficient CPU inference, and modular voice packaging. Model and voice registries simplify discovery and selection, while precomputed RoPE tables and quantized kernels optimize performance on constrained hardware. Updates and customization are facilitated by clear configuration files, manifests, and helper scripts.

[No sources needed since this section summarizes without analyzing specific files]