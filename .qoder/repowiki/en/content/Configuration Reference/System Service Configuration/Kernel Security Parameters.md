# Kernel Security Parameters

<cite>
**Referenced Files in This Document**
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-runtime-setup.sh](file://android-runtime/prime-runtime-setup.sh)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [sysinfo.h](file://system/include/prime/sysinfo.h)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document explains the kernel-level security hardening parameters used by Prime Harmattan OS, focusing on sysctl configurations and kernel build options that protect the network stack, memory, filesystems, and process isolation. It describes each parameter’s purpose, default behavior, and performance impact, and provides migration guidance, compatibility notes, and testing procedures to validate boot-time security initialization.

The repository applies runtime sysctl settings through a hardened configuration file and reinforces them with systemd service sandboxing and kernel build flags for exploit mitigations. The goal is to reduce attack surface while maintaining acceptable performance for mobile and desktop targets.

## Project Structure
Security-related files are organized across runtime configuration, kernel fragments, systemd services, and tests:

- Runtime sysctl hardening: `system/etc/sysctl.d/99-prime-hardening.conf`
- Kernel hardening fragments: `config/kernel/prime-arm64-android.fragment`, `config/kernel/prime-x86_64.fragment`
- Systemd hardening for daemons: `system/etc/systemd/system/primed.service`, `system/etc/systemd/system/prime-dnsguard.service`
- Build-time installation of sysctl config: `buildroot/board/prime-os/post-build.sh`
- Runtime application of sysctl during Android runtime setup: `android-runtime/prime-runtime-setup.sh`
- System info helpers used by monitoring tools: `system/include/prime/sysinfo.h`, `system/lib/sysinfo.c`
- Validation script referencing hardened services: `tests/verify-prime-os.ps1`

```mermaid
graph TB
A["Kernel Fragments<br/>ARM64 / x86_64"] --> B["Kernel Build"]
C["Sysctl Hardening Config"] --> D["Boot-Time sysctl Apply"]
E["Systemd Services"] --> F["Daemon Sandboxing"]
G["Build Scripts"] --> C
H["Runtime Setup Script"] --> D
I["Monitoring Helpers"] --> J["System Info Read"]
```

**Diagram sources**
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [post-build.sh:45-50](file://buildroot/board/prime-os/post-build.sh#L45-L50)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [post-build.sh:45-50](file://buildroot/board/prime-os/post-build.sh#L45-L50)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Core Components
Prime Harmattan OS uses three layers to enforce kernel security:

- Sysctl runtime hardening: Network congestion control, memory tuning, kernel exploit mitigations, filesystem protections, and anti-spoofing rules.
- Kernel build-time hardening: Security frameworks, stack protector, strict RWX, ASLR, hardened usercopy, and crypto features.
- Systemd service hardening: Daemon sandboxing, restricted namespaces, system call filters, and write-execute memory denial.

Key runtime parameters include:
- Network stack protection: TCP BBR congestion control, reverse path filtering, redirect/source route blocking, SYN cookies, RFC 1337 handling.
- Memory and zRAM efficiency: Swappiness, page cluster, VFS cache pressure.
- Kernel exploit mitigations: Pointer restriction, dmesg restriction, unprivileged BPF disabled, ptrace scope, sysrq disabled, ASLR enabled.
- Filesystem restrictions: Protected hardlinks, symlinks, FIFOs, regular files.

These settings are applied at boot via sysctl and reinforced by daemon sandboxes.

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [prime-x86_64.fragment:4-16](file://config/kernel/prime-x86_64.fragment#L4-L16)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)

## Architecture Overview
The security architecture integrates kernel build flags, runtime sysctl policies, and systemd service confinement.

```mermaid
graph TB
subgraph "Kernel Build"
K1["CONFIG_SECURITY=y"]
K2["CONFIG_STACKPROTECTOR_STRONG=y"]
K3["CONFIG_STRICT_KERNEL_RWX=y"]
K4["CONFIG_RANDOMIZE_BASE=y"]
K5["CONFIG_HARDENED_USERCOPY=y"]
K6["CONFIG_FORTIFY_SOURCE=y (x86_64)"]
end
subgraph "Runtime Sysctl"
S1["net.ipv4.tcp_congestion_control=bbr"]
S2["vm.swappiness=100"]
S3["kernel.kptr_restrict=2"]
S4["kernel.yama.ptrace_scope=2"]
S5["fs.protected_hardlinks/symlinks/fifos/regular"]
S6["net.ipv4.conf.*.rp_filter=1"]
S7["net.ipv4.tcp_syncookies=1"]
end
subgraph "Systemd Sandboxing"
D1["NoNewPrivileges=yes"]
D2["ProtectKernelTunables=yes"]
D3["RestrictNamespaces=yes"]
D4["MemoryDenyWriteExecute=yes"]
D5["SystemCallFilter=@system-service"]
end
K1 --> S3
K2 --> S4
K3 --> S3
K4 --> S3
K5 --> S3
K6 --> S3
S1 --> D5
S2 --> D5
S5 --> D5
S6 --> D5
S7 --> D5
```

**Diagram sources**
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [prime-x86_64.fragment:4-16](file://config/kernel/prime-x86_64.fragment#L4-L16)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)

## Detailed Component Analysis

### Sysctl Hardening Configuration
The primary runtime policy is defined in the sysctl hardening file. It sets:

- Network congestion control and queues:
  - Default queue discipline set to fair queuing.
  - TCP congestion control set to BBR for improved throughput and latency under loss.
- Memory and zRAM efficiency:
  - Aggressive swappiness tuned for zRAM usage.
  - Page cluster disabled to reduce latency.
  - VFS cache pressure adjusted to balance inode/dentry caching.
- Kernel and userspace exploit mitigations:
  - Restrict kernel pointer exposure.
  - Restrict dmesg access.
  - Disable unprivileged BPF.
  - Set ptrace scope to restrict debugging across processes.
  - Disable magic SysRq keys.
  - Enable full ASLR.
- Filesystem protections:
  - Protect hardlinks, symlinks, FIFOs, and regular files from unsafe creation or access patterns.
- Network anti-spoofing and flood protection:
  - Enable reverse path filtering globally and by default.
  - Block IPv4 and IPv6 redirects and source routing.
  - Enable SYN cookies and RFC 1337 handling.

```mermaid
flowchart TD
Start(["Apply sysctl"]) --> NetQ["Set default qdisc and TCP congestion control"]
NetQ --> Mem["Tune vm.swappiness, page-cluster, vfs_cache_pressure"]
Mem --> Mitig["Enable kptr_restrict, dmesg_restrict, unprivileged_bpf_disabled, yama.ptrace_scope, randomize_va_space, disable sysrq"]
Mitig --> FS["Enable fs.protected_* for hardlinks, symlinks, fifos, regular"]
FS --> AntiSpoof["Enable rp_filter, block redirects/source_route, enable tcp_syncookies, tcp_rfc1337"]
AntiSpoof --> End(["Hardening Active"])
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Kernel Build-Time Hardening
Kernel fragments enable core security features:

- ARM64 Android fragment:
  - Security framework, Landlock, YAMA, seccomp, stack protector strong, strict kernel/module RWX, base randomization, hardened usercopy, dm-verity, and hardware crypto acceleration.
  - Networking stack includes nftables, connection tracking, WireGuard, and tun support.
  - Containers and namespaces enabled for isolation.
  - Performance features include preemption, low-latency scheduler, zRAM with ZSTD, and BBR congestion control.
- x86_64 fragment:
  - Security framework, YAMA, stack protector strong, strict kernel/module RWX, base randomization, hardened usercopy, and Fortify Source.
  - Networking stack includes nftables and connection tracking.
  - Performance features include preemption, transparent huge pages, zRAM with ZSTD, and BBR congestion control.

```mermaid
classDiagram
class KernelConfig_ARM64 {
+CONFIG_SECURITY
+CONFIG_SECURITY_LANDLOCK
+CONFIG_SECURITY_YAMA
+CONFIG_SECCOMP
+CONFIG_STACKPROTECTOR_STRONG
+CONFIG_STRICT_KERNEL_RWX
+CONFIG_RANDOMIZE_BASE
+CONFIG_HARDENED_USERCOPY
+CONFIG_DM_VERITY
+CONFIG_NETFILTER
+CONFIG_NF_TABLES
+CONFIG_ZRAM
+CONFIG_TCP_CONG_BBR
}
class KernelConfig_x86_64 {
+CONFIG_SECURITY
+CONFIG_SECURITY_YAMA
+CONFIG_STACKPROTECTOR_STRONG
+CONFIG_STRICT_KERNEL_RWX
+CONFIG_RANDOMIZE_BASE
+CONFIG_HARDENED_USERCOPY
+CONFIG_FORTIFY_SOURCE
+CONFIG_NETFILTER
+CONFIG_NF_TABLES
+CONFIG_ZRAM
+CONFIG_TCP_CONG_BBR
}
KernelConfig_ARM64 <.. KernelConfig_x86_64 : "Shared Hardening Goals"
```

**Diagram sources**
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [prime-arm64-android.fragment:27-84](file://config/kernel/prime-arm64-android.fragment#L27-L84)
- [prime-x86_64.fragment:4-16](file://config/kernel/prime-x86_64.fragment#L4-L16)
- [prime-x86_64.fragment:21-84](file://config/kernel/prime-x86_64.fragment#L21-L84)

**Section sources**
- [prime-arm64-android.fragment:7-26](file://config/kernel/prime-arm64-android.fragment#L7-L26)
- [prime-arm64-android.fragment:27-84](file://config/kernel/prime-arm64-android.fragment#L27-L84)
- [prime-x86_64.fragment:4-16](file://config/kernel/prime-x86_64.fragment#L4-L16)
- [prime-x86_64.fragment:21-84](file://config/kernel/prime-x86_64.fragment#L21-L84)

### Systemd Service Hardening
Daemons run with strict sandboxing to limit privilege escalation and system call exposure:

- primed.service:
  - No new privileges, strict system protection, home directory protection, private tmp, kernel tunables protection, cgroups protection, restricted address families, namespace restriction, personality lock, write-execute memory denial, and system call filter limited to system service set.
- prime-dnsguard.service:
  - Similar sandboxing with read-only paths restricted to `/etc`, DNS guard restart policy, and system call filtering.

```mermaid
sequenceDiagram
participant Boot as "Systemd Boot"
participant Primed as "primed.service"
participant DNSGuard as "prime-dnsguard.service"
participant Kernel as "Kernel Tunables"
Boot->>Primed : Start with sandbox profile
Primed->>Kernel : Respect ProtectKernelTunables
Boot->>DNSGuard : Start after network.target and primed
DNSGuard->>Kernel : Respect ProtectKernelTunables
Note over Primed,DNSGuard : Restricted syscalls, namespaces, and memory permissions
```

**Diagram sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### Migration Guide for Updating Kernel Parameters
To update kernel hardening safely:

- Edit the sysctl hardening file to add or adjust parameters.
- Ensure the file is installed into the rootfs during build.
- Validate runtime application during Android runtime setup or early boot.
- Confirm systemd services do not attempt to modify protected tunables due to sandboxing.

```mermaid
flowchart TD
A["Edit 99-prime-hardening.conf"] --> B["Rebuild rootfs with post-build.sh"]
B --> C["Install sysctl config into /etc/sysctl.d"]
C --> D["Run prime-runtime-setup.sh to apply sysctl"]
D --> E["Verify services start with sandbox profiles"]
E --> F["Test network and memory behavior"]
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [post-build.sh:45-50](file://buildroot/board/prime-os/post-build.sh#L45-L50)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)

**Section sources**
- [post-build.sh:45-50](file://buildroot/board/prime-os/post-build.sh#L45-L50)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)

### Compatibility Requirements
- Kernel versions must support the selected sysctls and security frameworks.
- ARM64 Android devices require additional drivers and crypto accelerators; ensure vendor defconfig is layered with the provided fragment.
- x86_64 builds should retain nftables and connection tracking for firewall functionality.
- Systemd version must honor sandbox directives such as `ProtectKernelTunables`, `RestrictNamespaces`, and `SystemCallFilter`.

**Section sources**
- [prime-arm64-android.fragment:27-84](file://config/kernel/prime-arm64-android.fragment#L27-L84)
- [prime-x86_64.fragment:21-84](file://config/kernel/prime-x86_64.fragment#L21-L84)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)

### Testing Procedures for Validating Security Configurations
- Verify sysctl application:
  - Use runtime setup script to apply sysctl and confirm no errors.
- Validate daemon sandboxing:
  - Check that services start with restricted capabilities and system call filters.
- Monitor system state:
  - Use system info helpers to read load averages, uptime, memory, swap, CPU count, and network counters.
- Automated checks:
  - Run validation script to assert presence of hardened services and expected build artifacts.

```mermaid
sequenceDiagram
participant Test as "verify-prime-os.ps1"
participant Sysctl as "sysctl apply"
participant Primed as "primed.service"
participant DNSGuard as "prime-dnsguard.service"
participant Info as "sysinfo helpers"
Test->>Sysctl : Apply hardening config
Sysctl-->>Test : Success or error log
Test->>Primed : Assert sandbox directives present
Test->>DNSGuard : Assert restart and sandbox directives present
Test->>Info : Read meminfo and loadavg
Info-->>Test : Values for verification
```

**Diagram sources**
- [verify-prime-os.ps1:258-271](file://tests/verify-prime-os.ps1#L258-L271)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)
- [sysinfo.h:1-33](file://system/include/prime/sysinfo.h#L1-L33)
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)

**Section sources**
- [verify-prime-os.ps1:258-271](file://tests/verify-prime-os.ps1#L258-L271)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)
- [sysinfo.h:1-33](file://system/include/prime/sysinfo.h#L1-L33)
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)

## Dependency Analysis
Security components depend on each other and on kernel features:

- Sysctl hardening depends on kernel support for netfilter, TCP congestion control, and filesystem protections.
- Systemd services depend on kernel tunable protection and namespace restrictions.
- Monitoring helpers depend on procfs and sysfs availability.

```mermaid
graph TB
Sysctl["Sysctl Hardening"] --> KernelNet["Kernel Net Features"]
Sysctl --> KernelFS["Kernel FS Protections"]
Sysctl --> KernelMem["Kernel Memory Settings"]
Services["Systemd Services"] --> KernelTun["Kernel Tunables Protection"]
Services --> Namespaces["Namespace Restrictions"]
Monitors["System Info Helpers"] --> ProcFS["/proc and /sys"]
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)
- [sysinfo.c:1-57](file://system/lib/sysinfo.c#L1-L57)

## Performance Considerations
- TCP BBR can improve throughput and reduce latency compared to default cubic, especially on lossy links.
- Aggressive swappiness may increase zRAM usage; monitor swap activity to avoid excessive compression overhead.
- Disabling page cluster reduces latency but may slightly affect sequential read performance.
- Strict kernel/module RWX and hardened usercopy add minimal runtime overhead but significantly reduce exploit success rates.
- Systemd sandboxing limits syscalls and memory permissions; ensure applications do not rely on excluded capabilities.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:

- Sysctl not applied:
  - Ensure the hardening file is installed into `/etc/sysctl.d` and executed by runtime setup or boot scripts.
  - Check for permission errors when applying sysctl.
- Daemon fails to start:
  - Verify systemd sandbox directives are supported by the running systemd version.
  - Inspect logs for denied syscalls or missing capabilities.
- Network connectivity problems:
  - Reverse path filtering and redirect/source route blocking can break certain NAT or VPN setups; verify interface-specific settings if needed.
- Memory pressure symptoms:
  - Adjust `vm.swappiness` and `vm.vfs_cache_pressure` based on workload characteristics.
- Boot-time security initialization failures:
  - Confirm kernel build flags for security frameworks and hardening are enabled.
  - Validate that required modules (e.g., nftables, conntrack) are present.

**Section sources**
- [post-build.sh:45-50](file://buildroot/board/prime-os/post-build.sh#L45-L50)
- [prime-runtime-setup.sh:28-30](file://android-runtime/prime-runtime-setup.sh#L28-L30)
- [primed.service:16-27](file://system/etc/systemd/system/primed.service#L16-L27)
- [prime-dnsguard.service:12-22](file://system/etc/systemd/system/prime-dnsguard.service#L12-L22)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

## Conclusion
Prime Harmattan OS enforces kernel security through a layered approach: hardened kernel build options, runtime sysctl policies, and strict systemd service sandboxes. These measures mitigate buffer overflows, privilege escalation, and information disclosure while preserving performance for mobile and desktop use cases. Proper migration, compatibility checks, and testing ensure reliable deployment and ongoing security posture.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Parameter Reference Summary
- Network stack protection:
  - Default qdisc and TCP congestion control for low-latency queues.
  - Reverse path filtering, redirect/source route blocking, SYN cookies, RFC 1337 handling.
- Memory and zRAM efficiency:
  - Swappiness, page cluster, VFS cache pressure tuned for compressed memory usage.
- Kernel exploit mitigations:
  - Pointer restriction, dmesg restriction, unprivileged BPF disabled, ptrace scope, ASLR enabled, SysRq disabled.
- Filesystem restrictions:
  - Protected hardlinks, symlinks, FIFOs, and regular files.

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)