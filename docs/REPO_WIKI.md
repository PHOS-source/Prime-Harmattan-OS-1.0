# Prime Harmattan OS - Repository Wiki

## Overview
Prime Harmattan OS is a privacy-first Linux phone operating system for ARM64
phones: Google Pixel (6-10), Motorola Signature 27 and other ARM64 GKI phones.
It has a MeeGo Harmattan 1.2 style Qt6/QML shell, the Prime Firewall (Unbound +
nftables), offline AI voices and models, and Android apps through Waydroid.
It does not run on Windows or on a PC desktop.

## Folder map
| Path | Contents |
|---|---|
| `ui/` | Qt6/QML Harmattan shell (`main.qml`, `components/`, `apps/`, `theme/`, `bin/prime-shell`). |
| `preview/` | Browser UI mockup (`index.html` + `devserver.js`). Not the OS. |
| `site/public/` | Static OS website and UI preview, published with GitHub Pages. |
| `system/` | Platform libraries, `primed`, `prime-ctl`, `prime-drivers`, `prime-backup`, `prime-modem`, `prime-encrypt`, `prime-gesture`, `prime-voice-*`. |
| `firewall/` | Prime Firewall CLI, Unbound config, nftables rules, company lists. |
| `dualboot/` | `prime-dualboot` hook manager, `init`, `prime-bootmenu.c`. |
| `android-runtime/` | Waydroid setup and device profiles (`google-pixel.conf`, `motorola-signature-27.conf`, `generic-arm64-gki.conf`). |
| `buildroot/` | Buildroot external tree for the ARM64 phone image. |
| `config/` | `prime-os.conf` and ARM64 kernel fragment. |
| `scripts/` | Kernel fetch, ARM64 image build, dual-boot image build, flash, checks, update server. |
| `tests/` | Static verification scripts (`bash tests/test-*.sh`). |
| `docs/` | Setup, analysis, fixes, feature guide, website notes. |

## Prime Shell (QML)
- `main.qml` wires the shell state, lock screen, tutorial, emergency dialer,
  Kids Mode gate, real NFC app, Chess app with engine, Backup app, Settings app and daily apps.
- `components/`: `LauncherView`, `EventsView`, `SwitcherView`, `LockScreen`, `PrimeAvatar`,
  `StatusBar`, `PrimeKeyboard`, `PrimeAssistantPopup`, `HaHead`, `HarmattanIcon`.
- `apps/`: `DailyApps`, `BrowserApp`, `PrimeAOSApp`, `SettingsApp`,
  `BackupApp`, `NfcApp`, `ChessApp`, `KeyboardApp`, `TerminalApp`, `DualBootApp`,
  `SystemMonitorApp`, `VoiceRecorderApp`, `ScannerApp`, `VaultApp`.
- No Freebuff app and no bundled Android app wrappers.
- Chess: White is the Prime Operator (human), Black is the engine AI.

## System helpers
- `system/daemons/primed.c`: platform daemon. IPC commands include status,
  firewall-mode, android, backup, modem, maps, notes, contacts, mail, messages,
  voices, web fetch, voice-listen, nfc, cast, biometric, otg, stores, callrec, navvoice, call and gallery.
- `system/usr/bin/prime-backup`: real tar.gz backup, AES-256 via openssl,
  restore, systemd timer.
- `system/usr/bin/prime-modem`: SIM status and USSD through ModemManager.
- `system/usr/bin/prime-call`: real voice calls through oFono (`org.ofono` over D-Bus): status, dial, answer, hangup and hangupall. The Phone app and the incoming call screen use it through `primed` (`call ...`).
- `system/usr/bin/prime-nfc`: libnfc tag reads (nfc-list) and neard control (power, beam).
- `system/usr/bin/prime-cast`: Miracast display discovery/connection over wpa_supplicant Wi-Fi P2P.
- `system/usr/bin/prime-biometric`: fprintd fingerprint and howdy face enroll/verify.
- `system/usr/bin/prime-callrec`: call audio recording (parecord/pw-record/arecord).
- `system/usr/bin/prime-otg`: USB OTG storage list and mount/unmount.
- `system/usr/bin/prime-stores`: F-Droid and Aurora Store download and Waydroid install.
- `system/usr/bin/prime-navvoice`: offline turn-by-turn navigation voice.
- `system/usr/bin/prime-gallery`: EXIF + pixel auto-tagging and rclone cloud sync.
- `system/usr/bin/prime-encrypt`, `prime-sandbox`, `prime-gesture`,
  `prime-voice-piper`, `prime-voice-sherpa`, `prime-voice-listen`.
  `prime-voice-piper`, `prime-voice-sherpa`, `prime-voice-listen`.

## Phone targets
- Build: `make build` (ARM64 rootfs + kernel + initramfs in `out/android/`).
- Dual-boot image: `bash scripts/build-dualboot-image.sh <stock-boot.img|stock-init_boot.img>`.
- Flash helper: `scripts/flash-android.sh`.
- Device profiles: `android-runtime/device-profiles/`.

## Website
- Source: `site/public/` (`index.html`, `preview.html`, `media/`, `assets/`).
- Published with GitHub Pages from the `gh-pages` branch:
  https://phos-source.github.io/Prime-Harmattan-OS-1.0/
- Real QML screenshots: `site/public/media/os-*.jpg`.
- Do not add Freebuff worker files or Freebuff app code.

## Checks
```bash
bash scripts/check-errors.sh
bash tests/test-firewall.sh
bash tests/test-system.sh
```
`scripts/check-errors.sh` checks shell syntax, C/header/QML braces, JSON,
preview JavaScript and voice asset sizes.

## Editing rules
1. Edit the QML OS (`ui/qml/`) first.
2. Mirror the change to `preview/index.html` (CRLF line endings), then copy it
   to `site/public/preview.html`.
3. Keep docs accurate: a feature is listed as added only when real code exists and the QML UI calls it.
4. Run `bash scripts/check-errors.sh` before committing.
