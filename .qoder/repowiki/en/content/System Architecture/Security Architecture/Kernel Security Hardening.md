# Kernel Security Hardening

<cite>
**Referenced Files in This Document**
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [prime-os.conf](file://config/prime-os.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [build-os.sh](file://scripts/build-os.sh)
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
This document explains the Linux kernel security hardening implementation in Prime Harmattan OS. It covers:
- Sysctl parameters for memory protection, process isolation, network stack security, and filesystem restrictions
- Kernel configuration fragments for x86_64 and ARM64 that enable security features such as YAMA, Landlock, seccomp, namespaces, capability restrictions, and verified boot components
- Security implications of each hardening parameter
- Guidance for customizing the kernel security posture
- Kernel module loading restrictions, user namespace isolation, and privilege escalation prevention mechanisms
- Performance trade-offs and compatibility considerations across hardware platforms

## Project Structure
The hardening is implemented through three layers:
- Kernel build-time options via architecture-specific fragments
- Runtime sysctl tuning applied at boot
- System services and policies that enforce sandboxing, permissions, and firewall rules

```mermaid
graph TB
subgraph "Build Time"
A["Kernel Fragment<br/>x86_64"]
B["Kernel Fragment<br/>ARM64"]
C["Global Config<br/>prime-os.conf"]
end
subgraph "Runtime"
D["Sysctl Hardening<br/>99-prime-hardening.conf"]
E["Systemd Services<br/>primed.service"]
F["DNS Guard Service<br/>prime-dnsguard.service"]
end
subgraph "Policy & Enforcement"
G["Sandbox Policy<br/>sandbox.conf"]
H["App Permissions<br/>permissions.conf"]
I["Firewall Defaults<br/>prime-firewall.conf"]
J["Driver Manifest<br/>drivers.conf"]
end
C --> A
C --> B
A --> D
B --> D
D --> E
D --> F
E --> G
E --> H
E --> I
E --> J
```

**Diagram sources**
- [prime-os.conf](file://config/prime-os.conf)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)

**Section sources**
- [prime-os.conf](file://config/prime-os.conf)
- [build-os.sh](file://scripts/build-os.sh)

## Core Components
- Kernel hardening options (x86_64 and ARM64): security primitives, exploit mitigations, networking stack hardening, container support, and verified boot elements
- Runtime sysctl hardening: memory behavior, kernel pointer exposure, ptrace scope, magic SysRq, ASLR, filesystem protections, anti-spoofing, SYN flood protection
- Sandboxing and policy: app sandbox backend selection, seccomp default profile, read-only root, private tmp, no new privileges, resource limits, environment stripping
- App-level permissions: per-app storage, camera, microphone, and location access controls
- Firewall defaults: strict mode, third-party DNS blocking, operator approval, logging prefixes
- Driver manifest: required and optional drivers for storage, graphics, input, camera, networking, and security features

**Section sources**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)

## Architecture Overview
The hardening spans compile time and runtime:
- Build-time: kernel fragments add security features and disable unnecessary telemetry/debug interfaces
- Boot-time: sysctl values are applied to tighten kernel and network behavior
- Runtime: systemd services run with minimal privileges; policies restrict app capabilities and network access

```mermaid
sequenceDiagram
participant Boot as "Bootloader"
participant K as "Linux Kernel"
participant Sysctl as "sysctl.d"
participant SD as "systemd"
participant Primed as "primed"
participant DNSG as "prime-dnsguard"
participant FW as "Prime Firewall"
Boot->>K : Load kernel (fragments applied)
K-->>Sysctl : Apply hardening sysctls
Sysctl-->>K : Memory, ptrace, ASLR, fs protections
SD->>Primed : Start primed (restricted service)
SD->>DNSG : Start DNS guard (restricted service)
Primed->>FW : Enforce firewall mode and policies
Primed->>K : Use namespaces, cgroups, seccomp, landlock
DNSG->>K : Ensure resolv.conf points to local resolver
```

**Diagram sources**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)

## Detailed Component Analysis

### Sysctl Parameters (Memory, Process Isolation, Network, Filesystem)
Key parameters and their security implications:
- net.core.default_qdisc = fq: Fair queuing improves latency and reduces head-of-line blocking under load
- net.ipv4.tcp_congestion_control = bbr: Modern congestion control can improve throughput and reduce latency
- vm.swappiness = 100: Aggressive swapping favors keeping working sets in RAM; may increase swap usage but can reduce page cache churn
- vm.page-cluster = 0: Disables background page clustering; reduces latency spikes at cost of slightly higher CPU on demand paging
- vm.vfs_cache_pressure = 80: Balances reclaim pressure between inode/dentry caches vs page cache
- kernel.kptr_restrict = 2: Hides kernel pointers from unprivileged userspace, reducing info leaks
- kernel.dmesg_restrict = 1: Restricts dmesg access to privileged users
- kernel.unprivileged_bpf_disabled = 1: Disallows unprivileged BPF usage, preventing potential abuse
- kernel.yama.ptrace_scope = 2: Limits ptrace to parent-child relationships, reducing debugging-based attacks
- kernel.sysrq = 0: Disables magic SysRq keys to prevent accidental or malicious system control
- kernel.randomize_va_space = 2: Enables full ASLR for processes and libraries
- fs.protected_hardlinks = 1: Prevents creating hard links to files owned by other users
- fs.protected_symlinks = 1: Prevents following symlinks in sticky world-writable directories unless owner matches
- fs.protected_fifos = 2: Restricts opening FIFOs in sticky world-writable directories
- fs.protected_regular = 2: Restricts opening regular files in sticky world-writable directories
- net.ipv4.conf.*.rp_filter = 1: Reverse path filtering prevents IP spoofing
- net.ipv4.conf.*.accept_redirects = 0 / send_redirects = 0: Blocks ICMP redirects to prevent routing manipulation
- net.ipv4.conf.all.accept_source_route = 0: Disables source-routed packets
- net.ipv4.tcp_syncookies = 1: Protects against SYN flood DoS
- net.ipv4.tcp_rfc1337 = 1: Mitigates TIME_WAIT socket races
- net.ipv6.*.accept_redirects = 0 / accept_source_route = 0: Same protections for IPv6

Customization guidance:
- For low-latency interactive workloads, keep fq + BBR and consider lowering swappiness if swap thrashing occurs
- In environments where ptrace is needed for development, raise yama.ptrace_scope cautiously and re-evaluate kptr_restrict
- If you rely on ICMP redirects for dynamic routing, selectively enable accept_redirects only on trusted interfaces

**Section sources**
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)

### Kernel Configuration Fragments (x86_64 and ARM64)
Security-relevant options enabled:
- Identity and hardening:
  - CONFIG_SECURITY=y, CONFIG_STACKPROTECTOR=y, CONFIG_STACKPROTECTOR_STRONG=y, CONFIG_STRICT_KERNEL_RWX=y, CONFIG_STRICT_MODULE_RWX=y, CONFIG_RANDOMIZE_BASE=y, CONFIG_HARDENED_USERCOPY=y, CONFIG_FORTIFY_SOURCE=y
- Exploit mitigations and LSMs:
  - x86_64: CONFIG_SECURITY_YAMA=y
  - ARM64: CONFIG_SECURITY_LANDLOCK=y, CONFIG_SECURITY_YAMA=y, CONFIG_SECCOMP=y, CONFIG_SECCOMP_FILTER=y
- Verified boot and integrity:
  - ARM64: CONFIG_DM_VERITY=y
- Namespaces and containers:
  - ARM64: CONFIG_NAMESPACES=y, CONFIG_NET_NS=y, CONFIG_PID_NS=y, CONFIG_USER_NS=y, CONFIG_IPC_NS=y
- Networking stack hardening:
  - Both: NETFILTER, NF_TABLES, NF_CONNTRACK, owner match, NAT, reject, hash, log, limit (ARM64), fib inet (ARM64), WireGuard/TUN (ARM64)
- Android/container runtime:
  - Both: CONFIG_ANDROID_BINDER_IPC=y, CONFIG_ANDROID_BINDERFS=y, CONFIG_BRIDGE=y, CONFIG_VETH=y, CONFIG_PSI=y

Security implications:
- Strict RWX and hardened usercopy reduce code execution and buffer overflow risks
- YAMA and Landlock constrain process tracing and file system access
- Seccomp filters provide syscall-level restrictions for sandboxes
- Namespaces isolate PID, network, IPC, and user contexts
- DM-Verity supports verified read-only partitions on ARM64

Compatibility notes:
- ARM64 fragment includes SoC GPU drivers, UFS storage, and mobile peripherals
- x86_64 fragment includes desktop GPUs, NVMe/SATA, and common PC devices

Customization guidance:
- Enable LANDLOCK on x86_64 if your workload benefits from mandatory file access controls
- Keep USER_NS enabled for containerized apps; disable only if a specific deployment requires it
- Retain SECCOMP and YAMA for strong isolation; adjust filter profiles per application needs

**Section sources**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)

### Kernel Module Loading Restrictions and Driver Manifest
- The driver manifest enumerates required and optional modules and filesystems, enabling automated checks at boot
- Required entries ensure critical drivers (e.g., ext4, f2fs, virtio_blk, dm_crypt, drm, cfg80211) are present
- Optional entries allow device-specific drivers (e.g., iwlwifi, rtw88, brcmfmac, ath11k, mt7921e) without breaking baseline checks
- dm_verity is listed as optional; when enabled, it enforces verified read-only partitions

Guidance:
- Treat missing required drivers as a build-time failure to avoid insecure or non-functional systems
- Prefer built-in drivers for critical paths (storage, crypto, DRM) to minimize attack surface from dynamic loading

**Section sources**
- [drivers.conf](file://system/etc/prime/drivers.conf)

### User Namespace Isolation and Privilege Escalation Prevention
- Namespaces: PID, network, IPC, and user namespaces are enabled on ARM64; these isolate process IDs, network stacks, IPC objects, and UID/GID mappings
- YAMA ptrace scope restricts debugging across unrelated processes
- Unprivileged BPF disabled prevents untrusted programs from loading eBPF programs
- Systemd service hardening:
  - NoNewPrivileges=yes
  - ProtectSystem=strict/full
  - ProtectHome=yes
  - PrivateTmp=yes
  - ProtectKernelTunables=yes
  - ProtectControlGroups=yes
  - RestrictAddressFamilies limited to AF_UNIX, AF_NETLINK, AF_INET, AF_INET6
  - RestrictNamespaces=yes
  - LockPersonality=yes
  - MemoryDenyWriteExecute=yes
  - SystemCallFilter=@system-service with SystemCallErrorNumber=EPERM

Implications:
- These settings significantly reduce the impact of a compromised daemon by limiting syscalls, address families, and privilege elevation
- RestrictNamespaces prevents services from creating additional namespaces, containing blast radius

Customization guidance:
- Only relax RestrictAddressFamilies or SystemCallFilter if a specific service requires it, and document the justification
- Keep NoNewPrivileges and MemoryDenyWriteExecute enabled wherever possible

**Section sources**
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)

### Sandboxing and Application Policies
- Sandbox backend auto-selection among Landlock, bubblewrap, or unshare
- Default seccomp profile set to strict
- Read-only root filesystem enforced
- Private temporary directory per app
- No new privileges allowed
- Resource limits: memory high watermark, CPU weight, max PIDs
- Environment variable stripping to prevent library injection

Per-app permissions:
- Storage access modes: rw, ro, scoped, none
- Camera/mic/location: allow, deny, ask

Firewall defaults:
- Strict mode by default
- Block third-party DNS and enforce local resolver
- Per-company block toggles
- Operator approval for app requests
- Logging prefixes for dropped packets and corporate blocks

**Section sources**
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)

### Build-Time Integration
- Global config selects kernel channel and fragment
- Build script fetches latest stable kernel, applies Buildroot configuration, injects kernel version, and builds kernel/rootfs/ISO

Customization guidance:
- Change KERNEL_CONFIG_FRAGMENT to switch between x86_64 and ARM64 fragments
- Adjust PRIME_FIREWALL_MODE and DNS settings according to deployment requirements

**Section sources**
- [prime-os.conf](file://config/prime-os.conf)
- [build-os.sh](file://scripts/build-os.sh)

## Dependency Analysis
Hardening dependencies flow from build-time kernel options to runtime enforcement:

```mermaid
graph LR
X86["x86_64 Fragment"] --> SYS["Sysctl Hardening"]
ARM["ARM64 Fragment"] --> SYS
SYS --> PRIMED["primed.service"]
SYS --> DNSG["prime-dnsguard.service"]
PRIMED --> POL["Sandbox & Permissions"]
PRIMED --> FW["Firewall Defaults"]
PRIMED --> DRV["Driver Manifest Checks"]
```

**Diagram sources**
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [drivers.conf](file://system/etc/prime/drivers.conf)

**Section sources**
- [prime-os.conf](file://config/prime-os.conf)
- [build-os.sh](file://scripts/build-os.sh)

## Performance Considerations
- TCP BBR and fair queuing can improve throughput and latency under mixed workloads
- High swappiness increases swap usage; monitor swap activity and tune down if swap thrash appears
- Disabling page clustering reduces latency spikes but may slightly increase CPU during paging
- zRAM and ZSTD compression trade CPU for reduced physical memory pressure
- Preemptible kernel and schedutil governor favor responsiveness on interactive workloads
- Built-in drivers reduce boot time and attack surface compared to dynamic loading

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing required drivers: use the driver manifest check to identify gaps; rebuild kernel with required options
- DNS leakage: ensure DNS guard service is running and resolv.conf points to the local resolver
- Excessive swap usage: lower vm.swappiness or increase physical memory; monitor vmstat and free
- Network connectivity problems after hardening: verify rp_filter and redirect settings on specific interfaces; temporarily relax only for diagnostics
- App sandbox failures: review SANDBOX_BACKEND and SANDBOX_SECCOMP_DEFAULT; adjust SANDBOX_MEMORY_HIGH_MB or SANDBOX_PIDS_MAX as needed
- Service restricted syscalls: inspect systemd logs for denied calls; refine SystemCallFilter only when necessary

**Section sources**
- [drivers.conf](file://system/etc/prime/drivers.conf)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)

## Conclusion
Prime Harmattan OS applies a layered approach to kernel security hardening:
- Compile-time options enable robust mitigations, namespaces, and verified boot components
- Runtime sysctls tighten memory, process, filesystem, and network behaviors
- Systemd services and policies enforce least privilege, sandboxing, and strict network controls
Customize carefully based on workload needs, always validating with driver checks and service logs to maintain both security and performance.