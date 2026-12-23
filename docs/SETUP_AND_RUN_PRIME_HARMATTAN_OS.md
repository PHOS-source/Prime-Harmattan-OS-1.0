# Setup, Build, and Run Prime Harmattan OS 1.0

This guide explains how to set up and run **Prime Harmattan OS 1.0**, how to build bootable OS images (`x86_64` ISO, `ARM64` rootfs, and dual-boot `boot.img` / `init_boot.img`), and how to run and **dual-boot** it on **Google Pixel phones**, **Motorola Signature 27**, and **all other Android phones**.

---

## 1. Project Folder Layout

| Path | Purpose |
|---|---|
| `ui/qml/` | Primary Qt 6 / QML shell (edit here first, then mirror to `preview/index.html`) |
| `ui/qml/assets/` | Prime-E cyberface portraits (`cyberface-male.jpg`, `cyberface-female.jpg` from `folax_ai_draw_762956247-1849229236.png`) |
| `ui/qml/apps/apk/` | Real QML Waydroid/ART host wrappers (`MinecraftApp`, `EliminateSlimeApp`, `WhatsAppApp`, `RedNoteApp`, `ApkRunner`) |
| `ui/qml/components/PrimeAssistantPopup.qml` | Interactive Prime-1 + Prime-E audiovisual cyberface popup |
| `preview/index.html` | Browser preview mirroring `ui/qml/` (served from project root) |
| `APKs/` | Bundled Android APKs (`base.apk` WhatsApp, `Rednote/base.apk`, `Eliminate_Slime_027fc868.apk`, `Minecraft - Pocket Edition ...apk`) |
| `android-runtime/` | Waydroid setup, `prime-apk-convert`, `prime-device-detect.sh`, `prime-runtime-setup.sh`, and `device-profiles/` |
| `dualboot/` | `prime-dualboot` (hook manager for any phone), `init` (initramfs switcher), `prime-bootmenu.c` (framebuffer Volume/Power chooser) |
| `firewall/` | Prime Firewall CLI (`prime-firewall`), hardened `nftables`, tuning-hardened `Unbound`, `security_threats.list`, and company lists |
| `system/` | Platform C libraries (`libprime-*`), `primed`, `prime-drivers`, `prime-sandbox`, `prime-encrypt`, `permissions.conf`, `sandbox.conf`, `99-prime-hardening.conf` |
| `config/` | `prime-os.conf` and kernel fragments (`prime-x86_64.fragment`, `prime-arm64-android.fragment`) |
| `docs/` | This setup/build/dual-boot manual and `ANDROID_AND_INFINIX_SMART_20.md` |

---

## 2. How to Make the Images of Prime Harmattan OS

All Linux/ARM64 images are built inside **Linux** or **WSL2 (Ubuntu)** on Windows.

### 2.1 Install build dependencies (WSL2 Ubuntu / Linux)
```bash
sudo apt update
sudo apt install -y build-essential git curl wget cpio gzip lz4 unzip \
    gcc-aarch64-linux-gnu bc bison flex libssl-dev libelf-dev \
    android-sdk-libsparse-utils mkbootimg abootimg busybox-static \
    qemu-system-x86 qemu-system-arm squashfs-tools cryptsetup
```
On Windows PowerShell (elevated), you can also install WSL2 and QEMU with:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup-wsl-and-qemu.ps1
```

### 2.2 Build the x86_64 bootable PC / VM ISO (`prime-os.iso`)
```bash
make build
# or step by step:
bash firewall/lists/build-lists.sh
bash scripts/build-os.sh
```
Output: `out/prime-os.iso`
Boot it in QEMU:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\run-qemu.ps1
```
*(Or from Linux/WSL2: `make run`.)*

### 2.3 Build the ARM64 Android phone rootfs & boot image
```bash
make build-android
# Optional: supply a device-specific DTB extracted from your stock boot.img
PRIME_DEVICE_DTB=/path/to/stock.dtb make build-android
```
Outputs in `out/android/`:
- `prime-os-rootfs.img` — ext4 ARM64 root filesystem (copied onto `/sdcard/PrimeOS/` for dual-boot)
- `kernel-Image.gz` — mainline Linux ARM64 kernel compiled with `config/kernel/prime-arm64-android.fragment`
- `initramfs.cpio.gz` — initramfs archive (without models and APKs)
- `boot-prime-os.img` — RAM-disk boot image (if `mkbootimg` is installed). It puts the whole OS in the RAM disk, so it does not fit a phone boot partition. **Do not flash it to a phone.**

The models and bundled APKs go into `prime-os-rootfs.img` only. On a phone, copy `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img` and boot with the dual-boot image from section 2.4.

> **Large files are not in this repository:** GitHub rejects files larger than 100 MB. Download the two GGUF models and the English (Male) voice into the project folders before you run `make build-android`. See `docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md`.

### 2.4 Build the Dual-Boot chooser image (`boot-dualboot-prime-os.img` or `init_boot-dualboot-prime-os.img`)
`scripts/build-dualboot-image.sh` **automatically detects and preserves** your stock image's `header_version` (v2, v3, or v4), `page size`, `os version`, `os patch level`, and `cmdline`, and handles both `gzip` and `lz4` ramdisks!

- **Older phones (Android 9–12, boot header v2/v3):** extract your exact build's `boot.img`:
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/stock-boot.img
  # Output: out/android/boot-dualboot-prime-os.img
  ```
- **Modern GKI 2.0 phones (Pixel 7–10, Motorola Signature 27, Android 13–16, boot header v4):** extract your exact build's **`init_boot.img`** (which holds the generic ramdisk while `boot.img` holds the kernel):
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/stock-init_boot.img
  # Output: out/android/init_boot-dualboot-prime-os.img
  ```

> **Install on the phone:** Copy `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img` and flash the dual-boot image (`boot-dualboot-prime-os.img` or `init_boot-dualboot-prime-os.img`). Do not flash `boot-prime-os.img` to a phone. It holds the whole OS in the RAM disk and does not fit the boot partition.

> **Backup Warning:** Always keep verified offline backups of your exact firmware's `boot.img`, `init_boot.img` (if present), and `vbmeta.img`. Unlocking the bootloader erases all user data on Pixel, Motorola, and most Android phones.

---

## 3. Running & Dual-Booting on Google Pixel Phones (Pixel 6 / 7 / 8 / 9 / 10)

Google Pixel phones have the cleanest official bootloader unlock flow and A/B partition slots.

### 3.1 Device Profile & Drivers
Profile: `android-runtime/device-profiles/google-pixel.conf`
- **Storage:** UFS (`ufshcd_pltfrm`)
- **GPU:** ARM Mali (`panthor` / `panfrost` + Vulkan)
- **Wi-Fi / BT:** Broadcom (`brcmfmac` + `hci_bcm`)
- **Boot ramdisk:**
  - **Pixel 6 / 6 Pro / 6a:** `boot.img` (header v4)
  - **Pixel 7 / 7a / 8 / 8a / 9 / 9a / 10 series:** `init_boot.img` (header v4)

### 3.2 Step-by-Step Dual-Boot on Pixel
1. **Enable OEM Unlocking & USB Debugging:**
   - Settings → About phone → tap **Build number** 7 times.
   - Settings → System → Developer options → enable **OEM unlocking** and **USB debugging**.
2. **Unlock Bootloader:**
   ```powershell
   adb reboot bootloader
   fastboot flashing unlock
   ```
   Confirm on the phone with Volume + Power.
3. **Push `prime-os-rootfs.img` and `prime-dualboot`:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup-dualboot-any-phone.ps1 -Next prime
   ```
4. **Option A — Shared-Kernel Dual-Boot (keeps Android intact, safest):**
   - **Recommended (no boot image overwrite):** Root Android with Magisk or KernelSU and let `prime-dualboot` install `/data/adb/service.d/prime-dualboot.sh`.
   - **Initramfs Menu (hardware Volume Up/Down + Power chooser):** repack your stock `init_boot.img` (Pixel 7+) or `boot.img` (Pixel 6) with `scripts/build-dualboot-image.sh`, then flash:
     ```powershell
     adb reboot bootloader
     fastboot --disable-verity --disable-verification flash vbmeta stock-vbmeta.img
     fastboot flash init_boot out\android\init_boot-dualboot-prime-os.img   # Pixel 7+
     # or for Pixel 6:
     # fastboot flash boot out\android\boot-dualboot-prime-os.img
     fastboot reboot
     ```
5. **Option B — A/B Slot Dual-Boot:**
   Keep stock Android on Slot A and flash the dual-boot image on Slot B, switching with `fastboot set_active a` or `fastboot set_active b`. Keep `prime-os-rootfs.img` at `/sdcard/PrimeOS/prime-os-rootfs.img`.
6. **Restore Stock Pixel at any time:**
   ```powershell
   fastboot flash vbmeta stock-vbmeta.img
   fastboot flash init_boot stock-init_boot.img   # or boot stock-boot.img
   fastboot reboot
   ```

---

## 4. Running & Dual-Booting on Motorola Signature 27

Profile: `android-runtime/device-profiles/motorola-signature-27.conf`

### 4.1 Prepare & Unlock Bootloader
1. On the phone: **Settings → About phone** → tap **Build number** 7 times.
2. **Settings → System → Developer options** → turn on **USB debugging** and **OEM unlocking**.
3. On Motorola phones, also set companion/runtime apps to **Battery optimization → Unrestricted** so background services aren't killed.
4. *(Only needed for custom boot/`init_boot` flashing or root)* Unlock via Motorola's official bootloader unlock portal:
   ```powershell
   adb reboot bootloader
   fastboot oem get_unlock_data
   # Paste the string into Motorola's portal to receive your unlock key, then:
   fastboot oem unlock <YOUR_UNLOCK_KEY>
   ```
   *(Skip bootloader unlocking if you only want non-root Route A — Termux + proot + Qt/QML shell!)*

### 4.2 Dual-Boot on Motorola Signature 27
- **With Magisk / KernelSU (Recommended, keeps stock boot intact):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\scripts\setup-dualboot-any-phone.ps1 -Next prime
  ```
  Switch OS anytime inside Android/Prime OS:
  ```sh
  prime-dualboot status
  prime-dualboot next prime      # Next reboot enters Prime Harmattan OS
  prime-dualboot next android    # Next reboot enters Android
  prime-dualboot recover         # Emergency fallback to Android & resets fail counter
  ```
- **With Initramfs Chooser (`init_boot.img` / `boot.img` repack):**
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/moto-stock-init_boot.img
  ```
  Flash `vbmeta` with `--disable-verity --disable-verification` plus the repacked image via `fastboot`.
- **On-device runtime setup inside Prime Harmattan OS:**
  ```sh
  sudo prime-runtime-setup setup
  prime-drivers check
  ```

---

## 5. Dual-Booting on ALL Other Android Phones

Prime Harmattan OS supports **four dual-boot paths** so you can run it alongside Android on virtually any modern ARM64 phone:

| Path | Needs Unlocked Bootloader? | Best For | Safety / Recovery |
|---|---|---|---|
| **1. Magisk / KernelSU `service.d` hook** (`prime-dualboot`) | Yes (root) | Pixel, Motorola, OnePlus, Xiaomi, Nothing, most phones | Keeps stock `boot.img` untouched; **3 failed boots auto-recover to Android** |
| **2. Initramfs Boot Menu** (`build-dualboot-image.sh`) | Yes | True pre-Android Volume-Key menu (`Prime / Android / Recovery / Power off`) | Keep `stock-boot.img` / `stock-init_boot.img` backup; 3-fail safe mode |
| **3. A/B Slot Dual-Boot** (`fastboot set_active`) | Yes | A/B slot devices (Pixel, OnePlus, Motorola) | Zero risk to primary slot |
| **4. Non-root Termux + proot + Qt6/QML** | **No** | Locked carrier phones, Samsung non-unlockable variants, quick trials | Zero partition edits; uninstall removes everything cleanly |

### SoC / Vendor Notes
- **Qualcomm Snapdragon:** `drm_msm` (Adreno), `ath11k` Wi-Fi, `hci_qca`, `ufshcd_pltfrm`.
- **MediaTek Dimensity / Helio:** `mediatek_drm`, `mt7921e`/`mt76`, `hci_mtk`, `mmc_block`/`ufshcd_pltfrm`. Note: some MediaTek bootloaders disable `fastboot boot` temporary boots; use Magisk `service.d` or flash `boot` + patched `vbmeta`.
- **Samsung Exynos / Snapdragon:** Samsung uses **Odin Download Mode** rather than `fastboot`. Use Route 4 (Termux/proot) or patch `AP_*.tar` with Magisk for Route 1 (`prime-dualboot`).
- **Shared-Kernel Firewall Note:** When dual-booting via shared Android kernel, `Prime Firewall` (`nftables`) requires `CONFIG_NF_TABLES=y` in that kernel. Check with `prime-drivers check` or `zcat /proc/config.gz | grep NF_TABLES`.

---

## 6. Installing the 4 Bundled APKs & Media

The 4 simulated mini-games/apps have been **removed** and replaced with **real QML Waydroid/ART host wrappers** (`ui/qml/apps/apk/`).

> **Note:** The build copies every APK file it finds in `APKs/` into `/sdcard/PrimeOS/APKs/` in the image. The repository includes `Minecraft` and `Eliminate Slime`. The three files larger than 100 MB (`APKs/base.apk`, `APKs/Rednote/base.apk`, `APKs/Subway_Surfers_City_2.8.1.xapk`) are not in the repository. To add them, put them in `APKs/` before the build. See `docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md`.

| App | Package | Bundled File | Size | Real Technical Note |
|---|---|---|---|---|
| **Minecraft** | `com.mojang.minecraftpe` | `APKs/Minecraft - Pocket Edition 1.1.5.0 (872010500) aka_ 1.1.5 (x86-jb).apk` | 56.7 MB | **32-bit `x86` APK** — runs natively on x86_64 Waydroid/QEMU; ARM64 phones need an `arm64-v8a` / `armeabi-v7a` build or x86 translation. |
| **Eliminate Slime** | `com.eliminateslime.youfa.aha` | `APKs/Eliminate_Slime_027fc868.apk` | 30.8 MB | **`armeabi-v7a` (32-bit ARM)** — needs 32-bit ARM kernel support or `libndk_translation` / `libhoudini` on 64-bit-only ARM64 phones. |
| **WhatsApp** | `com.whatsapp` | `APKs/base.apk` | 135.1 MB | **Split base APK** (13 DEX files, no `lib/<abi>/` inside base). Provide matching `split_config.*.apk` files via `adb install-multiple`. |
| **RedNote** | `com.xingin.xhs` | `APKs/Rednote/base.apk` | 145.2 MB | **Split base APK** (22 DEX files, no `lib/<abi>/` inside base). Provide matching `split_config.*.apk` files via `adb install-multiple`. |

Install standalone APKs via ADB or Waydroid:
```bash
adb install -r "APKs/Eliminate_Slime_027fc868.apk"
# Or inside Prime Harmattan OS (Waydroid container):
prime-pkg-installer install "APKs/Eliminate_Slime_027fc868.apk"
# Generate a new QML wrapper for any other APK:
bash android-runtime/prime-apk-convert path/to/app.apk com.example.app "My App"
```

Copy media files to Android storage:
```bash
adb push "Eminem_-_Not_Afraid(720p).mp4" /sdcard/DCIM/
adb push "Kumasi_in_1950___Rare_Gold_Coast_Archive_Footage_Before_Independence(360p).mp4" /sdcard/DCIM/
adb push "OSIBISA_-_Welcome_Home(360p).mp3" /sdcard/Music/
```

---

## 7. Run the Preview & QML Shell on a Computer

### Browser Preview (must be served from the **project root**)
```powershell
# With Python 3:
python -m http.server 62156 --bind 127.0.0.1
# Or with Bun:
bun serve . --listen 127.0.0.1:62156
```
Open: `http://127.0.0.1:62156/preview/index.html` in Chrome or Edge (needed for live Camera, Mic, Speech Recognition, and Speech Synthesis).

### Qt 6 / QML Shell
```powershell
python -m pip install PySide6
python -c "import sys; from PySide6.QtGui import QGuiApplication; from PySide6.QtQml import QQmlApplicationEngine; app=QGuiApplication(sys.argv); e=QQmlApplicationEngine(); e.load('ui/qml/main.qml'); sys.exit(app.exec())"
```

### Offline `.gguf ai model runner`
```bash
cc -O3 -funroll-loops -std=c11 -D_GNU_SOURCE -pthread \
  -o gguf-ai-model-runner system/daemons/gguf-ai-model-runner.c -lm
./gguf-ai-model-runner "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf" -i
./gguf-ai-model-runner "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf" -i
```

---

## 8. Prime-E Cyberface Assistant, Gestures & Security

- **Gestures:**
  - **Swipe left or right inside any app** → moves intuitively to **Open Applications**.
  - **Swipe left or right on the bottom gesture bar** → switches between open apps.
  - **Swipe down from the top of an app** → quits the app (saves battery).
  - **Touch and hold the green neon notch** → opens **Prime Assistant** (`Prime-1 + Prime-E`) and **speaks aloud immediately**.
- **Prime-E Audiovisual Cyberface:**
  - `Prime Assistant` sits at the top, the animated interactive cyberface directly below, followed by the model bar, chat, tools, and input bar.
  - **English (Male)** voice displays the male cyberface; **Asante Twi** displays the female cyberface (created from `folax_ai_draw_762956247-1849229236.png`).
  - **Animated cyberface:** the stills are converted into seamless talking-head animations by `scripts/make-cyberface-animation.py` (Seedance 2.5 image-to-video), producing `cyberface-male.mp4` / `cyberface-female.mp4` (and an optional animated `.webp`). The popup and the preview **auto-play** these when present; otherwise a procedural animation (breathing, blinking, lip-synced mouth, head tilt, brow lift, eye squint) drives the still. The old glow/emblem animation behind the portrait was removed.
  - **Inline keyboard:** the ⌨ button in the Prime Assistant popup now opens the **Gboard-style Prime Keyboard inline** (contextual suggestions, top number row, long-press accents, Emoji/GIF/Clipboard/Voice, T9, English & Asante Twi) instead of leaving the assistant.
- **Security, Firewall & Encryption:**
  - `prime-firewall` adds `timeout 1h` temporary approvals, rate-limited logs, DHCP/NTP/WireGuard bootstrap, STUN/WebRTC leak drop, `security_threats.list`, and allowlist-aware subdomain matching.
  - `prime-sandbox` isolates untrusted apps/Android runtimes (bubblewrap/namespaces/cgroup limits).
  - `prime-encrypt` manages LUKS2 (AES-256-XTS + Argon2id) and Android `fscrypt`.
  - `99-prime-hardening.conf` applies TCP BBR, zRAM tuning, ASLR, `kptr_restrict=2`, `ptrace_scope=2`, and anti-spoofing.

---

## 9. Boot Animation, Multi-Language Support & Wallpapers

### 9.1 Procedural boot animation (no photo slides)
`ui/qml/components/BootAnimation.qml` and the preview now render a **fully procedural** boot animation instead of the three `assets/boot/boot-*.jpg` photo slides: a twinkling starfield, a rising glowing glass globe wrapped by the five Prime colours on an orbiting ring, and a warm Harmattan horizon glow. The **"PRIME HARMATTAN OS"** title, the **"Welcome Prime Operator"** line, the progress **bar**, the boot-step log and **Tap to skip** are all preserved.
> `scripts/make-boot-seedance.py` (Seedance 2.5 text-to-video) is still available if you prefer a generated cinematic clip; the procedural animation needs no API key or assets.

### 9.2 Multi-language support (English default)
Settings → **Gestures & System → System Language** offers **English (default), Asante Twi, Hausa, Yoruba, Swahili, French, Spanish, Portuguese, German, Arabic, Chinese and Hindi**. The choice is stored as `systemLanguage`, localizes the boot greeting through `main.qml`'s `tr()` table, and drives the Prime Assistant voice/cyberface (**Asante Twi → female voice + female cyberface**; all others → male/English). Add more languages by extending the `languages` model and the `i18n` table in `ui/qml/main.qml` (mirrored by `PRIME_LANGS` / `PRIME_I18N` in `preview/index.html`).

### 9.3 Wallpapers
Settings → **Appearance & Theme → Wallpaper** shows real generated wallpaper thumbnails (`ui/qml/assets/wallpapers/*.png`: `harmattan-bokeh`, `midnight-ocean`, `aurora-night`, `solar-dawn`). Selecting one paints the shell background immediately (fixed: the previous near-black colour fallback made switching look like nothing happened).

---

## 10. Verification & Troubleshooting

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\verify-prime-os.ps1
```
Inside Linux/WSL2:
```bash
bash scripts/check-errors.sh
make test-firewall
make test-system
```

| Problem | Fix |
|---|---|
| `adb devices` shows nothing | Use a data USB cable, enable USB debugging, accept the prompt on the phone. |
| Video/audio fails to load in preview | Serve the project root folder, not `preview/`. |
| Camera / Mic denied | Allow permissions in Chrome/Edge and use `http://127.0.0.1` or `https://`. |
| Phone won't boot after custom `init_boot` / `boot` flash | Boot to fastboot and re-flash your backed-up `stock-vbmeta.img` + `stock-init_boot.img` / `stock-boot.img`. |
| Split APK fails with `INSTALL_FAILED_MISSING_SPLIT` | Use `adb install-multiple base.apk split_config.*.apk`. |
| `Minecraft` x86 APK won't install on Pixel / Motorola | Use an `arm64-v8a` / `armeabi-v7a` APK build (the bundled file only has `lib/x86/`). |
| Dual-boot looped back to Android | That's safe mode after 3 failed boots. Run `prime-dualboot status` and inspect `/sdcard/PrimeOS/logs/boot.log`. |
