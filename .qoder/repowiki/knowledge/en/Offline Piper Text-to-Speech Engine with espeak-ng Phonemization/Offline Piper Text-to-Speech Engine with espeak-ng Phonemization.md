---
kind: external_dependency
name: Offline Piper Text-to-Speech Engine with espeak-ng Phonemization
slug: piper-tts
category: external_dependency
category_hints:
    - sdk_real_api
scope:
    - '**'
---

English male voice (`en-male`, Piper `en_US-ryan-high`) is served by `system/usr/bin/prime-voice-piper`, which wraps the bundled Piper binary plus `libespeak-ng.so` and `libpiper_phonemize.so` from `system/lib/prime/voice-runtime/<arch>/piper/`. Voice manifests live in `system/share/prime/voices/en-male/voice.conf` and `voices.json`; the registry is exposed via `libprime-tts` (`voices list | voices find en male`). Models are downloaded by `scripts/fetch-voices.sh` and installed to `/usr/share/prime/voices`.