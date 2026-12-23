---
kind: external_dependency
name: CPU-only GGUF Inference Runner (Phi-4 & Ministral)
slug: gguf-ai-model-runner
category: external_dependency
category_hints:
    - sdk_real_api
scope:
    - '**'
---

`/usr/bin/gguf-ai-model-runner` (symlink `prime-aos` kept) loads GGUF files and runs them on CPU with no extra libraries. Supports Phi-4-mini-instruct (`phi3` architecture) and Ministral-3-3B-Instruct (`mistral3`), with GPT-2 BPE tokenization and F32/Q4_K/Q5_K/Q6_K quantizations. Uses a precomputed RoPE cos/sin table. Model discovery is driven by `system/share/prime/models/models.json` (`models.json` lists `prime1`, `phi4`, `ministral` with their file paths, SHA256, context size, RAM, and quant). On phones models live under `/sdcard/PrimeOS/models/...`.