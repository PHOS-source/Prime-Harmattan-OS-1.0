# Prime Harmattan OS 1.0 - Changelog & Bug Fixes

**Date**: December 2026
**Version**: 1.0.2 (Fixes and honesty pass)
**Files Modified**: `ui/qml/*`, `preview/index.html`, `site/public/*`, `system/*`, `docs/*.md`

---

## Latest update: phone-only target and honesty pass

### Target phones only
- Removed the Windows / QEMU / x86_64 OS target: no Windows code in `gguf-ai-model-runner.c`, no QEMU boot scripts, no x86_64 defconfig, no PowerShell host scripts.
- `make build` now builds the ARM64 phone image (`make build-android`) for Google Pixel (6-10) and Motorola Signature 27.
- The QML shell opens full screen on phones (`window.visibility = Window.FullScreen` on android/linux).
- Removed the "run the OS on Windows" instructions from the README, setup guide and website.

### Website moved off Freebuff
- Removed Freebuff Sites files (`site/worker.js`, `site/site-id.txt`, `sites.manifest.json`) and the Freebuff app inside the OS and preview.
- The website is now static and published with GitHub Pages from `site/public/`.
- Replaced the broken text-box screenshots with real Qt 6 renders of the QML shell (`site/public/media/os-home.jpg`, `os-lock.jpg`, `os-status.jpg`, `os-phone.jpg`, `os-backup.jpg`).

### Fake features fixed or marked open
- **Backup** was a fake list. Now `ui/qml/apps/BackupApp.qml` calls `/usr/bin/prime-backup` through primed. The helper writes a real `tar.gz` to `/sdcard/PrimeOS/backups`, encrypts with AES-256 (openssl), restores, and sets a systemd timer. Needs a phone test.
- **SIM Toolkit** was fake toast messages. Now Settings sends real USSD through `prime-modem` and ModemManager (`mmcli`) and shows the reply. Needs a phone test.
- **Kids Mode** turned off without a check. Now turning it off needs the parent PIN or password. The switcher also blocks non-child apps.
- **NFC** is labelled a placeholder everywhere. It is not fixed; no hardware driver.
- **Cast screen (Miracast)** was a fake switch. It is removed and listed as open.
- Removed leftover APK wrapper QML files (`ui/qml/apps/apk/`) and bundled APK paths from the QML apps and preview.

### Existing fixes kept
- Separate lock screen wallpaper with 8 choices.
- Emergency dialer above the lock screen without unlocking.
- Lock clock styles including Analog; owner message.
- Notch visible on all home panes, hidden on the lock screen and in apps.
- Keyboard moves the input above the emoji/GIF panel.
- Maps drag with inertia.
- First-boot tutorial and replay from Settings.
- Bundled Android app packages removed from the repository and docs.

---

## Earlier fixes (preview and QML)

### Lock screen wallpaper
- Added `lockWallpaper` state and `applyLockWallpaper()`.
- Settings → Lock Screen → Lock Screen Wallpaper offers 8 choices.
- Saved in personalization.

### Emergency call
- Emergency Call button at the bottom of the lock screen.
- Opens a dialer above the lock screen without unlocking.

### Documentation corrections
- Removed the old alternate OS name; "Prime Harmattan OS" is the only name.
- Removed all APK mentions from `docs/`.

---

## Still open
- Real NFC hardware driver (libnfc/neard).
- Cast screen (Miracast) stack.
- Face unlock and fingerprint hardware drivers.
- Phone test of Backup and USSD helpers.
- Kernel, touchscreen and modem checks on Pixel and Motorola Signature 27.
- Call recording, USB OTG, F-Droid, maps voice guidance, advanced camera modes, gallery extras.

**Status**: Beta testing on supported ARM64 phones.
