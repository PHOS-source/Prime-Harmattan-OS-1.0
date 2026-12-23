# Prime OS Android 7–17 Runtime: Waydroid + ART

**Prime Android Runtime** runs Android apps on Prime Harmattan OS with **Waydroid** (AOSP/LineageOS ART container over Linux `binderfs` + Wayland). It supports apps from **Android 7 (API 24) to Android 17 (API 37)**. It is built for phones first: **Pixel (Tensor)**, **Motorola Signature 27**, and **generic ARM64 GKI** phones. It also runs on Linux x86_64 PCs.

## What is included
- `prime-android-setup.sh` — installs Waydroid, mounts BinderFS, initializes the Android image (`GAPPS`, `microG` or `VANILLA`), starts/stops the session, checks the ART runtime and ARM translation.
- `prime-android-ctl` — one-line JSON control helper for `primed`: `status`, `start`, `launch <pkg>`, `stop <pkg>`, `install <apk|xapk>`.
- `prime-apk-installer` (installed as `prime-pkg-installer`) — installs `.apk`, `.xapk`/`.apks` (split packages, e.g. Subway Surfers City) and native `.tar.zst` packages.
- `prime-device-detect.sh` and `device-profiles/` — picks the right profile for Pixel, Motorola Signature 27 or generic ARM64 GKI.
- `system/etc/prime/android.conf`, `prime-binderfs.service`, `prime-waydroid.service` — runtime config and boot units.
- `ui/qml/components/HaHead.qml`, `ui/qml/apps/apk/ApkRunner.qml` — the real QML APK host used by Subway Surfers City, Minecraft, Eliminate Slime, WhatsApp and RedNote.

## Setup on the phone (Linux/Android device)
```sh
prime-android-setup install     # installs the Waydroid package (apt/dnf/pacman/zypper)
prime-android-setup init        # binderfs + ARM translation (libndk) + GAPPS image
prime-android-setup start       # starts the container and Waydroid session
prime-android-setup status      # shows Waydroid, ART, image and BinderFS state
```
On first boot the OS enables `prime-binderfs.service` and `prime-waydroid.service`.
`prime-android-ctl start` (also exposed as **Start Android runtime** in Settings → Android & Google) does the same from the UI.

### ARM translation
ARM64 phones that also run 32-bit ARM or x86 apps need a bridge:
- `libndk_translation` (default) or `libhoudini`.
- `prime-android-setup init` installs `libndk` through `waydroid_script` when it is present and sets `ro.dalvik.vm.native.bridge=libndk_translation.so` in `/var/lib/waydroid/waydroid.cfg`.
- ARM64-only apps (like Subway Surfers City, arm64-v8a) run natively on Pixel and Motorola Signature 27 without a bridge.

## Install Subway Surfers City (real XAPK)
The real package is `APKs/Subway_Surfers_City_2.8.1.xapk` (SYBO Games, `com.sybogames.subway.surfers.game`, 251.6 MB, base APK + `config.arm64_v8a.apk`).
```sh
prime-pkg-installer install APKs/Subway_Surfers_City_2.8.1.xapk
prime-android-ctl launch com.sybogames.subway.surfers.game
```
The installer extracts the XAPK, installs the base APK, then the split config APK with `waydroid app install` (or `adb install-multiple` when adb is attached), and records the package in `/var/lib/prime-pkg/installed.list`. In the OS, open **Subway Surfers City** from the launcher or Play Store → Open. **Launch Real APK** installs it first if it is missing, then starts it with `waydroid app launch`.

**Windows PC note:** Waydroid needs the Linux kernel `binderfs` and Wayland. A Windows PC cannot run the real APK container. On Windows the UI, install script, XAPK extraction, and launch commands are present and testable with a stub, but the game itself runs on a Linux/Android device.

## Google Services & Play Store vs. Prime Firewall
- By default, **Prime Firewall** blocks Google domains/CIDRs in `strict` mode.
- To sign in and download apps via **Google Play Store** & **GMS / microG**:
  1. Run `prime-android-setup enable-play-services` (or toggle **Play Store Sandbox** in **Settings → Android & Google**).
  2. Prime Firewall switches to scoped Play Store/GMS access while other big-company tracking and third-party DNS stay blocked through local Unbound root recursion.

## Package Installer (`prime-pkg-installer`)
Install `.apk`, `.xapk` / `.apks` or `.tar.zst` packages from **Files**, **Play Store**, or terminal:
```sh
prime-pkg-installer install /sdcard/PrimeOS/APKs/app.apk
prime-pkg-installer install /sdcard/PrimeOS/APKs/Subway_Surfers_City_2.8.1.xapk
prime-pkg-installer list
```

## Prime Assistant microphone and Prime Keyboard
The assistant popup uses `ui/qml/components/PrimeMic.qml` (real QtMultimedia microphone capture) and the inline `ui/qml/components/PrimeKeyboard.qml`.
Voice goes to `system/usr/bin/prime-voice-listen` (through `primed` command `voice-listen <file>`), which uses an offline speech-to-text engine on the device (`PRIME_STT_CMD`, or `whisper-cli` + `PRIME_WHISPER_MODEL`, or `vosk-transcriber` + `PRIME_VOSK_MODEL`). Without an STT engine the popup shows a clear message and the operator can type with Prime Keyboard.
