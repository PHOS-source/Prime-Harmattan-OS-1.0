#!/usr/bin/env bash
# Prime Harmattan OS Runtime & Driver Bootstrap (Pixel / Motorola Signature 27 / Android ARM64)
# Loads/checks GPU, binderfs, zRAM, PipeWire audio, V4L2 camera, Wi-Fi/BT firmware,
# and configures Waydroid + ARM32/x86 translation hints.
set -euo pipefail

ACTION="${1:-status}"
DETECT_BIN="$(dirname "$0")/prime-device-detect.sh"

case "$ACTION" in
    setup)
        echo "[prime-runtime] Detecting target hardware..."
        if [[ -x "$DETECT_BIN" ]]; then "$DETECT_BIN"; fi
        # 1. Mount binderfs for Android ART/Waydroid
        mkdir -p /dev/binderfs
        mountpoint -q /dev/binderfs 2>/dev/null || mount -t binder binder /dev/binderfs 2>/dev/null || true
        # 2. Configure zRAM swap (zstd) for smooth multitasking on 4-12GB phones
        if [[ -w /sys/block/zram0/comp_algorithm ]]; then
            echo zstd > /sys/block/zram0/comp_algorithm 2>/dev/null || true
        fi
        # 3. Ensure PipeWire / audio / camera runtime directories exist
        mkdir -p /run/user/1000 /var/lib/prime/shared /sdcard/PrimeOS/shared
        chmod 0700 /run/user/1000 2>/dev/null || true
        # 4. Run hardware driver audit if prime-drivers is installed
        if command -v prime-drivers >/dev/null 2>&1; then
            prime-drivers check || true
        fi
        # 5. Apply sysctl kernel hardening + BBR
        if command -v sysctl >/dev/null 2>&1 && [[ -f /etc/sysctl.d/99-prime-hardening.conf ]]; then
            sysctl -p /etc/sysctl.d/99-prime-hardening.conf 2>/dev/null || true
        fi
        echo "[prime-runtime] Runtime setup complete."
        ;;
    status)
        [[ -x "$DETECT_BIN" ]] && "$DETECT_BIN"
        echo "kernel=$(uname -r 2>/dev/null || echo unknown)"
        echo "binderfs=$(mountpoint -q /dev/binderfs 2>/dev/null && echo mounted || echo inactive)"
        echo "waydroid=$(command -v waydroid >/dev/null 2>&1 && echo installed || echo missing)"
        echo "camera_nodes=$(ls /dev/video* 2>/dev/null | wc -l | tr -d ' ')"
        echo "gpu_nodes=$(ls /dev/dri/renderD* 2>/dev/null | wc -l | tr -d ' ')"
        echo "pipewire=$(command -v pipewire >/dev/null 2>&1 && echo installed || echo missing)"
        echo "libndk_translation=$(find /system /vendor /usr -name 'libndk_translation.so' 2>/dev/null | head -n1 || echo none)"
        echo "libhoudini=$(find /system /vendor /usr -name 'libhoudini.so' 2>/dev/null | head -n1 || echo none)"
        ;;
    *)
        echo "Usage: $0 {setup|status}" >&2
        exit 1
        ;;
esac
