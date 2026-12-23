# Website, Preview and Mirroring Notes

## Live website (Freebuff Sites)
- Production: https://prime-harmattan-os-5be9t7.freebuff.site
- Preview: https://prime-harmattan-os-5be9t7-preview.freebuff.site
- Sites project: `Prime Harmattan OS` (`4ddc4f40-9f94-4401-80e7-e6eae97a7178`), stored in `site/site-id.txt`.
- Worker: `site/worker.js`; manifest: `sites.manifest.json` (`entrypoint: worker.js`, `assetsDirectory: site/public`).
- `www.ph-os.com` belongs to another owner, so the OS site is published on the Freebuff Sites URLs above. `preview/CNAME` is kept for a future custom domain.

## Preview mirror rule
The QML OS (`ui/qml/`) is the source. `preview/index.html` must show the same apps and behavior:
- Shared Harmattan look: `ui/qml/components/HaHead.qml` and the preview `.ha-head`, `.ha-avatar`, `.ha-tab`, `.ha-row`, `.dial-pad`, `.dial-key`, `.mail-row` styles.
- Daily apps: Phone, Contacts, Mail, Gallery and Maps use the same headers, pill tabs, round dial keys and rounded cards in QML and the preview.
- Prime Assistant: both have the cyberface, inline Prime Keyboard (⌨ button) and microphone Listen button.
- Android runtime: Settings → Android & Google shows the Waydroid/ART state, Start Android runtime and Install Subway Surfers City in both.
- When you edit `preview/index.html`, remember it uses CRLF line endings. Patch it with Python universal newlines and write with `newline="\r\n"`.
- After a preview change, copy `preview/index.html` to `site/public/index.html`. Do not copy media files over 25 MiB (for example `preview/media/eminem-not-afraid.mp4`).

## Subway Surfers City (real app)
- Package: `APKs/Subway_Surfers_City_2.8.1.xapk` (251,600,336 bytes, SHA-256 of the APKPure download; package `com.sybogames.subway.surfers.game`, version 2.8.1, base APK 192.9 MB + `config.arm64_v8a.apk` 58.0 MB).
- QML host: `ui/qml/apps/apk/SubwaySurfersCityApp.qml`, routed from `DailyApps.qml`, listed in `LauncherView.qml` and the Play Store catalog.
- Preview: launcher entry `android_subwaysurferscity`, Play Store catalog row, `realApkCatalog` entry and `playInstall` mapping to the XAPK path.
- Install: `android-runtime/prime-apk-installer install APKs/Subway_Surfers_City_2.8.1.xapk` (extracts base + split, installs through `waydroid app install`/`adb install-multiple`).
- Launch: `waydroid app launch com.sybogames.subway.surfers.game`; the QML host and preview install automatically if the package is missing, then launch.
- **Limitation:** Waydroid needs Linux kernel `binderfs` and Wayland. This Windows PC has no Waydroid, so the real game was downloaded and its install/launch pipeline was tested with a stub runtime only. Run it on a Linux/Android phone (Pixel or Motorola Signature 27).

## Android runtime files added
- `android-runtime/prime-android-setup.sh` — `install`, `init`, `start`, `stop`, `boot`, `enable-play-services`, `status`.
- `android-runtime/prime-apk-installer` — `.apk`, `.xapk`/`.apks`, `.tar.zst`.
- `android-runtime/prime-android-ctl` — `status`, `start`, `launch`, `stop`, `install`.
- `system/etc/prime/android.conf`, `system/etc/systemd/system/prime-binderfs.service`, `system/etc/systemd/system/prime-waydroid.service`.
- `system/usr/bin/prime-voice-listen` — offline speech-to-text helper for the assistant microphone.
- QML: `ui/qml/components/PrimeMic.qml`, `ui/qml/components/HaHead.qml`.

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
