---
kind: external_dependency
name: Offline Sherpa-ONNX TTS for Asante Twi
slug: sherpa-onnx-tts
category: external_dependency
category_hints:
    - sdk_real_api
scope:
    - '**'
---

Asante Twi voice (`tw-asante`, nano-twi sherpa-onnx) is served by `system/usr/bin/prime-voice-sherpa`, wrapping the bundled `sherpa-onnx-offline-tts` binary plus its libs from `system/lib/prime/voice-runtime/<arch>/sherpa-onnx/`. Manifests live in `system/share/prime/voices/tw-asante/voice.conf` and `voices.json`. The combined voice runtime manifest is `system/lib/prime/voice-runtime/runtime.json`.