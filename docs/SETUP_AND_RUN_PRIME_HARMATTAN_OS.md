# Setup, Build, and Run Prime Harmattan OS 1.0.2

This guide explains how to build **Prime Harmattan OS 1.0.2** on a Linux host and install it on **Google Pixel phones (6-10)** and **Motorola Signature 27**. Other ARM64 Android phones (for example Infinix Smart 20) can use the same steps with a device profile.

The OS runs only on ARM64 phones. It does not run on Windows or on a PC desktop. `make build` builds the phone image (`make build-android`).

---

## 1. Project Folder Layout

| Path | Purpose |
|---|---|
| `ui/qml/` | Primary Qt 6 / QML shell (edit here first, then mirror to `preview/index.html`) |
| `ui/qml/assets/` | Wallpapers including Spectrum |
| `ui/qml/components/PrimeAssistantPopup.qml` | Interactive Prime-1 + Prime-E popup with the animated avatar |
| `ui/qml/components/PrimeAvatar.qml` | Canvas animated avatar: mouth sync, expressions, male and female variants |
| `preview/index.html` | Browser UI mockup (not the OS) |
| `android-runtime/` | Waydroid setup, `prime-device-detect.sh`, `prime-runtime-setup.sh`, `device-profiles/` |
| `dualboot/` | `prime-dualboot` hook manager, `init` initramfs switcher, `prime-bootmenu.c` chooser |
| `firewall/` | Prime Firewall CLI, `nftables`, hardened `Unbound`, company lists |
| `system/` | Platform C libraries, `primed`, `prime-drivers`, `prime-sandbox`, `prime-encrypt`, `prime-backup`, `prime-modem` |
| `config/` | `prime-os.conf` and ARM64 kernel fragment (`prime-arm64-android.fragment`) |
| `site/public/` | Dark OS information website and UI preview (GitHub Pages) |
| `docs/` | This manual and the other guides |

---

## 2. Build the Phone Image (Linux host)

### 2.1 Install build dependencies (Ubuntu / Debian)
```bash
sudo apt update
sudo apt install -y build-essential git curl wget cpio gzip lz4 unzip \
    gcc-aarch64-linux-gnu bc bison flex libssl-dev libelf-dev \
    android-sdk-libsparse-utils mkbootimg abootimg busybox-static \
    adb fastboot squashfs-tools
```

### 2.2 Build the ARM64 Android phone rootfs & kernel
```bash
make build
# Optional: supply a device-specific DTB extracted from your stock boot.img
PRIME_DEVICE_DTB=/path/to/stock.dtb make build
```
Outputs in `out/android/`:
- `prime-os-rootfs.img` — ext4 ARM64 root filesystem (copied onto `/sdcard/PrimeOS/` for dual-boot)
- `kernel-Image.gz` — mainline Linux ARM64 kernel compiled with `config/kernel/prime-arm64-android.fragment`
- `initramfs.cpio.gz` — initramfs archive (without models)
- `boot-prime-os.img` — RAM-disk boot image (if `mkbootimg` is installed). It holds the whole OS in the RAM disk and does **not** fit a phone boot partition. **Do not flash it to a phone.**

The models go into `prime-os-rootfs.img` only. On the phone, copy `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img` and boot with the dual-boot image from section 2.3.

> **Large files are not in this repository:** GitHub rejects files larger than 100 MB. Download the two GGUF models and the English (Male) voice into the project folders before you run `make build`. See `docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md`.

### 2.3 Build the dual-boot chooser image
`scripts/build-dualboot-image.sh` detects and preserves your stock image's `header_version`, `page size`, `os version`, `os patch level`, and `cmdline`, and handles `gzip` and `lz4` ramdisks.

- **Older phones (Android 9-12, boot header v2/v3):** use stock `boot.img`:
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/stock-boot.img
  # Output: out/android/boot-dualboot-prime-os.img
  ```
- **Modern GKI 2.0 phones (Pixel 6-10, Motorola Signature 27, Android 13-16, header v4):** use stock **`init_boot.img`**:
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/stock-init_boot.img
  # Output: out/android/init_boot-dualboot-prime-os.img
  ```

> **Install on the phone:** Copy `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img` and flash the dual-boot image (`boot-dualboot-prime-os.img` or `init_boot-dualboot-prime-os.img`). Do not flash `boot-prime-os.img`.

> **Backup Warning:** Keep verified offline backups of your exact firmware `boot.img`, `init_boot.img` (if present), and `vbmeta.img`. Unlocking the bootloader erases all user data on Pixel, Motorola, and most Android phones.

---

## 3. Install on Google Pixel Phones (Pixel 6 / 7 / 8 / 9 / 10)

Profile: `android-runtime/device-profiles/google-pixel.conf`
- **Storage:** UFS (`ufshcd_pltfrm`)
- **GPU:** ARM Mali (`panthor` / `panfrost` + Vulkan)
- **Wi-Fi / BT:** Broadcom (`brcmfmac` + `hci_bcm`)
- **Boot ramdisk:** Pixel 6 uses `boot.img`; Pixel 7/7a/8/8a/9/9a/10 series use `init_boot.img` (header v4)

### Steps
1. **Enable OEM Unlocking & USB Debugging:**
   - Settings → About phone → tap **Build number** 7 times.
   - Settings → System → Developer options → enable **OEM unlocking** and **USB debugging**.
2. **Unlock Bootloader:**
   ```bash
   adb reboot bootloader
   fastboot flashing unlock
   ```
   Confirm on the phone with Volume + Power.
3. **Push `prime-os-rootfs.img` and set the next boot:**
   ```bash
   adb push out/android/prime-os-rootfs.img /sdcard/PrimeOS/prime-os-rootfs.img
   adb push dualboot/prime-dualboot /data/local/tmp/prime-dualboot
   adb shell su -c "sh /data/local/tmp/prime-dualboot install"
   adb shell su -c "prime-dualboot next prime"
   ```
   (Use Magisk or KernelSU for root. `prime-dualboot` keeps the stock boot image and installs `/data/adb/service.d/prime-dualboot.sh`.)
4. **Option A — Initramfs Menu (Volume Up/Down + Power chooser):** repack your stock `init_boot.img` (Pixel 7+) or `boot.img` (Pixel 6), then flash:
   ```bash
   adb reboot bootloader
   fastboot --disable-verity --disable-verification flash vbmeta stock-vbmeta.img
   fastboot flash init_boot out/android/init_boot-dualboot-prime-os.img   # Pixel 7+
   # Pixel 6: fastboot flash boot out/android/boot-dualboot-prime-os.img
   fastboot reboot
   ```
5. **Option B — A/B Slot Dual-Boot:** keep stock Android on Slot A, flash the dual-boot image on Slot B, and switch with `fastboot set_active a` or `fastboot set_active b`. Keep `prime-os-rootfs.img` at `/sdcard/PrimeOS/prime-os-rootfs.img`.
6. **Restore stock Pixel:**
   ```bash
   fastboot flash vbmeta stock-vbmeta.img
   fastboot flash init_boot stock-init_boot.img   # or boot stock-boot.img
   fastboot reboot
   ```

---

## 4. Install on Motorola Signature 27

Profile: `android-runtime/device-profiles/motorola-signature-27.conf`

### 4.1 Prepare & unlock bootloader
1. On the phone: **Settings → About phone** → tap **Build number** 7 times.
2. **Settings → System → Developer options** → turn on **USB debugging** and **OEM unlocking**.
3. Set companion/runtime apps to **Battery optimization → Unrestricted** so background services are not killed.
4. Unlock via Motorola's official bootloader unlock portal:
   ```bash
   adb reboot bootloader
   fastboot oem get_unlock_data
   # Paste the string into Motorola's portal to get your unlock key, then:
   fastboot oem unlock <YOUR_UNLOCK_KEY>
   ```

### 4.2 Dual-boot on Motorola Signature 27
- **With Magisk / KernelSU (recommended, keeps stock boot intact):**
  ```bash
  adb push out/android/prime-os-rootfs.img /sdcard/PrimeOS/prime-os-rootfs.img
  adb push dualboot/prime-dualboot /data/local/tmp/prime-dualboot
  adb shell su -c "sh /data/local/tmp/prime-dualboot install"
  adb shell su -c "prime-dualboot next prime"
  ```
  Switch OS at any time:
  ```sh
  prime-dualboot status
  prime-dualboot next prime      # next reboot enters Prime Harmattan OS
  prime-dualboot next android    # next reboot enters Android
  prime-dualboot recover         # emergency fallback to Android, resets fail counter
  ```
- **With Initramfs Chooser (`init_boot.img` repack):**
  ```bash
  bash scripts/build-dualboot-image.sh /path/to/moto-stock-init_boot.img
  adb reboot bootloader
  fastboot --disable-verity --disable-verification flash vbmeta stock-vbmeta.img
  fastboot flash init_boot out/android/init_boot-dualboot-prime-os.img
  fastboot reboot
  ```
- **On-device runtime setup inside Prime Harmattan OS:**
  ```sh
  sudo prime-runtime-setup setup
  prime-drivers check
  ```

---

## 5. Dual-Boot Paths for Other ARM64 Phones

| Path | Needs unlocked bootloader? | Best for | Safety / recovery |
|---|---|---|---|
| **1. Magisk / KernelSU `service.d` hook** (`prime-dualboot`) | Yes (root) | Pixel, Motorola, Infinix, most ARM64 phones | Keeps stock `boot.img`; 3 failed boots auto-recover to Android |
| **2. Initramfs Boot Menu** (`build-dualboot-image.sh`) | Yes | Pre-Android Volume-Key menu | Keep stock image backup; 3-fail safe mode |
| **3. A/B Slot Dual-Boot** (`fastboot set_active`) | Yes | A/B slot devices | Zero risk to primary slot |
| **4. Non-root Termux + proot + Qt6/QML** | No | Locked devices, quick trials | Zero partition edits |

SoC notes:
- **Qualcomm Snapdragon:** `drm_msm` (Adreno), `ath11k` Wi-Fi, `hci_qca`, `ufshcd_pltfrm`.
- **MediaTek Dimensity / Helio:** `mediatek_drm`, `mt7921e`/`mt76`, `hci_mtk`, `mmc_block`/`ufshcd_pltfrm`.
- **Shared kernel firewall:** when dual-booting via shared Android kernel, Prime Firewall needs `CONFIG_NF_TABLES=y`. Check with `prime-drivers check` or `zcat /proc/config.gz | grep NF_TABLES`.

---

## 6. Copy Media to the Phone
```bash
adb push "Eminem_-_Not_Afraid(720p).mp4" /sdcard/DCIM/
adb push "Kumasi_in_1950___Rare_Gold_Coast_Archive_Footage_Before_Independence(360p).mp4" /sdcard/DCIM/
adb push "OSIBISA_-_Welcome_Home(360p).mp3" /sdcard/Music/
```

---

## 7. Browser UI Preview (Not the OS)

The website has a browser UI mockup at `/preview.html` (source `preview/index.html`). It runs in a desktop browser and simulates the shell. It is not the OS and cannot run Android apps, telephony, backup or the modem.

To serve the UI mockup locally from the project root on a Linux host:
```bash
python3 -m http.server 62156 --bind 127.0.0.1
# Open http://127.0.0.1:62156/preview/index.html
```

To render the real QML shell to an image on a Linux host:
```bash
python3 scripts/grab-qml-preview.py preview/qml-preview-home.png
python3 scripts/grab-qml-preview.py preview/qml-preview-status.png --drawer
```
The script uses the Qt `offscreen` platform.

---

## 8. Prime-E Animated Avatar Assistant, Gestures & Security

- **Gestures:**
  - **Swipe left or right inside any app** → moves to **Open Applications**.
  - **Swipe left or right on the bottom gesture bar** → switches between open apps.
  - **Swipe down from the top of an app** → quits the app.
  - **Touch and hold the green neon notch** → opens **Prime Assistant** (`Prime-1 + Prime-E`) and speaks aloud.
- **Prime-E Animated Avatar:**
  - English (Male) voice displays the male animated avatar; Asante Twi displays the female animated avatar.
  - The avatar is drawn live on a Canvas by `PrimeAvatar.qml`. It has no photo or video files. The mouth moves in sync with speech, and the face shows expressions for idle, listening, thinking, seeing and speaking, plus blinking and gaze.
  - Inline keyboard: the keyboard button in the assistant opens the Gboard-style Prime Keyboard inline.
- **Security, Firewall & Encryption:**
  - `prime-firewall`, `prime-sandbox`, `prime-encrypt`, `99-prime-hardening.conf` as described in the analysis doc.
  - `prime-backup` writes real tar.gz backups (AES-256 with openssl) to `/sdcard/PrimeOS/backups`; Backup app and systemd timer use it.
  - SIM services: Settings sends USSD codes through `prime-modem` and ModemManager (`mmcli`).

---

## 9. Boot Animation, Languages, Wallpapers

- **Procedural boot animation:** `ui/qml/components/BootAnimation.qml` renders a starfield, glowing globe and Harmattan horizon glow with the progress bar, boot log and Tap to skip.
- **Languages:** English (default), Asante Twi, Hausa, Yoruba, Swahili, French, Spanish, Portuguese, German, Arabic, Chinese, Hindi.
- **Wallpapers:** Settings → Appearance & Theme → Wallpaper shows generated thumbnails (`harmattan-bokeh`, `midnight-ocean`, `aurora-night`, `solar-dawn`, `spectrum`). Spectrum is the clean blue glass sphere image.

---

## 10. Verification & Troubleshooting

On the Linux host:
```bash
bash scripts/check-errors.sh
make test-firewall
make test-system
```
On the phone:
```sh
prime-gesture status
prime-gesture touch
prime-gesture tune
prime-drivers check
prime-backup list
prime-modem status
```

| Problem | Fix |
|---|---|
| `adb devices` shows nothing | Use a data USB cable, enable USB debugging, accept the prompt on the phone. |
| Phone won't boot after custom `init_boot` / `boot` flash | Boot to fastboot and re-flash your backed-up `stock-vbmeta.img` + `stock-init_boot.img` / `stock-boot.img`. |
| Dual-boot looped back to Android | Safe mode after 3 failed boots. Run `prime-dualboot status` and read `/sdcard/PrimeOS/logs/boot.log`. |
| Backup fails with "openssl is not installed" | Rebuild the image with OpenSSL enabled (`BR2_PACKAGE_OPENSSL=y`, set in the ARM64 defconfig). |
| USSD fails with "mmcli is not installed" | Install ModemManager in the phone image and make sure the modem is up (`mmcli -L`). |
