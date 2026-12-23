# Running Prime OS on Android Phones & Infinix Smart 20

## 1. Android Phone Hardware Requirements

To run **Prime OS (ARM64 + MeeGo Harmattan 1.2 UI + Prime Firewall)** natively on an Android smartphone, the device should meet:

| Component | Minimum Requirement | Recommended |
|---|---|---|
| **CPU Architecture** | 64-bit ARMv8-A (`aarch64`) | ARMv8.2-A / Cortex-A75 + A55 or newer |
| **RAM** | 2 GB | 3 GB – 4 GB+ (Qt6/Wayland + Unbound) |
| **Free Storage** | 4 GB (initramfs + rootfs) | 8 GB+ |
| **Display** | Framebuffer / DRM-KMS panel with `evdev` multitouch | 720p+ IPS/OLED with mainline DRM or Halium/libhybris |
| **Bootloader** | **Unlockable** via `fastboot flashing unlock` (no permanent carrier/MDM lock) | Unlocked bootloader + downloadable stock firmware (`boot.img`, `vbmeta.img`) |
| **Kernel Support** | `CONFIG_NF_TABLES`, `CONFIG_NETFILTER_XT_MATCH_OWNER`, `CONFIG_DEVTMPFS`, `CONFIG_INPUT_EVDEV` | Mainline Linux DTS support *or* device vendor kernel source + DTB |

> **Important Technical Reality for Android Phones:**
> Unlike x86 PCs (which standardize on ACPI/UEFI/DRM), Android SoCs—especially MediaTek chipsets—need a **device-specific Device Tree Blob (`.dtb`)** and vendor drivers/firmware for the display panel, touchscreen, Wi-Fi, and cellular modem.
> - On phones without full mainline Linux support, you must supply the phone's **extracted stock `.dtb`** (`PRIME_DEVICE_DTB=/path/to/dtb`) or compile your device's vendor kernel tree with `config/kernel/prime-arm64-android.fragment` applied.

---

## 2. Infinix Smart 20 Compatibility Check

Reported hardware specifications of the **Infinix Smart 20** (MediaTek Helio G81 Ultimate):
- **SoC:** MediaTek Helio G81 Ultimate (12 nm, Octa-core ARM64 `aarch64`) — **Meets CPU arch**
- **RAM:** 3 GB or 4 GB — **Meets & exceeds RAM requirement**
- **Storage:** 64 GB or 128 GB + microSD — **Meets storage requirement**
- **Display:** 6.78" IPS LCD, 720×1576, 120 Hz
- **OS / Bootloader:** Android 16 (XOS 16) with MediaTek Verified Boot (AVB 2.0)

### Critical Warnings Before Flashing an Infinix Smart 20
1. **Back up stock firmware first:** Always extract or obtain your exact build's stock `boot.img` and `vbmeta.img` before modifying partitions.
2. **Financing / MDM locks:** Units bought on installment plans (e.g., EasyBuy / PayJoy) block `fastboot flashing unlock` at the bootloader level.
3. **MediaTek `fastboot boot` limitation:** Many MediaTek bootloaders disable temporary `fastboot boot` and require flashing `boot` + patching `vbmeta`.
4. **Display / Wi-Fi / Modem Bring-Up:** Because the Helio G81 Ultimate does not have full out-of-the-box mainline Linux drivers for its display/Wi-Fi/modem, running the generic mainline ARM64 image may boot to serial/USB-RNDIS or basic framebuffer until you pass the extracted stock `dtb` (`PRIME_DEVICE_DTB`) or build with the Infinix Smart 20's kernel source + `config/kernel/prime-arm64-android.fragment`.

---

## 3. Step-by-Step: How to Boot Prime OS on Infinix Smart 20

### Step 1 — Install PC Tools & Build the ARM64 Android Image
1. On Windows, install Android Platform Tools (`adb` & `fastboot`):
   ```powershell
   winget install Google.PlatformTools
   ```
2. Inside WSL2 (Ubuntu), build the ARM64 Android image:
   ```bash
   cd /mnt/c/Users/redst/.gemini/antigravity/scratch/PrimeOS
   make build-android
   ```
   *(If you extracted your stock `dtb` from your Infinix Smart 20 `boot.img`, pass it as `PRIME_DEVICE_DTB=/path/to/dtb make build-android`.)*

   Outputs are placed in `out/android/`:
   - `prime-os-rootfs.img` — the OS image. Copy it to `/sdcard/PrimeOS/prime-os-rootfs.img` on the phone.
   - `kernel-Image.gz` and `initramfs.cpio.gz` — kernel and RAM disk for QEMU tests.

   > **Do not flash `boot-prime-os.img` to a phone.** It puts the whole OS in the RAM disk. It is larger than a phone boot partition, even without the models. Use the dual-boot image below and keep `prime-os-rootfs.img` on `/sdcard/PrimeOS/`.

### Step 2 — Unlock the Bootloader on Infinix Smart 20
*(This factory-resets the phone—back up all personal data first!)*
1. On the phone: **Settings → About Phone** → tap **Build Number** 7 times.
2. Go to **Settings → System → Developer Options** → enable **USB Debugging** and **OEM Unlocking**.
3. Connect the phone via USB and run on your PC:
   ```powershell
   adb devices
   adb reboot bootloader
   ```
4. Verify fastboot sees the phone, then unlock:
   ```powershell
   fastboot devices
   fastboot flashing unlock
   ```
5. Press **Volume Up** on the phone to confirm, then reboot once to let Android complete the reset.

### Step 3 — Make the Dual-Boot Image, Copy the OS, and Boot

Do not flash `boot-prime-os.img` to a phone. It holds the whole OS in the RAM disk, so it does not fit the boot partition. Use the dual-boot image. It has a small RAM disk and starts Prime OS from `/sdcard/PrimeOS/prime-os-rootfs.img`.

1. **Back up your stock `boot.img`, `init_boot.img` (if it exists) and `vbmeta.img`.**
2. **In WSL2, make the dual-boot image from your stock `boot.img`:**
   ```bash
   cp /path/to/your/stock-boot.img out/android/stock-boot.img
   make build-dualboot
   ```
   Output: `out/android/boot-dualboot-prime-os.img`. If your phone uses a separate `init_boot.img` (Pixel 7+), run `bash scripts/build-dualboot-image.sh /path/to/stock-init_boot.img` instead.
3. **Put your backed-up stock `vbmeta.img` at `out/android/stock-vbmeta.img`.**
4. **On Windows, preview the commands with `-DryRun`:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\push-and-setup-dualboot.ps1 -DryRun
   ```
5. **Run the script without `-DryRun`.** The script copies `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img`, reboots to fastboot, disables AVB verity, flashes `boot-dualboot-prime-os.img` to the `boot` partition, and reboots:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\push-and-setup-dualboot.ps1
   ```
6. **On restart:** The Prime OS / Android menu appears. Use **Volume Up / Volume Down + Power** to pick **Prime OS** or **Android**.

The helper `scripts/flash-infinix-smart20.ps1` now does the same steps. It copies `prime-os-rootfs.img` to `/sdcard/PrimeOS/` and flashes the dual-boot image. It refuses `boot-prime-os.img`.

### Step 4 — How to Restore Stock Android
If you want to go back to XOS / Android at any time, reboot to fastboot and flash your stock backups:
```powershell
fastboot flash vbmeta out\android\stock-vbmeta.img
fastboot flash boot stock-boot.img
fastboot reboot
```

---

## 4. Dual-Booting: Put Prime OS on Phone Storage & Choose OS on Restart

If you want to keep **Android (XOS)** intact, copy `prime-os-rootfs.img` onto your phone's storage, and see an **on-screen OS chooser every time you restart**:

### How It Works
1. **`prime-os-rootfs.img` lives on phone storage** (`/sdcard/PrimeOS/prime-os-rootfs.img`).
2. **`boot-dualboot-prime-os.img`** repacks your stock `boot.img` kernel + DTB with a custom initramfs (`dualboot/init` + `dualboot/prime-bootmenu.c`), keeping your original Android `init` saved as `/init.android`.
3. When you restart the phone, **Prime OS Dual-Boot Manager** appears on screen for 8 seconds:
   - Press **Volume Up / Volume Down** to highlight:
     1. **Prime OS** *(mounts `/sdcard/PrimeOS/prime-os-rootfs.img` and runs `switch_root` into Harmattan 1.2 UI + Prime Firewall)*
     2. **Android** *(executes `/init.android` and boots stock XOS normally)*
     3. **Shell** *(initramfs rescue console)*
   - Press **Power** to boot the selected OS.

> **Important Kernel Note for Shared-Kernel Dual-Boot:**
> Because `boot-dualboot-prime-os.img` uses your stock kernel to guarantee display/buttons/Android compatibility, Prime Firewall's `nftables` filtering requires `CONFIG_NF_TABLES=y` in that kernel. If your stock MediaTek kernel disabled `CONFIG_NF_TABLES`, recompile your device kernel source with `config/kernel/prime-arm64-android.fragment` before running `build-dualboot-image.sh`.
> *(Alternative for A/B phones: if your Infinix Smart 20 uses A/B slots, you can keep stock Android on Slot A and flash Prime OS to Slot B, switching via `fastboot set_active a|b`.)*

### Step-by-Step Dual-Boot Setup
1. **Build the ARM64 rootfs** in WSL2:
   ```bash
   make build-android
   ```
2. **Build the Dual-Boot `boot.img`** using your extracted `stock-boot.img` (in WSL2):
   ```bash
   cp /path/to/your/stock-boot.img out/android/stock-boot.img
   make build-dualboot
   ```
3. **Copy `prime-os-rootfs.img` onto the phone & flash the Dual-Boot chooser** (Windows PowerShell):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\push-and-setup-dualboot.ps1 -DryRun
   powershell -ExecutionPolicy Bypass -File .\scripts\push-and-setup-dualboot.ps1
   ```
4. **Restart the phone:** Use **Volume Up/Down + Power** at the boot menu to pick **Prime OS** or **Android**.

