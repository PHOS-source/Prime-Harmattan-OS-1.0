# Troubleshooting & FAQ

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md)
- [android-runtime README.md](file://android-runtime/README.md)
- [firewall README.md](file://firewall/README.md)
- [setup-wsl-and-qemu.ps1](file://scripts/setup-wsl-and-qemu.ps1)
- [run-qemu.sh](file://scripts/run-qemu.sh)
- [build-os.sh](file://scripts/build-os.sh)
- [flash-android.sh](file://scripts/flash-android.sh)
- [prime-device-detect.sh](file://android-runtime/prime-device-detect.sh)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [prime.conf](file://system/etc/prime/prime.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [test-system.sh](file://tests/test-system.sh)
- [Makefile (system)](file://system/Makefile)
- [common.c](file://system/lib/common.c)
- [sysinfo.c](file://system/lib/sysinfo.c)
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
10. [Appendices](#appendices)

## Introduction
This document provides comprehensive troubleshooting and frequently asked questions for Prime Harmattan OS. It covers WSL2 setup, kernel compilation failures, QEMU boot issues, Android deployment challenges, network connectivity problems, performance tuning, memory diagnostics, hardware compatibility, log analysis, service debugging, UI responsiveness, driver and audio issues, touch calibration, privacy and security considerations, migration guidance, recovery procedures, system restoration, and data backup strategies.

## Project Structure
Prime Harmattan OS is organized into clear layers:
- Build and scripts for building the ISO, Android images, dual-boot images, and running QEMU
- System services and libraries that provide platform capabilities
- Firewall configuration and DNS guard to enforce privacy
- Android runtime integration and device detection
- UI components and preview assets

```mermaid
graph TB
A["Build Scripts<br/>scripts/*"] --> B["Kernel + RootFS ISO<br/>out/prime-os.iso"]
A --> C["Android Images<br/>out/android/*"]
D["System Services<br/>system/*"] --> E["primed / prime-ctl / prime-dnsguard"]
F["Firewall Config<br/>firewall/*"] --> G["nftables + Unbound"]
H["Android Runtime<br/>android-runtime/*"] --> I["Device Profiles + Setup"]
J["UI Preview<br/>preview/index.html"] --> K["Qt/QML Shell"]
```

[No sources needed since this diagram shows conceptual structure]

## Core Components
Key components involved in common troubleshooting scenarios:
- Build pipeline and image generation
- QEMU virtualization and boot flow
- Android runtime and device detection
- Firewall and DNS guard enforcement
- Driver manifest and system info reporting

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-dnsguard.c:1-137](file://system/daemons/prime-dnsguard.c#L1-L137)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)

## Architecture Overview
The end-to-end flow from build to runtime includes:
- Fetching the latest kernel and configuring Buildroot
- Building the rootfs and ISO
- Booting via QEMU or flashing to Android devices
- Running system services like primed and prime-dnsguard
- Enforcing firewall policies and DNS integrity

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Build as "build-os.sh"
participant BR as "Buildroot"
participant ISO as "ISO Image"
participant QEMU as "QEMU"
participant Sys as "System Services"
participant FW as "Firewall/DNS Guard"
Dev->>Build : Run build script
Build->>BR : Configure and compile kernel/rootfs
BR-->>Build : Output ISO
Dev->>QEMU : Boot ISO
QEMU->>Sys : Start primed and services
Sys->>FW : Apply nftables and Unbound policy
FW-->>Sys : Report status and events
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)
- [prime-dnsguard.service:1-25](file://system/etc/systemd/system/prime-dnsguard.service#L1-L25)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Detailed Component Analysis

### WSL2 Setup and Kernel Compilation Failures
Common issues:
- Missing dependencies in WSL2 Ubuntu
- Incorrect environment variables or paths
- Network timeouts fetching kernel or Buildroot artifacts
- Insufficient disk space or permissions

Resolution steps:
- Use the provided Windows helper to install WSL2 and QEMU, then follow the post-reboot instructions to install prerequisites inside Ubuntu.
- Ensure you are in the correct project directory and have execute permissions on scripts.
- Verify network access to kernel.org and buildroot.org; retry if transient errors occur.
- Confirm sufficient free space for out/ and build directories.

```mermaid
flowchart TD
Start(["Start"]) --> InstallWSL["Install WSL2 + QEMU"]
InstallWSL --> Prereqs["Install build prerequisites in Ubuntu"]
Prereqs --> BuildOS["Run make build or scripts/build-os.sh"]
BuildOS --> CheckOut{"Output ISO exists?"}
CheckOut --> |No| Diagnose["Check logs, network, disk space"]
Diagnose --> Retry["Retry build with updated env"]
CheckOut --> |Yes| Next["Proceed to run QEMU"]
Retry --> BuildOS
Next --> End(["Done"])
```

**Diagram sources**
- [setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)

**Section sources**
- [setup-wsl-and-qemu.ps1:1-15](file://scripts/setup-wsl-and-qemu.ps1#L1-L15)
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)

### QEMU Boot Problems
Symptoms:
- ISO not found error
- No display or graphics issues
- Networking not available inside VM
- Slow boot due to insufficient CPU/memory

Fixes:
- Ensure the ISO path is correct and built before running QEMU.
- Adjust QEMU parameters such as memory and SMP if needed.
- Verify virtio VGA and networking options are present.
- On Linux/WSL2, use the provided run script to standardize arguments.

```mermaid
flowchart TD
Start(["Start"]) --> CheckISO["Verify ISO path"]
CheckISO --> Exists{"ISO exists?"}
Exists --> |No| BuildFirst["Run make build first"]
Exists --> |Yes| LaunchQEMU["Launch QEMU with correct args"]
LaunchQEMU --> DisplayOK{"Display works?"}
DisplayOK --> |No| AdjustVGADisplay["Adjust -vga and -display options"]
DisplayOK --> |Yes| NetOK{"Network works?"}
NetOK --> |No| AddNetDev["Add netdev and virtio-net-pci"]
NetOK --> |Yes| Done(["Booted"])
AdjustVGADisplay --> LaunchQEMU
AddNetDev --> LaunchQEMU
BuildFirst --> CheckISO
```

**Diagram sources**
- [run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

**Section sources**
- [run-qemu.sh:1-20](file://scripts/run-qemu.sh#L1-L20)

### Android Deployment Challenges
Issues:
- Device detection failures
- Flashing errors or unsupported fastboot commands
- Split APK installation failures
- Dual-boot conflicts or safe mode loops

Solutions:
- Use the device detection script to select the best profile for Pixel, Motorola Signature 27, or generic ARM64 devices.
- Test temporary boot first using fastboot boot; many MediaTek devices require flashing instead.
- For split APKs, use install-multiple with base and split_config files.
- If dual-boot loops back to Android, inspect logs and use recovery commands to reset fail counters.

```mermaid
sequenceDiagram
participant User as "User"
participant Detect as "prime-device-detect.sh"
participant Runtime as "prime-runtime-setup.sh"
participant Flash as "flash-android.sh"
participant Fastboot as "fastboot"
User->>Detect : Run device detection
Detect-->>User : Profile selection
User->>Runtime : Run setup/status
Runtime-->>User : binderfs, zRAM, drivers check
User->>Flash : Test boot or flash image
Flash->>Fastboot : fastboot devices/boot/flash
Fastboot-->>Flash : Result
Flash-->>User : Status and next steps
```

**Diagram sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)

**Section sources**
- [prime-device-detect.sh:1-33](file://android-runtime/prime-device-detect.sh#L1-L33)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [flash-android.sh:1-29](file://scripts/flash-android.sh#L1-L29)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:87-193](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L87-L193)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:197-223](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L197-L223)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

### Network Connectivity Issues
Problems:
- Firewall blocking legitimate traffic
- DNS resolution failures or leaks
- VPN conflicts changing resolv.conf
- Third-party DNS attempts blocked by policy

Diagnosis and fixes:
- Review firewall mode and company block toggles; adjust strictness if necessary.
- Ensure Unbound is running and resolv.conf points to loopback.
- The DNS guard restores loopback resolver when third-party entries are detected and notifies primed.
- Validate nftables rules and logging prefixes for dropped packets.

```mermaid
flowchart TD
Start(["Start"]) --> Mode["Check PRIME_FW_MODE"]
Mode --> Policy{"Policy too strict?"}
Policy --> |Yes| Adjust["Adjust mode/company toggles"]
Policy --> |No| DNS["Check resolv.conf"]
DNS --> Guard{"Third-party nameserver?"}
Guard --> |Yes| Restore["DNS guard restores 127.0.0.1"]
Guard --> |No| VPN{"VPN conflict?"}
VPN --> |Yes| Reapply["Reapply loopback resolver and restart dnsguard"]
VPN --> |No| Logs["Inspect nftables logs and prefixes"]
Adjust --> End(["Resolved"])
Restore --> End
Reapply --> End
Logs --> End
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-dnsguard.c:1-137](file://system/daemons/prime-dnsguard.c#L1-L137)
- [prime-dnsguard.service:1-25](file://system/etc/systemd/system/prime-dnsguard.service#L1-L25)

**Section sources**
- [firewall README.md:1-42](file://firewall/README.md#L1-L42)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-dnsguard.c:1-137](file://system/daemons/prime-dnsguard.c#L1-L137)
- [prime-dnsguard.service:1-25](file://system/etc/systemd/system/prime-dnsguard.service#L1-L25)

### Performance Optimization Techniques
Recommendations:
- Enable zRAM compression algorithm for better multitasking on phones.
- Apply sysctl hardening and TCP BBR settings where available.
- Tune power save modes and background app behavior via platform config.
- Monitor load averages and memory usage through system info APIs.

Practical steps:
- Run runtime setup to configure binderfs, zRAM, and shared directories.
- Apply hardening sysctl configuration if present.
- Use system info to read load averages and memory stats.

**Section sources**
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)

### Memory Usage Troubleshooting
Approach:
- Read MemTotal, MemAvailable, SwapTotal, SwapFree from /proc/meminfo via system info library.
- Check load averages from /proc/loadavg.
- Use zRAM to improve effective memory capacity.
- Monitor primed events and logs for resource-heavy operations.

**Section sources**
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

### Hardware Compatibility Issues
Guidance:
- Use the driver manifest to verify required modules and classes.
- Check DRM, GPU, Wi-Fi, Bluetooth, storage, and input drivers.
- For phones, ensure vendor-specific modules like panfrost, panthor, drm_msm, brcmfmac, ath11k, mt7921e are present.
- Use prime-drivers list/check to audit current state.

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-drivers.c:142-226](file://system/daemons/prime-drivers.c#L142-L226)

### Log Analysis Procedures
Steps:
- Use the common logging utilities to open/close logs and set levels.
- Inspect primed logs and events reported by the DNS guard.
- Review nftables logs with configured prefixes for DNS leaks, corporate blocks, and requests.
- Run system tests to validate primed protocol and DNS guard behavior.

**Section sources**
- [common.c:1-58](file://system/lib/common.c#L1-L58)
- [prime-dnsguard.c:1-137](file://system/daemons/prime-dnsguard.c#L1-L137)
- [test-system.sh:1-118](file://tests/test-system.sh#L1-L118)

### Debugging System Services
Actions:
- Build and run primed with a custom socket and config for testing.
- Validate prime-ctl commands against the running daemon.
- Ensure systemd unit for DNS guard is enabled and restarting on failure.
- Use Makefile targets to build libraries and binaries locally.

**Section sources**
- [test-system.sh:1-118](file://tests/test-system.sh#L1-L118)
- [prime-dnsguard.service:1-25](file://system/etc/systemd/system/prime-dnsguard.service#L1-L25)
- [Makefile (system):34-68](file://system/Makefile#L34-L68)

### Diagnosing UI Responsiveness Problems
Tips:
- Ensure the preview is served from the project root so assets resolve correctly.
- Verify Qt/QML shell dependencies and PySide6 installation if running locally.
- Check browser permissions for camera/mic and use localhost or HTTPS.
- Optimize display scale and font size in accessibility settings.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:226-249](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L226-L249)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

### Driver Issues, Audio Problems, and Touch Input Calibration
Driver issues:
- Confirm required drivers are loaded; missing required drivers cause boot/runtime failures.
- Use prime-drivers check to identify missing modules or classes.

Audio problems:
- Ensure PipeWire is installed and audio runtime directories exist.
- Verify snd modules and SoC audio core are present on phones.

Touch input calibration:
- Confirm evdev and hid_multitouch modules are loaded.
- Ensure input class devices are present and touchscreen modules match your device.

**Section sources**
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)
- [prime-drivers.c:142-226](file://system/daemons/prime-drivers.c#L142-L226)

### Privacy Features, Security Implications, and Migration FAQs
Privacy:
- Zero third-party DNS enforced via Unbound and nftables.
- Big-company tracking domains sinkholed and CIDR ranges dropped.
- Operator prompts control per-request allow/block decisions.

Security:
- LUKS2 encryption with AES-256-XTS and Argon2id key derivation.
- Hardened sysctl settings including ASLR and anti-spoofing.
- Sandboxing and permission controls for apps and Android runtime.

Migration:
- When migrating from other OSes, review firewall policies and company toggles.
- Backup stock boot images and vbmeta before unlocking bootloader.
- Use dual-boot paths to test safely without overwriting primary partitions.

**Section sources**
- [firewall README.md:1-42](file://firewall/README.md#L1-L42)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:87-193](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L87-L193)

### Recovery Procedures, System Restoration, and Data Backup Strategies
Recovery:
- Keep verified offline backups of stock boot.img/init_boot.img and vbmeta.img.
- On dual-boot loops, use recovery commands to reset fail counters and return to Android.
- Re-flash stock images via fastboot to restore original firmware.

Backup:
- Back up user data and models stored under /sdcard/PrimeOS.
- Preserve voice runtimes and offline models for quick restoration.
- Export firewall allowlists and company toggles for reproducibility.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:87-193](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L87-L193)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Dependency Analysis
Component relationships:
- Build scripts depend on external tools and network resources.
- System services depend on shared libraries and configuration files.
- Firewall depends on nftables and Unbound; DNS guard enforces resolv.conf integrity.
- Android runtime depends on device profiles and kernel features like binderfs and zRAM.

```mermaid
graph TB
Build["build-os.sh"] --> Kernel["Linux Kernel"]
Build --> RootFS["RootFS"]
RootFS --> Services["primed / prime-dnsguard"]
Services --> Libs["libprime-*"]
Services --> Conf["prime.conf / drivers.conf"]
FW["prime-firewall.conf"] --> Nft["nftables"]
FW --> Unb["Unbound"]
DR["drivers.conf"] --> KernelMod["Kernel Modules"]
AR["prime-runtime-setup.sh"] --> Binder["binderfs"]
AR --> Zram["zRAM"]
```

**Diagram sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

**Section sources**
- [build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-runtime-setup.sh:1-50](file://android-runtime/prime-runtime-setup.sh#L1-L50)

## Performance Considerations
- Prefer balanced firewall mode during development to reduce operator prompts while retaining protection.
- Enable zRAM and apply sysctl hardening for improved responsiveness on constrained devices.
- Avoid unnecessary third-party DNS to prevent latency and leakage.
- Monitor load averages and memory stats to detect bottlenecks early.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Quick reference table:
- adb devices shows nothing: Use a data USB cable, enable USB debugging, accept prompt on phone.
- Video/audio fails in preview: Serve project root folder, not preview/.
- Camera/Mic denied: Allow permissions in browser and use http://127.0.0.1 or https.
- Phone won’t boot after custom init_boot/boot flash: Re-flash backed-up stock-vbmeta.img and stock-init_boot.img/boot.img.
- Split APK fails with INSTALL_FAILED_MISSING_SPLIT: Use install-multiple with base.apk and split_config.*.apk.
- Minecraft x86 APK won’t install on Pixel/Motorola: Use arm64-v8a/armeabi-v7a APK build.
- Dual-boot looped back to Android: Safe mode after 3 failed boots; run status and inspect logs.

**Section sources**
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-293](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L293)

## Conclusion
This guide consolidates practical solutions for installation, kernel builds, QEMU boot, Android deployment, networking, performance, memory, hardware compatibility, logging, services, UI responsiveness, drivers, audio, touch input, privacy/security, migration, recovery, and backup. Use the referenced scripts, configurations, and services to diagnose and resolve issues systematically.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices
- Verification and testing:
  - Run verification suite on Windows PowerShell.
  - Inside Linux/WSL2, run error checks and firewall/system tests.

**Section sources**
- [README.md:35-41](file://README.md#L35-L41)
- [SETUP_AND_RUN_PRIME_HARMATTAN_OS.md:272-282](file://docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md#L272-L282)