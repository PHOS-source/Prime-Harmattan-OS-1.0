#!/usr/bin/env bash
# Boots Prime OS ISO in QEMU (Linux / WSL2)
set -euo pipefail

ISO_PATH="${1:-out/prime-os.iso}"
if [[ ! -f "$ISO_PATH" ]]; then
    echo "ISO not found at $ISO_PATH. Run 'make build' first." >&2
    exit 1
fi

exec qemu-system-x86_64 \
    -m 2048 \
    -smp 2 \
    -cdrom "$ISO_PATH" \
    -boot d \
    -vga virtio \
    -display gtk,gl=on \
    -netdev user,id=net0 \
    -device virtio-net-pci,netdev=net0
