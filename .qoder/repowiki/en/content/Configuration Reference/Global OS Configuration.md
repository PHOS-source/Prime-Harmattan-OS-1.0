# Global OS Configuration

<cite>
**Referenced Files in This Document**
- [config/prime-os.conf](file://config\prime-os.conf)
- [scripts/build-os.sh](file://scripts\build-os.sh)
- [scripts/build-android.sh](file://scripts\build-android.sh)
- [buildroot/board/prime-os/post-build.sh](file://buildroot\board\prime-os\post-build.sh)
- [system/etc/systemd/system/primed.service](file://system\etc\systemd\system\primed.service)
- [system/daemons/primed.c](file://system\daemons\primed.c)
- [system/etc/systemd/system/prime-dnsguard.service](file://system\etc\systemd\system\prime-dnsguard.service)
- [system/daemons/prime-dnsguard.c](file://system\daemons/prime-dnsguard.c)
- [firewall/etc/unbound/unbound.conf](file://firewall\etc\unbound\unbound.conf)
- [buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf](file://buildroot\board\prime-os\rootfs-overlay\etc\resolv.conf)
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
This document explains the global operating system configuration file used by Prime Harmattan OS and how its parameters influence the build process, runtime behavior, and system identification. It covers all documented parameters, their valid values, defaults, and effects on kernel selection, Buildroot rootfs generation, firewall mode, DNS resolver behavior, and UI shell/style. It also provides practical examples for x86_64 desktop and ARM64 Android targets, guidance for custom builds, and troubleshooting steps for common configuration issues.

## Project Structure
The global configuration is sourced by build scripts and influences multiple downstream components:

```mermaid
graph TB
A["config/prime-os.conf"] --> B["scripts/build-os.sh"]
A --> C["scripts/build-android.sh"]
B --> D["Buildroot rootfs + ISO"]
C --> E["ARM64 Android image"]
D --> F["post-build.sh installs services"]
E --> F
F --> G["prime-firewall.service"]
F --> H["prime-ui.service"]
F --> I["primed.service"]
F --> J["prime-dnsguard.service"]
G --> K["Unbound local resolver"]
J --> L["/etc/resolv.conf enforcement"]
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot\board\prime-os\post-build.sh#L1-L92)

**Section sources**
- [config/prime-os.conf:1-24](file://config\prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)

## Core Components
The global configuration defines identity, target architecture, kernel source channel, Buildroot version, firewall defaults, DNS resolver settings, and UI shell/style. These variables are consumed by build scripts and influence runtime services.

| Parameter | Purpose | Valid Values | Default in Repository | Impact |
|---|---|---|---|---|
| `OS_NAME` | Human-readable OS name shown during boot and in UI branding | Any string | `"Prime Harmattan OS"` | Affects branding strings and user-facing messages |
| `OS_ID` | Unique OS identifier used by tools and logs | Alphanumeric slug | `"prime-os"` | Used to identify the distribution in logs and tooling |
| `OS_VERSION` | Semantic version of the OS release | Semver-like string | `"1.0.0"` | Version reporting and compatibility checks |
| `OS_CODENAME` | Internal codename for the release | Any string | `"Harmattan"` | Displayed in UI and branding |
| `TARGET_ARCH` | Target CPU architecture for the build | e.g., `x86_64`, `aarch64` | `"x86_64"` | Selects defconfig and toolchain; affects kernel fragment and output artifacts |
| `KERNEL_CHANNEL` | Kernel source channel or tag to fetch | e.g., `"latest-stable"` | `"latest-stable"` | Determines which Linux kernel version is downloaded and built |
| `KERNEL_CONFIG_FRAGMENT` | Path to kernel config fragment merged into the final kernel config | Relative path from repo root | `"config/kernel/prime-x86_64.fragment"` | Adds device-specific kernel options |
| `BUILDROOT_VERSION` | Buildroot release used to generate the rootfs | Buildroot tarball tag | `"2025.02"` | Downloads and uses a specific Buildroot tree for reproducible builds |
| `PRIME_FIREWALL_MODE` | Initial firewall policy applied at startup | `"strict"`, `"balanced"`, `"audit"`, `"panic"` | `"strict"` | Controls default packet filtering and prompt behavior |
| `PRIME_DNS_RESOLVER` | Identifier for the DNS resolver strategy | `"unbound-root-recursive"` (and others as implemented) | `"unbound-root-recursive"` | Selects Unbound-based local recursive resolver with DNSSEC |
| `PRIME_DNS_LISTEN` | Local IP address where the DNS resolver listens | Loopback addresses like `"127.0.0.1"` | `"127.0.0.1"` | Restricts resolver access to local processes |
| `PRIME_DNS_PORT` | Port for the local DNS resolver | Typically `"53"` | `"53"` | Must match resolv.conf nameserver port |
| `PRIME_UI_SHELL` | Executable name of the UI shell | `"prime-shell"` | `"prime-shell"` | Defines the primary UI entry point |
| `PRIME_UI_STYLE` | UI theme/style identifier | `"meego-harmattan-1.2"` | `"meego-harmattan-1.2"` | Selects QML theme assets and visual style |

These variables are sourced by both desktop and Android build scripts, ensuring consistent identity and build inputs across targets.

**Section sources**
- [config/prime-os.conf:1-24](file://config\prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)

## Architecture Overview
The configuration flows from the global file into build scripts, then into Buildroot, kernel compilation, and post-build installation of services. At runtime, primed enforces firewall mode, prime-dnsguard protects the resolver configuration, and Unbound provides a secure local DNS resolver.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Build as "build-os.sh / build-android.sh"
participant BR as "Buildroot"
participant Kernel as "Linux Kernel"
participant Post as "post-build.sh"
participant Primed as "primed.service"
participant Firewall as "prime-firewall.service"
participant Guard as "prime-dnsguard.service"
participant Unbound as "Unbound Resolver"
Dev->>Build : Run build script
Build->>BR : Configure with BUILDROOT_VERSION and TARGET_ARCH
Build->>Kernel : Fetch latest kernel via KERNEL_CHANNEL
Build->>BR : Merge KERNEL_CONFIG_FRAGMENT
BR-->>Post : Rootfs ready
Post->>Firewall : Install firewall rules and lists
Post->>Guard : Enable dnsguard service
Post->>Primed : Enable platform daemon
Primed->>Firewall : Apply PRIME_FIREWALL_MODE
Guard->>Unbound : Enforce loopback resolver
Unbound-->>Guard : Listen on PRIME_DNS_LISTEN : PRIME_DNS_PORT
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot\board\prime-os\post-build.sh#L1-L92)
- [system/daemons/primed.c:189-221](file://system\daemons\primed.c#L189-L221)
- [system/daemons/prime-dnsguard.c:139-197](file://system\daemons/prime-dnsguard.c#L139-L197)
- [firewall/etc/unbound/unbound.conf:1-62](file://firewall\etc\unbound\unbound.conf#L1-L62)

## Detailed Component Analysis

### Identity and Target Parameters
- `OS_NAME`, `OS_ID`, `OS_VERSION`, `OS_CODENAME`: Provide human-readable and machine-readable identity. They affect branding and logs.
- `TARGET_ARCH`: Selects the appropriate Buildroot defconfig and toolchain. For example, the desktop build uses an x86_64 defconfig while the Android build uses an ARM64 defconfig.
- `KERNEL_CHANNEL` and `KERNEL_CONFIG_FRAGMENT`: Control which kernel source is fetched and which device-specific options are merged. The repository includes fragments for x86_64 and ARM64 Android targets.
- `BUILDROOT_VERSION`: Pins the Buildroot release used for reproducible rootfs generation. Both build scripts download and cache this exact version.

Example scenarios:
- x86_64 desktop: Keep `TARGET_ARCH="x86_64"` and `KERNEL_CONFIG_FRAGMENT="config/kernel/prime-x86_64.fragment"`.
- ARM64 Android: Change `TARGET_ARCH="aarch64"` and set `KERNEL_CONFIG_FRAGMENT="config/kernel/prime-arm64-android.fragment"`.

Impact:
- Changing `TARGET_ARCH` switches the defconfig and output artifact type (ISO vs Android image).
- Changing `KERNEL_CONFIG_FRAGMENT` alters kernel features and drivers included in the final image.
- Changing `BUILDROOT_VERSION` changes the base packages and toolchain versions in the rootfs.

**Section sources**
- [config/prime-os.conf:1-24](file://config\prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)

### Firewall Mode and Runtime Enforcement
- `PRIME_FIREWALL_MODE`: Sets the initial firewall policy. The primed daemon validates allowed modes and applies them by invoking the firewall binary.
- Valid modes include strict, balanced, audit, and panic. Invalid modes are rejected by the daemon.

Runtime behavior:
- primed loads firewall configuration and can update it dynamically through IPC.
- The firewall service enforces packet policies based on the selected mode.

```mermaid
flowchart TD
Start(["primed starts"]) --> LoadCfg["Load platform and firewall configs"]
LoadCfg --> ValidateMode{"Is PRIME_FIREWALL_MODE valid?"}
ValidateMode --> |No| Reject["Reject invalid mode"]
ValidateMode --> |Yes| Apply["Apply mode via prime-firewall"]
Apply --> SaveCfg["Save updated firewall config"]
SaveCfg --> End(["Running with enforced mode"])
```

**Diagram sources**
- [system/daemons/primed.c:189-221](file://system\daemons\primed.c#L189-L221)
- [system/daemons/primed.c:391-402](file://system\daemons\primed.c#L391-L402)

**Section sources**
- [config/prime-os.conf:15-19](file://config\prime-os.conf#L15-L19)
- [system/daemons/primed.c:189-221](file://system\daemons\primed.c#L189-L221)
- [system/daemons/primed.c:391-402](file://system\daemons\primed.c#L391-L402)

### DNS Resolver Configuration and Protection
- `PRIME_DNS_RESOLVER`: Selects the resolver strategy. The default uses Unbound with direct root recursion and DNSSEC validation.
- `PRIME_DNS_LISTEN` and `PRIME_DNS_PORT`: Define the local listener address and port for the resolver. The default binds to loopback on port 53.
- `/etc/resolv.conf` is locked to the loopback resolver and protected by prime-dnsguard, which restores the canonical configuration if third-party resolvers are detected.

```mermaid
sequenceDiagram
participant App as "Application"
participant Resolv as "/etc/resolv.conf"
participant Guard as "prime-dnsguard"
participant Unbound as "Unbound"
participant Primed as "primed"
App->>Resolv : Read nameserver
Guard->>Resolv : Check for foreign nameservers
alt Foreign nameserver found
Guard->>Resolv : Restore loopback resolver
Guard->>Primed : Notify event
else Clean resolver
Guard->>Resolv : Leave unchanged
end
App->>Unbound : Query DNS on PRIME_DNS_LISTEN : PRIME_DNS_PORT
Unbound-->>App : DNS response with DNSSEC
```

**Diagram sources**
- [system/daemons/prime-dnsguard.c:139-197](file://system\daemons/prime-dnsguard.c#L139-L197)
- [firewall/etc/unbound/unbound.conf:1-62](file://firewall\etc\unbound\unbound.conf#L1-L62)
- [buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf:1-3](file://buildroot\board\prime-os\rootfs-overlay\etc\resolv.conf#L1-L3)

**Section sources**
- [config/prime-os.conf:15-19](file://config\prime-os.conf#L15-L19)
- [system/daemons/prime-dnsguard.c:139-197](file://system\daemons/prime-dnsguard.c#L139-L197)
- [firewall/etc/unbound/unbound.conf:1-62](file://firewall\etc\unbound\unbound.conf#L1-L62)
- [buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf:1-3](file://buildroot\board\prime-os\rootfs-overlay\etc\resolv.conf#L1-L3)

### UI Shell and Style
- `PRIME_UI_SHELL`: Specifies the executable that launches the UI shell. The default is `"prime-shell"`.
- `PRIME_UI_STYLE`: Selects the UI theme. The default is `"meego-harmattan-1.2"`.

Build-time integration:
- The post-build hook installs the UI shell and QML assets into the target rootfs.
- The systemd unit for the UI service is enabled to start the shell after boot.

Runtime impact:
- Changing `PRIME_UI_SHELL` changes the primary UI entry point.
- Changing `PRIME_UI_STYLE` selects different QML theme assets and visual styling.

**Section sources**
- [config/prime-os.conf:21-24](file://config\prime-os.conf#L21-L24)
- [buildroot/board/prime-os/post-build.sh:34-43](file://buildroot\board\prime-os\post-build.sh#L34-L43)
- [buildroot/board/prime-os/post-build.sh:54-57](file://buildroot\board\prime-os\post-build.sh#L54-L57)

## Dependency Analysis
Configuration dependencies span build scripts, kernel fragments, Buildroot, and runtime services.

```mermaid
graph LR
Conf["config/prime-os.conf"] --> BuildOS["scripts/build-os.sh"]
Conf --> BuildAndroid["scripts/build-android.sh"]
BuildOS --> DefconfigX86["prime_os_x86_64_defconfig"]
BuildAndroid --> DefconfigArm64["prime_os_arm64_android_defconfig"]
Conf --> KernelFrag["KERNEL_CONFIG_FRAGMENT"]
Conf --> BRVer["BUILDROOT_VERSION"]
Conf --> FWMode["PRIME_FIREWALL_MODE"]
Conf --> DNSConf["PRIME_DNS_*"]
Conf --> UIShell["PRIME_UI_SHELL"]
Conf --> UIStyle["PRIME_UI_STYLE"]
DefconfigX86 --> Rootfs["Rootfs + ISO"]
DefconfigArm64 --> AndroidImg["Android Image"]
Rootfs --> Services["Services installed by post-build.sh"]
AndroidImg --> Services
Services --> Primed["primed.service"]
Services --> Firewall["prime-firewall.service"]
Services --> Dnsguard["prime-dnsguard.service"]
Services --> Unbound["Unbound"]
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot\board\prime-os\post-build.sh#L1-L92)

**Section sources**
- [config/prime-os.conf:1-24](file://config\prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts\build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts\build-android.sh#L1-L37)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot\board\prime-os\post-build.sh#L1-L92)

## Performance Considerations
- Pinning `BUILDROOT_VERSION` ensures reproducible builds and avoids unexpected package upgrades.
- Using `KERNEL_CHANNEL="latest-stable"` pulls the newest stable kernel, which may include performance improvements but requires revalidation of device support.
- Unbound’s local resolver is tuned for privacy and efficiency, including caching and DNSSEC validation. Ensure sufficient memory for caches when running on constrained devices.
- Firewall mode impacts network latency and CPU usage. Strict mode blocks more traffic by default, while balanced or audit modes reduce blocking overhead.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common configuration-related issues and resolutions:

- Build fails due to wrong architecture:
  - Verify `TARGET_ARCH` matches the intended defconfig.
  - Confirm `KERNEL_CONFIG_FRAGMENT` exists for the chosen architecture.
  - Re-run the appropriate build script for x86_64 or ARM64 Android.

- Kernel build errors:
  - Ensure `KERNEL_CHANNEL` resolves to a valid kernel source.
  - Check that `KERNEL_CONFIG_FRAGMENT` contains required options for your hardware.

- Rootfs build failures:
  - Confirm `BUILDROOT_VERSION` corresponds to an available Buildroot tarball.
  - Clear cached Buildroot directories if switching versions.

- Firewall not applying mode:
  - Validate `PRIME_FIREWALL_MODE` is one of the supported modes.
  - Check primed logs for rejection messages and ensure the firewall binary is present.

- DNS resolution failures:
  - Ensure `PRIME_DNS_LISTEN` and `PRIME_DNS_PORT` match Unbound’s listening configuration.
  - Verify `/etc/resolv.conf` points to the loopback resolver and is not overwritten by DHCP.
  - Confirm prime-dnsguard is running and has permissions to restore the canonical resolver.

- UI does not start:
  - Verify `PRIME_UI_SHELL` points to an installed executable.
  - Ensure QML assets are installed under the expected path by post-build hooks.
  - Check that the UI systemd unit is enabled.

**Section sources**
- [config/prime-os.conf:1-24](file://config\prime-os.conf#L1-L24)
- [system/daemons/primed.c:189-221](file://system\daemons\primed.c#L189-L221)
- [system/daemons/prime-dnsguard.c:139-197](file://system\daemons/prime-dnsguard.c#L139-L197)
- [firewall/etc/unbound/unbound.conf:1-62](file://firewall\etc\unbound\unbound.conf#L1-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot\board\prime-os\post-build.sh#L1-L92)

## Conclusion
The global configuration file centralizes identity, target architecture, kernel selection, Buildroot version, firewall defaults, DNS resolver settings, and UI shell/style. Modifying these parameters directly affects build reproducibility, kernel features, rootfs composition, and runtime security posture. Use the provided examples for x86_64 desktop and ARM64 Android targets to tailor builds, and follow the troubleshooting guidance to resolve common configuration issues.

[No sources needed since this section summarizes without analyzing specific files]