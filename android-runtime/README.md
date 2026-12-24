# Prime Android Runtime (Waydroid / ART)

The Android layer lets Prime Harmattan OS run Android apps (Android 7 to 17) in a sandboxed Waydroid container.

## Files
- `prime-android-setup.sh` — set up, start, stop and check the Android runtime.
- `prime-android-ctl` — one-line JSON helper for `primed`: `status`, `start`, `launch <pkg>`, `stop <pkg>`, `install <file>`.
- `prime-apk-installer` (installed as `prime-pkg-installer`) — install app packages and native `.tar.zst` packages on the device.
- `prime-device-detect.sh` and `device-profiles/` — detect the phone and load a device profile.
- `prime-runtime-setup.sh` — on-device runtime setup.
- `ui/qml/components/HaHead.qml` and the Android runtime app wrappers launch apps inside the runtime.

## Requirements
- Linux kernel with `binderfs` support.
- Wayland.
- A device profile for the phone (Pixel, Motorola Signature 27, Infinix Smart 20 or generic ARM64 GKI).

## Set up and start
```sh
prime-android-setup setup
prime-android-setup start
prime-android-ctl status
```

## Install apps
Apps can be installed from the Play Store in the OS (sandbox must be on) or from a local file on the device:
```sh
prime-pkg-installer install /path/to/app.pkg
prime-android-ctl launch com.example.app
```

## Windows PC note
Waydroid needs Linux `binderfs` and Wayland. A Windows PC cannot run the Android container. The UI and install scripts are present and testable with a stub, but Android apps run on a Linux/Android device.
