# Kernel Configuration Fragments

<cite>
**Referenced Files in This Document**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [build-os.sh](file://scripts/build-os.sh)
- [build-android.sh](file://scripts/build-android.sh)
- [README.md](file://README.md)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
- [prime-drivers.c](file://system/daemons/prime-drivers.c)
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

## Introduction
This document explains the kernel configuration fragments for Prime Harmattan OS on x86_64 desktop and ARM64 Android targets. It focuses on security hardening, networking with nftables, DRM/KMS graphics support for Wayland, minimal telemetry attack surface, performance tuning, and hardware compatibility. It also provides guidance for adding modules, enabling or disabling features, understanding stability and security impacts, common customization scenarios, and troubleshooting boot issues.

## Project Structure
The kernel configuration is applied by Buildroot during image builds:
- x86_64 desktop uses `config/kernel/prime-x86_64.fragment` on top of `x86_64_defconfig`.
- ARM64 Android phones use `config/kernel/prime-arm64-android.fragment`, typically layered over a device vendor defconfig or mainline arm64 defconfig.

Build scripts fetch the latest stable Linux kernel, configure Buildroot, inject the resolved kernel version, and build the final ISO or Android image.

```mermaid
flowchart TD
A["User runs build script"] --> B["scripts/build-os.sh<br/>or scripts/build-android.sh"]
B --> C["Fetch latest kernel version"]
C --> D["Configure Buildroot with prime_os_x86_64_defconfig<br/>or prime_os_arm64_android_defconfig"]
D --> E["Inject BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE"]
E --> F["Apply kernel fragment:<br/>prime-x86_64.fragment<br/>or prime-arm64-android.fragment"]
F --> G["Compile kernel + rootfs + image"]
G --> H{"Target?"}
H --> |x86_64| I["out/prime-os.iso"]
H --> |ARM64 Android| J["out/android/boot-prime-os.img"]
```

**Diagram sources**
- [build-os.sh:1-41](file://scripts/build-os.sh#L1-L41)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)
- [build-os.sh:1-41](file://scripts/build-os.sh#L1-L41)
- [build-android.sh:1-36](file://scripts/build-android.sh#L1-L36)

## Core Components
- Security hardening: stack protector, strict RWX, KASLR, hardened usercopy, YAMA, Landlock (ARM64), seccomp filters (ARM64).
- Networking: netfilter/nftables with connection tracking, owner match, NAT, reject, hash, logging; WireGuard and TUN on ARM64.
- Graphics: DRM/KMS, framebuffer emulation, simpledrm, VirtIO GPU (x86_64), panel/DSI/backlight (ARM64), SoC GPUs (Panfrost, Panthor, MSM, MediaTek).
- Input: evdev, multitouch HID, touchscreen drivers for phones.
- Storage: ext4, f2fs, squashfs, overlay, tmpfs, devtmpfs, USB, MMC, NVMe, AHCI, UFS, dm-crypt, dm-verity.
- Performance: preemptible kernel, schedutil, zRAM with ZSTD, TCP BBR, transparent huge pages (x86_64).
- Containers: binder IPC, binderfs, bridge, veth, PSI.
- Minimal telemetry: disable profiling/kprobes comments, restrict sysrq, kptr_restrict, dmesg_restrict, unprivileged BPF disabled.

**Section sources**
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

## Architecture Overview
The two fragments share core privacy and performance goals but differ in platform-specific drivers and capabilities:
- x86_64 emphasizes desktop VMs and PCs: VirtIO GPU, Bochs, simpledrm, Intel/AMD GPUs, NVMe/SATA, Intel Wi-Fi, Realtek Wi-Fi, Bluetooth, USB audio, ACPI, RTC, IIO, LEDs.
- ARM64 Android emphasizes phones: Landlock, SECCOMP, DM-Verity, ARM crypto acceleration, UFS/eMMC, Type-C/RNDIS/ECM, camera V4L2, Qualcomm/Broadcom/MediaTek Wi-Fi, BT stacks, SoC audio, GPIO/pinctrl.

```mermaid
graph TB
subgraph "x86_64 Desktop"
X1["VirtIO GPU / Bochs / SimpleDRM"]
X2["Intel i915 / AMD amdgpu"]
X3["NVMe / SATA / USB / MMC"]
X4["Intel Wi-Fi / Realtek Wi-Fi / BT"]
X5["ACPI / RTC / IIO / LEDs"]
end
subgraph "ARM64 Android Phones"
A1["Panfrost / Panthor / MSM / MediaTek"]
A2["UFS / eMMC / SD / Type-C RNDIS/ECM"]
A3["Broadcom / Qualcomm / MediaTek Wi-Fi / BT"]
A4["V4L2 Camera / SoC Audio / GPIO / Pinctrl"]
A5["Landlock / SECCOMP / DM-Verity / ARM Crypto"]
end
X1 --> X2
X2 --> X3
X3 --> X4
X4 --> X5
A1 --> A2
A2 --> A3
A3 --> A4
A4 --> A5
```

**Diagram sources**
- [prime-x86_64.fragment:39-153](file://config/kernel/prime-x86_64.fragment#L39-L153)
- [prime-arm64-android.fragment:82-184](file://config/kernel/prime-arm64-android.fragment#L82-L184)

## Detailed Component Analysis

### Security Hardening
Both fragments enable strong kernel hardening:
- Stack protector, strict kernel/module RWX, KASLR, hardened usercopy.
- x86_64 adds Fortify Source; ARM64 adds Landlock, SECCOMP filter, DM-Verity, and ARM crypto accelerators.
- Runtime sysctl hardening includes restricted kernel pointers, dmesg restrictions, unprivileged BPF disabled, ptrace scope, SYN cookies, anti-spoofing, redirect blocking, and source route protection.

```mermaid
flowchart TD
S0["Kernel Boot"] --> S1["Enable CONFIG_SECURITY and LSMs"]
S1 --> S2["Stack Protector Strong"]
S2 --> S3["Strict Kernel/Module RWX"]
S3 --> S4["KASLR + Hardened Usercopy"]
S4 --> S5{"Platform?"}
S5 --> |x86_64| S6["Fortify Source"]
S5 --> |ARM64| S7["Landlock + SECCOMP Filter + DM-Verity + ARM Crypto"]
S6 --> S8["Runtime sysctl hardening"]
S7 --> S8
S8 --> S9["Network anti-spoofing & flood protection"]
```

**Diagram sources**
- [prime-x86_64.fragment:4-19](file://config/kernel/prime-x86_64.fragment#L4-L19)
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

**Section sources**
- [prime-x86_64.fragment:4-19](file://config/kernel/prime-x86_64.fragment#L4-L19)
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

### Networking and Prime Firewall Support
- Both fragments enable NET, INET, IPV6, NETFILTER, NF_TABLES, conntrack, owner match, NAT, reject, hash, logging.
- ARM64 additionally enables WireGuard and TUN for VPN tunnels.
- The runtime network stack sets TCP BBR congestion control and fq qdisc.

```mermaid
sequenceDiagram
participant App as "Application"
participant Net as "Linux Network Stack"
participant NF as "nftables Conntrack"
participant FW as "Prime Firewall Rules"
participant DNS as "Unbound Resolver"
App->>Net : Outbound TCP/UDP request
Net->>NF : Packet enters netfilter
NF->>FW : Match rules (owner, CIDR, domain sinkhole)
alt Allowed
FW-->>Net : Accept
Net->>DNS : Resolve via 127.0.0.1
DNS-->>App : Answer
else Blocked
FW-->>Net : Drop/Reject
Net-->>App : No response
end
```

**Diagram sources**
- [prime-x86_64.fragment:21-37](file://config/kernel/prime-x86_64.fragment#L21-L37)
- [prime-arm64-android.fragment:27-48](file://config/kernel/prime-arm64-android.fragment#L27-L48)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

**Section sources**
- [prime-x86_64.fragment:21-37](file://config/kernel/prime-x86_64.fragment#L21-L37)
- [prime-arm64-android.fragment:27-48](file://config/kernel/prime-arm64-android.fragment#L27-L48)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

### Graphics, DRM/KMS, and Wayland Readiness
- x86_64 enables DRM, KMS helper, fbdev emulation, VirtIO GPU, Bochs, simpledrm, framebuffer console, Intel/AMD GPUs, VESA fallback.
- ARM64 enables DRM, fbdev emulation, simplefb, panel/DSI, backlight PWM, SoC GPUs (Panfrost, Panthor, MSM, MediaTek), and touchscreen drivers.
- These options provide the foundation for Wayland compositors and the Harmattan UI.

```mermaid
classDiagram
class DRM_Core {
+CONFIG_DRM
+CONFIG_DRM_KMS_HELPER
+CONFIG_DRM_FBDEV_EMULATION
}
class X86_Graphics {
+CONFIG_DRM_VIRTIO_GPU
+CONFIG_DRM_BOCHS
+CONFIG_DRM_SIMPLEDRM
+CONFIG_DRM_I915
+CONFIG_DRM_AMDGPU
+CONFIG_FB_EFI
+CONFIG_FRAMEBUFFER_CONSOLE
}
class ARM64_Graphics {
+CONFIG_DRM_PANEL
+CONFIG_DRM_MIPI_DSI
+CONFIG_BACKLIGHT_CLASS_DEVICE
+CONFIG_BACKLIGHT_PWM
+CONFIG_DRM_PANFROST
+CONFIG_DRM_PANTHOR
+CONFIG_DRM_MSM
+CONFIG_DRM_MEDIATEK
+CONFIG_INPUT_TOUCHSCREEN
+CONFIG_HID_MULTITOUCH
}
DRM_Core <|-- X86_Graphics
DRM_Core <|-- ARM64_Graphics
```

**Diagram sources**
- [prime-x86_64.fragment:39-49](file://config/kernel/prime-x86_64.fragment#L39-L49)
- [prime-x86_64.fragment:125-131](file://config/kernel/prime-x86_64.fragment#L125-L131)
- [prime-arm64-android.fragment:82-97](file://config/kernel/prime-arm64-android.fragment#L82-L97)
- [prime-arm64-android.fragment:99-104](file://config/kernel/prime-arm64-android.fragment#L99-L104)

**Section sources**
- [prime-x86_64.fragment:39-49](file://config/kernel/prime-x86_64.fragment#L39-L49)
- [prime-x86_64.fragment:125-131](file://config/kernel/prime-x86_64.fragment#L125-L131)
- [prime-arm64-android.fragment:82-104](file://config/kernel/prime-arm64-android.fragment#L82-L104)

### Storage, Filesystems, and Encryption
- Common filesystems: ext4, f2fs (with compression/xattr), squashfs, overlay, tmpfs, FAT/VFAT/exFAT, NLS codepages, EFI/MSDOS partitions, autofs.
- x86_64 adds btrfs, iso9660, quota, NVMe, AHCI, USB storage, MMC/SDHCI, dm-crypt, blkdev-dm.
- ARM64 adds UFS host controller/platform, PHY QCOM UFS, USB DWC3, Type-C TCPCI, RNDIS/ECM configfs, dm-verity, fs-encryption.

```mermaid
flowchart TD
FS0["Root and Data Layout"] --> FS1["ext4 (root/data)"]
FS1 --> FS2["f2fs (flash-friendly phone storage)"]
FS2 --> FS3["squashfs (read-only images)"]
FS3 --> FS4["overlay (atomic updates)"]
FS4 --> FS5["tmpfs/devtmpfs (runtime RAM disks)"]
FS5 --> FS6{"Platform?"}
FS6 --> |x86_64| FS7["NVMe/AHCI/USB/MMC + btrfs/iso9660/quota"]
FS6 --> |ARM64| FS8["UFS/eMMC/SD + Type-C + RNDIS/ECM + dm-verity/fs-encryption"]
```

**Diagram sources**
- [prime-x86_64.fragment:56-68](file://config/kernel/prime-x86_64.fragment#L56-L68)
- [prime-x86_64.fragment:93-124](file://config/kernel/prime-x86_64.fragment#L93-L124)
- [prime-arm64-android.fragment:50-69](file://config/kernel/prime-arm64-android.fragment#L50-L69)
- [prime-arm64-android.fragment:105-143](file://config/kernel/prime-arm64-android.fragment#L105-L143)

**Section sources**
- [prime-x86_64.fragment:56-68](file://config/kernel/prime-x86_64.fragment#L56-L68)
- [prime-x86_64.fragment:93-124](file://config/kernel/prime-x86_64.fragment#L93-L124)
- [prime-arm64-android.fragment:50-69](file://config/kernel/prime-arm64-android.fragment#L50-L69)
- [prime-arm64-android.fragment:105-143](file://config/kernel/prime-arm64-android.fragment#L105-L143)

### Containers, Binder, and Android Runtime Integration
- Both fragments enable binder IPC and binderfs for Android container runtimes like Waydroid.
- ARM64 adds cgroups, memory cgroup, namespaces (net/pid/user/ipc), bridge, veth, PSI.
- x86_64 adds bridge and veth for container networking.

```mermaid
flowchart TD
C0["Container Runtime"] --> C1["Binder IPC + BinderFS"]
C1 --> C2{"Namespaces/CGroups?"}
C2 --> |ARM64| C3["cgroups + memcg + net/pid/user/ipc ns"]
C2 --> |x86_64| C4["bridge + veth"]
C3 --> C5["PSI + resource accounting"]
C4 --> C5
```

**Diagram sources**
- [prime-x86_64.fragment:86-92](file://config/kernel/prime-x86_64.fragment#L86-L92)
- [prime-arm64-android.fragment:50-69](file://config/kernel/prime-arm64-android.fragment#L50-L69)

**Section sources**
- [prime-x86_64.fragment:86-92](file://config/kernel/prime-x86_64.fragment#L86-L92)
- [prime-arm64-android.fragment:50-69](file://config/kernel/prime-arm64-android.fragment#L50-L69)

### Minimal Telemetry Attack Surface
- Comments explicitly disable profiling and kprobes to reduce debug/telemetry surfaces.
- Runtime sysctl disables unprivileged BPF, restricts kernel pointer exposure, limits dmesg access, disables magic SysRq, and enforces filesystem protections.

```mermaid
flowchart TD
T0["Boot-time policy"] --> T1["Disable profiling/kprobes (comments)"]
T1 --> T2["Runtime sysctl hardening"]
T2 --> T3["kptr_restrict=2"]
T2 --> T4["dmesg_restrict=1"]
T2 --> T5["unprivileged_bpf_disabled=1"]
T2 --> T6["sysrq=0"]
T2 --> T7["fs.protected_* = restrictive"]
```

**Diagram sources**
- [prime-x86_64.fragment:17-19](file://config/kernel/prime-x86_64.fragment#L17-L19)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

**Section sources**
- [prime-x86_64.fragment:17-19](file://config/kernel/prime-x86_64.fragment#L17-L19)
- [99-prime-hardening.conf:1-34](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L34)

### Performance Optimizations
- Preemptible kernel, NO_HZ_IDLE, schedautogroup, schedutil CPU frequency governor.
- Transparent huge pages (x86_64), zRAM with ZSTD backend, TCP BBR congestion control.
- Runtime swappiness set high for zRAM efficiency, vfs_cache_pressure tuned.

```mermaid
flowchart TD
P0["Scheduler & Power"] --> P1["PREEMPT + NO_HZ_IDLE"]
P1 --> P2["SCHED_AUTOGROUP + SCHEDUTIL"]
P2 --> P3{"Memory"}
P3 --> |x86_64| P4["Transparent Huge Pages"]
P3 --> P5["zRAM + ZSTD Backend"]
P5 --> P6["vm.swappiness=100"]
P6 --> P7["TCP BBR + fq qdisc"]
```

**Diagram sources**
- [prime-x86_64.fragment:74-84](file://config/kernel/prime-x86_64.fragment#L74-L84)
- [prime-arm64-android.fragment:71-80](file://config/kernel/prime-arm64-android.fragment#L71-L80)
- [99-prime-hardening.conf:1-10](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L10)

**Section sources**
- [prime-x86_64.fragment:74-84](file://config/kernel/prime-x86_64.fragment#L74-L84)
- [prime-arm64-android.fragment:71-80](file://config/kernel/prime-arm64-android.fragment#L71-L80)
- [99-prime-hardening.conf:1-10](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L10)

### Hardware Compatibility Settings
- x86_64: VirtIO block/net/input, NVMe, AHCI, USB/XHCI/EHCI, MMC/SDHCI, Intel/Realtek Wi-Fi, BT, HDA/USB audio, ACPI, RTC, IIO, LEDs.
- ARM64: UFS host/controller/PHY, MMC/eMMC/SD, USB DWC3, Type-C TCPCI, RNDIS/ECM, Broadcom/Qualcomm/MediaTek Wi-Fi, BT stacks, V4L2 camera, SoC audio, GPIO/pinctrl.

**Section sources**
- [prime-x86_64.fragment:56-68](file://config/kernel/prime-x86_64.fragment#L56-L68)
- [prime-x86_64.fragment:110-153](file://config/kernel/prime-x86_64.fragment#L110-L153)
- [prime-arm64-android.fragment:122-184](file://config/kernel/prime-arm64-android.fragment#L122-L184)

## Dependency Analysis
The driver manifest describes required and optional components checked at runtime by `prime-drivers`. It maps directly to kernel options in the fragments.

```mermaid
graph LR
M["drivers.conf"] --> D1["Required: drm, virtio_gpu, simpledrm, evdev, hid_multitouch, cfg80211, mac80211, virtio_net"]
M --> D2["Optional: i915, amdgpu, drm_msm, panfrost, panthor, mediatek_drm"]
M --> D3["Storage: nvme, ahci, usb_storage, mmc_block, ufshcd_core"]
M --> D4["Security: wireguard, binder_linux, zram"]
M --> D5["Camera: videodev, uvcvideo"]
M --> D6["Audio: snd, snd_hda_intel, snd_usb_audio, snd_soc_core"]
```

**Diagram sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-x86_64.fragment:39-153](file://config/kernel/prime-x86_64.fragment#L39-L153)
- [prime-arm64-android.fragment:82-184](file://config/kernel/prime-arm64-android.fragment#L82-L184)

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-drivers.c:1-249](file://system/daemons/prime-drivers.c#L1-L249)

## Performance Considerations
- Use PREEMPT and schedutil for responsive UI and low-latency input.
- Enable zRAM with ZSTD for fast swap on constrained devices.
- Apply TCP BBR and fq qdisc for improved throughput and fairness.
- On x86_64, consider transparent huge pages for large workloads.
- Keep vm.swappiness high when using zRAM to favor compressed swap.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common kernel-related boot issues and resolutions:
- Missing required drivers: Run `prime-drivers check` to detect missing required modules/filesystems. If it exits non-zero, verify that corresponding CONFIG options are enabled in the appropriate fragment.
- No display output: Ensure DRM/KMS and framebuffer options are enabled. For VMs, confirm VirtIO GPU/simpledrm; for phones, ensure panel/DSI and SoC GPU drivers are present.
- No Wi-Fi: Verify cfg80211/mac80211 and vendor-specific drivers (Intel/Realtek on x86_64; Broadcom/Qualcomm/MediaTek on ARM64).
- No storage mount: Confirm ext4/f2fs/squashfs/overlay and storage controllers (NVMe/AHCI/UFS/MMC) are enabled.
- Network filtering blocks traffic: Check nftables conntrack and owner match rules; ensure Unbound resolver is running and resolv.conf points to localhost.
- Boot fails after changes: Rebuild with the correct fragment for your target and validate with `tests/verify-prime-os.ps1` checks for key flags.

```mermaid
flowchart TD
B0["System boots"] --> B1{"Display works?"}
B1 --> |No| B2["Check DRM/KMS + framebuffer + GPU drivers"]
B1 --> |Yes| B3{"Wi-Fi works?"}
B3 --> |No| B4["Enable cfg80211/mac80211 + vendor Wi-Fi driver"]
B3 --> |Yes| B5{"Storage mounts?"}
B5 --> |No| B6["Enable ext4/f2fs/squashfs + storage controllers"]
B5 --> |Yes| B7{"Firewall allows traffic?"}
B7 --> |No| B8["Inspect nftables rules + Unbound resolver"]
B7 --> |Yes| B9["Run prime-drivers check to validate"]
```

**Section sources**
- [prime-drivers.c:1-249](file://system/daemons/prime-drivers.c#L1-L249)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [verify-prime-os.ps1:136-154](file://tests/verify-prime-os.ps1#L136-L154)
- [verify-prime-os.ps1:360-378](file://tests/verify-prime-os.ps1#L360-L378)

## Conclusion
The x86_64 and ARM64 kernel fragments implement a consistent privacy-first baseline with strong hardening, robust networking, and graphics readiness for Wayland. They diverge where necessary to support PC hardware and phone SoCs. Use the driver manifest and runtime checks to validate configurations, apply targeted changes carefully, and rebuild only what is needed to maintain stability and security.

[No sources needed since this section summarizes without analyzing specific files]