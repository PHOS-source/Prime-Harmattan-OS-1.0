---
kind: external_dependency
name: Waydroid Containerized Android Runtime over binderfs + Wayland
slug: waydroid
category: external_dependency
category_hints:
    - framework_behavior
scope:
    - '**'
---

Android apps (API 24–37) run inside a Waydroid container providing AOSP/LineageOS ART over Linux `binderfs` + Wayland. Integration points: `android-runtime/prime-apk-convert`, `prime-apk-installer`, `prime-device-detect.sh`, `prime-android-setup.sh`, `prime-runtime-setup.sh`, and device profiles under `android-runtime/device-profiles/` (`generic-arm64-gki.conf`, `google-pixel.conf`, `motorola-signature-27.conf`). APKs are placed under `APKs/` and installed via `prime-pkg-installer install <path>`.