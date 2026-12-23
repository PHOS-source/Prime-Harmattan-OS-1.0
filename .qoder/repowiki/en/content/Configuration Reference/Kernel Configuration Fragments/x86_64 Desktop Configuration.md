# x86_64 Desktop Configuration

<cite>
**Referenced Files in This Document**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-os.conf](file://config/prime-os.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [test-firewall.sh](file://tests/test-firewall.sh)
- [primed.c](file://system/daemons/primed.c)
- [README.md](file://README.md)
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
This document explains the x86_64 desktop kernel configuration fragment used by Prime Harmattan OS. It focuses on security hardening, networking for Prime Firewall with nftables, graphics stack support for DRM/KMS and Wayland, input device support for touchscreen and multitouch gestures required by the Harmattan UI, storage drivers and file systems, performance optimizations such as PREEMPT scheduling, zRAM compression, and TCP BBR congestion control, and Android container runtime support for Waydroid compatibility. It also provides guidance for customizing the configuration for different hardware setups and troubleshooting common boot issues.

## Project Structure
The relevant configuration is primarily defined in a Linux kernel config fragment that is applied on top of the x86_64 default configuration during build. Global build settings select this fragment and define defaults for Prime Firewall and the UI shell. A driver manifest describes required and optional modules for storage, graphics, input, network, and containers. The firewall uses nftables rules and generated blocklists to enforce DNS and company blocking policies.

```mermaid
graph TB
A["Build Config<br/>config/prime-os.conf"] --> B["Kernel Fragment<br/>config/kernel/prime-x86_64.fragment"]
B --> C["Kernel Modules & Features"]
D["Driver Manifest<br/>system/etc/prime/drivers.conf"] --> E["Runtime Driver Checks"]
F["Firewall Policy<br/>firewall/etc/prime-firewall.conf"] --> G["nftables Ruleset<br/>firewall/etc/nftables/prime-firewall.nft"]
H["Blocklist Generator<br/>firewall/lists/build-lists.sh"] --> G
I["Verification Script<br/>tests/test-firewall.sh"] --> G
J["System Daemon<br/>system/daemons/primed.c"] --> F
```

**Diagram sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-59](file://firewall/etc/nftables/prime-firewall.nft#L1-L59)
- [build-lists.sh:136-144](file://firewall/lists/build-lists.sh#L136-L144)
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)

**Section sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [README.md:1-83](file://README.md#L1-L83)

## Core Components
- Security hardening options enable kernel security features, stack protector, strict read/write/execute protections, address randomization, hardened usercopy, and source fortification.
- Networking enables Netfilter and nftables with IPv4/IPv6 tables, connection tracking, logging, reject actions, NAT, hash sets, and owner match for per-process filtering.
- Graphics stack includes DRM core, KMS helper, framebuffer emulation, virtual GPU drivers, VESA fallback, and Intel i915 and AMDGPU drivers.
- Input devices include evdev, touchscreen, HID multitouch, and VirtIO input for touchscreens and tablets.
- Storage includes VirtIO block/net, NVMe, SATA AHCI, USB mass storage, MMC/eMMC, and multiple file systems including F2FS, FAT/VFAT/exFAT, SquashFS, OverlayFS, BTRFS, ISO9660, tmpfs/devtmpfs, quotas, and autofs.
- Performance optimizations include preemptible kernel, tickless idle, auto-group scheduling, schedutil CPU frequency governor, transparent huge pages, zRAM with ZSTD backend, and TCP BBR congestion control.
- Android container runtime support includes Binder IPC, binderfs, bridge networking, veth pairs, and PSI accounting.

**Section sources**
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)

## Architecture Overview
The x86_64 desktop configuration integrates three layers:
- Kernel layer: Hardened base with networking, graphics, input, storage, and Android container features.
- Runtime layer: Driver manifest validates required modules; system daemon manages firewall modes and reloads configurations.
- Firewall layer: nftables rules enforce zero third-party DNS, company blocklists, mode-aware gating, and logging.

```mermaid
sequenceDiagram
participant User as "User"
participant Primed as "primed (system/daemons/primed.c)"
participant FWConf as "prime-firewall.conf"
participant Builder as "build-lists.sh"
participant NFTables as "prime-firewall.nft"
participant Kernel as "Linux Kernel"
User->>Primed : Set firewall mode
Primed->>FWConf : Load policy
Primed->>Builder : Generate blocklists
Builder-->>NFTables : Emit defines and sets
Primed->>NFTables : Apply ruleset
NFTables->>Kernel : Install nftables chains
Kernel-->>User : Enforce DNS leak protection and company blocks
```

**Diagram sources**
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:136-144](file://firewall/lists/build-lists.sh#L136-L144)
- [prime-firewall.nft:1-59](file://firewall/etc/nftables/prime-firewall.nft#L1-L59)

## Detailed Component Analysis

### Security Hardening
Security options provide defense-in-depth:
- CONFIG_SECURITY enables the security framework.
- CONFIG_STACKPROTECTOR_STRONG enables strong stack smashing detection.
- CONFIG_STRICT_KERNEL_RWX and CONFIG_STRICT_MODULE_RWX restrict memory permissions.
- Additional hardening includes YAMA LSM, RANDOMIZE_BASE, HARDENED_USERCOPY, and FORTIFY_SOURCE.

These options reduce exploitability and protect against buffer overflows and code reuse attacks.

**Section sources**
- [prime-x86_64.fragment:5-16](file://config/kernel/prime-x86_64.fragment#L5-L16)

### Networking and Prime Firewall Integration
Networking enables Netfilter and nftables for IPv4 and IPv6, connection tracking, logging, reject, NAT, hash sets, and per-owner matching. Prime Firewall uses these capabilities to:
- Block third-party DNS endpoints and DoH/DoT ports except for the local Unbound resolver.
- Drop known corporate and tracker CIDRs.
- Apply mode-aware gating (strict, balanced, audit, panic).
- Log dropped packets and requests.

Generated blocklists are included into the nftables ruleset, which defines sets for DNS and corporate blocks and applies filter chains.

```mermaid
flowchart TD
Start(["Boot"]) --> LoadPolicy["Load prime-firewall.conf"]
LoadPolicy --> BuildLists["Generate blocklists via build-lists.sh"]
BuildLists --> IncludeNFT["Include generated nft-block.nft"]
IncludeNFT --> ApplyRules["Apply nftables chains and sets"]
ApplyRules --> EnforceDNS["Block UDP/TCP :53 and :853 except unbound"]
EnforceDNS --> BlockCorp["Drop corporate/tracker CIDRs"]
BlockCorp --> ModeGating{"Mode?"}
ModeGating --> |strict| Strict["Allow only operator-approved traffic"]
ModeGating --> |balanced| Balanced["Open apps allowed; closed apps ask operator"]
ModeGating --> |audit| Audit["Open apps allowed and logged"]
ModeGating --> |panic| Panic["Block all except loopback"]
Strict --> End(["Enforced"])
Balanced --> End
Audit --> End
Panic --> End
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:136-144](file://firewall/lists/build-lists.sh#L136-L144)
- [prime-firewall.nft:1-59](file://firewall/etc/nftables/prime-firewall.nft#L1-L59)

**Section sources**
- [prime-x86_64.fragment:21-38](file://config/kernel/prime-x86_64.fragment#L21-L38)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-59](file://firewall/etc/nftables/prime-firewall.nft#L1-L59)
- [build-lists.sh:136-144](file://firewall/lists/build-lists.sh#L136-L144)
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)

### Graphics Stack for DRM/KMS/Wayland
Graphics support includes:
- DRM core and KMS helper for display management.
- Framebuffer emulation and console support.
- Virtual GPU drivers for QEMU and VMs.
- Intel i915 and AMDGPU drivers for discrete or integrated GPUs.
- VESA framebuffer fallback for basic display output.

This stack enables Wayland compositors and the Harmattan UI to render efficiently across virtualized and bare-metal environments.

**Section sources**
- [prime-x86_64.fragment:39-49](file://config/kernel/prime-x86_64.fragment#L39-L49)
- [prime-x86_64.fragment:125-131](file://config/kernel/prime-x86_64.fragment#L125-L131)
- [drivers.conf:36-47](file://system/etc/prime/drivers.conf#L36-L47)

### Input Device Support for Touchscreen and Multitouch Gestures
Input support includes:
- evdev for event devices.
- Touchscreen and HID multitouch for capacitive panels.
- VirtIO input for virtualized environments.

These options allow swipe gestures, edge navigation, and multi-touch interactions required by the Harmattan UI.

**Section sources**
- [prime-x86_64.fragment:50-55](file://config/kernel/prime-x86_64.fragment#L50-L55)
- [drivers.conf:49-55](file://system/etc/prime/drivers.conf#L49-L55)

### Storage Drivers and File Systems
Storage and file system support includes:
- VirtIO block and net for QEMU and VMs.
- NVMe and SATA AHCI controllers.
- USB mass storage and MMC/eMMC for SD cards and phone storage.
- File systems: EXT4, F2FS, VFAT/FAT, exFAT, SquashFS, OverlayFS, BTRFS, ISO9660, tmpfs, devtmpfs, quotas, and autofs.
- Encryption via dm-crypt and device-mapper.

This combination supports fast flash storage, read-only system images, atomic updates, and encrypted volumes.

**Section sources**
- [prime-x86_64.fragment:56-68](file://config/kernel/prime-x86_64.fragment#L56-L68)
- [prime-x86_64.fragment:93-123](file://config/kernel/prime-x86_64.fragment#L93-L123)
- [drivers.conf:21-34](file://system/etc/prime/drivers.conf#L21-L34)

### Performance Optimizations
Performance features include:
- CONFIG_PREEMPT for low-latency responsiveness.
- CONFIG_NO_HZ_IDLE for tickless idle power saving.
- CONFIG_SCHED_AUTOGROUP for automatic process grouping.
- CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL for efficient CPU frequency scaling.
- CONFIG_TRANSPARENT_HUGEPAGE for large page optimization.
- CONFIG_ZRAM with ZSTD backend for compressed swap.
- CONFIG_TCP_CONG_BBR and CONFIG_DEFAULT_BBR for modern congestion control.

These options improve interactivity, memory efficiency, and network throughput.

**Section sources**
- [prime-x86_64.fragment:74-84](file://config/kernel/prime-x86_64.fragment#L74-L84)
- [drivers.conf:31-34](file://system/etc/prime/drivers.conf#L31-L34)

### Android Container Runtime Support for Waydroid
Android container support includes:
- CONFIG_ANDROID_BINDER_IPC and CONFIG_ANDROID_BINDERFS for Binder IPC and filesystem.
- CONFIG_BRIDGE and CONFIG_VETH for container networking.
- CONFIG_PSI for pressure stall information.

These features enable Waydroid to run Android applications within the Linux environment.

**Section sources**
- [prime-x86_64.fragment:86-91](file://config/kernel/prime-x86_64.fragment#L86-L91)
- [drivers.conf:31-34](file://system/etc/prime/drivers.conf#L31-L34)

## Dependency Analysis
The kernel fragment depends on global build configuration to select the correct architecture and fragment path. The driver manifest complements the fragment by declaring required and optional modules checked at runtime. The firewall policy drives rule generation and application through the system daemon.

```mermaid
graph LR
PC["prime-os.conf"] --> KF["prime-x86_64.fragment"]
KF --> KM["Kernel Modules"]
DM["drivers.conf"] --> RC["Runtime Checks"]
FP["prime-firewall.conf"] --> BL["build-lists.sh"]
BL --> NF["prime-firewall.nft"]
PD["primed.c"] --> FP
NF --> KM
```

**Diagram sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:136-144](file://firewall/lists/build-lists.sh#L136-L144)
- [prime-firewall.nft:1-59](file://firewall/etc/nftables/prime-firewall.nft#L1-L59)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)

**Section sources**
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)

## Performance Considerations
- Use PREEMPT for interactive workloads and lower latency.
- Enable zRAM with ZSTD to compress swap and reduce disk I/O under memory pressure.
- Keep TCP BBR enabled for improved throughput on high-latency networks.
- Transparent huge pages can improve performance for memory-intensive applications but may increase latency; tune based on workload.
- Ensure CPU frequency governor remains schedutil for dynamic scaling.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common boot and runtime issues and resolutions:
- Missing storage controller: Verify NVMe or SATA AHCI modules are present; check /sys/module for nvme and ahci. If absent, add corresponding CONFIG options and rebuild.
- No display output: Confirm DRM, KMS, and appropriate GPU drivers (i915 or amdgpu) are loaded; fall back to simpledrm or fbdev if necessary.
- Touch gestures not working: Ensure evdev, touchscreen, and hid_multitouch modules are present; verify input class devices exist.
- Firewall blocks all traffic: Check PRIME_FW_MODE and ensure unbound is running; validate generated nftables rules and blocklists; use test-firewall.sh to verify syntax and content.
- Android apps fail to start: Confirm binder_linux, binderfs, bridge, and veth modules are available; verify PSI accounting is enabled.

Validation steps:
- Run tests/test-firewall.sh to generate and validate blocklists and nftables syntax.
- Use system/etc/prime/drivers.conf entries to list and check required modules at runtime.
- Adjust firewall policy in firewall/etc/prime-firewall.conf and reload via primed.

**Section sources**
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)
- [drivers.conf:1-81](file://system/etc/prime/drivers.conf#L1-L81)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)

## Conclusion
The x86_64 desktop configuration fragment provides a hardened, feature-rich foundation for Prime Harmattan OS. Security options protect the kernel, networking enables robust firewalling with nftables, graphics and input stacks support Wayland and Harmattan gestures, storage and file systems cover both desktop and mobile scenarios, performance options optimize responsiveness and throughput, and Android container support enables Waydroid. Customization should align kernel options with target hardware, validate drivers at runtime, and tune firewall policies for desired privacy and usability levels.

[No sources needed since this section summarizes without analyzing specific files]