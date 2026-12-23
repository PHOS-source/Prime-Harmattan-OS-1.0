# AI Model Runner

<cite>
**Referenced Files in This Document**
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [models.json](file://system/share/prime/models/models.json)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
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
This document describes the gguf-ai-model-runner daemon that executes offline GGUF-based AI models locally on Prime Harmattan OS. It explains model loading, caching, memory management, inference execution, and integration with Phi-4-mini-instruct and Ministral-3-3B-Instruct models. It also covers model metadata handling via a local registry, configuration options for parameters and resource limits, security sandboxing, invocation examples, error handling, and optimization strategies for ARM64 mobile devices.

## Project Structure
The runner is implemented as a single C daemon with an embedded tokenizer, dequantization kernels, transformer inference, sampling, and CLI. Model metadata and discovery are provided by a JSON registry. Security policies are defined in a sandbox configuration file.

```mermaid
graph TB
subgraph "Prime Harmattan OS"
A["gguf-ai-model-runner<br/>CPU-only GGUF runtime"]
B["models.json<br/>Model registry"]
C["GGUF files<br/>Phi-4 / Ministral"]
D["Sandbox policy<br/>sandbox.conf"]
end
A --> B
A --> C
A -. respects .-> D
```

**Diagram sources**
- [gguf-ai-model-runner.c:1-18](file://system/daemons/gguf-ai-model-runner.c#L1-L18)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

**Section sources**
- [gguf-ai-model-runner.c:1-18](file://system/daemons/gguf-ai-model-runner.c#L1-L18)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

## Core Components
- GGUF loader and metadata parser: reads header, KV pairs, tensors, tokenizer vocabulary, merges, and architecture-specific fields.
- Tokenizer: GPT-2 byte-level BPE with special token handling for both architectures.
- Inference engine: RMSNorm, attention (with fused or separate Q/K/V), FFN (fused gate/up or separate), RoPE, KV cache, logits generation.
- Sampling: temperature, top-p, repeat penalty, selectable-token filtering.
- Concurrency: persistent thread pool for matrix-vector operations.
- CLI: info, prompt, interactive chat, parameter tuning, thread control.

Key responsibilities and behaviors are implemented within the runner source. The model registry provides human-readable metadata and paths used by higher layers to discover models.

**Section sources**
- [gguf-ai-model-runner.c:39-108](file://system/daemons/gguf-ai-model-runner.c#L39-L108)
- [gguf-ai-model-runner.c:532-936](file://system/daemons/gguf-ai-model-runner.c#L532-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1658](file://system/daemons/gguf-ai-model-runner.c#L1219-L1658)
- [gguf-ai-model-runner.c:1660-1820](file://system/daemons/gguf-ai-model-runner.c#L1660-L1820)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)

## Architecture Overview
The runner performs CPU-only inference without external libraries or network access. It maps the GGUF file into memory, parses metadata, builds a tokenizer index, caches layer tensors, and runs a transformer loop with RoPE and KV cache.

```mermaid
sequenceDiagram
participant User as "Operator / Caller"
participant Runner as "gguf-ai-model-runner"
participant FS as "Filesystem"
participant GGUF as "GGUF File"
participant Reg as "models.json"
participant SB as "Sandbox Policy"
User->>Runner : Start with model path or default
Runner->>Reg : Read model metadata (optional)
Runner->>FS : Open GGUF file
FS-->>Runner : File descriptor
Runner->>GGUF : mmap + parse header/tensors/tokenizer
GGUF-->>Runner : Metadata, vocab, merges, tensors
Runner->>Runner : Build vocab hash tables, layer bindings
User->>Runner : Prompt / interactive input
Runner->>Runner : Tokenize, build RoPE table
Runner->>Runner : Forward pass per token (attention + FFN)
Runner->>User : Stream tokens until stop condition
Note over SB,Runner : Sandbox policy applies at process level
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:1504-1597](file://system/daemons/gguf-ai-model-runner.c#L1504-L1597)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

## Detailed Component Analysis

### GGUF Loader and Metadata Handling
- Validates GGUF magic and version range.
- Parses KV metadata including architecture, context length, embedding size, feed-forward size, head counts, rotary dimensions, RMS epsilon, rope scaling factors, BOS/EOS IDs, and tokenizer flags.
- Reads tensor list, computes data offset alignment, binds tensor pointers, and validates required tensors.
- Detects architecture (phi3 vs mistral3) and sets fused vs separate attention and FFN layouts accordingly.
- Loads tokenizer vocabulary and merges into open-address hash tables for fast lookup.

```mermaid
flowchart TD
Start(["Load GGUF"]) --> CheckMagic["Check 'GGUF' magic and version"]
CheckMagic --> ParseKV["Parse KV metadata"]
ParseKV --> Arch{"Architecture?"}
Arch --> |phi3| SetPhi["Set phi3 layout"]
Arch --> |mistral3| SetMistral["Set mistral3 layout"]
SetPhi --> Tensors["Read tensor list and align data"]
SetMistral --> Tensors
Tensors --> Bind["Bind tensors and validate required names"]
Bind --> Vocab["Load tokenizer.ggml.tokens and merges"]
Vocab --> Index["Build vocab and merge hash tables"]
Index --> Done(["Ready for inference"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

### Tokenizer (GPT-2 Byte-Level BPE)
- Implements UTF-8 codepoint handling, pre-tokenizer categories (letters, digits, spaces, punctuation).
- Special token passthrough for Ministral bracket tokens.
- Encodes chunks into pieces, merges using rank table, then resolves tokens via vocab hash.
- Supports verbose mode for diagnostics.

```mermaid
flowchart TD
Input["UTF-8 text"] --> Split["Pre-tokenize into runs"]
Split --> Encode["Byte-level encode to pieces"]
Encode --> Merge["Apply BPE merges by rank"]
Merge --> Lookup["Lookup tokens in vocab hash"]
Lookup --> Tokens["Token IDs"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)

**Section sources**
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)

### Inference Engine and Memory Management
- State buffers include KV cache, per-layer scratch buffers, RoPE cos/sin tables, and reusable allocations to avoid per-token mallocs.
- Attention supports fused QKV or separate Q/K/V; uses grouped-query attention where applicable.
- FFN supports fused gate/up or separate gate and up tensors.
- RoPE table built once per state with capped context length to limit memory.
- Thread pool performs parallel matvec_row across output rows.

```mermaid
classDiagram
class model_t {
+arch
+model_name
+is_mistral
+n_embd
+n_ff
+n_layers
+n_head
+n_head_kv
+rot_dim
+head_dim
+kv_head_dim
+q_dim
+kv_dim
+n_ctx_train
+n_ctx_orig
+sliding_window
+rms_eps
+rope_freq_base
+attn_factor
+rope_yarn_factor
+rope_beta_fast
+rope_beta_slow
+bos_id
+eos_id
+unk_id
+add_bos
+add_eos
+tokens
+token_type
+n_vocab
+vocab_slots
+merge_keys
+merge_rank
+tok_embd
+out_norm
+rope_short_t
+rope_long_t
}
class layer_t {
+attn_norm
+attn_qkv
+attn_out
+attn_q
+attn_k
+attn_v
+ffn_norm
+ffn_up
+ffn_down
+ffn_gate
+fused_qkv
}
class state_t {
+m
+n_ctx
+head_dim
+kv_dim
+q_dim
+kv
+x
+xb
+xn
+q
+att
+gate
+gate_raw
+out
+probs
+qkv_buf
+scores
+gu_buf
+rope_cos
+rope_sin
+rope_half
+rope_cap
}
model_t "1" o--> "*" layer_t : "layers"
state_t "1" --> "1" model_t : "uses"
```

**Diagram sources**
- [gguf-ai-model-runner.c:49-108](file://system/daemons/gguf-ai-model-runner.c#L49-L108)
- [gguf-ai-model-runner.c:1221-1232](file://system/daemons/gguf-ai-model-runner.c#L1221-L1232)

**Section sources**
- [gguf-ai-model-runner.c:1219-1658](file://system/daemons/gguf-ai-model-runner.c#L1219-L1658)

### Sampling and Generation Loop
- Temperature scaling, softmax, top-p cutoff, repeat penalty on recent tokens.
- Selectable token filter excludes padding, reserved, unused, and bracket tokens.
- Generation stops at EOS or turn markers depending on architecture.
- Timing metrics for prompt and generation phases.

```mermaid
flowchart TD
Logits["Logits from last token"] --> Filter["Filter non-selectable tokens"]
Filter --> Scale["Scale by temperature"]
Scale --> TopP{"Top-p < 1.0?"}
TopP --> |Yes| Cutoff["Cutoff low-prob tokens"]
TopP --> |No| Sample["Sample from distribution"]
Cutoff --> Sample
Sample --> Stop{"EOS or turn marker?"}
Stop --> |No| Emit["Emit token piece"]
Emit --> Update["Update recent tokens and position"]
Update --> Next["Next forward pass"]
Stop --> |Yes| End(["End generation"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:1395-1597](file://system/daemons/gguf-ai-model-runner.c#L1395-L1597)

**Section sources**
- [gguf-ai-model-runner.c:1395-1597](file://system/daemons/gguf-ai-model-runner.c#L1395-L1597)

### Integration with Phi-4-mini-instruct and Ministral-3-3B-Instruct
- Architecture detection sets fused vs separate attention and FFN layouts.
- Chat templates differ: Phi-4 uses system/user/assistant tags; Ministral uses bracket tokens.
- Context lengths and KV heads vary per model; defaults and overrides come from GGUF metadata.
- Registry entries provide human-readable metadata, quantization, context, RAM estimates, and file paths.

```mermaid
flowchart TD
Meta["GGUF metadata"] --> Arch{"phi3 or mistral3?"}
Arch --> |phi3| Phi["Use Phi-4 chat template<br/>Fused attn_qkv / ffn_up"]
Arch --> |mistral3| Mis["Use Ministral bracket tokens<br/>Separate attn_q/k/v / ffn_gate"]
Phi --> Run["Run inference"]
Mis --> Run
```

**Diagram sources**
- [gguf-ai-model-runner.c:793-936](file://system/daemons/gguf-ai-model-runner.c#L793-L936)
- [gguf-ai-model-runner.c:1504-1597](file://system/daemons/gguf-ai-model-runner.c#L1504-L1597)
- [models.json:55-97](file://system/share/prime/models/models.json#L55-L97)

**Section sources**
- [gguf-ai-model-runner.c:793-936](file://system/daemons/gguf-ai-model-runner.c#L793-L936)
- [gguf-ai-model-runner.c:1504-1597](file://system/daemons/gguf-ai-model-runner.c#L1504-L1597)
- [models.json:55-97](file://system/share/prime/models/models.json#L55-L97)

### Model Registry and Discovery
- models.json lists available models with id, name, maker, parameters, quantization, context, RAM estimate, speed, size, file path, architecture, and optional checksum/source notes.
- Default selection and multimodal fusion metadata are included for broader system integration.
- The runner itself does not parse this JSON; it is intended for higher-level components to discover and select models.

```mermaid
erDiagram
MODEL_REGISTRY {
boolean ok
boolean offline
string default
object multimodal_fusion
array models
}
MODELS_ENTRY {
string id
string name
string maker
string params
string quant
int ctx
string ram
float speed_tokens_per_sec
string size
int bytes
string source_file
string file
string sha256_source
string runner
string architecture
string audiovisual_module
string access
string access_note
string voice_runtime
array generators
}
MODEL_REGISTRY ||--o{ MODELS_ENTRY : contains
```

**Diagram sources**
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)

**Section sources**
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)

### Configuration Options and Resource Limits
- CLI options allow setting prompt, raw mode, system prompt, number of generated tokens, context size, temperature, top-p, seed, and threads.
- Context size is clamped between minimum and maximum bounds.
- Threads default to online processors and are capped.
- Sandbox policy controls backend, seccomp mode, read-only root, shared directories, private tmp, no new privileges, memory high watermark, CPU weight, PID max, and environment stripping.

```mermaid
flowchart TD
CLI["CLI args"] --> Parse["Parse options"]
Parse --> Bounds["Clamp ctx and threads"]
Bounds --> Init["Initialize model and state"]
Init --> Run["Run prompt or interactive"]
Policy["sandbox.conf"] --> Runtime["Process-level constraints"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:1678-1820](file://system/daemons/gguf-ai-model-runner.c#L1678-L1820)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

**Section sources**
- [gguf-ai-model-runner.c:1678-1820](file://system/daemons/gguf-ai-model-runner.c#L1678-L1820)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

## Dependency Analysis
- Internal dependencies:
  - GGUF loader depends on tokenizer and tensor binding logic.
  - Inference depends on tokenizer outputs, RoPE table, and KV cache.
  - Sampling depends on logits and selectable-token filters.
  - Threading depends on a persistent worker pool.
- External dependencies:
  - POSIX threading and memory mapping.
  - No external ML libraries or network calls.

```mermaid
graph LR
Load["GGUF Loader"] --> Token["Tokenizer"]
Load --> Layers["Layer Tensor Binding"]
Token --> Gen["Generation Loop"]
Layers --> Gen
Gen --> Sample["Sampling"]
Gen --> Pool["Thread Pool"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:532-936](file://system/daemons/gguf-ai-model-runner.c#L532-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1658](file://system/daemons/gguf-ai-model-runner.c#L1219-L1658)

**Section sources**
- [gguf-ai-model-runner.c:532-936](file://system/daemons/gguf-ai-model-runner.c#L532-L936)
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)
- [gguf-ai-model-runner.c:1219-1658](file://system/daemons/gguf-ai-model-runner.c#L1219-L1658)

## Performance Considerations
- Dequantization and dot products are fused to reduce memory traffic.
- RoPE cos/sin table is computed once per state to avoid repeated trigonometric calls.
- Reusable scratch buffers eliminate per-token allocations.
- Persistent thread pool reduces thread creation overhead.
- Context size and thread count should be tuned for ARM64 devices; large contexts increase KV cache memory usage.
- Quantized formats (Q4_K, Q5_K, Q6_K) reduce memory footprint while maintaining acceptable quality.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Unsupported GGUF version or missing magic: ensure the file is a valid GGUF v2/v3 file produced by compatible tooling.
- Missing tokenizer vocabulary: the model must include tokenizer.ggml.tokens as strings.
- Unsupported tokenizer model: only gpt2-style tokenizer is supported.
- Missing dimensions or tensors: embedding width, feed-forward size, and required layer tensors must be present.
- Embedding/feed-forward sizes not multiples of block size: Q4_K/Q5_K/Q6_K require specific alignments.
- Prompt too long for context: reduce context size or shorten prompts.
- Empty prompt: ensure non-empty input before running.
- Out-of-memory during load or state initialization: lower context size, use smaller quantization, or reduce threads.
- Unknown CLI option: verify argument spelling and values.

Operational tips:
- Use --info to inspect model metadata before running prompts.
- Adjust --threads based on device cores; cap at 64.
- Tune --temp and --top-p for desired creativity versus determinism.
- For Ministral, ensure bracket tokens are present if using special formatting.

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:1504-1597](file://system/daemons/gguf-ai-model-runner.c#L1504-L1597)
- [gguf-ai-model-runner.c:1678-1820](file://system/daemons/gguf-ai-model-runner.c#L1678-L1820)

## Conclusion
The gguf-ai-model-runner provides a compact, offline-capable CPU inference engine for GGUF models on Prime Harmattan OS. It supports Phi-4-mini-instruct and Ministral-3-3B-Instruct with robust metadata parsing, efficient dequantization, optimized inference loops, and configurable sampling. Combined with a local model registry and sandbox policy, it offers a secure and performant foundation for mobile deployments on ARM64 devices. Proper tuning of context size, threads, and quantization ensures reliable operation under memory constraints.

[No sources needed since this section summarizes without analyzing specific files]