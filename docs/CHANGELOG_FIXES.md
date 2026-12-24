# Prime Harmattan OS 1.0.2 - Changelog & Bug Fixes

**Date**: December 2026
**Version**: 1.0.2
**Files Modified**: `ui/qml/*`, `system/*`, `preview/index.html`, `site/public/*`, `docs/*.md`

---

## Version 1.0.2: former open features, chess engine, animated avatars and Spectrum

### Animated avatars and Spectrum wallpaper
- Removed the old photo portrait images, the video loader component and the photo animation script from the OS, preview and website.
- New `ui/qml/components/PrimeAvatar.qml`: clean Canvas-drawn animated avatar. It has mouth sync with speech, blinking, gaze, breathing and facial expressions (idle, listening, thinking, seeing, speaking).
- Male avatar for English. Female avatar for Asante Twi. Only the animated avatar is shown in the stage; there is no image or caption before it.
- The browser preview has the same Canvas avatar with the same male/female variants, mouth sync and expressions.
- Added **Spectrum** wallpaper (`spectrum.png`) from the attached blue glass sphere image. The RedNote tag, ID text and numbers were removed from the bottom-right corner before saving. It is in Settings → Wallpaper and Lock Screen Wallpaper, the OS wallpaper folder, preview and website.
- Fixed the unlock panel Emergency Call button: the QML lock credential panel height now includes its 16 px top and bottom margins, so the button is not clipped. The QML lock layout reserves bottom room so the button does not overlap notifications. The preview always displays the unlock panel with Emergency Call in lock mode.
- Updated the lock wallpaper count to 9 choices (8 wallpapers plus Same as Home).


### Chess app
- New `ui/qml/apps/ChessApp.qml`, added to the launcher and the app loader.
- Real chess engine: legal move generation, check, checkmate, stalemate, castling, en passant, queen promotion, captured pieces and move history.
- **White is the Prime Operator (human). Black plays on its own** with a 2-ply alpha-beta search and piece-square evaluation.
- The HTML preview has the same engine and the same White/Black roles.

### NFC (real)
- New `/usr/bin/prime-nfc`.
- Tag reads use `nfc-list` (libnfc). Power, polling and beam use `neard` through `busctl`. Tags are stored from real reads only; the fake sample tags were removed.
- QML `NfcApp` and the Settings NFC page call `primed` `nfc status|on|off|scan|lockpayment|beam`.
- Preview uses real Web NFC (`NDEFReader.scan()` and `.write()`), and says clearly when the browser has no Web NFC.

### Cast screen / Miracast (real)
- New `/usr/bin/prime-cast`.
- Discovers Wi-Fi P2P displays (`wpa_cli p2p_find`, `p2p_peers`, `p2p_peer`) and connects with `p2p_connect <mac> pbc`. Stops with `p2p_disconnect`.
- Settings has a Cast screen page with Scan displays, Connect and Stop casting.
- Preview Cast uses the browser screen-capture API (`getDisplayMedia`) with a live preview.

### Other former open features added to the OS
- **Fingerprint and face unlock:** `/usr/bin/prime-biometric` (fprintd and howdy enroll/verify) and Settings → Fingerprint & face unlock.
- **Call recording:** `/usr/bin/prime-callrec` (parecord / pw-record / arecord) and a Record call button on the Phone in-call screen.
- **USB OTG:** `/usr/bin/prime-otg` (lsblk, udisksctl or mount/umount) and Settings → USB OTG.
- **F-Droid and Aurora Store:** `/usr/bin/prime-stores` (official F-Droid download, Aurora Store from the F-Droid repository, `waydroid app install`) and Settings → F-Droid & Aurora Store plus Play Store buttons.
- **Turn-by-turn navigation voice:** `/usr/bin/prime-navvoice` (offline Piper voice plus pipewire/pulse/alsa player) and Maps → Voice guidance.
- **Camera modes:** Portrait, HDR (-1 / 0 / +1 EV bracket), Night (+2 EV), Video and Slow motion (120 fps) in the QML Camera; preview has the same modes with real canvas filters.
- **Gallery auto-tagging and cloud sync:** `/usr/bin/prime-gallery` (EXIF + pixel colour tags, `rclone sync`) and Gallery → Auto-tag photos / Cloud sync.
- `primed` now dispatches `nfc`, `cast`, `biometric`, `otg`, `stores`, `callrec`, `navvoice` and `gallery` with argument validation.

### Version and docs
- OS version set to **1.0.2** in `config/prime-os.conf`, `/etc/os-release`, `system/Makefile`, QML, preview and docs.
- All documents with the old "Still open" list now state **"All added to the OS."** under the list.
- Website preview links now use `preview.html` (relative), so they work on GitHub Pages project sites.

---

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

Phone hardware tests are still needed for NFC, Miracast with a TV, fprintd/howdy, audio recording, USB drives, Waydroid store install, offline voice playback, camera modes and rclone sync.

---

## Earlier fixes kept in 1.0.2
- Separate lock screen wallpaper with 9 choices including Spectrum.
- Emergency dialer above the lock screen without unlocking.
- Lock clock styles including Analog; owner message.
- Notch visible on all home panes, hidden on the lock screen and in apps.
- Keyboard moves the input above the emoji/GIF panel.
- Maps drag with inertia.
- First-boot tutorial and replay from Settings.
- Kids Mode off needs the parent PIN/password.
- Backup uses real `prime-backup` (tar.gz, AES-256, restore, systemd timer).
- USSD uses real `prime-modem` and ModemManager.
- No Freebuff app or site; no bundled Android packages; phone-only target.

**Status**: Beta testing on supported ARM64 phones.
