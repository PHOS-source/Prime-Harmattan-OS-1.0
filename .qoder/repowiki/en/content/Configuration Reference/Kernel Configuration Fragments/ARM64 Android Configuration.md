# ARM64 Android Configuration

<cite>
**Referenced Files in This Document**
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [generic-arm64-gki.conf](file://android-runtime/device-profiles/generic-arm64-gki.conf)
- [google-pixel.conf](file://android-runtime/device-profiles/google-pixel.conf)
- [motorola-signature-27.conf](file://android-runtime/device-profiles/motorola-signature-27.conf)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [prime-android-setup.sh](file://android-runtime/prime-android-setup.sh)
- [post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [build-android.sh](file://scripts/build-android.sh)
- [README.md](file://android-runtime/README.md)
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
This document explains the ARM64 Android-specific kernel configuration fragment and its surrounding runtime tooling for Prime Harmattan OS on ARM64 phones. It covers architecture-specific optimizations (CPU frequency scaling, power management, memory layout), Android integration features (Binder IPC, binderfs, low memory killer via PSI), mobile hardware support (display panels, touch controllers, sensors, PMICs), cellular modem enablers, GPS/camera/audio interfaces, battery and thermal considerations, wireless connectivity (Wi-Fi, Bluetooth), and Android security features (SELinux, stack hardening, verity). It also provides guidance for adapting the configuration to different ARM64 SoCs and troubleshooting common mobile issues such as display initialization and power state transitions.

## Project Structure
The ARM64 Android build is composed of:
- A kernel config fragment that enables Android and mobile features on top of a vendor or mainline defconfig.
- Device profiles that select drivers and boot image parameters per device family.
- Runtime scripts that detect devices, mount binderfs, configure zRAM, and bootstrap Waydroid.
- Buildroot hooks that assemble the final Android boot image.

```mermaid
graph TB
subgraph "Kernel"
KCFG["kernel fragment<br/>prime-arm64-android.fragment"]
end
subgraph "Device Profiles"
GP["google-pixel.conf"]
MS["motorola-signature-27.conf"]
GA["generic-arm64-gki.conf"]
end
subgraph "Runtime Scripts"
DETECT["prime-device-detect.sh"]
RUNTIME["prime-runtime-setup.sh"]
ANDSETUP["prime-android-setup.sh"]
end
subgraph "Buildroot"
POSTIMG["post-image-android.sh"]
BLD["build-android.sh"]
end
KCFG --> POSTIMG
GP --> DETECT
MS --> DETECT
GA --> DETECT
DETECT --> RUNTIME
RUNTIME --> ANDSETUP
BLD --> POSTIMG
```

**Diagram sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)

**Section sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Core Components
- Kernel fragment: Enables Android IPC, DRM/KMS, storage, networking, media, audio, power, and security features required by Android runtimes on ARM64 phones.
- Device profiles: Provide per-device driver selection, GPU stacks, Wi-Fi/BT drivers, refresh rates, binder paths, and AVB flags.
- Runtime detection and setup: Auto-selects device profile, mounts binderfs, configures zRAM, ensures runtime directories, and applies sysctl hardening.
- Android runtime initialization: Mounts binderfs, initializes Waydroid with optional GAPPS, and toggles firewall rules for Google services.
- Build hook: Assembles kernel + ramdisk (+DTB) into an Android boot image using mkbootimg.

Key responsibilities:
- Mobile hardware enablement: Display, touch, GPU, storage, USB Type-C, camera, audio, Wi-Fi/BT.
- Android integration: Binder IPC/binderfs, containerized ART runtime (Waydroid), PSI-based memory pressure.
- Security: SELinux, Yama, seccomp, stack protector, strict RWX, hardened usercopy, dm-verity.

**Section sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Architecture Overview
The ARM64 Android configuration integrates three layers:
- Kernel layer: Mobile drivers, Android IPC, security hardening, and performance tuning.
- Runtime layer: Device detection, binderfs mounting, zRAM, PipeWire audio, V4L2 camera, and Waydroid initialization.
- Build layer: Buildroot orchestration and mkbootimg packaging for Android boot images.

```mermaid
sequenceDiagram
participant User as "User/Script"
participant Detect as "prime-device-detect.sh"
participant Runtime as "prime-runtime-setup.sh"
participant Android as "prime-android-setup.sh"
participant Kernel as "Linux Kernel"
participant Waydroid as "Waydroid Container"
User->>Detect : Run device detection
Detect-->>User : brand/model/soc/profile
User->>Runtime : setup
Runtime->>Kernel : Mount binderfs, set zRAM, apply sysctl
Runtime-->>User : Runtime ready
User->>Android : init (GAPPS/VANILLA)
Android->>Kernel : Ensure /dev/binderfs mounted
Android->>Waydroid : Initialize container
Waydroid-->>Android : Ready
Android-->>User : Android runtime active
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

## Detailed Component Analysis

### Kernel Fragment: prime-arm64-android.fragment
This fragment targets ARM64 smartphones and enables:
- Identity & security: SELinux, Yama, seccomp, stack protector, strict RWX, hardened usercopy, dm-verity, ARM64 crypto accelerators.
- Networking & firewall: nftables, conntrack, NAT/MASQ, owner match, WireGuard/TUN.
- Init/storage/containers: devtmpfs, tmpfs, ext4, squashfs, cgroups, memcg, namespaces, binder IPC, bridge/veth, PSI.
- Performance: preemptible kernel, schedutil CPU governor, zRAM with zstd, TCP BBR.
- Display & input: DRM/KMS, fbdev emulation, framebuffer console, evdev, multitouch, Goodix/Atmel/Synaptics touch, MIPI DSI panel, PWM backlight.
- GPUs: Panfrost/Panthor (Mali), MSM (Adreno), MediaTek DRM.
- Filesystems: F2FS (with compression/security), FAT/VFAT/exFAT, overlayfs, squashfs-zstd, NLS UTF8, MSDOS/EFI partition.
- Storage & USB: UFS host controller/platform PHY, MMC/eMMC/SDHCI, USB/XHCI/DWC3, Type-C/TCPCI, USB storage/HID, USB configfs RNDIS/ECM/F-FS, dm-crypt/block DM.
- Camera: Media support, V4L2, USB video class.
- Network drivers: cfg80211/mac80211, Broadcom brcmfmac, MediaTek mt76/mt7921e, Qualcomm ath11k, QRTR/QMI helpers; BT HCI UART/BTUSB/QCA/BTM/MTK; CDC Ethernet.
- Sound/power/sensors: USB audio, SOC QCOM, power supply, BQ25700 charger, RTC, IIO, GPIO, LEDs, pin control.

```mermaid
flowchart TD
Start(["Kernel Config Entry"]) --> Sec["Security Hardening<br/>SELinux/Yama/seccomp/stackprotector/RWX"]
Sec --> Net["Networking & Firewall<br/>nftables/conntrack/NAT/WireGuard"]
Net --> Ctn["Containers & IPC<br/>cgroups/namespaces/binderfs/bridge/veth/PSI"]
Ctn --> Perf["Performance Tuning<br/>PREEMPT/schedutil/zRAM(BBR)"]
Perf --> Disp["Display & Input<br/>DRM/KMS/fbdev/touch/panel/backlight"]
Disp --> GPU["GPU Drivers<br/>Panfrost/Panthor/MSM/Mediatek"]
GPU --> FS["Filesystems<br/>F2FS/ext4/squashfs/overlay/NLS"]
FS --> Store["Storage & USB<br/>UFS/MMC/USB-XHCI/DWC3/Type-C/configfs/dm-crypt"]
Store --> Cam["Camera<br/>Media/V4L2/USB Video"]
Cam --> NW["Network Drivers<br/>Wi-Fi/BT/CDC-Ethernet"]
NW --> Audio["Audio & Power<br/>SND_SOC_QCOM/Power Supply/RTC/IIO/GPIO/LEDs"]
Audio --> End(["Kernel Ready for Android Runtime"])
```

**Diagram sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Device Profiles: generic-arm64-gki.conf, google-pixel.conf, motorola-signature-27.conf
Profiles define:
- Device family, SoC vendor, architecture, boot header version, and ramdisk partition.
- Storage driver hints, GPU stack selection, Wi-Fi/BT drivers, display refresh rate.
- Android runtime choice (Waydroid arm64), ARM32 translation hints, binder device path, audio backend, camera backend.
- AVB flags and dual-boot modes.

```mermaid
classDiagram
class GenericARM64GKI {
+DEVICE_FAMILY="generic-arm64-gki"
+SOC_VENDOR="generic"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="3"
+RAMDISK_PARTITION="boot"
+STORAGE_DRIVER="ufshcd_pltfrm,mmc_block"
+GPU_STACK="vulkan-mesa-llvmpipe"
+WIFI_DRIVER="cfg80211,mac80211"
+BT_DRIVER="btusb,hci_uart"
+DISPLAY_REFRESH_HZ="60"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="auto"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="magisk-service-d,kernelsu,termux-proot"
}
class GooglePixel {
+DEVICE_FAMILY="google-pixel"
+SOC_VENDOR="google-tensor"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+STORAGE_DRIVER="ufshcd_pltfrm"
+GPU_STACK="mali-panthor,panfrost,angle-vulkan"
+WIFI_DRIVER="brcmfmac"
+BT_DRIVER="hci_bcm"
+DISPLAY_REFRESH_HZ="120"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="auto"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa-sof"
+CAMERA_BACKEND="v4l2-libcamera"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="slot-ab,magisk-service-d,kernelsu"
}
class MotorolaSignature27 {
+DEVICE_FAMILY="motorola-signature-27"
+SOC_VENDOR="auto-detect"
+ARCH="arm64-v8a"
+BOOT_HEADER_VERSION="4"
+RAMDISK_PARTITION="init_boot"
+STORAGE_DRIVER="ufshcd_pltfrm"
+GPU_STACK="auto-adreno-mali-vulkan"
+WIFI_DRIVER="ath11k,mt7921e"
+BT_DRIVER="hci_qca,hci_mtk"
+DISPLAY_REFRESH_HZ="120"
+ANDROID_RUNTIME="waydroid-arm64"
+ARM32_TRANSLATION="libndk_translation,libhoudini"
+BINDER_DEV="/dev/binderfs/binder"
+AUDIO_BACKEND="pipewire-alsa"
+CAMERA_BACKEND="v4l2-libcamera"
+AVB_FLAGS="--disable-verity --disable-verification"
+DUALBOOT_MODES="magisk-service-d,kernelsu,init-boot-repack,termux-proot"
}
```

**Diagram sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

**Section sources**
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [google-pixel.conf:1-20](file://android-runtime/device-profiles/google-pixel.conf#L1-L20)
- [motorola-signature-27.conf:1-20](file://android-runtime/device-profiles/motorola-signature-27.conf#L1-L20)

### Runtime Detection and Setup
- Device detection reads product properties and selects a profile file from the device profiles directory.
- Runtime setup mounts binderfs, configures zRAM compression algorithm, creates runtime directories, runs a driver audit if available, and applies sysctl hardening.

```mermaid
flowchart TD
A["Start Runtime Setup"] --> B["Run Device Detection Script"]
B --> C{"Profile Found?"}
C --> |Yes| D["Load Profile Variables"]
C --> |No| E["Use Defaults"]
D --> F["Mount binderfs"]
E --> F
F --> G["Configure zRAM (zstd)"]
G --> H["Create Runtime Directories"]
H --> I["Run Driver Audit (optional)"]
I --> J["Apply Sysctl Hardening"]
J --> K["Runtime Ready"]
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Android Runtime Initialization
- Initializes Waydroid container with GAPPS or VANILLA mode.
- Optionally allows scoped Play Store/GMS endpoints through the firewall.
- Reports status including binderfs mount state and API range supported.

```mermaid
sequenceDiagram
participant Admin as "Admin Script"
participant AndroidSetup as "prime-android-setup.sh"
participant Binder as "binderfs"
participant Waydroid as "waydroid CLI"
participant Firewall as "prime-firewall"
Admin->>AndroidSetup : init
AndroidSetup->>Binder : mount -t binder /dev/binderfs
alt GAPPS mode
AndroidSetup->>Waydroid : waydroid init -s GAPPS -f
else VANILLA mode
AndroidSetup->>Waydroid : waydroid init -s VANILLA -f
end
Admin->>AndroidSetup : enable-play-services
AndroidSetup->>Firewall : disable-company google
AndroidSetup->>Waydroid : start container
```

**Diagram sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)

**Section sources**
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [README.md:1-17](file://android-runtime/README.md#L1-L17)

### Buildroot Post-Image Hook
- Copies kernel image, rootfs, and optional DTB into the Android output directory.
- Uses mkbootimg to create a boot image with configurable header version and cmdline.
- Supports optional PRIME_DEVICE_DTB for device-specific DTBs.

```mermaid
flowchart TD
S["Post-Image Hook"] --> C1["Copy Image.gz/Image"]
C1 --> C2["Copy rootfs.cpio.gz"]
C2 --> C3["Copy rootfs.ext4 (if present)"]
C3 --> D{"mkbootimg available?"}
D --> |Yes| P["mkbootimg --kernel --ramdisk --header_version --cmdline [--dtb]"]
D --> |No| O["Raw artifacts copied only"]
P --> OUT["out/android/boot-prime-os.img"]
O --> OUT
```

**Diagram sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)
- [build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)

## Dependency Analysis
- The kernel fragment depends on base defconfig (vendor or mainline) and adds Android/mobile features.
- Device profiles depend on runtime scripts to load correct variables at boot/setup time.
- Runtime scripts depend on kernel features (binderfs, zRAM, sysctl) and external tools (waydroid, prime-drivers, sysctl).
- Buildroot hook depends on mkbootimg and outputs artifacts consumed by flashing procedures.

```mermaid
graph LR
KCFG["kernel fragment"] --> IMG["boot image"]
PROF["device profiles"] --> RT["runtime setup"]
RT --> KCFG
RT --> WAY["waydroid"]
BUILD["build-android.sh"] --> BR["buildroot"]
BR --> POST["post-image-android.sh"]
POST --> IMG
```

**Diagram sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [generic-arm64-gki.conf:1-20](file://android-runtime/device-profiles/generic-arm64-gki.conf#L1-L20)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Performance Considerations
- CPU frequency scaling: schedutil governor selected for responsive scaling on mobile workloads.
- Memory: zRAM with zstd backend reduces swap latency and improves multitasking on 4–12 GB devices.
- Networking: TCP BBR default congestion control improves throughput under lossy conditions.
- Preemption: PREEMPT=y reduces latency for UI responsiveness.
- Containers: cgroups and memcg isolate Android containers; PSI provides memory pressure metrics.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common mobile-specific issues and checks:
- Display initialization:
  - Verify DRM/KMS and panel drivers are enabled; ensure MIPI DSI and backlight PWM are present.
  - Check GPU stack selection in device profile (Panfrost/Panthor/MSM/MediaTek) matches SoC.
  - Confirm framebuffer console and fbdev emulation are enabled for fallback.
- Power state transitions:
  - Ensure power supply and charger drivers are enabled; verify RTC and IIO presence.
  - Validate zRAM and schedutil governor are active at runtime.
- Binder IPC:
  - Confirm binderfs is mounted at /dev/binderfs; check runtime status output.
  - Ensure CONFIG_ANDROID_BINDER_IPC and CONFIG_ANDROID_BINDERFS are enabled in the kernel.
- Low memory killer:
  - Use PSI-enabled kernels; monitor memory pressure via system tools.
- Wi-Fi/BT:
  - Match device profile drivers (Broadcom, MediaTek, Qualcomm) and BT transports (UART/BTUSB/QCA/BTM/MTK).
- Camera:
  - Ensure MEDIA_SUPPORT, VIDEO_V4L2, and USB_VIDEO_CLASS are enabled; confirm /dev/video nodes exist.
- Audio:
  - Verify SND_USB_AUDIO and SOC QCOM drivers; confirm PipeWire backend availability.
- Boot image assembly:
  - If mkbootimg is missing, raw kernel and ramdisk are copied; install mkbootimg to produce a bootable image.

**Section sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-android-setup.sh:1-46](file://android-runtime/prime-android-setup.sh#L1-L46)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Conclusion
The ARM64 Android configuration combines a comprehensive kernel fragment with device-specific profiles and runtime scripts to deliver a functional Android compatibility layer on ARM64 phones. It emphasizes mobile hardware enablement, Android IPC, performance tuning, and security hardening. By selecting appropriate profiles and verifying runtime prerequisites, users can adapt the configuration across different SoCs and troubleshoot common mobile issues effectively.

[No sources needed since this section summarizes without analyzing specific files]