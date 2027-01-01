# Prime Harmattan OS

**Prime Harmattan OS** is a privacy-first Linux phone operating system for **Google Pixel (6-10)** and **Motorola Signature 27** (ARM64 Android phones). It is built around three pillars:

1. **Latest Mainline Linux Kernel** — Dynamically resolves and compiles the newest stable ARM64 release from `kernel.org` with hardened networking (`nftables`), DRM/KMS/Wayland graphics, and minimal telemetry attack surface.
2. **MeeGo Harmattan 1.2 UI ("Prime Shell")** — A modern Qt6/QML Wayland shell inspired by Nokia N9 / MeeGo 1.2 Harmattan:
   - Signature **3-pane swipe home**: *Events* feed, *Applications Launcher* (4-column squircle grid), and *Open Applications* live switcher.
   - **Edge-swipe multitasking** to minimize running apps back to the switcher.
   - **Pull-down Status Bar** with quick toggles and live Prime Firewall status.
3. **Prime Firewall** — Kernel-level and DNS-level anti-tracking defense:
   - **Zero Third-Party DNS**: Local **Unbound** recursive resolver talking directly to ICANN root DNS servers with DNSSEC.
   - **Anti-DNS-Leak Enforcement**: `nftables` drops outbound UDP/TCP port `53`, port `853` (DoT), and known DoH resolvers from any process other than `unbound`.
   - **Big-Company & Tracker Blocking**: Per-company blocklists for Google/Alphabet, Meta, Microsoft, Amazon, Apple, and ByteDance.

The OS does **not** run on Windows or on a PC desktop. Build it on a Linux host and install it on a supported phone.

## New in v1.0.2
- **Animated avatars:** clean Canvas avatar with mouth sync and facial expressions. Male for English, female for Asante Twi. No photo images.
- **Spectrum wallpaper:** clean blue glass sphere wallpaper (`spectrum.png`), with the RedNote tag and ID removed.
- **Emergency Call:** fixed in the lock screen unlock panel on the OS and preview.
- **Chess:** new Chess app with a real engine. White is the Prime Operator (human); Black plays on its own (2-ply alpha-beta search).
- **NFC:** real tag reading with libnfc (`nfc-list`) and neard control through `prime-nfc`.
- **Cast screen (Miracast):** real Wi-Fi P2P discovery and connection through `prime-cast` (wpa_supplicant).
- **Biometrics:** fingerprint (fprintd) and face (howdy) through `prime-biometric`.
- **Call recording:** `prime-callrec` with a Record call button in Phone.
- **USB OTG:** `prime-otg` with mount/unmount in Settings.
- **F-Droid and Aurora Store:** `prime-stores` downloads and installs through Waydroid.
- **Turn-by-turn navigation voice:** `prime-navvoice` with the offline Piper voice in Maps.
- **Camera modes:** Portrait, HDR bracket, Night, Video and Slow motion (120 fps).
- **Gallery:** auto-tagging (EXIF + colour, `prime-gallery`) and rclone cloud sync.
- All former "Still open" features are added to the OS. **All added to the OS.** Phone hardware tests are still needed.

---

## Folder Structure

```
PrimeOS/
├── config/          # Global OS config and ARM64 kernel config fragment
├── buildroot/       # Buildroot external tree (ARM64 defconfig, rootfs overlay, post-build/image)
├── firewall/        # Prime Firewall CLI, Unbound config, nftables rules, company blocklists
├── ui/              # MeeGo Harmattan 1.2 Qt6/QML shell (Prime Shell)
├── system/          # System libraries (libprime-*), services (primed, DNS guard), helpers
├── scripts/         # Kernel fetcher, ARM64 phone image builder, dual-boot and flash scripts
├── tests/           # Automated verification scripts
├── site/            # Dark OS information website and UI preview (GitHub Pages source)
├── preview/         # Browser UI mockup (HTML5). This is not the OS.
└── docs/            # Setup, analysis, fixes, feature guide, website notes
```

---

## Quick Start on a Linux Host

### 1. Install build tools
```bash
sudo apt update
sudo apt install -y build-essential git curl wget cpio gzip lz4 unzip \
    gcc-aarch64-linux-gnu bc bison flex libssl-dev libelf-dev \
    android-sdk-libsparse-utils mkbootimg abootimg busybox-static \
    adb fastboot squashfs-tools
```

### 2. Build the ARM64 phone image
```bash
make build          # same as: make build-android
```
Outputs in `out/android/`: `prime-os-rootfs.img`, `kernel-Image.gz`, `initramfs.cpio.gz`.
Two GGUF models and the English (Male) voice are optional and not in git (over 100 MB). See [`docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md`](docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md).

### 3. Install on Google Pixel or Motorola Signature 27
Follow [`docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md`](docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md) for unlock, `init_boot.img` / `boot.img` dual-boot, and restore steps.

### 4. Preview the UI
Open https://phos-source.github.io/Prime-Harmattan-OS-1.0/preview.html for the browser UI mockup. The site with real QML screenshots is https://phos-source.github.io/Prime-Harmattan-OS-1.0/.

---

## System Libraries & Services
The `system/` tree is part of the OS image and can also be built alone:
```bash
make system          # shared libraries + primed, prime-ctl, prime-dnsguard
make install-system  # install into /usr (root)
make test-system     # build and test the primed protocol (needs cc)
```
- `primed` is the platform daemon. It serves system state, events and helpers on `/run/prime/primed.sock`.
- `prime-backup` creates real `tar.gz` backups in `/sdcard/PrimeOS/backups`, encrypts them with AES-256 (openssl), restores them and sets the systemd timer.
- `prime-modem` sends USSD codes through ModemManager (`mmcli`) on the phone.
- `prime-call` makes real calls through oFono on the phone modem: `status`, `dial <number>`, `answer`, `hangup` and `hangupall`. The Phone app and the animated incoming call screen use it through `primed`.
- `prime-nfc`, `prime-cast`, `prime-biometric`, `prime-otg`, `prime-stores`, `prime-callrec`, `prime-navvoice` and `prime-gallery` are the real helpers for NFC, Miracast, biometrics, USB OTG, Android stores, call recording, navigation voice and gallery tagging/sync.
- `prime-drivers list | check` reports file systems and drivers.
- Offline voices: English (Male, Piper) and Asante Twi (sherpa-onnx) in `system/share/prime/voices`.
- Run `bash scripts/check-errors.sh` for static checks.

## Customization
- Edit `config/prime-os.conf` and `config/kernel/prime-arm64-android.fragment`.
- Device profiles: `android-runtime/device-profiles/google-pixel.conf` and `motorola-signature-27.conf`.
- Dual-boot: [`dualboot/prime-dualboot`](dualboot/prime-dualboot). On the phone run `prime-dualboot detect`, `install`, `next prime|android`, `boot`, `status` or `recover`.
- Firewall: `firewall/etc/prime-firewall.conf`, `firewall/lists/allowlist.conf`, `firewall/lists/companies/`.
- UI theme: `ui/qml/theme/HarmattanTheme.qml` and `ui/qml/main.qml`.
