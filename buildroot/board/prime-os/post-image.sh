#!/usr/bin/env bash
# Prime OS Buildroot Post-Image Hook
set -euo pipefail

BINARIES_DIR="$1"
BOARD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$BOARD_DIR/../../.." && pwd)"
OUT_DIR="$REPO_ROOT/out"

mkdir -p "$OUT_DIR"

if [[ -f "$BINARIES_DIR/rootfs.iso9660" ]]; then
    cp "$BINARIES_DIR/rootfs.iso9660" "$OUT_DIR/prime-os.iso"
    echo "[prime-os] Bootable ISO ready: $OUT_DIR/prime-os.iso"
fi
