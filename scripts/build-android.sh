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

# Grow the ext4 rootfs when the local GGUF models and large APKs are present.
# The two models add about 4.6 GB; the default 1536M rootfs cannot hold them.
EXTRA_MB=0
for f in \
    "${ROOT_DIR}/Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf" \
    "${ROOT_DIR}/Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf" \
    "${ROOT_DIR}/APKs/base.apk" \
    "${ROOT_DIR}/APKs/Rednote/base.apk" \
    "${ROOT_DIR}/APKs/Subway_Surfers_City_2.8.1.xapk"; do
    if [[ -f "$f" ]]; then
        EXTRA_MB=$((EXTRA_MB + ($(stat -c %s "$f") + 1048575) / 1048576))
    fi
done
if [[ "$EXTRA_MB" -gt 0 ]]; then
    ROOTFS_MB=$((1536 + EXTRA_MB + 512))
    echo "[prime-os] Models and APKs found: ARM64 rootfs grows to ${ROOTFS_MB}M"
    sed -i "s|^BR2_TARGET_ROOTFS_EXT2_SIZE=.*|BR2_TARGET_ROOTFS_EXT2_SIZE=\"${ROOTFS_MB}M\"|" "${BUILD_DIR}/.config"
fi

sed -i "s|^BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=.*|BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=\"${LATEST_KERNEL}\"|" "${BUILD_DIR}/.config"
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" olddefconfig

echo "[prime-os] Building ARM64 Android image (Linux ${LATEST_KERNEL})..."
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" -j"$(nproc)"

echo "[prime-os] ARM64 Android artifacts located in ${OUT_DIR}/android/"
