# AI Model Runner (GGUF)

<cite>
**Referenced Files in This Document**
- [gguf-ai-model-runner.c](file://system/daemons/gguf-ai-model-runner.c)
- [models.json](file://system/share/prime/models/models.json)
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
This document describes the GGUF AI model runner daemon that performs offline CPU inference for Phi-4-mini-instruct and Ministral-3-3B-Instruct models stored in GGUF format. It explains how the runner loads models, dequantizes Q4_K, Q5_K, and Q6_K tensors, handles both phi3 and mistral3 transformer architectures, integrates a GPT-2 byte-level BPE tokenizer, and uses a persistent worker pool for parallel matrix operations. It also covers command-line usage, supported parameters, performance tuning options, and troubleshooting guidance for model compatibility and resource constraints.

## Project Structure
The runner is implemented as a single C daemon with no external runtime dependencies beyond standard POSIX libraries. Model metadata for Prime OS integration is provided by a JSON manifest.

```mermaid
graph TB
A["gguf-ai-model-runner.c<br/>Daemon entrypoint"] --> B["load_model()<br/>Parse GGUF header, KV, tensors"]
A --> C["tokenize()<br/>GPT-2 byte-level BPE"]
A --> D["forward_token()<br/>Embedding + layers"]
D --> E["layer_forward()<br/>Attention + FFN"]
E --> F["matvec_par()<br/>Persistent thread pool"]
F --> G["dequant_* / dot_*<br/>Q4_K/Q5_K/Q6_K fused ops"]
A --> H["CLI main()<br/>Options parsing"]
I["models.json<br/>Model registry"] --> A
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:1019-1205](file://system/daemons/gguf-ai-model-runner.c#L1019-L1205)
- [gguf-ai-model-runner.c:1268-1393](file://system/daemons/gguf-ai-model-runner.c#L1268-L1393)
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)
- [gguf-ai-model-runner.c:210-384](file://system/daemons/gguf-ai-model-runner.c#L210-L384)
- [gguf-ai-model-runner.c:1701-1819](file://system/daemons/gguf-ai-model-runner.c#L1701-L1819)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)

**Section sources**
- [gguf-ai-model-runner.c:1-116](file://system/daemons/gguf-ai-model-runner.c#L1-L116)
- [models.json:1-100](file://system/share/prime/models/models.json#L1-L100)

## Core Components
- GGUF loader: Parses GGUF v2/v3 headers, KV metadata, tensor info, and binds tensor data via memory mapping.
- Tensor dequantization: Implements block-wise dequantization for Q4_K, Q5_K, Q6_K and fused dequant-and-dot kernels to reduce memory traffic.
- Transformer engine: Handles phi3 and mistral3 architectures, including fused or separate attention Q/K/V and fused or separate FFN gate/up/down weights.
- Tokenizer: GPT-2 byte-level BPE with pre-tokenization rules and merge table lookup.
- Inference loop: Embedding, RoPE, attention, FFN, sampling, and generation with context management.
- Parallel execution: Persistent pthread worker pool for matrix-vector operations across threads.
- CLI: Options for prompt, tokens, context size, temperature, top-p, seed, threads, interactive mode, and info display.

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:210-384](file://system/daemons/gguf-ai-model-runner.c#L210-L384)
- [gguf-ai-model-runner.c:1268-1393](file://system/daemons/gguf-ai-model-runner.c#L1268-L1393)
- [gguf-ai-model-runner.c:1019-1205](file://system/daemons/gguf-ai-model-runner.c#L1019-L1205)
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)
- [gguf-ai-model-runner.c:1701-1819](file://system/daemons/gguf-ai-model-runner.c#L1701-L1819)

## Architecture Overview
The runner follows a layered architecture:
- Data layer: GGUF file mapped into memory; tensors referenced by offsets.
- Model layer: Metadata parsed from KV fields; tensors bound to structures; rope factors loaded.
- Tokenization layer: Byte-level BPE with merges and vocabulary hash tables.
- Inference layer: Embedding, RMSNorm, attention with RoPE, FFN, output normalization, logits.
- Execution layer: Persistent thread pool dispatches row-wise matmul tasks.
- CLI layer: Argument parsing, default model discovery, and user interaction modes.

```mermaid
sequenceDiagram
participant User as "User"
participant CLI as "main()"
participant Loader as "load_model()"
participant Tok as "tokenize()"
participant Engine as "forward_token()/layer_forward()"
participant Pool as "matvec_par()"
participant Deq as "dequant/dot kernels"
User->>CLI : Run with options
CLI->>Loader : Open and map GGUF, parse KV/tensors
Loader-->>CLI : model_t ready
CLI->>Tok : Encode prompt
Tok-->>CLI : token IDs
CLI->>Engine : For each token, forward()
Engine->>Pool : matvec(tensor, x, out)
Pool->>Deq : Block dequant + dot per row
Deq-->>Pool : partial sums
Pool-->>Engine : row results
Engine-->>CLI : logits/sampling/output
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)
- [gguf-ai-model-runner.c:1019-1205](file://system/daemons/gguf-ai-model-runner.c#L1019-L1205)
- [gguf-ai-model-runner.c:1268-1393](file://system/daemons/gguf-ai-model-runner.c#L1268-L1393)
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)
- [gguf-ai-model-runner.c:210-384](file://system/daemons/gguf-ai-model-runner.c#L210-L384)
- [gguf-ai-model-runner.c:1701-1819](file://system/daemons/gguf-ai-model-runner.c#L1701-L1819)

## Detailed Component Analysis

### GGUF Loader and Memory Mapping
- Opens the model file, obtains its size, and maps it read-only using mmap for efficient loading without copying.
- Validates the GGUF magic and version, reads KV pairs, and extracts architecture-specific fields for phi3 and mistral3.
- Reads tensor metadata (name, dimensions, type, offset), computes aligned data offset, and binds tensor pointers to the mapped region.
- Validates required dimensions and ensures embedding/feed-forward sizes are multiples of 256 for K-quants.

```mermaid
flowchart TD
Start(["Open GGUF"]) --> Map["mmap(file)"]
Map --> Header{"Magic 'GGUF'?"}
Header --> |No| Error["die('not a GGUF file')"]
Header --> |Yes| ReadKV["Read KV fields"]
ReadKV --> Arch{"arch == phi3 or mistral3?"}
Arch --> |No| Error2["die('unsupported arch')"]
Arch --> |Yes| Tensors["Read tensor info"]
Tensors --> Align["Compute data_off (32-byte align)"]
Align --> Bind["Bind tensor.data = base + data_off + offset"]
Bind --> Validate["Validate dims & quant alignment"]
Validate --> Done(["model_t ready"])
```

**Diagram sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

**Section sources**
- [gguf-ai-model-runner.c:596-936](file://system/daemons/gguf-ai-model-runner.c#L596-L936)

### Tensor Dequantization and Fused Dot Products
- Implements block-wise dequantization for Q4_K, Q5_K, Q6_K following llama.cpp layouts.
- Provides fused dequant-and-dot functions that compute one block’s contribution directly against input x, avoiding temporary buffers and reducing memory bandwidth.
- row_bytes calculates per-row storage based on tensor type; matvec_row selects the correct kernel path.

```mermaid
flowchart TD
Entry(["matvec_row(t,row,x,out)"]) --> Type{"t.type"}
Type --> |F32| F32Path["Direct float multiply-accumulate"]
Type --> |Q4_K| Q4Path["dot_q4_k_block per block"]
Type --> |Q5_K| Q5Path["dot_q5_k_block per block"]
Type --> |Q6_K| Q6Path["dot_q6_k_block per block"]
F32Path --> Out(["out[i]"])
Q4Path --> Out
Q5Path --> Out
Q6Path --> Out
```

**Diagram sources**
- [gguf-ai-model-runner.c:290-424](file://system/daemons/gguf-ai-model-runner.c#L290-L424)
- [gguf-ai-model-runner.c:210-384](file://system/daemons/gguf-ai-model-runner.c#L210-L384)

**Section sources**
- [gguf-ai-model-runner.c:210-384](file://system/daemons/gguf-ai-model-runner.c#L210-L384)
- [gguf-ai-model-runner.c:290-424](file://system/daemons/gguf-ai-model-runner.c#L290-L424)

### Transformer Engine: Phi-3 and Mistral-3
- Attention: Supports fused attn_qkv or separate attn_q/k/v tensors. Applies RMSNorm, RoPE on q/k, caches k/v per position, computes scaled dot-product attention with softmax, and projects through attn_out.
- Feed-forward: Supports fused ffn_up (gate+up) or separate ffn_gate/ffn_up/ffn_down. Uses RMSNorm, gating (SiLU-like), and down projection with residual connections.
- Architecture differences: phi3 uses fused patterns; mistral3 uses separate tensors and bracket special tokens during tokenization.

```mermaid
classDiagram
class model_t {
+char arch[32]
+uint32_t n_embd
+uint32_t n_ff
+uint32_t n_layers
+uint32_t n_head
+uint32_t n_head_kv
+uint32_t rot_dim
+tensor_t* tok_embd
+tensor_t* out_norm
+layer_t* layers
}
class layer_t {
+tensor_t* attn_norm
+tensor_t* attn_qkv
+tensor_t* attn_q
+tensor_t* attn_k
+tensor_t* attn_v
+tensor_t* attn_out
+tensor_t* ffn_norm
+tensor_t* ffn_up
+tensor_t* ffn_gate
+tensor_t* ffn_down
+int fused_qkv
}
class state_t {
+float* kv
+float* x
+float* xn
+float* q
+float* att
+float* gate
+float* out
+float* probs
+float* rope_cos
+float* rope_sin
}
model_t --> layer_t : "contains"
state_t --> model_t : "uses"
```

**Diagram sources**
- [gguf-ai-model-runner.c:49-103](file://system/daemons/gguf-ai-model-runner.c#L49-L103)
- [gguf-ai-model-runner.c:1221-1232](file://system/daemons/gguf-ai-model-runner.c#L1221-L1232)
- [gguf-ai-model-runner.c:1268-1393](file://system/daemons/gguf-ai-model-runner.c#L1268-L1393)

**Section sources**
- [gguf-ai-model-runner.c:1268-1393](file://system/daemons/gguf-ai-model-runner.c#L1268-L1393)

### GPT-2 Byte-Level BPE Tokenizer
- Builds a byte-to-codepoint map for GPT-2 style encoding.
- Pre-tokenizes text into runs (letters, digits, punctuation, whitespace) and encodes chunks into pieces, then applies BPE merges from the GGUF vocab.
- Special handling for mistral3 bracket tokens ([INST], [SYSTEM_PROMPT], etc.) and BOS/EOS insertion when configured.

```mermaid
flowchart TD
Input["UTF-8 text"] --> Split["Pre-tokenize runs"]
Split --> Encode["encode_chunk(): byte->codepoint, BPE merges"]
Encode --> Vocab["vocab_find() -> token id"]
Vocab --> Tokens["Token ID sequence"]
Tokens --> Mistral{"mistral3?"}
Mistral --> |Yes| Special["Insert bracket tokens if needed"]
Mistral --> |No| Next["Proceed"]
Special --> Next
Next --> Output["IDs for forward()"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)

**Section sources**
- [gguf-ai-model-runner.c:938-1205](file://system/daemons/gguf-ai-model-runner.c#L938-L1205)

### Persistent Worker Pool for Parallel Matrix Operations
- Creates a fixed-size pool of pthreads once; jobs are dispatched by splitting output rows across threads.
- Uses condition variables to wake workers and synchronize completion; avoids per-call thread creation overhead.
- Limits maximum threads to 64 and scales based on output dimension and requested thread count.

```mermaid
sequenceDiagram
participant Caller as "matvec_tensor()"
participant Pool as "matvec_par()"
participant W1 as "pool_worker(0)"
participant Wn as "pool_worker(n-1)"
Caller->>Pool : matvec_par(t, x, out, n_out)
Pool->>Pool : Determine nt, split ranges
Pool->>W1 : Signal job (row range)
Pool->>Wn : Signal job (row range)
W1-->>Pool : done_cnt++
Wn-->>Pool : done_cnt++
Pool->>Pool : Wait until done_cnt == nt
Pool-->>Caller : Return
```

**Diagram sources**
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)

**Section sources**
- [gguf-ai-model-runner.c:426-522](file://system/daemons/gguf-ai-model-runner.c#L426-L522)

### Command-Line Interface and Usage
Supported options include:
- --info: Print model details and exit.
- -p/--prompt TEXT: Provide a prompt (chat template applied unless --raw).
- --raw: Do not apply chat template.
- --system TEXT: System prompt for chat.
- -n/--tokens N: Number of generated tokens (default 128).
- -c/--ctx N: Context size (default 1024, clamped between 16 and 131072).
- -t/--temp F: Temperature (default 0.7; 0 = greedy).
- --top-p F: Top-p filtering (default 0.9).
- --seed N: Random seed (default 42).
- --threads/-j N: CPU threads (default all cores, capped at 64).
- -i/--interactive: Chat loop on stdin.
- -h/--help: Show help.

Default model paths fall back to local copies if system paths are unavailable.

```mermaid
flowchart TD
Start(["main(argc, argv)"]) --> Parse["Parse options"]
Parse --> Model{"model_path set?"}
Model --> |No| Defaults["Try DEFAULT_MODEL / LOCAL_MODEL / DEFAULT_MINISTRAL / LOCAL_MINISTRAL"]
Model --> |Yes| Load["load_model(model_path)"]
Defaults --> Load
Load --> Info{"--info?"}
Info --> |Yes| Print["print_info()"]
Info --> |No| Mode{"Mode"}
Mode --> |Interactive| Loop["Chat loop"]
Mode --> |Prompt| Run["run_prompt()"]
Mode --> |None| Help["Print info + hint"]
Print --> End(["Exit"])
Loop --> End
Run --> End
Help --> End
```

**Diagram sources**
- [gguf-ai-model-runner.c:1680-1819](file://system/daemons/gguf-ai-model-runner.c#L1680-L1819)

**Section sources**
- [gguf-ai-model-runner.c:1680-1819](file://system/daemons/gguf-ai-model-runner.c#L1680-L1819)

## Dependency Analysis
- The runner depends only on POSIX C libraries (pthread, sys/mman, stdio, math, time).
- No external ML libraries are linked; all GGUF parsing, tokenization, and inference are self-contained.
- Integration metadata for Prime OS is provided by models.json, which lists supported models, their architectures, quantization, context sizes, and expected RAM usage.

```mermaid
graph TB
R["gguf-ai-model-runner.c"] --> P["POSIX: pthread, mmap, stdio, math, time"]
M["models.json"] --> R
R --> GGUF["GGUF v2/v3 binary format"]
R --> Phi3["phi3 tensors"]
R --> Mistral["mistral3 tensors"]
```

**Diagram sources**
- [gguf-ai-model-runner.c:1-31](file://system/daemons/gguf-ai-model-runner.c#L1-L31)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)

**Section sources**
- [gguf-ai-model-runner.c:1-31](file://system/daemons/gguf-ai-model-runner.c#L1-L31)
- [models.json:35-97](file://system/share/prime/models/models.json#L35-L97)

## Performance Considerations
- Memory mapping reduces load time and avoids duplicating model data.
- Fused dequant-and-dot kernels minimize memory traffic by computing block contributions directly against inputs.
- Persistent worker pool eliminates repeated thread creation overhead for many small matrix operations.
- RoPE cos/sin tables are computed once and reused across tokens and layers.
- Sampling uses a sorted top-p approach to avoid O(n^2) scans over large vocabularies.
- Thread count can be tuned via --threads; defaults to available cores but caps at 64.
- Context size affects KV cache memory; keep within device limits (max 131072 enforced).

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Unsupported GGUF version: Ensure the file is GGUF v2 or v3.
- Missing architecture: Only phi3 and mistral3 are supported.
- Missing tokenizer vocabulary: GGUF must contain tokenizer.ggml.tokens as strings.
- Quantization alignment errors: Embedding and feed-forward dimensions must be multiples of 256 for Q4_K/Q5_K/Q6_K.
- Prompt too long: Reduce context size or shorten prompts; max context is 131072.
- Empty prompt: Ensure non-empty input after pre-tokenization.
- Resource constraints: Lower --threads, reduce --ctx, or use smaller models listed in models.json.

**Section sources**
- [gguf-ai-model-runner.c:612-617](file://system/daemons/gguf-ai-model-runner.c#L612-L617)
- [gguf-ai-model-runner.c:793-824](file://system/daemons/gguf-ai-model-runner.c#L793-L824)
- [gguf-ai-model-runner.c:1532-1541](file://system/daemons/gguf-ai-model-runner.c#L1532-L1541)
- [gguf-ai-model-runner.c:1768-1771](file://system/daemons/gguf-ai-model-runner.c#L1768-L1771)

## Conclusion
The GGUF AI model runner provides a compact, dependency-free solution for offline CPU inference of Phi-4-mini-instruct and Ministral-3-3B-Instruct models. It efficiently loads GGUF files, dequantizes K-quants, implements both phi3 and mistral3 transformer variants, integrates a GPT-2 byte-level BPE tokenizer, and leverages a persistent thread pool for fast matrix operations. With clear CLI options and robust error handling, it is suitable for constrained environments while offering tunable performance parameters.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Supported Models and Parameters
- Phi-4-mini-instruct (phi3): Q4_K_M, context up to 131072, ~2.4 GB, ~14 tok/s on reference hardware.
- Ministral-3-3B-Instruct (mistral3): Q4_K_M, context up to 262144, ~2.0 GB, ~16 tok/s on reference hardware.

These entries are defined in the model registry and guide deployment expectations.

**Section sources**
- [models.json:55-97](file://system/share/prime/models/models.json#L55-L97)