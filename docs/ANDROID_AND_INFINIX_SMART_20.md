# Android Phone Install Guide (Pixel, Motorola Signature 27, Infinix Smart 20)

This guide installs Prime Harmattan OS beside Android on an ARM64 phone. It uses a Linux host. The OS does not run on Windows or on a PC desktop.

## Requirements
- A supported ARM64 phone: Google Pixel (6-10), Motorola Signature 27, Infinix Smart 20 or another ARM64 GKI phone.
- A Linux host with `adb`, `fastboot`, `mkbootimg` and the build packages from `SETUP_AND_RUN_PRIME_HARMATTAN_OS.md`.
- Your exact stock `boot.img`, `init_boot.img` (if present) and `vbmeta.img`.
- Unlocked bootloader, or root (Magisk/KernelSU) for the shared-kernel path.

## Step 1 - Build the ARM64 phone image
```bash
sudo apt update
sudo apt install -y build-essential git curl wget cpio gzip lz4 unzip \
    gcc-aarch64-linux-gnu bc bison flex libssl-dev libelf-dev \
    android-sdk-libsparse-utils mkbootimg abootimg busybox-static adb fastboot
make build
```
Outputs in `out/android/`:
- `prime-os-rootfs.img` - the ext4 phone root filesystem. Copy it to `/sdcard/PrimeOS/prime-os-rootfs.img`.
- `kernel-Image.gz` and `initramfs.cpio.gz` - kernel and RAM disk.
- `boot-prime-os.img` - RAM-disk image. Do not flash it to a phone.

## Step 2 - Unlock the bootloader
Pixel:
```bash
adb reboot bootloader
fastboot flashing unlock
```
Motorola Signature 27:
```bash
adb reboot bootloader
fastboot oem get_unlock_data
# Paste the string into Motorola's official portal, then:
fastboot oem unlock <YOUR_UNLOCK_KEY>
```
Infinix / other phones: use the vendor unlock command for your model.

## Step 3 - Copy the root filesystem and install the dual-boot hook
```bash
adb push out/android/prime-os-rootfs.img /sdcard/PrimeOS/prime-os-rootfs.img
adb push dualboot/prime-dualboot /data/local/tmp/prime-dualboot
adb shell su -c "sh /data/local/tmp/prime-dualboot install"
adb shell su -c "prime-dualboot next prime"
```
This keeps the stock boot image and installs `/data/adb/service.d/prime-dualboot.sh` with Magisk or KernelSU.

## Step 4 - Optional initramfs chooser
Repack your stock image and flash it:
```bash
bash scripts/build-dualboot-image.sh /path/to/stock-init_boot.img   # Pixel 7+, Motorola Signature 27
# or: bash scripts/build-dualboot-image.sh /path/to/stock-boot.img   # older phones
adb reboot bootloader
fastboot --disable-verity --disable-verification flash vbmeta stock-vbmeta.img
fastboot flash init_boot out/android/init_boot-dualboot-prime-os.img
fastboot reboot
```

## Step 5 - Switch systems
```sh
prime-dualboot status
prime-dualboot next prime
prime-dualboot next android
prime-dualboot recover
```
Android starts in safe mode after 3 failed Prime Harmattan OS boots.

## Step 6 - Restore stock Android
```bash
fastboot flash vbmeta stock-vbmeta.img
fastboot flash init_boot stock-init_boot.img
fastboot reboot
```

## Notes
- The OS runs only on ARM64 phones. There is no Windows or PC desktop target.
- No Android app packages are bundled. Install apps on the phone from the Play Store or local files.
- `prime-backup` writes real backups to `/sdcard/PrimeOS/backups`.
- `prime-modem` sends USSD codes through ModemManager (`mmcli`).
