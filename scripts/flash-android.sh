#!/usr/bin/env bash
# Linux/WSL2 Helper: test-boot the Prime OS dual-boot image on an unlocked Android ARM64 phone.
# Put prime-os-rootfs.img at /sdcard/PrimeOS/prime-os-rootfs.img on the phone first.
# Do not use boot-prime-os.img: it holds the whole OS in the RAM disk and does not fit the boot partition.
# Usage: bash scripts/flash-android.sh [out/android/boot-dualboot-prime-os.img] [stock-vbmeta.img]
set -euo pipefail

BOOT_IMG="${1:-out/android/boot-dualboot-prime-os.img}"
VBMETA_IMG="${2:-}"

if ! command -v fastboot >/dev/null 2>&1; then
    echo "fastboot not installed (sudo apt install android-tools-fastboot)" >&2
    exit 1
fi
if [[ "$(basename "$BOOT_IMG")" == "boot-prime-os.img" ]]; then
    echo "Do not flash boot-prime-os.img to a phone. It holds the whole OS in the RAM disk." >&2
    echo "Put prime-os-rootfs.img on /sdcard/PrimeOS/ and use out/android/boot-dualboot-prime-os.img." >&2
    exit 1
fi
if [[ ! -f "$BOOT_IMG" ]]; then
    echo "Dual-boot image not found: $BOOT_IMG (run 'make build-dualboot' first)" >&2
    exit 1
fi

echo "Connected fastboot devices:"
fastboot devices

if [[ -n "$VBMETA_IMG" && -f "$VBMETA_IMG" ]]; then
    fastboot --disable-verity --disable-verification flash vbmeta "$VBMETA_IMG"
fi

echo "Testing temporary boot first (does not overwrite stock boot partition if supported)..."
fastboot boot "$BOOT_IMG" || {
    echo "Note: Many MediaTek bootloaders disable 'fastboot boot' and require 'fastboot flash boot'." >&2
    echo "Use scripts/push-and-setup-dualboot.ps1 or flash the dual-boot image with fastboot." >&2
    exit 1
}
