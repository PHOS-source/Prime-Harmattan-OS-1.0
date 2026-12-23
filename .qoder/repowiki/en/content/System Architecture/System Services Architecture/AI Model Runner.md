# AI Model Runner

<cite>
**Referenced Files in This Document**
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [models.json](file://system/share/prime/models/models.json)
- [tts.h](file://system/include/prime/tts.h)
- [tts.c](file://system/lib/tts.c)
- [voices.json](file://system/share/prime/voices/voices.json)
- [voice.conf (en-male)](file://system/share/prime/voices/en-male/voice.conf)
- [voice.conf (tw-asante)](file://system/share/prime/voices/tw-asante/voice.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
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
This document explains the local AI model execution capabilities provided by Prime Harmattan OS through the gguf-ai-model-runner daemon. It covers GGUF format support for offline inference, model loading and memory management for large language models such as Phi-4-mini-instruct and Ministral-3-3B-Instruct, the model registry via models.json, discovery and validation processes, runtime resource allocation, integration with the text-to-speech system, voice synthesis workflows, multi-language support (English and Twi), performance optimization techniques, GPU acceleration options where available, mobile device memory constraints, installation procedures, compatibility requirements, troubleshooting, and security considerations for local model execution and data privacy guarantees.

## Project Structure
The AI runner is a standalone C program that loads GGUF files directly from disk, performs CPU-only inference, and exposes a simple CLI for prompts or interactive chat. The model registry and voice assets are stored under /usr/share/prime, while configuration for the platform is centralized in prime.conf.

```mermaid
graph TB
subgraph "System"
CFG["prime.conf"]
RUNNER["gguf-ai-model-runner.c"]
REG["models.json"]
TTS_H["tts.h"]
TTS_C["tts.c"]
VOICES_JSON["voices.json"]
EN_CONF["en-male/voice.conf"]
TW_CONF["tw-asante/voice.conf"]
end
subgraph "Storage"
PHI4["Phi-4-mini-instruct Q4_K_M.gguf"]
MINIS["Ministral-3-3B-Instruct Q4_K_M.gguf"]
PIPER["piper onnx models"]
SHERPA["sherpa-onnx onnx models"]
end
CFG --> RUNNER
REG --> RUNNER
RUNNER --> PHI4
RUNNER --> MINIS
TTS_H --> TTS_C
TTS_C --> VOICES_JSON
TTS_C --> EN_CONF
TTS_C --> TW_CONF
VOICES_JSON --> PIPER
VOICES_JSON --> SHERPA
```

**Diagram sources**
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [gguf-ai-model-runner.c:33-37](file://system/daemons/gguf-ai-model-runner.c#L33-L37)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

**Section sources**
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [gguf-ai-model-runner.c:33-37](file://system/daemons/gguf-ai-model-runner.c#L33-L37)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

## Core Components
- GGUF Model Runner: A self-contained C program that parses GGUF v2/v3 headers, maps tensors into memory, implements GPT-2 byte-level BPE tokenization, supports fused and separate attention heads, runs RMSNorm, RoPE, attention, feed-forward layers, and samples tokens with temperature and top-p. It uses a persistent thread pool for matrix-vector operations to reduce overhead.
- Model Registry (models.json): Declares available models, their metadata (size, quantization, context length, RAM footprint, architecture), file paths, and associated voice runtimes.
- Text-to-Speech Library: Discovers installed voices under /usr/share/prime/voices, reads per-voice configuration, validates model presence, and returns JSON listings. Supports English (Piper) and Twi (Sherpa-ONNX).
- Platform Configuration (prime.conf): Defines default languages, voice binaries, model manifest path, and the runner executable path.

Key responsibilities:
- GGUF parsing and tensor binding
- Tokenizer implementation (GPT-2 BPE)
- Inference pipeline (embedding, attention, FFN, sampling)
- Thread pooling for parallel matmul
- CLI for info, prompt, and interactive modes
- Voice discovery and JSON listing

**Section sources**
- [gguf-ai-model-runner.c:1-116](file://system/daemons/gguf-ai-model-runner.c#L1-L116)
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1599](file://system/daemons/gguf-ai-model-runner.c#L1219-L1599)
- [gguf-ai-model-runner.c:1600-1820](file://system/daemons/gguf-ai-model-runner.c#L1600-L1820)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)

## Architecture Overview
The system integrates three primary subsystems:
- GGUF Model Runner: Loads GGUF files, tokenizes input, runs transformer inference, and outputs generated tokens.
- Model Registry: Provides declarative metadata about models, including file locations, sizes, quantization, and required RAM.
- Text-to-Speech: Discovers and validates offline voices, returning JSON for UI or orchestration layers.

```mermaid
sequenceDiagram
participant User as "User/Orchestrator"
participant Runner as "gguf-ai-model-runner"
participant FS as "File System"
participant VConf as "Voice Config"
participant TTS as "TTS Library"
User->>Runner : Invoke with model path and prompt
Runner->>FS : Open and mmap GGUF file
Runner->>Runner : Parse GGUF header, load tensors
Runner->>Runner : Build tokenizer tables (vocab + merges)
Runner->>Runner : Tokenize prompt (GPT-2 BPE)
Runner->>Runner : Run transformer layers (attention + FFN)
Runner-->>User : Stream generated tokens
User->>TTS : Request voice list (lang=en|tw)
TTS->>VConf : Read voice.conf entries
TTS-->>User : JSON listing of voices
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1599](file://system/daemons/gguf-ai-model-runner.c#L1219-L1599)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)

## Detailed Component Analysis

### GGUF Model Runner
The runner implements a complete offline inference stack:
- GGUF parsing: Reads version, key-value pairs, tensor metadata, and binds tensor pointers to memory-mapped regions. Validates architecture (phi3 or mistral3) and essential dimensions.
- Tokenizer: Implements GPT-2 byte-level BPE with vocabulary and merge tables; handles special tokens for Mistral-style prompts.
- Inference: Embedding lookup, RMSNorm, attention (fused qkv or separate q/k/v), RoPE positional encoding, KV cache, softmax attention, FFN (gated MLP), and output normalization.
- Sampling: Temperature scaling, repeat penalty, top-p filtering, and EOS detection.
- Threading: Persistent worker pool for parallel matrix-vector operations across threads.

```mermaid
flowchart TD
Start(["Start"]) --> LoadGGUF["Load GGUF<br/>Parse header & tensors"]
LoadGGUF --> Validate{"Valid arch & dims?"}
Validate --> |No| Error["Exit with error"]
Validate --> |Yes| BuildTok["Build vocab & merges"]
BuildTok --> Tokenize["Tokenize prompt"]
Tokenize --> PromptOK{"Prompt fits context?"}
PromptOK --> |No| Error
PromptOK --> |Yes| InitState["Init state & RoPE table"]
InitState --> LoopTokens["For each token:<br/>Embedding -> Layers -> Sample"]
LoopTokens --> EOS{"EOS or stop?"}
EOS --> |No| LoopTokens
EOS --> |Yes| Output["Stream tokens"]
Output --> End(["End"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1599](file://system/daemons/gguf-ai-model-runner.c#L1219-L1599)
- [gguf-ai-model-runner.c:1600-1820](file://system/daemons/gguf-ai-model-runner.c#L1600-L1820)

Key implementation highlights:
- Memory mapping: Uses mmap to map GGUF files read-only, reducing copy overhead.
- Dequantization: Supports F32, Q4_K, Q5_K, Q6_K with fused dequant-and-dot products to minimize memory traffic.
- Thread pool: Creates workers once and reuses them for matrix operations, minimizing thread creation costs.
- Context limits: Enforces minimum and maximum context sizes; defaults to 1024, capped at 131072.

CLI usage patterns:
- Info mode prints model details and exits.
- Prompt mode runs a single generation pass.
- Interactive mode loops until user quits.

**Section sources**
- [gguf-ai-model-runner.c:1-116](file://system/daemons/gguf-ai-model-runner.c#L1-L116)
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1599](file://system/daemons/gguf-ai-model-runner.c#L1219-L1599)
- [gguf-ai-model-runner.c:1600-1820](file://system/daemons/gguf-ai-model-runner.c#L1600-L1820)

### Model Registry (models.json)
The registry defines:
- Global flags like offline operation and default model selection.
- Multimodal fusion metadata for Prime-E audiovisual interaction.
- Per-model entries specifying id, name, maker, parameters, quantization, context length, RAM footprint, speed, size, file path, architecture, access level, voice runtimes, and generators.

Models included:
- Prime-1 (combined with Prime-E)
- Phi-4-mini-instruct (phi3)
- Ministral-3-3B-Instruct (mistral3)

Each entry includes:
- File path pointing to GGUF on storage.
- Expected RAM usage and token throughput.
- Associated voice runtimes (piper+sherpa-onnx).

**Section sources**
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)

### Text-to-Speech Integration
The TTS library provides:
- Voice discovery under /usr/share/prime/voices/<id>/ with voice.conf metadata.
- Validation of model files and readiness status.
- JSON listing suitable for UI or orchestration.

Supported voices:
- en-male (Piper engine)
- tw-asante (Sherpa-ONNX engine)

Configuration fields include ID, NAME, LANG, GENDER, ENGINE, MODEL, VOCODER, TOKENS, SAMPLE_RATE, OFFLINE flag, SOURCE, and LICENSE.

```mermaid
classDiagram
class PrimeVoice {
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
class TTSLib {
+prime_voice_find(dir, lang, gender, out) int
+prime_voice_list_json(dir, out, cap) int
}
PrimeVoice <.. TTSLib : "populated by"
```

**Diagram sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:32-120](file://system/lib/tts.c#L32-L120)

**Section sources**
- [tts.h:1-33](file://system/include/prime/tts.h#L1-L33)
- [tts.c:1-195](file://system/lib/tts.c#L1-L195)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

### Runtime Resource Allocation
- Threads: Auto-detected from system cores, clamped between 1 and 64.
- Context window: Minimum 16, maximum 131072.
- Memory: GGUF file mapped read-only; tensors bound to offsets within the mapped region. Inference state allocates KV cache, buffers for attention, FFN, and RoPE tables.
- Quantization: Supports F32, Q4_K, Q5_K, Q6_K; embedding and feed-forward dimensions must be multiples of 256 for K-quants.

**Section sources**
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)
- [gguf-ai-model-runner.c:1635-1658](file://system/daemons/gguf-ai-model-runner.c#L1635-L1658)
- [gguf-ai-model-runner.c:1763-1771](file://system/daemons/gguf-ai-model-runner.c#L1763-L1771)

## Dependency Analysis
The runner depends on:
- GGUF files located under /sdcard/PrimeOS/models/...
- Model registry for metadata and paths
- Platform configuration for runner path and voice settings
- TTS library for voice discovery and JSON listing

```mermaid
graph LR
PRIMECONF["prime.conf"] --> RUNNER["gguf-ai-model-runner.c"]
MODELSJSON["models.json"] --> RUNNER
RUNNER --> PHI4["Phi-4 GGUF"]
RUNNER --> MINIS["Ministral GGUF"]
TTS_LIB["tts.c"] --> VOICESJSON["voices.json"]
TTS_LIB --> ENCONF["en-male/voice.conf"]
TTS_LIB --> TWCONF["tw-asante/voice.conf"]
```

**Diagram sources**
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [gguf-ai-model-runner.c:33-37](file://system/daemons/gguf-ai-model-runner.c#L33-L37)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

**Section sources**
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [gguf-ai-model-runner.c:33-37](file://system/daemons/gguf-ai-model-runner.c#L33-L37)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)

## Performance Considerations
- CPU-only inference: No external libraries or network dependencies; optimized for mobile CPUs.
- Quantization: Q4_K/Q5_K/Q6_K reduce memory bandwidth and improve throughput; embedding and FFN dimensions must align to 256 for K-quants.
- Thread pooling: Reuses worker threads to avoid startup overhead; scales up to 64 threads.
- RoPE caching: Precomputes cos/sin tables once per session to avoid repeated trigonometric calls.
- Context sizing: Larger contexts increase KV cache memory; balance between context length and available RAM.
- Top-p and temperature: Adjusting these can trade off quality vs. speed; greedy decoding (temp=0) is fastest.

GPU acceleration:
- Not implemented in this runner; it is designed for CPU inference without external libraries. If GPU backends are added later, they would require additional dependencies and build changes.

Mobile memory constraints:
- Models declare expected RAM usage (e.g., ~2.1–2.6 GB). Ensure sufficient free memory before launching.
- Reduce context size if encountering out-of-memory errors.

**Section sources**
- [gguf-ai-model-runner.c:197-384](file://system/daemons/gguf-ai-model-runner.c#L197-L384)
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)
- [gguf-ai-model-runner.c:1600-1658](file://system/daemons/gguf-ai-model-runner.c#L1600-L1658)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)

## Troubleshooting Guide
Common issues and resolutions:
- Cannot open model file: Verify path exists and is readable; check default paths in runner and ensure GGUF files are present under /sdcard/PrimeOS/models/.
- Unsupported GGUF version: Only GGUF v2/v3 supported; ensure models are exported correctly.
- Missing tokenizer vocabulary: GGUF must include tokenizer.ggml.tokens; otherwise loader fails.
- Embedding/FFN dimension mismatch: For K-quants, n_embd and n_ff must be multiples of 256.
- Prompt too long: Context size exceeded; reduce -c/--ctx or shorten prompt.
- Empty prompt: Ensure non-empty input; interactive mode requires valid lines.
- Out of memory during inference: Lower context size or use smaller models; verify available RAM matches model declarations.

Debugging tips:
- Use --info to print model details and confirm architecture and dimensions.
- Enable verbose mode when running prompts to see token counts and timing.
- Check voice readiness via TTS JSON listing; ensure model files exist and are larger than minimal threshold.

Security and privacy:
- Local execution: No network access required for inference; data stays on-device.
- Access levels: Models configured with full OS access; restrict usage to trusted operators.
- Privacy note: Zero frames or microphone recordings leave the device unless explicitly saved by the operator.

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:1660-1676](file://system/daemons/gguf-ai-model-runner.c#L1660-L1676)
- [models.json:5-34](file://system/share/prime/models/models.json#L5-L34)

## Conclusion
The gguf-ai-model-runner provides a robust, offline-capable inference engine for GGUF models on Prime Harmattan OS. It supports Phi-4-mini-instruct and Ministral-3-3B-Instruct with efficient CPU execution, quantization, and threading. The model registry and TTS integration enable seamless discovery and voice synthesis for English and Twi. With careful context sizing and quantization choices, the system delivers practical performance on mobile devices while maintaining strong privacy guarantees.

## Appendices

### Model Installation Procedures
- Place GGUF files at the paths declared in models.json:
  - Phi-4-mini-instruct: /sdcard/PrimeOS/models/phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf
  - Ministral-3-3B-Instruct: /sdcard/PrimeOS/models/ministral-3-3b-instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf
- Ensure voice assets are installed under /usr/share/prime/voices/<id>/ with corresponding voice.conf files.
- Confirm runner binary path in prime.conf points to /usr/bin/gguf-ai-model-runner.

Compatibility Requirements:
- GGUF v2/v3 format
- Supported architectures: phi3 (Phi-4-mini-instruct), mistral3 (Ministral-3-3B-Instruct)
- Quantizations: F32, Q4_K, Q5_K, Q6_K
- CPU-only execution; no external libraries required

Multi-Language Support:
- English voice: en-male (Piper)
- Twi voice: tw-asante (Sherpa-ONNX)

Runtime Options:
- --info: Print model details
- -p/--prompt TEXT: Generate from prompt
- -n/--tokens N: Number of tokens to generate
- -c/--ctx N: Context size
- -t/--temp F: Temperature
- --top-p F: Top-p filtering
- --threads N: CPU threads
- -i/--interactive: Chat loop

**Section sources**
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)
- [gguf-ai-model-runner.c:1680-1756](file://system/daemons/gguf-ai-model-runner.c#L1680-L1756)
- [voices.json:1-46](file://system/share/prime/voices/voices.json#L1-L46)
- [voice.conf (en-male):1-14](file://system/share/prime/voices/en-male/voice.conf#L1-L14)
- [voice.conf (tw-asante):1-16](file://system/share/prime/voices/tw-asante/voice.conf#L1-L16)
- [prime.conf:16-71](file://system/etc/prime/prime.conf#L16-L71)