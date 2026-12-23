#!/usr/bin/env sh
# Prime Harmattan OS Device & Runtime Auto-Detector
# Selects the best driver profile for Pixel, Motorola Signature 27, or any Android phone.
set -eu

PROFILE_DIR="${PRIME_DEVICE_PROFILES:-/etc/prime/devices}"
BRAND="$(getprop ro.product.brand 2>/dev/null || cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo unknown)"
MODEL="$(getprop ro.product.model 2>/dev/null || cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)"
SOC="$(getprop ro.board.platform 2>/dev/null || uname -m 2>/dev/null || echo unknown)"
ABIS="$(getprop ro.product.cpu.abilist 2>/dev/null || uname -m 2>/dev/null || echo unknown)"

LOWER="$(printf '%s %s' "$BRAND" "$MODEL" | tr '[:upper:]' '[:lower:]')"
case "$LOWER" in
    *pixel*|*google*)
        PROFILE="google-pixel.conf"
        ;;
    *motorola*|*"signature 27"*|*moto*)
        PROFILE="motorola-signature-27.conf"
        ;;
    *)
        PROFILE="generic-arm64-gki.conf"
        ;;
esac

echo "brand=$BRAND"
echo "model=$MODEL"
echo "soc=$SOC"
echo "abis=$ABIS"
echo "profile=$PROFILE"
if [ -f "$PROFILE_DIR/$PROFILE" ]; then
    echo "profile_path=$PROFILE_DIR/$PROFILE"
fi
