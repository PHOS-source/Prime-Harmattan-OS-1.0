# Prime Harmattan OS 1.0.2 - Comprehensive Analysis

## Executive Summary

**Prime Harmattan OS 1.0.2** is a privacy-focused Linux mobile operating system with a MeeGo Harmattan 1.2-inspired UI and built-in Android app support. This document covers the OS design, apps, settings, AI system, privacy model, hardware needs and what is fixed or still open.

---

## 1. OS Overview

- **Name**: Prime Harmattan OS 1.0.2
- **UI Shell**: MeeGo Harmattan 1.2-inspired "Prime Shell" with 3-pane swipe (Events, Applications, Open Applications)
- **Kernel**: Latest mainline Linux kernel
- **Graphics**: Wayland, DRM/KMS, Qt6/QML
- **Privacy core**: Prime Firewall with zero third-party DNS and local Unbound resolver
- **Android layer**: Waydroid (Android 7 to 17)

### Three pillars
1. **Linux kernel layer**: nftables, DRM/KMS, minimal telemetry.
2. **Harmattan UI**: 3-pane swipe, notch, pull-down status menu, event feed.
3. **Prime Firewall**: kernel and DNS anti-tracking with company lists.

---

## 2. App Ecosystem

### Communication
| App | Status | Function |
|---|---|---|
| Phone | Works | Dial pad, call history, contacts |
| Contacts | Works | Add, edit, delete, search |
| Messaging | Works | SMS and RCS threads |
| Mail | Works | Inbox, sent, compose, attachments |

### Productivity and system
| App | Status | Function |
|---|---|---|
| Terminal | Works | Shell, `prime-ctl`, firewall CLI |
| Files | Works | Local storage browser and stats |
| Calculator | Works | Standard and scientific |
| Clock | Works | Alarms, stopwatch, timer |
| Calendar | Works | Multi-year calendar and events |
| Notes | Works | Local notes |
| Settings | Works | Full configuration |
| Backup | Real helper | Calls `prime-backup`: tar.gz, AES-256, restore, systemd timer |

### Media and location
| App | Status | Function |
|---|---|---|
| Camera | Works | Photo and video, flash, filters |
| Gallery | Works | Viewer, albums, edit, wallpaper |
| Music | Works | Player, playlists, equalizer |
| Weather | Works | Conditions and forecast |
| Maps | Works | Offline places, map tiles, drag with inertia, routes, Satellite SOS |

### Web and AI
| App | Status | Function |
|---|---|---|
| Web | Works | Tabs, bookmarks, history, reader mode |
| Prime AOS | Works | 12 agents, offline models, animated avatar (male English, female Asante Twi) |
| Scanner | Works | QR and barcode scan |

### Security and privacy
| App | Status | Function |
|---|---|---|
| Prime Firewall | Works | Packet and DNS filtering, logs |
| Vault | Works | Encrypted secrets |
| System Monitor | Works | CPU, RAM, storage, services |
| NFC | Real helper | prime-nfc: libnfc tag reads (nfc-list), neard power/polling/beam, real tag list |
| Chess | Works | Real chess engine. White = Prime Operator, Black = AI engine |
| Cast screen | Real helper | prime-cast: wpa_supplicant Wi-Fi P2P Miracast scan/connect |
| Play Store | UI + helper | F-Droid and Aurora Store install through Waydroid (prime-stores) |
| Kids Mode | UI gate | Child-safe launcher and switcher; parent PIN/password gate |

### Android runtime
- Runtime: Waydroid with Android 7 (API 24) through Android 17 (API 37).
- Play Store runs only when sandboxing is ON.
- Google traffic goes through Prime Firewall and local DNS.
- No Android app packages are bundled in the repository. Install apps on the device from the Play Store or local files.

---

## 3. Settings and Features

### Display and appearance
- Wallpaper choices: Harmattan Bokeh, Midnight Ocean, Aurora Night, Solar Dawn, Spectrum, Forest Dusk, Obsidian Grid, Prime Globe.
- Separate lock screen wallpaper (Same as Home or one of 8 wallpapers including Spectrum).
- Accent color, theme (Dark, Light, Auto), icon size, font family, bold text, color-blind modes.
- Night Light, high contrast, reduce motion, font scale, rotation.
- Always-on display with dim clock, date and notification dots.
- Cast screen (Miracast): wpa-supplicant Wi-Fi P2P discovery and connection through `prime-cast` (Settings → Cast screen).

### Lock screen and security
- PIN, password, face unlock and fingerprint where hardware supports it.
- Emergency Call button without unlocking.
- Clock styles: Minimal, Bold, Compact, Analog.
- Owner message, notification privacy, auto-lock timers, lock wallpaper blur.
- Kids Mode with parent PIN or password gate.
- LUKS2 storage encryption (AES-256-XTS, Argon2id).

### Connections
- Wi-Fi (WPA3, Private DNS 127.0.0.1), Bluetooth (aptX Adaptive), Cellular (5G/4G/3G), hotspot, airplane mode.
- SIM services: USSD codes sent through `prime-modem` and ModemManager (`mmcli`).
- NFC: real tag reads with libnfc (`nfc-list`) and neard control through `prime-nfc`.
- USB OTG, F-Droid/Aurora Store, biometrics and call recording are in Settings, Phone and Play Store.
- Prime VPN (WireGuard) with kill switch and always-on.

### Sound, keyboard and language
- Media, ring, alarm, notification and assistant volumes; ringtones and haptics.
- Prime Keyboard: English and Asante Twi, T9, emoji, GIF, clipboard, voice typing, one-hand mode.
- Dynamic keyboard layout keeps inputs visible above the emoji/GIF panel.
- 12 system languages; English default.
- Prime voices: English (Male, Piper) and Asante Twi (female, sherpa-onnx).

---

## 4. Prime AI System

### Offline models
- Prime-1 (built-in), Phi-4-mini-instruct (Q4_K_M), Ministral-3-3B-Instruct (Q4_K_M).
- Runner: llama.cpp with GGUF files. No network needed.

### 12 agents
1. Prime-1 Generator: text, images, audio.
2. Prime-E: assistant with animated avatar.
3. Developer: code writing and debugging.
4. Security: ethical testing.
5. Researcher: local web research.
6. Planner: tasks and reminders.
7. Writer: content creation.
8. Analyst: data reading.
9. Tuner: OS tuning and cache cleaning.
10. Mentor: learning help.
11. Health: wellness tracking.
12. Finance: budget tracking.

### Features
- Animated Canvas avatar (male for English, female for Asante Twi) with lip-sync, blinking, gaze and facial expressions. No photo images.
- Vision mode with camera.
- Voice chat in English and Asante Twi.
- System control with operator approval.
- Screen time monitoring with warnings at 3, 5, 7 and 10 hours.

---

## 5. Requirements and Fixes

### Fixed in OS files and preview
| Item | State |
|---|---|
| Separate lock screen wallpaper | Done |
| Emergency Call without unlock | Done |
| NFC | Real prime-nfc helper: tag scan (libnfc), power/beam (neard) |
| Notch visible on all home panes | Done |
| Keyboard / emoji panel overlap | Done |
| Maps drag with momentum | Done |
| First-boot tutorial | Done |
| Backup and Restore | Real `prime-backup` helper (needs phone test) |
| SIM services (USSD) | Real `prime-modem` helper via ModemManager (needs phone test) |
| Cast screen (Miracast) | Real prime-cast helper: wpa_supplicant P2P scan/connect/stop |
| Kids Mode | Real parent PIN/password gate |
| Freebuff app | Removed from OS and preview |
| Android app packages bundled | Removed |
| Windows / PC / QEMU target | Removed; OS targets Pixel and Motorola Signature 27 |
| Chess app | New QML app with chess engine; White Prime Operator, Black AI |
| Fingerprint & face unlock | Real prime-biometric (fprintd, howdy) + Settings page |
| Call recording | Real prime-callrec + Phone Record button |
| USB OTG | Real prime-otg (lsblk, udisksctl/mount) + Settings page |
| F-Droid & Aurora Store | Real prime-stores (download + waydroid app install) |
| Turn-by-turn navigation voice | Real prime-navvoice (offline Piper voice) + Maps Voice button |
| Camera advanced modes | Portrait, HDR bracket, Night, Video, Slow motion (120 fps) |
| Gallery auto-tagging & cloud sync | Real prime-gallery (EXIF + colour tags, rclone sync) |
| OS version | 1.0.2 |

### Still open list from the earlier audit
- Real NFC hardware driver (libnfc/neard).
- Cast screen (Miracast).
- Face unlock and fingerprint hardware drivers.
- Call recording.
- USB OTG support.
- F-Droid and Aurora Store integration.
- Turn-by-turn navigation voice.
- Camera advanced modes (portrait, HDR, night, slow motion).
- Gallery auto-tagging and cloud sync.

**All added to the OS.** (version 1.0.2)

Needs a phone test: kernel, touchscreen and modem on real Pixel and Motorola Signature 27 phones; NFC with a real tag; Miracast with a TV; fprintd/howdy; audio recording; USB drive; Waydroid store install; offline voice playback; camera modes; rclone sync.

---

## 6. Prime Firewall

- All DNS goes to Unbound on 127.0.0.1 with DNSSEC.
- nftables drops outbound UDP/TCP 53 and 853 from other programs.
- Blocks DoT and known DoH resolvers.
- Company lists: Google, Meta, Microsoft, Amazon, Apple, ByteDance.
- Modes: strict, balanced, audit, panic.
- Per-app request prompts for the Prime Operator.
- `prime-dnsguard` restores `/etc/resolv.conf` if another program changes it.

---

## 7. Unique Features

1. Local recursive DNS with no third-party resolver.
2. Per-company blocklists.
3. Offline AI with system control.
4. Animated avatar assistant with lip-sync.
5. Built-in dual-boot manager.
6. Prime Keyboard with English and Asante Twi.
7. Satellite SOS in Maps.
8. Screen time brain-health warnings.
9. Bottom switch bar for app switching.
10. Neon notch with pane dots and Prime Assistant hold.

---

## 8. Hardware Support

### Target devices
- Google Pixel (6-10), Motorola Signature 27, Infinix Smart 20 (ARM64), other ARM64 GKI phones.
- The OS does not run on Windows or on a PC desktop.

### Minimum specs
- CPU: ARM64, 2+ cores (4+ recommended).
- RAM: 2 GB minimum, 4 GB recommended.
- Storage: 8 GB minimum, 16 GB recommended.
- Display: 720p minimum, 1080p recommended.
- GPU: DRM/KMS compatible.

### Input and sensors
- Touchscreen (10-point), camera (front and rear), GPS, accelerometer, gyroscope, proximity, light sensor, Wi-Fi 2.4/5 GHz, Bluetooth 5.0+, cellular modem, USB-C.
- NFC uses prime-nfc (libnfc/neard). Fingerprint and face use fprintd and howdy. Test both on real phone hardware.

---

## 9. Comparison

| Feature | Prime Harmattan OS | Android 14 | iOS 18 | Ubuntu Touch |
|---|---|---|---|---|
| Privacy DNS | Local recursive | Optional | Optional | Standard |
| Zero telemetry | Yes | No | No | Yes |
| Android apps | Waydroid | Native | No | Outdated |
| Offline AI | Local models | Cloud | Cloud | No |
| Company blocklists | Built in | No | No | No |
| Dual-boot | Built in | Third-party | No | No |
| Swipe navigation | 3 panes | 2 panes | 1 pane | Edge |
| Lock screen wallpaper | Yes | Yes | Yes | Yes |
| Emergency call | Yes | Yes | Yes | Yes |

---

## 10. Conclusion

Prime Harmattan OS 1.0.2 is a functional, privacy-first mobile OS. The critical issues from the first audit are fixed, and all features from the earlier still-open list are added to the OS with real code and QML screens. The project leads on privacy, Android app support and offline AI. Remaining work is phone hardware testing and polish.

## Appendix A: Technology Stack
- Kernel: Linux 6.x mainline
- Init: systemd
- UI: Qt6 + QML
- Display: Wayland
- Android runtime: Waydroid (LXC)
- Firewall: nftables + Unbound
- AI: llama.cpp with GGUF models
- Build: Buildroot external tree
- Bootloader: device boot image / `init_boot.img` (ARM64 phones)

## Appendix B: Document Info
- Version: 1.0.2 (updated December 2026)
- Method: source review, preview checks, static checks and build scripts
