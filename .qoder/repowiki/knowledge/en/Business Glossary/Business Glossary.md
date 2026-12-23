---
kind: business_term
name: Business Glossary
category: business_term
scope:
    - '**'
---

### Prime Operator
- Definition：The human-in-the-loop approval flow presented by the Prime Firewall panel. Every app packet and third-party DNS request passes through it; the operator chooses Allow or Block, and allowed hosts are recorded in `operator_allowed_v4` / `operator_allowed_v6`.
- Aliases：Operator prompt、operator

### cyberface
- Definition：The animated avatar portrait used by the Prime Assistant pop-up. Currently a static JPG (`cyberface-male.jpg` / `cyberface-female.jpg`) with a procedural mouth; the codebase now supports overlaying `cyberface-*.webp`/`.gif` (via `AnimatedImage`) and `cyberface-*.mp4`/`.webm` (via `Video`) for lip-synced talking, falling back to the still when no media asset exists.
- Aliases：cyberface image、avatar portrait

### Prime-E
- Definition：The audiovisual interaction module paired with Prime-1. It handles facial expression, gaze, lip-sync, camera vision, and the real-time voice pipeline, and is registered in `models.json` as `multimodal_fusion.id = "prime-e"` with modalities `audio-in`, `audio-out`, `vision-camera`, `cyberface-expression`, `lip-sync`.
- Aliases：prime-e、audiovisual module

### Prime-1
- Definition：The default 3.2B Q4_0 GGUF model (1.9 GB, ~24 tok/s, 8192 ctx) shipped as part of the multimodal fusion bundle. Its file path is `/sdcard/PrimeOS/models/prime-1/prime-1-3.2b-q4_0.gguf` and it pairs with the Prime-E audiovisual module.
- Aliases：prime1、default model

### Prime Firewall modes
- Definition：Four policy levels controlling how app packets and DNS requests are handled: **Strict** (operator approves every request), **Balanced** (open apps auto-allowed; closed-app requests shown for operator decision), **Audit** (open apps allowed and logged; Messages/Mail not auto-allowed), **Panic** (all DNS and packets blocked). Set via `prime-firewall mode <mode>` or `prime-ctl firewall-mode <mode>`.
- Aliases：firewall mode、strict、balanced、audit、panic

### Prime Shell
- Definition：The MeeGo Harmattan 1.2-inspired Qt6/QML Wayland shell that provides the signature 3-pane swipe home (Events feed, Applications Launcher, Open Applications switcher), edge-swipe multitasking, and pull-down Status Bar with quick toggles and the live Prime Firewall status pill.
- Aliases：MeeGo Harmattan 1.2 UI、shell

### Play Store Sandbox
- Definition：A toggle in Settings → Android Runtime that switches Prime Firewall's Google policy to scoped Play Store/GMS connectivity, allowing sign-in and app downloads while keeping all other big-company tracking and third-party DNS blocked. Enabled via `prime-android-setup enable-play-services`.
- Aliases：play services sandbox、GMS sandbox

### prime-dualboot
- Definition：The dual-boot helper installed at `/usr/bin/prime-dualboot`. Commands: `detect`, `install`, `next prime|android`, `boot`, `status`, `recover`. It preserves the stock boot image and uses a restart hook (Magisk/KernelSU `service.d` or Termux:Boot with proot); the boot menu offers Prime Harmattan OS, Android, Recovery, and Power off, and Android starts in safe mode after 3 failed Prime Harmattan OS boots.
- Aliases：dualboot、prime-dualboot detect/install/boot/status/recover

### operator_allowed_v4 / operator_allowed_v6
- Definition：Persistent allow-lists written by the firewall when the Prime Operator explicitly allows a host. They are consulted so subsequent traffic to those hosts bypasses the operator prompt.
- Aliases：operator allowlist、allowed hosts

### voice.conf / voices.json
- Definition：Voice registry metadata. Each voice directory (`en-male`, `tw-asante`) contains a `voice.conf` describing the engine, model, and language, plus a `voices.json` listing all installed voices with sizes and SHA256 hashes. Discovered by `libprime-tts` and surfaced via `prime-ctl voices list | voices find <lang> <gender>`.
- Aliases：voice registry、voice manifest
