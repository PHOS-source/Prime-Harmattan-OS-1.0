# Desktop Installation (x86_64)

<cite>
**Referenced Files in This Document**
- [Makefile](file://Makefile)
- [README.md](file://README.md)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [scripts/run-qemu.sh](file://scripts/run-qemu.sh)
- [config/prime-os.conf](file://config/prime-os.conf)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [buildroot/Config.in](file://buildroot/Config.in)
- [buildroot/board/prime-os/post-image.sh](file://buildroot/board/prime-os/post-image.sh)
- [buildroot/board/prime-os/grub.cfg](file://buildroot/board/prime-os/grub.cfg)
- [system/etc/prime/drivers.conf](file://system/etc/prime/drivers.conf)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
</cite>

## Table of Contents
1. [Introduction](#introduction)
2. [Project Structure](#project-structure)
3. [Core Components](#core-components)
4. [Architecture Overview](#architecture-overview)
5. [Detailed Component Analysis](#detailed-component-analysis)
6. [Dependency Analysis](#dependency-analysis)
7. [Performance Considerations](#performance-considerations)
8. [Troubleshooting Guide](#troubleshooting-guide)
9. [Conclusion](#conclusion)
10. [Appendices](#appendices)

## Introduction
This document provides a complete desktop installation guide for Prime Harmattan OS on x86_64 systems. It covers prerequisites, building from source (mainline Linux kernel, Buildroot rootfs, and ISO creation), configuration options, post-build customization, driver integration, hardware compatibility, step-by-step installation, boot configuration, partitioning guidance, initial system setup, and troubleshooting.

The build pipeline resolves the latest stable mainline Linux kernel, downloads a pinned Buildroot release, configures an external Buildroot tree with Prime OS customizations, compiles the kernel and rootfs, and produces a bootable ISO that can be booted in QEMU or installed to disk.

## Project Structure
Prime Harmattan OS uses a layered structure:
- Configuration: global OS settings and kernel fragments
- Build orchestration: top-level Makefile and scripts
- Buildroot external tree: defconfigs, overlays, hooks, and GRUB
- System services and libraries
- Firewall configuration and blocklists
- UI shell and preview assets

```mermaid
graph TB
A["Top-level Makefile"] --> B["scripts/build-os.sh"]
B --> C["scripts/fetch-latest-kernel.sh"]
B --> D["Buildroot (external tree)"]
D --> E["buildroot/Config.in"]
D --> F["buildroot/board/prime-os/post-image.sh"]
D --> G["buildroot/board/prime-os/grub.cfg"]
B --> H["config/prime-os.conf"]
H --> I["config/kernel/prime-x86_64.fragment"]
J["system/etc/prime/drivers.conf"] -.-> D
K["firewall/etc/prime-firewall.conf"] -.-> D
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)
- [Makefile:1-57](file://Makefile#L1-L57)

## Core Components
- Build orchestrator: top-level Makefile exposes targets such as `build`, `run`, `clean`, and delegates to `scripts/build-os.sh`.
- Kernel resolver: `scripts/fetch-latest-kernel.sh` queries kernel.org for the latest stable version and caches the tarball.
- Buildroot integration: `scripts/build-os.sh` downloads a pinned Buildroot release, applies the external tree, injects the resolved kernel version, and builds the kernel, rootfs, and ISO.
- Post-image hook: `buildroot/board/prime-os/post-image.sh` copies the generated ISO into the output directory.
- Boot configuration: `buildroot/board/prime-os/grub.cfg` defines menu entries for normal and verbose boot.
- Global configuration: `config/prime-os.conf` sets OS identity, target architecture, kernel channel, kernel fragment, Buildroot version, firewall defaults, and UI shell/theme.
- Kernel fragment: `config/kernel/prime-x86_64.fragment` enables security hardening, networking/nftables, DRM/KMS, input, storage, sound, performance features, Android container runtime support, file systems, USB/MMC, GPU drivers, Wi-Fi/Bluetooth, and power/sensors.
- Driver manifest: `system/etc/prime/drivers.conf` enumerates required and optional drivers and file systems used by `prime-drivers check`.
- Firewall defaults: `firewall/etc/prime-firewall.conf` sets default modes, DNS enforcement, company blocking toggles, logging, and encryption options.

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
The x86_64 desktop build is orchestrated by the top-level Makefile, which calls the OS builder script. The builder resolves the latest kernel, fetches Buildroot if needed, configures the external tree, injects the kernel version, and runs the full Buildroot build to produce the ISO. The ISO includes the kernel, initramfs, and rootfs, with GRUB configured for normal and verbose boot.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant MK as "Makefile"
participant BO as "scripts/build-os.sh"
participant FK as "scripts/fetch-latest-kernel.sh"
participant BR as "Buildroot"
participant PI as "post-image.sh"
participant OUT as "out/prime-os.iso"
Dev->>MK : make build
MK->>BO : bash scripts/build-os.sh
BO->>FK : resolve latest kernel
FK-->>BO : latest-kernel.version
BO->>BR : configure prime_os_x86_64_defconfig
BO->>BR : inject kernel version + olddefconfig
BO->>BR : build kernel, rootfs, ISO
BR-->>PI : generate rootfs.iso9660
PI-->>OUT : copy to out/prime-os.iso
BO-->>Dev : build complete message
```

**Diagram sources**
- [Makefile:40-41](file://Makefile#L40-L41)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)

## Detailed Component Analysis

### Build Orchestration and Prerequisites
- Top-level Makefile provides `make build` and `make run` targets. `make build` triggers firewall list compilation and then `scripts/build-os.sh`. `make run` boots the produced ISO via QEMU.
- Required packages are listed in the setup documentation for WSL2/Linux environments, including compilers, kernel headers, compression tools, QEMU, and Android image utilities.

Key steps:
- Install dependencies (compiler toolchain, kernel headers, compression utilities, QEMU).
- Run `make build` to compile the kernel, rootfs, and ISO.
- Use `make run` to test the ISO in QEMU.

Disk space considerations:
- Building the kernel and rootfs requires significant temporary space under `out/`. Ensure sufficient free space before starting.

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)

### Kernel Resolution and Compilation
- `scripts/fetch-latest-kernel.sh` queries kernel.org for the latest stable release, writes the version to `out/latest-kernel.version`, and caches the tarball under `out/downloads`.
- `scripts/build-os.sh` reads this version and injects it into Buildroot’s `.config` before running `olddefconfig` and the full build.
- The kernel fragment `config/kernel/prime-x86_64.fragment` adds security hardening, nftables, DRM/KMS, input, storage, sound, performance tuning, Android container runtime support, file systems, USB/MMC, GPU drivers, Wi-Fi/Bluetooth, and power/sensors.

```mermaid
flowchart TD
Start(["Start build"]) --> Fetch["Resolve latest kernel<br/>scripts/fetch-latest-kernel.sh"]
Fetch --> Version{"Version resolved?"}
Version --> |No| Error["Exit with error"]
Version --> |Yes| Inject["Inject version into .config"]
Inject --> OldDef["Run olddefconfig"]
OldDef --> Build["Build kernel + rootfs + ISO"]
Build --> Done(["ISO ready"])
```

**Diagram sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:15-39](file://scripts/build-os.sh#L15-L39)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:15-39](file://scripts/build-os.sh#L15-L39)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)

### Buildroot Rootfs Generation and ISO Creation
- `scripts/build-os.sh` downloads the pinned Buildroot release if not cached, configures the external tree with `prime_os_x86_64_defconfig`, injects the kernel version, and invokes the full Buildroot build.
- `buildroot/Config.in` enables Prime Firewall and Prime Shell packages.
- `buildroot/board/prime-os/post-image.sh` copies the generated ISO to `out/prime-os.iso`.
- `buildroot/board/prime-os/grub.cfg` defines two menu entries: normal boot and verbose debug console.

```mermaid
sequenceDiagram
participant BO as "scripts/build-os.sh"
participant BR as "Buildroot"
participant CFG as "buildroot/Config.in"
participant PI as "post-image.sh"
participant GR as "grub.cfg"
BO->>BR : configure prime_os_x86_64_defconfig
BO->>BR : inject kernel version + olddefconfig
BO->>BR : build kernel, rootfs, ISO
BR->>CFG : enable Prime Firewall & Prime Shell
BR->>PI : generate rootfs.iso9660
PI-->>BO : copy to out/prime-os.iso
BR->>GR : embed GRUB menu entries
```

**Diagram sources**
- [scripts/build-os.sh:27-41](file://scripts/build-os.sh#L27-L41)
- [buildroot/Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)

**Section sources**
- [scripts/build-os.sh:27-41](file://scripts/build-os.sh#L27-L41)
- [buildroot/Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)

### Build Configuration Options
Global configuration (`config/prime-os.conf`) controls:
- OS identity and version
- Target architecture (x86_64)
- Kernel selection channel and fragment path
- Buildroot version
- Prime Firewall defaults (mode, DNS resolver, listen address/port)
- UI shell and theme

Kernel fragment (`config/kernel/prime-x86_64.fragment`) enables:
- Security hardening (stack protector, strict RWX, randomize base, hardened usercopy, fortify source)
- Networking and nftables (connection tracking, NAT, reject, hash, inet/ipv4/ipv6 tables)
- Graphics (DRM/KMS, fbdev emulation, virtio-gpu, bochs, simpledrm, framebuffer console)
- Input (evdev, touchscreen, multitouch, virtio input)
- Storage (virtio, NVMe, AHCI, ext4, squashfs, tmpfs, devtmpfs)
- Sound (ALSA core, Intel HDA)
- Performance (preempt, nohz idle, autogroup, schedutil, transparent hugepage, zRAM, TCP BBR)
- Android container runtime (binder IPC/filesystem, bridge, veth, PSI)
- File systems (F2FS, FAT/VFAT/exFAT, overlay, btrfs, ISO9660, NLS, partitions, quota, autofs)
- USB/MMC (USB host controllers, storage, HID, MMC/eMMC/SDHCI)
- GPU drivers (i915, amdgpu, panel, backlight, VESA)
- Network drivers (cfg80211/mac80211, Intel Wi-Fi, Realtek Wi-Fi, Bluetooth, USB Ethernet)
- Power/sensors (USB audio, power supply, battery, ACPI, RTC, IIO, LEDs)

Firewall defaults (`firewall/etc/prime-firewall.conf`) set:
- Mode (strict/balanced/audit/panic)
- Third-party DNS blocking and Unbound-only enforcement
- Company blocklist toggles
- App request prompting and packet policies
- Encryption options and logging prefixes

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Post-Build Customization and Hooks
- `buildroot/board/prime-os/post-image.sh` is invoked by Buildroot after image generation. It copies `rootfs.iso9660` to `out/prime-os.iso`.
- You can extend this hook to add files, adjust permissions, or patch configurations before the ISO is finalized.
- Overlay files under `buildroot/board/prime-os/rootfs-overlay` are included in the rootfs during build.

Driver integration:
- `system/etc/prime/drivers.conf` lists required and optional drivers and file systems. Use `prime-drivers check` to validate presence at runtime.

Hardware compatibility:
- The kernel fragment includes broad support for common PC hardware (Intel/AMD GPUs, NVMe/SATA, USB, Wi-Fi, Bluetooth). For specific devices, ensure corresponding modules are enabled in the fragment or added as needed.

**Section sources**
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

### Step-by-Step Installation Procedures
- Prepare environment: install required packages per the setup guide.
- Build the ISO:
  - `make build`
  - Output: `out/prime-os.iso`
- Test in QEMU:
  - `make run`
- Install to disk:
  - Boot the ISO in BIOS/UEFI mode.
  - Partition the disk using GPT (recommended) with:
    - EFI System Partition (ESP) for `/boot/efi`
    - Root partition formatted as ext4
  - Mount partitions and install the rootfs from the ISO.
  - Configure GRUB to point to the installed kernel and rootfs.
  - Reboot and verify the system boots normally.

Initial system setup:
- Verify drivers with `prime-drivers check`.
- Confirm firewall mode and DNS behavior.
- Adjust firewall policy and company blocklists as needed.

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:30-55](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L30-L55)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

### Boot Configuration
- GRUB menu entries are defined in `buildroot/board/prime-os/grub.cfg`:
  - Normal entry boots with quiet mode and virtual terminal cursor disabled.
  - Verbose entry enables console output on tty0 and serial console for debugging.
- When installing to disk, ensure GRUB is configured to load the installed kernel and initramfs paths.

**Section sources**
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)

### Partitioning Schemes
- Recommended scheme:
  - GPT partition table
  - ESP at start of disk (FAT32)
  - ext4 root partition
- Alternative schemes may use additional partitions for swap or separate `/home`, but keep the rootfs compatible with the built initramfs and rootfs layout.

[No sources needed since this section provides general guidance]

### Initial System Setup
- Validate drivers and file systems with `prime-drivers check`.
- Check firewall mode and DNS enforcement.
- Customize firewall policy and company blocklists in `firewall/etc/prime-firewall.conf`.
- Adjust UI theme/layout under `ui/qml/theme/HarmattanTheme.qml` and `ui/qml/main.qml` if rebuilding the UI package.

**Section sources**
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Dependency Analysis
The build depends on:
- External Buildroot release (pinned by `BUILDROOT_VERSION`)
- Latest stable mainline Linux kernel (resolved dynamically)
- Compiler toolchain and kernel headers
- Compression utilities (gzip, lz4, etc.)
- QEMU for testing

```mermaid
graph LR
Conf["config/prime-os.conf"] --> BuildOS["scripts/build-os.sh"]
Fetch["scripts/fetch-latest-kernel.sh"] --> BuildOS
BuildOS --> BR["Buildroot"]
BR --> PKG["buildroot/Config.in"]
BR --> Hook["post-image.sh"]
BR --> GRUB["grub.cfg"]
Frag["kernel fragment"] --> BR
Drivers["drivers.conf"] --> Runtime["Runtime checks"]
FWConf["prime-firewall.conf"] --> Runtime
```

**Diagram sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [buildroot/board/prime-os/grub.cfg:1-13](file://buildroot/board/prime-os/grub.cfg#L1-L13)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)

## Performance Considerations
- Kernel performance features include preemptible kernel, nohz idle, autogroup scheduling, CPU frequency governor set to schedutil, transparent hugepages, zRAM with ZSTD, and TCP BBR congestion control.
- Enable appropriate GPU drivers for your hardware (Intel i915 or AMD amdgpu) to improve graphics performance.
- Use virtio devices when running in QEMU for better I/O performance.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Build fails due to missing dependencies: install required packages (compiler, kernel headers, compression tools, QEMU).
- Kernel resolution fails: ensure network access to kernel.org; verify `scripts/fetch-latest-kernel.sh` completes successfully.
- Buildroot download/cache issues: clear `out/downloads` and retry.
- ISO not generated: confirm `post-image.sh` executed and `rootfs.iso9660` exists.
- QEMU boot issues: verify VGA and network device flags; ensure the ISO path is correct.
- Driver detection failures: run `prime-drivers check` and enable missing required modules in the kernel fragment.
- Firewall/DNS problems: review `firewall/etc/prime-firewall.conf` and ensure Unbound is running and DNS leak protection is active.

**Section sources**
- [docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/board/prime-os/post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [scripts/run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [system/etc/prime/drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Conclusion
Prime Harmattan OS on x86_64 provides a privacy-focused, modern Linux desktop experience built from a mainline kernel, a hardened rootfs, and a Harmattan-inspired UI. The build pipeline is straightforward: install dependencies, run `make build`, and test with `make run`. Customize kernel options via the x86_64 fragment, adjust firewall policies, and integrate drivers as needed. With proper partitioning and GRUB configuration, you can install the OS to disk and enjoy a secure, performant desktop environment.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Quick Commands Reference
- Build: `make build`
- Run in QEMU: `make run`
- Clean artifacts: `make clean`

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)