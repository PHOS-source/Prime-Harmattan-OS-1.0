# Website, Preview and Mirroring Notes

## Live website (Freebuff Sites)
- Production: https://prime-harmattan-os-5be9t7.freebuff.site
- Preview: https://prime-harmattan-os-5be9t7-preview.freebuff.site
- Sites project: `Prime Harmattan OS` (`4ddc4f40-9f94-4401-80e7-e6eae97a7178`), stored in `site/site-id.txt`.
- Worker: `site/worker.js`; manifest: `sites.manifest.json` (`entrypoint: worker.js`, `assetsDirectory: site/public`).
- The home page (`site/public/index.html`) is a dark website with all information about the OS: features, app list, privacy model, AI system, hardware requirements, installation, update server and docs links.
- The interactive OS preview is served at `/preview.html` (`site/public/preview.html`) with the same assets folder.
- `www.ph-os.com` belongs to another owner, so the OS site is published on the Freebuff Sites URLs above. `preview/CNAME` is kept for a future custom domain.

## Preview mirror rule
The QML OS (`ui/qml/`) is the source. Save changes in the QML OS first, then copy them to `preview/index.html`:
- Shared Harmattan look: `ui/qml/components/HaHead.qml` and the preview `.ha-head`, `.ha-avatar`, `.ha-tab`, `.ha-row`, `.dial-pad`, `.dial-key`, `.mail-row` styles.
- Daily apps: Phone, Contacts, Mail, Gallery and Maps use the same headers, pill tabs, round dial keys and rounded cards in QML and the preview.
- Prime Assistant: both have the cyberface, inline Prime Keyboard (⌨ button) and microphone Listen button.
- Android runtime: Settings → Android & Google shows the Waydroid/ART state, Start Android runtime and app installation in both.
- Lock screen: separate lock wallpaper, emergency dialer that does not unlock the phone, and owner message are in both.
- New features in both: NFC placeholder and tags app, SIM Toolkit menu, Cast screen (Miracast), Kids Mode, Backup app, first-boot tutorial, map drag with inertia, and dynamic keyboard padding so the emoji panel does not cover the input.
- When you edit `preview/index.html`, remember it uses CRLF line endings. Patch it with a script that reads universal newlines and writes with `\r\n`.
- After a preview change, copy `preview/index.html` to `site/public/preview.html`. Keep `site/public/index.html` as the dark information website. Do not copy media files over 25 MiB (for example `preview/media/eminem-not-afraid.mp4`).

## Android runtime files added
- `android-runtime/prime-android-setup.sh` — `install`, `init`, `start`, `stop`, `boot`, `enable-play-services`, `status`.
- `android-runtime/prime-pkg-installer` — installs app packages from local files for the Android runtime.
- `android-runtime/prime-android-ctl` — `status`, `start`, `launch`, `stop`, `install`.
- `system/etc/prime/android.conf`, `system/etc/systemd/system/prime-binderfs.service`, `system/etc/systemd/system/prime-waydroid.service`.
- `system/usr/bin/prime-voice-listen` — offline speech-to-text helper for the assistant microphone.
- QML: `ui/qml/components/PrimeMic.qml`, `ui/qml/components/HaHead.qml`, `ui/qml/apps/NfcApp.qml`, `ui/qml/apps/BackupApp.qml`.

## Phone targets
- Profiles: `android-runtime/device-profiles/google-pixel.conf`, `motorola-signature-27.conf`, `generic-arm64-gki.conf`.
- OS shell uses Android-safe code: Qt platform `eglfs`/`wayland`/`linuxfb`, no Windows APIs. The only `_WIN32` code is an optional file-mapping path in `gguf-ai-model-runner.c`; the POSIX `mmap` path is used on Linux/Android.
- Host-side Windows helper scripts (`scripts/*.ps1`) are for flashing from a Windows PC and are not part of the OS image; shell equivalents (`scripts/flash-android.sh`) exist.

## Run the QML shell for a preview image
```sh
python scripts/grab-qml-preview.py preview/qml-preview-home.png
python scripts/grab-qml-preview.py preview/qml-preview-status.png --drawer
```
On Windows this uses `QT_QPA_PLATFORM=windows`; on Linux use `offscreen`.
