#!/usr/bin/env bash
# Check the ARM64 initramfs: it must have /init and must not hold model or APK data.
# Usage: bash scripts/check-initramfs.sh [out/android/initramfs.cpio.gz]
set -euo pipefail

IMG="${1:-out/android/initramfs.cpio.gz}"
if [[ ! -f "$IMG" ]]; then
    echo "initramfs not found: $IMG" >&2
    exit 1
fi
if ! command -v cpio >/dev/null 2>&1; then
    echo "cpio is required to check $IMG" >&2
    exit 1
fi

entries="$(gzip -dc "$IMG" | cpio -t --quiet)"
fail=0

if ! printf '%s\n' "$entries" | grep -Eq '^(\./)?init$'; then
    echo "FAIL $IMG: /init is missing" >&2
    fail=1
fi

bad="$(printf '%s\n' "$entries" | grep -E '^(\./)?sdcard/PrimeOS/(models|APKs)/.+$|\.(gguf|apk|xapk|apks)$' || true)"
if [[ -n "$bad" ]]; then
    echo "FAIL $IMG: model or APK files found in the initramfs:" >&2
    printf '%s\n' "$bad" | head -n 20 >&2
    fail=1
fi

if [[ "$fail" -ne 0 ]]; then
    exit 1
fi
echo "OK $IMG: /init present, no model or APK files ($(du -h "$IMG" | cut -f1))"
