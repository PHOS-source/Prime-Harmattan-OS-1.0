#!/usr/bin/env bash
# Linux/WSL2 Helper: Test-boot or flash Prime OS boot-prime-os.img on unlocked Android ARM64 phones
set -euo pipefail

BOOT_IMG="${1:-out/android/boot-prime-os.img}"
VBMETA_IMG="${2:-}"

if ! command -v fastboot >/dev/null 2>&1; then
    echo "fastboot not installed (sudo apt install android-tools-fastboot)" >&2
    exit 1
fi
if [[ ! -f "$BOOT_IMG" ]]; then
    echo "Boot image not found: $BOOT_IMG (run 'make build-android' first)" >&2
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
    exit 1
}
