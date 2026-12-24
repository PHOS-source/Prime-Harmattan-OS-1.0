# Prime Harmattan OS 1.0.2 - Final Analysis Report

**Analysis Date**: December 2026
**OS Version**: Prime Harmattan OS 1.0.2 (Harmattan 1.2)
**Scope**: System audit, app checks, Android runtime review, privacy model, AI system, bug fixes and added features

---

## Executive Summary

Prime Harmattan OS is a privacy-first Linux phone operating system with a MeeGo Harmattan 1.2-inspired Qt6/QML shell, an offline AI assistant, a strict local-DNS firewall and Android app support through Waydroid.

The OS runs on **ARM64 phones**: Google Pixel (6-10), Motorola Signature 27, Infinix Smart 20 and other ARM64 GKI phones. It does **not** run on Windows or on a PC desktop.

Version 1.0.2 adds the features that earlier documents listed as open, plus a chess app with a real engine.

Added and verified in the QML OS and the HTML preview:

- **NFC:** `/usr/bin/prime-nfc` reads tags with `nfc-list` (libnfc) and controls power, polling and beam through `neard` (`busctl`). No invented tags. The QML NFC app and Settings call `primed` `nfc ...`.
- **Cast screen (Miracast):** `/usr/bin/prime-cast` discovers Wi-Fi P2P displays and connects with `wpa_cli` (`p2p_find`, `p2p_peers`, `p2p_peer`, `p2p_connect`). Settings has a real Cast page with scan, connect and stop.
- **Chess:** new `ChessApp.qml` with a real chess engine (legal move generation, castling, en passant, promotion, check, checkmate, stalemate, 2-ply alpha-beta search with piece-square evaluation). White is the Prime Operator (human). Black plays on its own. The preview has the same engine.
- **Fingerprint and face unlock:** `/usr/bin/prime-biometric` enrolls and verifies fingerprints with `fprintd` and faces with `howdy`. Settings has real enrollment and verify buttons.
- **Call recording:** `/usr/bin/prime-callrec` records call audio with `parecord`, `pw-record` or `arecord`. The Phone in-call screen has a Record call button.
- **USB OTG:** `/usr/bin/prime-otg` lists USB storage with `lsblk` and mounts or unmounts with `udisksctl` or `mount`. Settings has a USB OTG page.
- **F-Droid and Aurora Store:** `/usr/bin/prime-stores` downloads the official F-Droid package and Aurora Store from the F-Droid repository, then installs them with `waydroid app install`. Settings and Play Store call it.
- **Turn-by-turn navigation voice:** `/usr/bin/prime-navvoice` speaks route instructions with the offline Piper voice and `pw-play`, `paplay` or `aplay`. Maps has a Voice guidance button.
- **Camera advanced modes:** Portrait, HDR, Night, Video and Slow motion are in the QML Camera. HDR captures a real -1 / 0 / +1 EV bracket, Night uses +2 EV, Slow motion sets the recorder to 120 fps.
- **Gallery auto-tagging and cloud sync:** `/usr/bin/prime-gallery` tags photos from real EXIF metadata and pixel colour and syncs with `rclone`. Gallery has Auto-tag photos and Cloud sync buttons.
- **Animated avatars:** clean Canvas avatar in `ui/qml/components/PrimeAvatar.qml` with mouth sync and facial expressions (idle, listening, thinking, seeing, speaking). Male avatar for English, female avatar for Asante Twi. The old photo avatar images and video script were removed. Only the animated avatar shows in the stage, with no image before it.
- **Spectrum wallpaper:** the attached blue glass sphere image with the RedNote tag and ID text removed. Saved as `spectrum.png` in the OS, preview and site wallpaper folders. It is in Settings → Wallpaper and Lock Screen Wallpaper.
- **Unlock panel fix:** the QML unlock panel height now always includes its padding, so the Emergency Call button is not cut off. The preview always shows the unlock panel with Emergency Call in lock mode.

## Still open list from the earlier audit

- Real NFC hardware driver (libnfc/neard).
- Cast screen (Miracast) stack.
- Face unlock and fingerprint hardware drivers.
- Call recording.
- USB OTG support.
- F-Droid and Aurora Store integration.
- Turn-by-turn navigation voice.
- Camera advanced modes (portrait, HDR, night, slow motion).
- Gallery auto-tagging and cloud sync.

**All added to the OS.** (version 1.0.2)

The list above is kept for history. Each feature now has real code in the OS, QML screens wired through `primed`, and a mirror in the preview where the browser allows it.

## Needs a phone test

- Kernel, touchscreen, modem and sensor paths on a real Pixel and Motorola Signature 27.
- NFC on a phone with NFC hardware, `neard`, libnfc and a real tag.
- Miracast with a TV that supports Wi-Fi Display.
- Backup and USSD helpers with `primed`, `openssl`, and ModemManager.
- Fingerprint with `fprintd`, face with `howdy`, call recording with PipeWire/PulseAudio, OTG with a USB-C drive, F-Droid/Aurora with Waydroid, maps voice playback, camera modes and gallery sync/rclone on the phone.

---

## 1. App Functionality

| App | Status | Function |
|---|---|---|
| Phone | UI + real helper | Dial pad, recents, contacts, call screen, call recording via `prime-callrec` |
| Contacts | UI | Add, edit, delete, search, avatars |
| Messaging | UI | SMS and RCS threads, bubbles, typing state |
| Mail | UI | Compose, inbox, read state, local account storage |
| Terminal | UI | Shell, `prime-ctl`, firewall commands |
| Files | UI | Local storage browser and storage info |
| Calculator | UI | Standard and scientific modes |
| Clock | UI | Alarms, stopwatch, timer, world clock |
| Calendar | UI | Month view and events |
| Notes | UI | Local notes with timestamps |
| Settings | UI + real helpers | System configuration, NFC, Cast, Biometrics, OTG, Stores, USSD |
| Backup | Real helper | `prime-backup`: tar.gz, AES-256, restore, systemd timer |
| Chess | Works | Real chess engine; White = Prime Operator, Black = engine AI |
| Camera | UI + modes | Photo, Portrait, HDR bracket, Night, Video, Slow motion (120 fps) |
| Gallery | UI + real helper | Viewer, albums, auto-tagging (`prime-gallery`) and cloud sync (rclone) |
| Music | UI | Offline player, playlists, equalizer, sleep timer |
| Weather | UI | Current conditions and forecast |
| Maps | UI + real helper | Map, routes and turn-by-turn voice (`prime-navvoice`) |
| Web | UI | Tabs, bookmarks, history, reader mode |
| Prime AOS | UI + local models | 12 agents, offline model runner, animated avatar (male English, female Asante Twi) |
| Scanner | UI | QR and barcode scanning |
| NFC | Real helper | Tag scan (libnfc), power, lock payment, beam (neard) |
| Cast screen | Real helper | Miracast display scan/connect/stop via wpa_supplicant P2P |
| Play Store | UI + real helper | Storefront; F-Droid and Aurora install through Waydroid |
| Prime Firewall | Works | Packet and DNS control, logs, company lists |
| Vault | UI | Encrypted notes and secrets |
| System Monitor | UI | CPU, RAM, zRAM, storage, service stats |
| Kids Mode | UI gate | Child-safe launcher and switcher; parent PIN/password gate |

## 2. Android Runtime
- Runtime: Waydroid with Android 7 (API 24) to Android 17 (API 37).
- Play Store runs only when the sandbox is ON. Turning the sandbox off stops the Play Store.
- Google traffic goes through Prime Firewall and local Unbound DNS.
- Android apps install from the Play Store, F-Droid, Aurora Store or local files. The repository and website do not ship Android app packages.

## 3. Fixed and added features

| Feature | Before | Now |
|---|---|---|
| Version | 1.0 | 1.0.2 |
| Lock screen wallpaper | Same as home | 9 choices including Spectrum, saved in personalization |
| Emergency dialer | Missing | Dialer over the lock screen, no unlock |
| Kids Mode | Toggle without a gate | Parent PIN/password required to turn it off |
| Backup/Restore | Fake list | `prime-backup`: tar.gz, AES-256, restore, systemd timer |
| SIM services | Fake menu | Real USSD through ModemManager (`mmcli`) |
| NFC | Claimed fixed | Real `prime-nfc` helper (libnfc tag read, neard control) |
| Cast screen | Fake switch | Real `prime-cast` (wpa_supplicant Wi-Fi P2P) |
| Biometrics | Placeholder | Real `prime-biometric` (fprintd and howdy) |
| Call recording | Missing | Real `prime-callrec` + Phone record button |
| USB OTG | Missing | Real `prime-otg` + Settings USB OTG page |
| F-Droid and Aurora | Missing | Real `prime-stores` download and Waydroid install |
| Maps voice | Missing | Real `prime-navvoice` + Maps Voice button |
| Camera modes | Photo/Video only | Portrait, HDR bracket, Night, Slow motion |
| Gallery | Viewer only | Auto-tagging (EXIF + colour) and rclone sync |
| Chess | Preview-only simple game | QML Chess app with engine; White Prime Operator, Black AI |
| Freebuff app | Bundled fake agent | Removed |
| Bundled app packages | APK wrappers | Removed |
| Windows/PC target | Docs and scripts | Removed |

## 4. Prime Firewall
- Zero third-party DNS: all queries go to Unbound on 127.0.0.1.
- nftables drops outbound port 53 and 853 from programs other than Unbound.
- Blocklists: Google/Alphabet, Meta, Microsoft, Amazon, Apple, ByteDance, plus security threats and custom allowlist.
- Modes: strict, balanced, audit, panic.
- Each app request can ask the Prime Operator to allow or block.
- Encryption: LUKS2, AES-256-XTS, Argon2id.

## 5. Prime AI System
- Offline models: Prime-1, Phi-4-mini-instruct, Ministral-3-3B-Instruct (GGUF through llama.cpp).
- 12 agents: Prime-1 Generator, Prime-E, Developer, Security, Researcher, Planner, Writer, Analyst, Tuner, Mentor, Health, Finance.
- Animated avatar (male for English, female for Asante Twi) with lip-sync, blinking, gaze and facial expressions. Drawn on a Canvas; no photo images.
- Voices: English (Male, Piper) and Asante Twi (female, sherpa-onnx), both offline.
- System control: agents can change settings, open apps and read local OS data.

## 6. Hard Requirements

| Item | Requirement |
|---|---|
| CPU | 64-bit ARM64, 2+ cores |
| RAM | 2 GB minimum, 4 GB recommended |
| Storage | 8 GB free minimum, 16 GB recommended |
| Display | 720p minimum, 1080p recommended |
| Input | Touch screen |
| Phone | Unlocked bootloader, or root (Magisk/KernelSU) for dual-boot |
| Target phones | Google Pixel (6-10), Motorola Signature 27, Infinix Smart 20, other ARM64 GKI phones |

## 7. Production Readiness

- Core UI, firewall, offline AI, dual-boot, Android runtime and chess engine are in place.
- Static checks pass, the QML shell renders, and the preview runs.
- All former "still open" features are added to the OS as real code and QML screens.
- Phone hardware tests are still needed for NFC, Miracast, biometrics, call recording, OTG, stores, map voice, camera modes and gallery sync.
- The OS does not run on Windows or on a PC desktop.

**Verdict**: Ready for beta testing on supported ARM64 phones. Remaining work is phone hardware tests and polish.

---

## 8. Documentation

- `Prime_Harmattan_OS_ANALYSIS.md` - full analysis
- `BUG_FIXES_AND_IMPROVEMENTS.md` - audit requirements
- `CHANGELOG_FIXES.md` - change log
- `NEW_FEATURES_GUIDE.md` - user guide for the added features
- `SETUP_AND_RUN_PRIME_HARMATTAN_OS.md` - build, install and dual-boot
- `ANDROID_AND_INFINIX_SMART_20.md` - phone install guide
- `DOWNLOAD_MODELS_AND_MALE_VOICE.md` - offline model and voice download
- `CODE_SIGNING_AND_UPDATE_SERVER.md` - signing and update server
- `GESTURES_AND_INPUT.md` - gestures and touch tuning
- `REPO_WIKI.md` - repository map
- `WEBSITE_AND_PREVIEW.md` - website, screenshots and preview notes
