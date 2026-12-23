#!/usr/bin/env bash
# Prime OS Android ARM64 Post-Image Hook
# Packages Image.gz + initramfs (rootfs.cpio.gz) + optional DTB into out/android/boot-prime-os.img
set -euo pipefail

BINARIES_DIR="$1"
BOARD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$BOARD_DIR/../../.." && pwd)"
ANDROID_OUT="$REPO_ROOT/out/android"

mkdir -p "$ANDROID_OUT"

KERNEL_IMG="${BINARIES_DIR}/Image.gz"
[[ -f "$KERNEL_IMG" ]] || KERNEL_IMG="${BINARIES_DIR}/Image"
ROOTFS_EXT4="${BINARIES_DIR}/rootfs.ext4"
TARGET_DIR="${TARGET_DIR:-$BINARIES_DIR/../target}"
RAMDISK_IMG="${BINARIES_DIR}/rootfs.cpio.gz"

# Pack the initramfs without the model and APK data folders. They stay in
# rootfs.ext4 only, so boot-prime-os.img does not grow by about 4.6 GB.
if [[ -d "$TARGET_DIR" ]] && command -v cpio >/dev/null 2>&1; then
    echo "[prime-os] Packing initramfs without /sdcard/PrimeOS/models and /sdcard/PrimeOS/APKs..."
    (
        cd "$TARGET_DIR"
        find . \
            -path './sdcard/PrimeOS/models/*' -prune -o \
            -path './sdcard/PrimeOS/APKs/*' -prune -o \
            -print | LC_ALL=C sort | cpio --quiet -o -H newc | gzip -c > "$RAMDISK_IMG"
    )
else
    echo "[prime-os] warning: cannot pack initramfs; target folder or cpio is missing"
    rm -f "$RAMDISK_IMG"
fi

# Fail the build if the initramfs has model/APK data or no /init.
if ! bash "$REPO_ROOT/scripts/check-initramfs.sh" "$RAMDISK_IMG"; then
    echo "[prime-os] ERROR: initramfs check failed. boot-prime-os.img was not built." >&2
    rm -f "$ANDROID_OUT/initramfs.cpio.gz"
    exit 1
fi

[[ -f "$ROOTFS_EXT4" ]] && cp "$ROOTFS_EXT4" "$ANDROID_OUT/prime-os-rootfs.img"
[[ -f "$KERNEL_IMG" ]] && cp "$KERNEL_IMG" "$ANDROID_OUT/kernel-Image.gz"
[[ -f "$RAMDISK_IMG" ]] && cp "$RAMDISK_IMG" "$ANDROID_OUT/initramfs.cpio.gz"

# Optional device-specific DTB extracted from stock Infinix Smart 20 boot.img
DTB_ARG=()
if [[ -n "${PRIME_DEVICE_DTB:-}" && -f "${PRIME_DEVICE_DTB}" ]]; then
    DTB_ARG=(--dtb "${PRIME_DEVICE_DTB}")
fi

if command -v mkbootimg >/dev/null 2>&1 && [[ -f "$KERNEL_IMG" && -f "$RAMDISK_IMG" ]]; then
    HEADER_VER="${PRIME_ANDROID_BOOT_HEADER:-2}"
    CMDLINE="${PRIME_ANDROID_CMDLINE:-console=tty0 console=ttyMT0,921600n1 root=/dev/ram0 rw earlycon}"
    mkbootimg \
        --kernel "$KERNEL_IMG" \
        --ramdisk "$RAMDISK_IMG" \
        --header_version "$HEADER_VER" \
        --cmdline "$CMDLINE" \
        "${DTB_ARG[@]}" \
        --output "$ANDROID_OUT/boot-prime-os.img"
    echo "[prime-os] Android boot image ready: $ANDROID_OUT/boot-prime-os.img"
else
    echo "[prime-os] mkbootimg not installed; raw kernel & ramdisk copied to $ANDROID_OUT/"
fi
