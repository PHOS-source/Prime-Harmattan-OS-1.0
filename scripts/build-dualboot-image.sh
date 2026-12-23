#!/usr/bin/env bash
# Repacks a stock Android boot.img OR init_boot.img (Pixel 6-10, Motorola Signature 27, Infinix, GKI v2/v3/v4)
# with the Prime Harmattan OS Dual-Boot Menu, preserving exact header metadata.
# Result: out/android/boot-dualboot-prime-os.img (or init_boot-dualboot-prime-os.img)
# Usage: bash scripts/build-dualboot-image.sh <path-to-stock-boot-or-init_boot.img>
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STOCK_BOOT="${1:-${ROOT_DIR}/out/android/stock-boot.img}"
WORK_DIR="${ROOT_DIR}/out/dualboot-work"
ANDROID_OUT="${ROOT_DIR}/out/android"

if [[ ! -f "$STOCK_BOOT" ]]; then
    echo "Error: Stock boot/init_boot image not found at '$STOCK_BOOT'." >&2
    echo "Extract your device's stock boot.img (v2/v3) or init_boot.img (v4 GKI) and pass its path." >&2
    exit 1
fi

for cmd in unpack_bootimg mkbootimg aarch64-linux-gnu-gcc cpio gzip; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Missing required tool: $cmd" >&2
        exit 1
    fi
done

rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR/unpacked" "$WORK_DIR/ramdisk" "$ANDROID_OUT"

echo "[prime-dualboot] Unpacking stock image ($STOCK_BOOT)..."
unpack_bootimg --boot_img "$STOCK_BOOT" --out "$WORK_DIR/unpacked" > "$WORK_DIR/boot-info.txt"
cat "$WORK_DIR/boot-info.txt"

# Preserve original header version, pagesize, os_version, os_patch_level, and cmdline
HEADER_VER="$(awk -F': ' '/^boot_magic|^header version/ { if ($1 ~ /header version/) print $2 }' "$WORK_DIR/boot-info.txt" | tr -d ' \r' || true)"
[[ -n "$HEADER_VER" ]] || HEADER_VER="${PRIME_ANDROID_BOOT_HEADER:-2}"
PAGESIZE="$(awk -F': ' '/^page size/ { print $2 }' "$WORK_DIR/boot-info.txt" | tr -d ' \r' || true)"
OS_VER="$(awk -F': ' '/^os version/ { print $2 }' "$WORK_DIR/boot-info.txt" | tr -d ' \r' || true)"
OS_PATCH="$(awk -F': ' '/^os patch level/ { print $2 }' "$WORK_DIR/boot-info.txt" | tr -d ' \r' || true)"
CMDLINE="$(awk -F': ' '/^command line args/ { $1=""; sub(/^ /, ""); print }' "$WORK_DIR/boot-info.txt" | tr -d '\r' || true)"

# Extract stock Android ramdisk (supports gzip or lz4)
pushd "$WORK_DIR/ramdisk" >/dev/null
if [[ -f "$WORK_DIR/unpacked/ramdisk" ]]; then
    if gzip -t "$WORK_DIR/unpacked/ramdisk" 2>/dev/null; then
        gzip -dc "$WORK_DIR/unpacked/ramdisk" | cpio -idm --quiet
    elif command -v lz4 >/dev/null 2>&1 && lz4 -dc "$WORK_DIR/unpacked/ramdisk" >/dev/null 2>&1; then
        lz4 -dc "$WORK_DIR/unpacked/ramdisk" | cpio -idm --quiet
    else
        cpio -idm --quiet < "$WORK_DIR/unpacked/ramdisk"
    fi
fi

# Preserve original Android /init as /init.android
if [[ -e init ]]; then
    mv init init.android
    chmod 0755 init.android
fi

echo "[prime-dualboot] Compiling static ARM64 prime-bootmenu..."
mkdir -p bin sbin mnt/data newroot
aarch64-linux-gnu-gcc -O2 -static "${ROOT_DIR}/dualboot/prime-bootmenu.c" -o bin/prime-bootmenu
chmod 0755 bin/prime-bootmenu

if command -v busybox-static >/dev/null 2>&1; then
    cp "$(command -v busybox-static)" bin/busybox
    chmod 0755 bin/busybox
    for applet in sh mount umount switch_root sleep mkdir grep cut cat tr head wc sed awk; do
        ln -sf busybox "bin/$applet"
    done
fi

cp "${ROOT_DIR}/dualboot/init" init
chmod 0755 init

find . | cpio -o -H newc --quiet | gzip -9 > "$WORK_DIR/ramdisk-dualboot.cpio.gz"
popd >/dev/null

# Build mkbootimg arguments dynamically for header v2, v3, or v4 (init_boot has no kernel!)
ARGS=(--header_version "$HEADER_VER" --ramdisk "$WORK_DIR/ramdisk-dualboot.cpio.gz")
if [[ -f "$WORK_DIR/unpacked/kernel" && -s "$WORK_DIR/unpacked/kernel" ]]; then
    ARGS+=(--kernel "$WORK_DIR/unpacked/kernel")
fi
if [[ -f "$WORK_DIR/unpacked/dtb" && -s "$WORK_DIR/unpacked/dtb" && "$HEADER_VER" -le 2 ]]; then
    ARGS+=(--dtb "$WORK_DIR/unpacked/dtb")
fi
if [[ -n "$PAGESIZE" && "$HEADER_VER" -le 2 ]]; then
    ARGS+=(--pagesize "$PAGESIZE")
fi
if [[ -n "$OS_VER" ]]; then
    ARGS+=(--os_version "$OS_VER")
fi
if [[ -n "$OS_PATCH" ]]; then
    ARGS+=(--os_patch_level "$OS_PATCH")
fi
if [[ -n "$CMDLINE" && "$HEADER_VER" -le 3 ]]; then
    ARGS+=(--cmdline "$CMDLINE")
fi

BASE_NAME="$(basename "$STOCK_BOOT")"
if [[ "$BASE_NAME" == *init_boot* ]]; then
    OUT_IMG="$ANDROID_OUT/init_boot-dualboot-prime-os.img"
else
    OUT_IMG="$ANDROID_OUT/boot-dualboot-prime-os.img"
fi

echo "[prime-dualboot] Repacking header v${HEADER_VER} -> ${OUT_IMG}..."
mkbootimg "${ARGS[@]}" --output "$OUT_IMG"
echo "[prime-dualboot] Dual-boot image ready: ${OUT_IMG}"
