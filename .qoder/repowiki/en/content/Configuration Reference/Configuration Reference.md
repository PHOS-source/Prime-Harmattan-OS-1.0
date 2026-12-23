# Configuration Reference

<cite>
**Referenced Files in This Document**
- [config/prime-os.conf](file://config/prime-os.conf)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [config/kernel/prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [system/etc/prime/prime.conf](file://system/etc/prime/prime.conf)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [firewall/lists/allowlist.conf](file://firewall/lists/allowlist.conf)
- [firewall/etc/nftables/prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [system/etc/sysctl.d/99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [system/etc/sysusers.d/prime.conf](file://system/etc/sysusers.d/prime.conf)
- [system/etc/tmpfiles.d/prime.conf](file://system/etc/tmpfiles.d/prime.conf)
- [buildroot/board/prime-os/post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [system/lib/config.c](file://system/lib/config.c)
- [system/include/prime/config.h](file://system/include/prime/config.h)
- [system/daemons/primed.c](file://system/daemons/primed.c)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document is a comprehensive configuration reference for Prime Harmattan OS. It explains global build and runtime configuration, kernel configuration fragments for x86_64 and ARM64 targets, system service hardening, sysctl security parameters, and firewall policy configuration. It also covers configuration file formats, parameter descriptions, default values, impact of changes, validation procedures, rollback strategies, migration guidance, backup procedures, and troubleshooting steps.

## Project Structure
Prime Harmattan OS separates configuration into several layers:
- Global build and runtime defaults are defined in the top-level configuration file.
- Kernel configuration fragments enable networking hardening, graphics, input, storage, and minimal telemetry surfaces.
- System services and runtime behavior are configured under the system configuration directory.
- Firewall policies use a dedicated configuration file, nftables ruleset, and allowlist management.
- Build-time hooks install and wire these configurations into the target root filesystem.

```mermaid
graph TB
A["Global Config<br/>config/prime-os.conf"] --> B["Kernel Fragments<br/>x86_64 / ARM64"]
A --> C["System Runtime Config<br/>system/etc/prime/prime.conf"]
C --> D["Systemd Services<br/>prime-firewall.service"]
C --> E["Sysctl Hardening<br/>99-prime-hardening.conf"]
C --> F["Firewall Policy<br/>prime-firewall.conf + nftables"]
F --> G["Company Blocklists<br/>lists/companies/*"]
F --> H["User Allowlist<br/>allowlist.conf"]
I["Build Hook<br/>post-build.sh"] --> J["Installed Rootfs Paths"]
J --> D
J --> E
J --> F
```

**Diagram sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Core Components
- Global OS configuration defines identity, architecture, kernel channel, Buildroot version, firewall defaults, DNS resolver settings, and UI shell/style.
- Kernel fragments enable security hardening, networking stack features (nftables, conntrack), DRM/KMS graphics, input devices, storage drivers, Android container support, and minimal telemetry exposure.
- System runtime configuration controls device name, power mode, background app behavior, Android runtime selection, internet access for built-in apps, offline voice runtimes, AI model paths, encryption settings, and firewall prompts.
- Firewall configuration sets policy modes, third-party DNS blocking, per-company block toggles, operator approval requirements, logging prefixes, and encryption flags.
- Sysctl hardening applies network anti-spoofing, redirect blocking, SYN flood protection, memory tuning, and exploit mitigations.
- Systemd service hardens the firewall service with restricted privileges and capabilities.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Architecture Overview
The configuration pipeline connects build-time choices to runtime enforcement:
- The global configuration selects the kernel fragment and sets default firewall/DNS behavior.
- The build hook installs firewall binaries, lists, Unbound configuration, and enables systemd units.
- At boot, systemd starts the hardened firewall service after Unbound and before general networking.
- The firewall enforces zero third-party DNS leaks, blocks known company CIDRs, rate-limits logs, and gates outbound packets through the Operator unless explicitly allowed.
- Sysctl hardening applies kernel and network protections at boot.

```mermaid
sequenceDiagram
participant Builder as "Buildroot Post-Build"
participant Target as "Target Rootfs"
participant Boot as "Systemd Boot"
participant FW as "prime-firewall Service"
participant NF as "nftables Ruleset"
participant DNS as "Unbound Resolver"
Builder->>Target : Install firewall, lists, unbound config
Builder->>Target : Enable prime-firewall.service
Boot->>DNS : Start unbound.service
Boot->>FW : Start prime-firewall.service
FW->>NF : Load nftables ruleset
NF-->>FW : Active sets and chains
FW-->>Boot : Ready before network.target
```

**Diagram sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Detailed Component Analysis

### Global OS Configuration
- Identity and version fields define OS name, ID, version, codename, and target architecture.
- Kernel channel selects the latest stable kernel source; the kernel config fragment path is set per architecture.
- Buildroot version pins the rootfs toolchain release.
- Firewall defaults include strict mode, local Unbound recursive resolver, listen address, and port.
- UI shell and style select the Harmattan 1.2 interface.

Impact of changes:
- Changing TARGET_ARCH requires switching the kernel fragment and rebuilding.
- Modifying PRIME_FIREWALL_MODE affects runtime enforcement and Operator prompts.
- Adjusting PRIME_DNS_* values changes local resolver binding and port usage.

Validation:
- Verify that the selected kernel fragment exists and matches the target architecture.
- Confirm that PRIME_DNS_LISTEN and PRIME_DNS_PORT do not conflict with other services.

Rollback strategy:
- Keep a copy of the original global configuration before edits.
- Revert to the previous KERNEL_CHANNEL and KERNEL_CONFIG_FRAGMENT if kernel issues arise.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### Kernel Configuration Fragments

#### x86_64 Fragment
Key areas:
- Security hardening: YAMA, stack protector, strict RWX, randomized base, hardened usercopy, fortify source.
- Networking: netfilter, nftables inet/ipv4/ipv6, connection tracking, owner match, NAT, reject, hash.
- Graphics: DRM, KMS helper, fbdev emulation, virtio GPU, Bochs, simpledrm, framebuffer console.
- Input: evdev, touchscreen, multitouch HID, virtio input.
- Storage: virtio block/net, NVMe, AHCI, ext4, squashfs, tmpfs, devtmpfs.
- Performance: preempt, nohz idle, autogroup, schedutil governor, transparent huge pages, zRAM with zstd, TCP BBR.
- Android containers: binder IPC/filesystem, bridge, veth, PSI.
- Filesystems: f2fs, fat/vfat/exfat, overlay, btrfs, iso9660, quotas, autofs.
- Drivers: USB, MMC/SDHCI, DM-Crypt, i915/amdgpu, Wi-Fi (Intel/Realtek), Bluetooth, audio.

Minimal telemetry attack surface:
- Telemetry/debug interfaces such as profiling and kprobes are disabled by default.

Impact of changes:
- Enabling additional DRM or Wi-Fi drivers may increase attack surface; prefer vendor defconfigs on phones.
- Disabling nftables or conntrack breaks firewall operation.
- Removing zRAM or BBR reduces performance and responsiveness.

Validation:
- Ensure CONFIG_NF_TABLES, CONFIG_DRM, CONFIG_INPUT_TOUCHSCREEN, and hardening options remain enabled.
- Confirm that required storage and filesystem options exist for your deployment.

Rollback strategy:
- Keep the original fragment committed; revert changes and rebuild when driver or feature regressions occur.

**Section sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)

#### ARM64 Android Fragment
Key areas:
- Security: Landlock, YAMA, seccomp filters, stack protector, strict RWX, randomize base, hardened usercopy, dm-verity, crypto accelerators.
- Firewall and VPN: nftables inet/ipv4/ipv6, conntrack, owner match, WireGuard, TUN.
- Containers and namespaces: cgroups, memcg, pid/user/ipc/net namespaces, binder IPC/filesystem, bridge/veth, PSI.
- Performance: preempt, nohz idle, autogroup, schedutil, zRAM with zstd, TCP BBR.
- Display and touch: DRM, fbdev emulation, framebuffer console, evdev, multitouch, Goodix/Atmel/Synaptics touchscreens, MIPI DSI, backlight PWM.
- SoC GPUs: Panfrost, Panthor, MSM, MediaTek.
- Filesystems: f2fs with compression/security, fs-encryption, fat/vfat/exfat, overlay, squashfs-zstd, autoFS.
- Storage: UFS host controller/platform, PHY, MMC/SDHCI, USB XHCI/DWC3, Type-C, RNDIS/ECM, DM-Crypt.
- Camera: V4L2 media support.
- Network drivers: Broadcom, MediaTek, Qualcomm ath11k, BT HCI variants.
- Power/sensors: SOC audio, charger, RTC, IIO, GPIO, LEDs, pin control.

Impact of changes:
- Adding vendor-specific drivers improves hardware support but can expand the attack surface.
- Disabling WireGuard/TUN breaks VPN kill-switch behavior.
- Removing crypto accelerators may degrade performance on ARM64 devices.

Validation:
- Verify that DRM, touchscreen, and SoC GPU options match the target device.
- Confirm that container and namespace options are present for Waydroid/Halium environments.

Rollback strategy:
- Maintain the original fragment and revert to it if display or connectivity regressions appear.

**Section sources**
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### System Runtime Configuration
- Device name, shell command, power save mode, and background app quitting behavior.
- Android runtime selection (Waydroid).
- Internet access for Prime AOS and built-in apps routed through Prime Firewall and local Unbound DNS.
- Offline voice runtimes and models, including Piper and Sherpa versions and binary paths.
- Prime-E assistant features, avatar assets, and microphone/camera access toggles.
- Permissions, sandboxing, and encryption configuration paths.
- OS encryption settings: LUKS2, AES-256-XTS, Argon2id KDF, encrypted DNS flag.
- Firewall prompt and packet blocking toggles for Operator visibility.
- AI model manifest, default model, runner binary, and model-specific paths/access levels.

Impact of changes:
- Changing PRIME_ENCRYPTION or cipher/KDF requires re-provisioning volumes.
- Disabling PRIME_AOS_INTERNET isolates built-in apps from the network.
- Modifying PRIME_VOICE_RUNTIMES or model paths affects offline AI functionality.

Validation:
- Ensure referenced binaries and manifests exist at the configured paths.
- Confirm that encryption volume and cipher settings match provisioning.

Rollback strategy:
- Back up prime.conf before editing.
- Restore previous encryption and model settings if runtime fails.

**Section sources**
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### Firewall Policy Configuration
Policy modes:
- Strict: Every DNS request and network packet is allowed or blocked by the Prime Operator.
- Balanced: Open apps can send/receive; closed apps ask the Operator.
- Audit: Open apps are allowed and logged; closed apps and Messages/Mail ask the Operator.
- Panic: All DNS and network packets are blocked except loopback.

Third-party DNS enforcement:
- Blocks external :53, :853, and known DoH IPs.
- Enforces Unbound-only resolution.

Per-company block toggles:
- Google, Meta, Microsoft, Amazon, Apple, ByteDance can be individually blocked or allowed.

Operator approval:
- Prompts for every app packet and third-party DNS request.
- Blocks all app packets unless approved.

Encryption flags:
- Mirrors OS encryption settings and encrypts DNS traffic.

Logging:
- Prefixes for dropped DNS, corporate blocks, and requests.

Allowlist management:
- Exact domains or IPv4/IPv6 CIDRs can be added to exempt entries from blocking.

nftables enforcement:
- Flushes ruleset and includes generated blocklists.
- Uses interval sets for third-party DNS and company CIDRs.
- Rate-limits logs for DNS leaks, STUN probes, corporate blocks, and requests.
- Accepts essential DHCP/NTP/WireGuard traffic and local Unbound DNS.
- Drops all other outbound traffic unless approved via operator sets.

Impact of changes:
- Switching to panic mode isolates the device completely.
- Disabling BLOCK_THIRD_PARTY_DNS weakens privacy guarantees.
- Adding allowlist entries may expose traffic to third parties.

Validation:
- Confirm that PRIME_FW_MODE is one of the supported modes.
- Verify that generated blocklists exist and nftables loads without errors.
- Check that Unbound is running and listening on the configured address/port.

Rollback strategy:
- Revert PRIME_FW_MODE to strict or balanced if Operator prompts become disruptive.
- Remove allowlist entries if unexpected traffic is permitted.

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Systemd Hardening Settings
- The firewall service starts after Unbound and before network.target.
- It runs as a oneshot unit that reloads the nftables ruleset.
- Privileges are restricted: NoNewPrivileges, PrivateTmp, ProtectHome, ProtectKernelModules, ProtectControlGroups.
- Address families are limited to Unix, IPv4, IPv6, and Netlink.
- Capabilities are bounded to NET_ADMIN, NET_RAW, and SYS_MODULE.

Impact of changes:
- Removing capability restrictions may weaken isolation.
- Changing service ordering can break DNS leak prevention.

Validation:
- Ensure the service is enabled in multi-user.target.wants.
- Confirm that ExecStart points to the installed firewall binary.

Rollback strategy:
- Restore the original service file and reload systemd if customizations cause boot failures.

**Section sources**
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

### Sysctl Security Parameters
- Network congestion control uses fq and TCP BBR.
- Memory tuning sets swappiness, page-cluster, and vfs cache pressure.
- Kernel exploit mitigations restrict kernel pointers, dmesg, unprivileged BPF, ptrace scope, sysrq, VA space randomization, and protected filesystem links/symlinks/fifos/regular files.
- Network anti-spoofing disables redirects and source routing, enables rp_filter, SYN cookies, and RFC1337 handling for both IPv4 and IPv6.

Impact of changes:
- Disabling rp_filter or accept_source_route increases spoofing risk.
- Lowering kptr_restrict or enabling sysrq may expose sensitive information.

Validation:
- Apply sysctl parameters at boot and verify with system queries.
- Confirm that BBR is active and qdisc is fq.

Rollback strategy:
- Keep a backup of the sysctl file and restore defaults if network instability occurs.

**Section sources**
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Configuration File Formats and Parsing
- Key=value format with optional quoting for values containing spaces, tabs, or comments.
- Comments and blank lines are preserved when saving.
- Missing files result in empty configs rather than fatal errors.
- Boolean parsing accepts 1, true, yes, on and their negations.
- Integer parsing falls back to provided defaults on invalid input.

Impact of changes:
- Incorrect quoting can alter parsed values.
- Invalid booleans/integers silently fall back to defaults, which may mask misconfiguration.

Validation:
- Use the built-in getters to read keys safely.
- Validate modes and critical paths before applying changes.

Rollback strategy:
- Save a snapshot of the original file before runtime edits.
- Reapply saved snapshots if parsing or behavior regresses.

**Section sources**
- [system/lib/config.c:133-336](file://system/lib/config.c#L133-L336)
- [system/include/prime/config.h:1-32](file://system/include/prime/config.h#L1-L32)

### Build-Time Installation and Wiring
- The post-build hook installs firewall binaries, configuration files, Unbound configuration, and list directories.
- It compiles blocklists into generated files and downloads root hints when possible.
- It installs UI assets, Android runtime tools, and dualboot utilities.
- It copies permissions, sandbox, and sysctl hardening files into the target rootfs.
- It enables prime-firewall.service and prime-ui.service, plus primed and prime-dnsguard units if present.
- It places AI model files into the sdcard model directories when available.
- It locks resolv.conf against DHCP overwrite.

Impact of changes:
- Removing installation steps can break firewall or DNS behavior at boot.
- Omitting systemd symlinks prevents services from starting automatically.

Validation:
- Verify that installed paths match expected locations.
- Confirm that generated blocklists exist and resolv.conf is locked.

Rollback strategy:
- Re-run the post-build hook with the original repository state to restore defaults.

**Section sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Configuration Migration Between Versions
- Global configuration pins BUILDROOT_VERSION and OS_VERSION; update these together when upgrading toolchains or releases.
- Kernel CHANNEL and FRAGMENT should be updated together to ensure compatibility between kernel features and runtime expectations.
- Firewall configuration keys are stable; new keys can be added without breaking older deployments.
- System runtime keys are additive; unknown keys are ignored by the parser.

Migration checklist:
- Update OS_VERSION and BUILDROOT_VERSION consistently.
- Review kernel fragment changes for deprecated or renamed options.
- Validate firewall modes and DNS settings after upgrade.
- Rebuild generated blocklists and confirm Unbound root hints are present.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Backup Procedures
- Back up global configuration: config/prime-os.conf.
- Back up kernel fragments: config/kernel/prime-x86_64.fragment and config/kernel/prime-arm64-android.fragment.
- Back up system runtime configuration: system/etc/prime/prime.conf.
- Back up firewall policy: firewall/etc/prime-firewall.conf and firewall/lists/allowlist.conf.
- Back up nftables ruleset: firewall/etc/nftables/prime-firewall.nft.
- Back up sysctl hardening: system/etc/sysctl.d/99-prime-hardening.conf.
- Back up systemd service definition: buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service.
- Back up generated blocklists: etc/prime-firewall/generated (installed at runtime).

Restore procedure:
- Replace backed-up files with originals.
- Rebuild generated blocklists using the build-lists script.
- Reload systemd units and restart the firewall service.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

### Validation Procedures
- Verify OS identity and version strings.
- Confirm kernel fragment contains required hardening, nftables, DRM/KMS, and input options.
- Ensure resolv.conf points to local Unbound and does not reference external DNS servers.
- Validate Unbound configuration uses root hints and minimization without forward zones.
- Check that firewall service is enabled and starts successfully.
- Confirm sysctl parameters apply and BBR/qdisc are active.

Automated checks:
- The verification script asserts OS identity, hostname, package presence, kernel fragment options, resolv.conf locking, and Unbound configuration.

**Section sources**
- [tests/verify-prime-os.ps1:136-154](file://tests/verify-prime-os.ps1#L136-L154)

### Rollback Strategies
- Revert global configuration to previous OS_VERSION and BUILDROOT_VERSION.
- Restore original kernel fragments and rebuild.
- Restore prime.conf and firewall configuration backups.
- Re-enable original systemd units and reload nftables rulesets.
- Reapply sysctl defaults if network or stability issues occur.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Troubleshooting Configuration Issues
Common symptoms and fixes:
- No network access:
  - Ensure PRIME_FW_MODE is not panic unless intentional.
  - Verify Unbound is running and listening on the configured address/port.
  - Check that nftables rules allow DHCP/NTP/WireGuard and local Unbound DNS.
- Excessive Operator prompts:
  - Switch PRIME_FW_MODE to balanced or audit temporarily.
  - Add necessary domains/CIDRs to allowlist.conf.
- DNS leaks detected:
  - Confirm BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY are enabled.
  - Validate that only unbound owns UDP/TCP port 53 and 853.
- Boot service failures:
  - Ensure prime-firewall.service is enabled and ExecStart points to the correct binary.
  - Check systemd ordering relative to unbound.service and network.target.
- Sysctl not applied:
  - Confirm 99-prime-hardening.conf is installed and loaded at boot.
  - Verify BBR and fq are active.

Runtime configuration reloading:
- The daemon reloads platform and firewall configurations and validates firewall modes.
- Supported modes are strict, balanced, audit, and panic.

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [system/daemons/primed.c:189-243](file://system/daemons/primed.c#L189-L243)

## Dependency Analysis
Configuration dependencies across components:
- Global configuration selects kernel fragment and firewall defaults.
- Build hook installs and wires firewall, Unbound, and systemd units.
- Systemd service depends on Unbound and applies nftables rules.
- Sysctl hardening applies at boot independently of firewall.
- Runtime configuration references binaries, manifests, and encryption settings used by daemons.

```mermaid
graph LR
G["Global Config"] --> K["Kernel Fragment"]
G --> FConf["Firewall Config"]
G --> SConf["System Runtime Config"]
B["Post-Build Hook"] --> Svc["prime-firewall.service"]
Svc --> Nft["nftables Ruleset"]
SConf --> Sysctl["Sysctl Hardening"]
FConf --> Lists["Company Blocklists"]
FConf --> Allow["Allowlist"]
```

**Diagram sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

## Performance Considerations
- Kernel preemption, nohz idle, autogroup, schedutil governor, transparent huge pages, and zRAM improve responsiveness on constrained devices.
- TCP BBR and fq queueing optimize throughput and latency.
- Squashfs-zstd and f2fs compression reduce storage overhead.
- Sysctl swappiness and vfs cache pressure tune memory behavior for low-memory workloads.
- Avoid enabling unnecessary telemetry or debug interfaces to minimize overhead and attack surface.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Validate configuration syntax using key/value getters and boolean/int parsers.
- Check service status and logs for firewall and Unbound.
- Inspect nftables sets and chains for expected elements and rate-limited logs.
- Verify sysctl parameters are applied and network stacks reflect intended settings.
- Use automated verification scripts to assert OS identity, kernel options, resolv.conf locking, and Unbound configuration.

**Section sources**
- [system/lib/config.c:133-336](file://system/lib/config.c#L133-L336)
- [system/include/prime/config.h:1-32](file://system/include/prime/config.h#L1-L32)
- [tests/verify-prime-os.ps1:136-154](file://tests/verify-prime-os.ps1#L136-L154)

## Conclusion
Prime Harmattan OS centralizes configuration across build-time, kernel, runtime, firewall, and system hardening layers. The global configuration anchors identity and defaults, while kernel fragments provide targeted hardening and feature sets for x86_64 and ARM64 targets. System runtime and firewall policies enforce privacy, security, and Operator-driven governance. Sysctl and systemd hardening complete the defense-in-depth posture. Careful validation, backups, and rollback strategies ensure safe evolution across versions.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Configuration Templates
- Global template:
  - Set OS_NAME, OS_ID, OS_VERSION, OS_CODENAME, TARGET_ARCH.
  - Choose KERNEL_CHANNEL and KERNEL_CONFIG_FRAGMENT.
  - Pin BUILDROOT_VERSION.
  - Configure PRIME_FIREWALL_MODE, PRIME_DNS_RESOLVER, PRIME_DNS_LISTEN, PRIME_DNS_PORT.
  - Select PRIME_UI_SHELL and PRIME_UI_STYLE.

- Firewall template:
  - Choose PRIME_FW_MODE.
  - Enable BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY.
  - Toggle per-company blocks.
  - Enable PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, ALLOW_ONLY_OPERATOR_APPROVED.
  - Mirror encryption settings and enable ENCRYPT_DNS.
  - Set log prefixes for DNS leaks, corporate blocks, and requests.

- Allowlist template:
  - Add DOMAIN entries for exact domain exemptions.
  - Add CIDR4 or CIDR6 entries for IP range exemptions.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

### Validation Checklist
- OS identity and version strings present.
- Kernel fragment includes hardening, nftables, DRM/KMS, and input options.
- resolv.conf locked to local Unbound.
- Unbound uses root hints and minimization without forward zones.
- Firewall service enabled and starts successfully.
- Sysctl parameters applied and BBR/qdisc active.

**Section sources**
- [tests/verify-prime-os.ps1:136-154](file://tests/verify-prime-os.ps1#L136-L154)