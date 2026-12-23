#!/usr/bin/env bash
# Builds Prime OS (Latest Mainline Linux Kernel + Buildroot RootFS + Prime Firewall + Harmattan UI)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
source "${ROOT_DIR}/config/prime-os.conf"

OUT_DIR="${ROOT_DIR}/out"
BR_DIR="${OUT_DIR}/buildroot-${BUILDROOT_VERSION}"
BUILD_DIR="${OUT_DIR}/build"

mkdir -p "$OUT_DIR" "$BUILD_DIR"

# 1. Resolve latest stable Linux kernel version
bash "${ROOT_DIR}/scripts/fetch-latest-kernel.sh"
LATEST_KERNEL="$(cat "${OUT_DIR}/latest-kernel.version")"

# 2. Fetch Buildroot if not cached
if [[ ! -d "$BR_DIR" ]]; then
    BR_TAR="buildroot-${BUILDROOT_VERSION}.tar.xz"
    echo "[prime-os] Downloading Buildroot ${BUILDROOT_VERSION}..."
    curl -fL "https://buildroot.org/downloads/${BR_TAR}" -o "${OUT_DIR}/${BR_TAR}"
    tar -xf "${OUT_DIR}/${BR_TAR}" -C "$OUT_DIR"
fi

# 3. Configure Buildroot with Prime OS external tree
make -C "$BR_DIR" \
    O="$BUILD_DIR" \
    BR2_EXTERNAL="${ROOT_DIR}/buildroot" \
    prime_os_x86_64_defconfig

# 4. Inject resolved latest Linux kernel version into .config
sed -i "s|^BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=.*|BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE=\"${LATEST_KERNEL}\"|" "${BUILD_DIR}/.config"
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" olddefconfig

# 5. Build kernel, rootfs, and bootable ISO
echo "[prime-os] Compiling Linux ${LATEST_KERNEL} and Prime OS rootfs..."
make -C "$BR_DIR" O="$BUILD_DIR" BR2_EXTERNAL="${ROOT_DIR}/buildroot" -j"$(nproc)"

echo "[prime-os] Build complete! Bootable ISO: ${OUT_DIR}/prime-os.iso"
