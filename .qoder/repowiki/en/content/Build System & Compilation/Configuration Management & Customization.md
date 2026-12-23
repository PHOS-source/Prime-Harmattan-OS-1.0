# Configuration Management & Customization

<cite>
**Referenced Files in This Document**
- [config/prime-os.conf](file://config/prime-os.conf)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [buildroot/board/prime-os/post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [system/etc/prime/prime.conf](file://system/etc/prime/prime.conf)
- [system/etc/sysctl.d/99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [system/lib/config.c](file://system/lib/config.c)
- [system/include/prime/config.h](file://system/include/prime/config.h)
- [system/include/prime/common.h](file://system/include/prime/common.h)
- [buildroot/package/prime-system/prime-system.mk](file://buildroot/package/prime-system/prime-system.mk)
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
This document explains how Prime Harmattan OS manages configuration during build and runtime, focusing on:
- The global build-time configuration file config/prime-os.conf and its role in customizing the build.
- How system configurations such as system/etc/prime/prime.conf and security settings in system/etc/sysctl.d/99-prime-hardening.conf are integrated into the rootfs via Buildroot.
- Configuration inheritance and override mechanisms across build scripts, post-build hooks, and runtime daemons.
- Practical guidance for customizing build parameters, adding new options, managing versions, validating configuration, handling defaults, and troubleshooting common issues.

## Project Structure
The configuration management spans three layers:
- Build-time configuration: config/prime-os.conf is sourced by build scripts to select kernel channel, Buildroot version, firewall defaults, and UI shell/style.
- Rootfs assembly: buildroot/board/prime-os/post-build.sh installs runtime configs (e.g., prime.conf, sysctl hardening), services, and generated lists into the target rootfs.
- Runtime configuration: primed reads /etc/prime/prime.conf using libprime-config; kernel sysctl values are applied from /etc/sysctl.d/99-prime-hardening.conf.

```mermaid
graph TB
A["config/prime-os.conf"] --> B["scripts/build-os.sh"]
B --> C["Buildroot (BR2_EXTERNAL)"]
C --> D["buildroot/board/prime-os/post-build.sh"]
D --> E["Target rootfs /etc/prime/prime.conf"]
D --> F["Target rootfs /etc/sysctl.d/99-prime-hardening.conf"]
G["system/lib/config.c"] --> H["primed daemon"]
H --> E
```

**Diagram sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Core Components
- Global build configuration: config/prime-os.conf defines OS identity, target architecture, kernel channel, Buildroot version, firewall defaults, and UI shell/style. It is sourced by build scripts to drive deterministic builds.
- Build orchestration: scripts/build-os.sh sources the global config, resolves the latest kernel, fetches Buildroot if needed, configures the external tree, injects the resolved kernel version, and triggers the full build.
- Post-build integration: buildroot/board/prime-os/post-build.sh installs runtime configuration files (including prime.conf and 99-prime-hardening.conf), enables systemd units, and prepares generated firewall lists.
- Runtime configuration loader: system/lib/config.c provides a robust key=value parser with default fallbacks, boolean/int helpers, and atomic save functionality used by primed and other components.
- Default paths: system/include/prime/common.h defines PRIME_CONF_PATH pointing to /etc/prime/prime.conf, which primed uses at runtime.

Key responsibilities:
- Build-time customization: config/prime-os.conf and scripts/build-os.sh.
- Rootfs composition: buildroot/board/prime-os/post-build.sh.
- Runtime behavior: system/etc/prime/prime.conf and system/lib/config.c.
- Kernel hardening: system/etc/sysctl.d/99-prime-hardening.conf.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)
- [system/include/prime/common.h:1-57](file://system/include/prime/common.h#L1-L57)

## Architecture Overview
The configuration flow connects build-time inputs to runtime outputs:

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant Build as "scripts/build-os.sh"
participant BR as "Buildroot"
participant Hook as "post-build.sh"
participant Target as "Target rootfs"
participant Daemon as "primed"
participant Lib as "libprime-config"
Dev->>Build : Run build script
Build->>Build : source config/prime-os.conf
Build->>BR : Configure external tree and defconfig
BR->>Hook : Execute post-build hook
Hook->>Target : Install /etc/prime/prime.conf
Hook->>Target : Install /etc/sysctl.d/99-prime-hardening.conf
Note over Target : Rootfs assembled with configs
Daemon->>Lib : Load /etc/prime/prime.conf
Lib-->>Daemon : Parsed key/value map with defaults
Daemon->>Target : Apply runtime behavior based on config
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)

## Detailed Component Analysis

### Global Build Configuration: config/prime-os.conf
Purpose:
- Centralizes build-time variables such as OS name/id/version/codename, target architecture, kernel channel, kernel config fragment, Buildroot version, and Prime Firewall defaults.
- Used by build scripts to ensure consistent builds across environments.

How it integrates:
- scripts/build-os.sh sources this file to obtain BUILDROOT_VERSION and other variables.
- Variables influence Buildroot selection, kernel resolution, and output layout.

Customization examples:
- Change TARGET_ARCH or KERNEL_CHANNEL to switch architectures or kernel streams.
- Adjust PRIME_FIREWALL_MODE, PRIME_DNS_* to tune firewall and DNS behavior at build time.
- Set PRIME_UI_SHELL and PRIME_UI_STYLE to customize the UI shell and theme.

Versioning:
- OS_VERSION and BUILDROOT_VERSION provide explicit version anchors for reproducibility.

Validation and defaults:
- Build scripts should validate required variables before invoking Buildroot.
- Defaults can be provided in scripts when variables are missing.

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)

### Build Orchestration: scripts/build-os.sh
Responsibilities:
- Sources config/prime-os.conf.
- Resolves the latest stable kernel version and caches it.
- Fetches and extracts the specified Buildroot release.
- Configures Buildroot with the external tree and defconfig.
- Injects the resolved kernel version into .config and rebuilds config.
- Triggers the full build producing the ISO.

Environment-specific settings:
- Uses OUT_DIR and BUILD_DIR under out/.
- Relies on nproc for parallelism.

Override mechanisms:
- Developers can adjust BUILDROOT_VERSION or kernel channel via config/prime-os.conf.
- Additional overrides can be passed to make commands if needed.

**Section sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)

### Rootfs Assembly: buildroot/board/prime-os/post-build.sh
Responsibilities:
- Installs Prime Firewall binaries, configs, and lists into the target rootfs.
- Compiles blocklists into /etc/prime-firewall/generated.
- Copies UI assets and Android runtime tools.
- Installs device profiles, permissions, sandbox, encryption utilities, and sysctl hardening.
- Enables systemd units for firewall and UI.
- Optionally copies AI model files into the target sdcard path.

Integration points:
- Copies system/etc/prime/prime.conf and system/etc/sysctl.d/99-prime-hardening.conf into the target rootfs.
- Sets up directories and permissions for runtime components.

Override mechanisms:
- Environment variables like PRIME_FW_CONF and PRIME_FW_GEN_DIR control list generation.
- Conditional checks allow graceful handling of missing optional assets.

**Section sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Runtime Platform Configuration: system/etc/prime/prime.conf
Purpose:
- Defines runtime platform settings consumed by primed and related services.
- Includes device name, shell command, power save mode, background app behavior, Android runtime choice, internet access toggles, timeouts, voice runtimes, cyberface assistant features, permissions/sandbox paths, encryption settings, firewall prompts, and AI model manifests.

Defaults and validation:
- Many keys have sensible defaults; primed uses libprime-config to read values and apply fallbacks.
- Boolean keys accept multiple representations (on/off, true/false, yes/no, 1/0).

Override mechanisms:
- Values can be changed at runtime by editing /etc/prime/prime.conf and reloading/restarting relevant services.
- Paths to permissions and sandbox configs allow modular policy updates.

**Section sources**
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

### Kernel Hardening: system/etc/sysctl.d/99-prime-hardening.conf
Purpose:
- Applies kernel-level hardening and performance tuning via sysctl parameters.
- Covers network congestion control, memory behavior, exploit mitigations, anti-spoofing, redirect blocking, SYN flood protection, and IPv6 hardening.

Integration:
- Installed into the target rootfs by post-build.sh.
- Applied by the system’s sysctl service at boot.

Customization:
- Modify parameters to balance security and performance per deployment needs.

**Section sources**
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

### Runtime Configuration Loader: system/lib/config.c
Capabilities:
- Parses key=value files while preserving comments and blank lines.
- Supports quoted values and inline comments.
- Provides getters with defaults: get, get_def, get_int, get_bool.
- Allows in-memory set and atomic save back to disk.
- Exposes enumeration helpers for keys/values.

Design patterns:
- Defensive parsing: missing files yield empty configs rather than errors.
- Robust type conversion with fallbacks ensures safe defaults.

Usage:
- primed and other components load /etc/prime/prime.conf and use typed getters to enforce correct types and defaults.

Complexity:
- Linear scan for key lookup; suitable for typical config sizes.

**Section sources**
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)
- [system/include/prime/config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [system/include/prime/common.h:1-57](file://system/include/prime/common.h#L1-L57)

### Buildroot Package Integration: buildroot/package/prime-system/prime-system.mk
Role:
- Builds and installs the prime-system package (shared libraries, primed, prime-ctl, prime-dnsguard) into the target rootfs.
- Passes compiler flags and install prefix to the system Makefile.

Configuration impact:
- Ensures runtime binaries that consume /etc/prime/prime.conf are present and enabled by post-build hooks.

**Section sources**
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)

## Dependency Analysis
High-level dependencies:
- scripts/build-os.sh depends on config/prime-os.conf for environment setup.
- buildroot/board/prime-os/post-build.sh depends on repo-root paths to copy runtime configs and assets into the target rootfs.
- primed depends on system/lib/config.c to parse /etc/prime/prime.conf.
- Kernel hardening relies on /etc/sysctl.d/99-prime-hardening.conf being installed and applied at boot.

```mermaid
graph LR
Conf["config/prime-os.conf"] --> Script["scripts/build-os.sh"]
Script --> BR["Buildroot"]
BR --> Hook["buildroot/board/prime-os/post-build.sh"]
Hook --> RootFS["Target rootfs"]
RootFS --> PrimeConf["/etc/prime/prime.conf"]
RootFS --> Sysctl["/etc/sysctl.d/99-prime-hardening.conf"]
Primed["primed"] --> Lib["system/lib/config.c"]
Lib --> PrimeConf
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/etc/prime/prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [system/etc/sysctl.d/99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)

**Section sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)

## Performance Considerations
- Kernel tuning: net.core.default_qdisc=fq and tcp_congestion_control=bbr aim for low-latency and efficient throughput.
- Memory behavior: vm.swappiness=100 and vm.vfs_cache_pressure=80 favor aggressive caching and swapping tuned for constrained devices.
- Security mitigations: kptr_restrict, dmesg_restrict, unprivileged_bpf_disabled, yama.ptrace_scope, and randomize_va_space reduce attack surface.
- Network protections: rp_filter, accept_redirects/send_redirects disabled, accept_source_route disabled, tcp_syncookies enabled.

These settings are applied at boot via sysctl and should be validated per deployment environment to avoid regressions.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Build fails due to missing or invalid config variables:
  - Ensure config/prime-os.conf is present and contains required variables (e.g., BUILDROOT_VERSION, TARGET_ARCH).
  - Validate variables in scripts/build-os.sh before invoking Buildroot.
- Kernel version mismatch:
  - Confirm scripts/fetch-latest-kernel.sh writes the expected version and that scripts/build-os.sh injects it into .config.
- Missing runtime configs in rootfs:
  - Verify buildroot/board/prime-os/post-build.sh runs and copies system/etc/prime/prime.conf and system/etc/sysctl.d/99-prime-hardening.conf into the target rootfs.
- primed cannot read /etc/prime/prime.conf:
  - Check that PRIME_CONF_PATH points to /etc/prime/prime.conf and that the file exists and is readable.
  - Use libprime-config typed getters to handle missing keys gracefully.
- Sysctl hardening not applied:
  - Ensure 99-prime-hardening.conf is installed and the sysctl service applies it at boot.
  - Validate parameter names and values against kernel capabilities.

Best practices:
- Always use typed getters (get_int, get_bool) to enforce defaults and avoid runtime errors.
- Keep config/prime-os.conf synchronized with scripts and post-build expectations.
- Version pinning: lock OS_VERSION and BUILDROOT_VERSION for reproducible builds.

**Section sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [system/include/prime/common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [system/lib/config.c:1-337](file://system/lib/config.c#L1-L337)

## Conclusion
Prime Harmattan OS separates build-time and runtime configuration clearly:
- config/prime-os.conf centralizes build-time customization and is consumed by scripts/build-os.sh.
- buildroot/board/prime-os/post-build.sh composes the rootfs, installing runtime configs and enabling services.
- system/etc/prime/prime.conf drives runtime behavior, parsed by system/lib/config.c with robust defaults and type safety.
- system/etc/sysctl.d/99-prime-hardening.conf enforces kernel hardening and performance tuning.

Following the guidance above ensures predictable builds, secure defaults, and maintainable customization paths.