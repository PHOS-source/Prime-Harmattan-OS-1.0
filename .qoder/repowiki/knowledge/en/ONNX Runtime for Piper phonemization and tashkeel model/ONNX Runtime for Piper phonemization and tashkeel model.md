---
kind: external_dependency
name: ONNX Runtime for Piper phonemization and tashkeel model
slug: onnx-runtime
category: external_dependency
category_hints:
    - client_constraint
scope:
    - '**'
---

Bundled as `libonnxruntime.so` (v1.14.1) and `libtashkeel_model.ort` under both `aarch64/piper/` and `x86_64/piper/`. Used by the Piper TTS pipeline for phonemization and Arabic diacritics handling; no network access needed at runtime.