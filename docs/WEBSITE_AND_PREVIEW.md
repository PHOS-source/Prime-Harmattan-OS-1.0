# Website, Screenshots and Preview Notes

## Live website (GitHub Pages)
- The OS website is in `site/public/index.html` and is published from the `gh-pages` branch with GitHub Pages.
- URL: https://phos-source.github.io/Prime-Harmattan-OS-1.0/
- The UI preview is `site/public/preview.html` (a copy of `preview/index.html`), served at `/preview.html`.
- The site is a static website. It does not use Freebuff Sites, Freebuff workers or any Freebuff account.
- To publish again, copy `site/public/` to the `gh-pages` branch root (including `.nojekyll`).

## Real screenshots
The website shows real screenshots of the Prime Shell QML code in `site/public/media/`:
- `os-home.jpg` - launcher grid with the neon notch.
- `os-lock.jpg` - lock screen with the separate Spectrum wallpaper and the Emergency Call button in the unlock panel.
- `os-spectrum.jpg` - home screen with the Spectrum wallpaper.
- `os-avatar.jpg` - Prime Assistant popup with the animated male avatar for English.
- `os-status.jpg` - pull-down Harmattan status menu.
- `os-phone.jpg` - Phone app dial pad.
- `os-backup.jpg` - Backup app screen.

They were rendered from `ui/qml/main.qml` with Qt 6 (`PySide6`) using `scripts/grab-qml-preview.py` style rendering. They are not HTML mockups and not generated pictures. The old screenshots with missing text boxes were removed.

## Preview mirror rule
The QML OS (`ui/qml/`) is the source. Save changes in the QML OS first, then copy them to `preview/index.html`:
- Shared Harmattan look: `ui/qml/components/HaHead.qml` and the preview `.ha-head`, `.ha-avatar`, `.ha-tab`, `.ha-row`, `.dial-pad`, `.dial-key`, `.mail-row` styles.
- Daily apps: Phone, Contacts, Mail, Gallery and Maps use the same headers, pill tabs, round dial keys and rounded cards in QML and the preview.
- Prime Assistant: both have the clean Canvas animated avatar (male for English, female for Asante Twi) with mouth sync and expressions, inline Prime Keyboard (keyboard button) and microphone Listen button. No photo images are used.
- Android runtime: Settings shows the Waydroid/ART state, Start Android runtime and app installation in both.
- Lock screen: separate lock wallpaper, emergency dialer that does not unlock the phone, and owner message are in both.
- Real in the QML OS and called through `primed`: Backup (`prime-backup`), USSD (`prime-modem`), NFC (`prime-nfc`), Cast/Miracast (`prime-cast`), biometrics (`prime-biometric`), call recording (`prime-callrec`), USB OTG (`prime-otg`), F-Droid/Aurora (`prime-stores`), navigation voice (`prime-navvoice`) and gallery auto-tag/sync (`prime-gallery`).
- Preview mirrors these where the browser allows: Web NFC (`NDEFReader`), screen capture (`getDisplayMedia`), microphone call recording (`MediaRecorder`), speech synthesis voice guidance, WebAuthn/camera biometric checks, camera canvas modes, real F-Droid/Aurora links, and the same chess engine.
- Not in the OS or preview: Freebuff app, bundled Android app packages and APK wrapper screens.
- The website preview button uses the relative link `preview.html`, so it works on GitHub Pages: https://phos-source.github.io/Prime-Harmattan-OS-1.0/preview.html
- When you edit `preview/index.html`, remember it uses CRLF line endings. Patch it with a script that reads universal newlines and writes with `\r\n`.
- After a preview change, copy `preview/index.html` to `site/public/preview.html`. Keep `site/public/index.html` as the dark information website. Do not copy media files over 25 MiB.

## Phone targets only
- The OS runs on ARM64 phones: Google Pixel (6-10), Motorola Signature 27, Infinix Smart 20 and generic ARM64 GKI phones.
- It does not run on Windows or on a PC desktop. The x86_64/Windows/QEMU targets, scripts and docs were removed.
- Host scripts are Linux shell scripts in `scripts/`.
- OS shell uses Android-safe code: Qt platform `eglfs`, `wayland` or `linuxfb`, no Windows APIs.

## Render a QML screenshot on a Linux host
```sh
python3 scripts/grab-qml-preview.py preview/qml-preview-home.png
python3 scripts/grab-qml-preview.py preview/qml-preview-status.png --drawer
```
The script uses the Qt `offscreen` platform on Linux. It refuses Windows use: the OS targets phones.
