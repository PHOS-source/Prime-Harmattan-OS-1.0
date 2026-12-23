---
kind: build_system
name: Build & Artifact Management for Prime Harmattan OS
category: build_system
scope:
    - '**'
source_files:
    - Makefile
    - config/prime-os.conf
    - scripts/build-os.sh
    - scripts/build-android.sh
    - scripts/build-dualboot-image.sh
    - scripts/fetch-latest-kernel.sh
    - scripts/compile-all.sh
    - scripts/sign-os.sh
    - system/Makefile
    - buildroot/package/prime-system/prime-system.mk
    - buildroot/configs/prime_os_x86_64_defconfig
    - buildroot/configs/prime_os_arm64_android_defconfig
    - buildroot/board/prime-os/post-build.sh
    - buildroot/board/prime-os/post-image.sh
    - buildroot/board/prime-os/post-image-android.sh
    - tests/test-system.sh
    - tests/test-firewall.sh
---

## Overview

Prime Harmattan OS is assembled with a layered build system: a top-level `Makefile` orchestrates shell scripts, which invoke **Buildroot** (external tree) to compile the Linux kernel and rootfs, while a per-component `system/Makefile` builds the C libraries and daemons using either the host `cc` or **Zig** as a portable cross-compiler. Artifacts are produced as an x86_64 bootable ISO and ARM64 Android phone images.

## Entry Points

- `Makefile` (repo root) — user-facing targets: `build`, `build-android`, `build-dualboot`, `fetch-kernel`, `build-lists`, `system`, `install-system`, `test-system`, `test-firewall`, `run`, `clean`. Each target delegates to a script under `scripts/`.
- `scripts/build-os.sh` — builds the x86_64 ISO via Buildroot (`prime_os_x86_64_defconfig`).
- `scripts/build-android.sh` — builds the ARM64 Android image via Buildroot (`prime_os_arm64_android_defconfig`).
- `scripts/build-dualboot-image.sh` — repacks a stock Android `boot.img` with the Prime dual-boot chooser.
- `scripts/fetch-latest-kernel.sh` — queries `kernel.org/releases.json` for the latest stable version, caches the tarball in `out/downloads/`, and writes it to `out/latest-kernel.version`.
- `scripts/compile-all.sh` — compiles every C source file with Zig (`aarch64-linux-musl` and `x86_64-linux-musl`) into `out/compiled/<target>/bin` and `lib`.
- `scripts/sign-os.sh` — produces RSA-4096 SHA-256 detached signatures over images using `system/keys/prime-harmattan-os-signing.key`.

## Configuration

- `config/prime-os.conf` — single source of truth for `OS_NAME`, `OS_ID`, `OS_VERSION="1.0.0"`, `OS_CODENAME="Harmattan"`, `TARGET_ARCH`, `KERNEL_CHANNEL`, `KERNEL_CONFIG_FRAGMENT`, `BUILDROOT_VERSION="2025.02"`, firewall defaults, and UI shell/style.
- Kernel config fragments live in `config/kernel/prime-x86_64.fragment` and `config/kernel/prime-arm64-android.fragment`.
- Buildroot defconfigs live in `buildroot/configs/prime_os_x86_64_defconfig` and `buildroot/configs/prime_os_arm64_android_defconfig`; both set `BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE="6.14"` as a placeholder that `scripts/build-os.sh` / `scripts/build-android.sh` overwrite with the resolved latest kernel before invoking `make olddefconfig`.

## Buildroot Integration

- `buildroot/package/prime-system/prime-system.mk` — declares the `PRIME_SYSTEM` package (`PRIME_SYSTEM_SITE = $(BR2_EXTERNAL_PRIME_OS_PATH)/../system`, `local` method), invokes `$(MAKE) all` with `CC=$(TARGET_CC)`, `CFLAGS=$(TARGET_CFLAGS)`, `LDFLAGS=$(TARGET_LDFLAGS)`, then runs `DESTDIR=$(TARGET_DIR) PREFIX=/usr install`.
- `buildroot/board/prime-os/post-build.sh` and `post-image.sh` / `post-image-android.sh` are invoked by Buildroot hooks (`BR2_ROOTFS_POST_BUILD_SCRIPT`, `BR2_ROOTFS_POST_IMAGE_SCRIPT`).
- Rootfs overlay at `buildroot/board/prime-os/rootfs-overlay` supplies systemd units, `/etc/os-release`, hostname, and resolv.conf.
- The x86_64 defconfig enables GRUB2 EFI + ISO9660 hybrid squashfs; the ARM64 defconfig enables `BR2_TARGET_ROOTFS_CPIO_GZIP` and ext2 (1536M) for Android packaging.

## Component Build (`system/Makefile`)

- Builds shared libraries `libprime-{common,config,sysinfo,ipc,net,apps,tts,fs}` with `-fPIC -shared -Wl,-soname,libprime-<n>.so.1` and versioned symlinks (`libprime-<n>.so.1.0.0` → `.so.1` → `.so`).
- Builds binaries `primed`, `prime-ctl`, `prime-dnsguard`, `prime-drivers`, plus `gguf-ai-model-runner` (statically linked against `-lm`).
- `install` target installs binaries to `$(SBINDIR)`, headers to `$(INCLUDEDIR)/prime`, configs to `/etc/prime`, systemd units, sysusers/tmpfiles entries, voice runtimes, and model registry.
- Supports cross-compilation through `CC`, `CFLAGS`, `LDFLAGS`, `PREFIX`, `DESTDIR` — consumed by Buildroot.

## Cross-Compilation

- `scripts/compile-all.sh` uses Zig as the portable compiler: resolves `$ZIG`, falls back to `%LOCALAPPDATA%\prime-toolchain\zig\zig.exe` on Windows, then `command -v zig`. It builds both `aarch64-linux-musl` and `x86_64-linux-musl` targets with `-std=c11 -O2 -Wall -D_GNU_SOURCE -I$ROOT/system/include`, producing static binaries in `out/compiled/<target>/bin`.
- Buildroot handles toolchain selection per defconfig (glibc-based, `BR2_TOOLCHAIN_BUILDROOT_GLIBC=y`).

## Versioning

- `OS_VERSION="1.0.0"` in `config/prime-os.conf` and `VERSION := 1.0.0` / `SOVERSION := 1` in `system/Makefile` keep the OS release and library soname in sync.
- `BUILDROOT_VERSION="2025.02"` pins the external Buildroot snapshot.
- Kernel version is not pinned in-tree: `scripts/fetch-latest-kernel.sh` resolves it at build time from kernel.org and injects it into the generated `.config`.

## Testing

- `tests/test-system.sh` — builds `system/` with `make CC=$CC BUILD=... all`, starts `primed` on a temp socket, asserts protocol responses (`status`, `sysinfo`, `events`), validates `prime-dnsguard` behavior, and verifies cleanup.
- `tests/test-firewall.sh` — validates Unbound & nftables rule generation.
- `tests/verify-prime-os.ps1` — PowerShell verification entry point.
- Firewall list generation: `firewall/lists/build-lists.sh` is invoked via `make build-lists`.

## Output Layout

- `out/` — all build artifacts: `prime-os.iso`, `latest-kernel.version`, `downloads/`, `buildroot-<version>/`, `build/`, `android/`, `compiled/arm64`, `compiled/x86_64`.
- Signed images: `<image>.sig` next to the input image when using `scripts/sign-os.sh`.