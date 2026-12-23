#!/usr/bin/env bash
# Builds Prime OS for ARM64 Android Phones (Kernel + RootFS + boot-prime-os.img)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/config/prime-os.conf"

OUT_DIR="${ROOT_DIR}/out"
BR_DIR="${OUT_DIR}/buildroot-${BUILDROOT_VERSION}"
BUILD_DIR="${OUT_DIR}/build-arm64-android"

mkdir -p "$OUT_DIR" "$BUILD_DIR"

bash "${ROOT_DIR}/scripts/fetch-latest-kernel.sh"
LATEST_KERNEL="$(cat "${OUT_DIR}/latest-kernel.version")"

if [[ ! -d "$BR_DIR" ]]; then
    BR_TAR="buildroot-${BUILDROOT_VERSION}.tar.xz"
    echo "[prime-os] Downloading Buildroot ${BUILDROOT_VERSION}..."
    curl -fL "https://buildroot.org/downloads/${BR_TAR}" -o "${OUT_DIR}/${BR_TAR}"
    tar -xf "${OUT_DIR}/${BR_TAR}" -C "$OUT_DIR"
fi

make -C "$BR_DIR" \
    O="$BUILD_DIR" \
    BR2_EXTERNAL="${ROOT_DIR}/buildroot" \
    prime_os_arm64_android_defconfig

sed -i "s|^BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=.*|BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=\"${LATEST_KERNEL}\"|" "${BUILD_DIR}/.config"
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" olddefconfig

echo "[prime-os] Building ARM64 Android image (Linux ${LATEST_KERNEL})..."
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" -j"$(nproc)"

echo "[prime-os] ARM64 Android artifacts located in ${OUT_DIR}/android/"
