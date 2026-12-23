# Makefile Targets & Build Automation

<cite>
**Referenced Files in This Document**
- [Makefile](file://Makefile)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/build-dualboot-image.sh](file://scripts/build-dualboot-image.sh)
- [system/Makefile](file://system/Makefile)
- [config/prime-os.conf](file://config/prime-os.conf)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [firewall/lists/build-lists.sh](file://firewall/lists/build-lists.sh)
- [tests/test-system.sh](file://tests/test-system.sh)
- [tests/test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains the Prime Harmattan OS build automation surface exposed by the top-level Makefile and its supporting scripts. It covers all available make targets, their dependencies, and how they orchestrate building x86_64 ISO images, ARM64 Android phone images, dual-boot repacking, system libraries and services, tests, and cleanup. It also provides guidance on customizing builds, conditional flags, incremental builds, error handling, logging, and debugging failed builds.

## Project Structure
The build is centered around a top-level Makefile that delegates to:
- scripts/build-os.sh for x86_64 ISO creation
- scripts/build-android.sh for ARM64 Android image creation
- scripts/build-dualboot-image.sh for repacking stock Android boot or init_boot images with a dual-boot menu
- system/Makefile for building Prime OS system libraries and services
- firewall/lists/build-lists.sh for generating Unbound and nftables blocklists
- config/prime-os.conf for global build configuration
- scripts/fetch-latest-kernel.sh for resolving and downloading the latest stable Linux kernel
- tests/test-system.sh and tests/test-firewall.sh for validating system and firewall components

```mermaid
graph TB
M["Top-level Makefile"] --> BOS["scripts/build-os.sh"]
M --> BAND["scripts/build-android.sh"]
M --> BDUAL["scripts/build-dualboot-image.sh"]
M --> SYSM["system/Makefile"]
M --> FWL["firewall/lists/build-lists.sh"]
M --> TSY["tests/test-system.sh"]
M --> TFW["tests/test-firewall.sh"]
BOS --> FKL["scripts/fetch-latest-kernel.sh"]
BOS --> CONF["config/prime-os.conf"]
BAND --> FKL
BAND --> CONF
BDUAL --> CONF
SYSM --> CONF
FWL --> CONF
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

## Core Components
- Top-level Makefile defines the primary user-facing targets: fetch-kernel, build-lists, build, build-android, build-dualboot, system, install-system, test-system, test-firewall, run, clean, and help.
- scripts/build-os.sh orchestrates x86_64 ISO creation using Buildroot with the Prime OS external tree.
- scripts/build-android.sh builds ARM64 Android images using Buildroot with an Android-specific defconfig.
- scripts/build-dualboot-image.sh repacks stock Android boot/init_boot images with a dual-boot menu while preserving header metadata.
- system/Makefile compiles shared libraries and binaries for the Prime OS system layer and installs them into a target rootfs.
- firewall/lists/build-lists.sh generates Unbound and nftables artifacts from company and third-party lists.
- scripts/fetch-latest-kernel.sh resolves and caches the latest stable Linux kernel version and tarball.
- tests/test-system.sh builds and validates primed, prime-ctl, and prime-dnsguard behavior.
- tests/test-firewall.sh verifies generated firewall rules and optional nft syntax check.

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Architecture Overview
The build pipeline integrates multiple stages:
- Firewall list generation ensures deterministic blocking rules are built before OS images.
- Kernel resolution selects the latest stable kernel and downloads it for caching.
- Buildroot is configured with the Prime OS external tree and either x86_64 or ARM64 Android defconfigs.
- The kernel version is injected into Buildroot’s .config and olddefconfig is applied.
- Buildroot compiles the kernel, rootfs, and outputs either an ISO (x86_64) or Android artifacts (ARM64).
- Dual-boot repacking takes a stock Android boot/init_boot image and produces a new image with the Prime dual-boot menu.
- System layer builds produce libraries and daemons used at runtime; tests validate behavior.

```mermaid
sequenceDiagram
participant User as "Developer"
participant MK as "Top-level Makefile"
participant FW as "build-lists.sh"
participant K as "fetch-latest-kernel.sh"
participant BOS as "build-os.sh"
participant BAND as "build-android.sh"
participant BD as "build-dualboot-image.sh"
participant BR as "Buildroot"
participant OUT as "out/"
User->>MK : make build
MK->>FW : build-lists
FW-->>MK : generated Unbound/nftables files
MK->>BOS : scripts/build-os.sh
BOS->>K : resolve latest kernel
K-->>BOS : latest-kernel.version
BOS->>BR : configure + olddefconfig + compile
BR-->>OUT : prime-os.iso
User->>MK : make build-android
MK->>BAND : scripts/build-android.sh
BAND->>K : resolve latest kernel
BAND->>BR : configure + olddefconfig + compile
BR-->>OUT : android artifacts
User->>MK : make build-dualboot
MK->>BD : scripts/build-dualboot-image.sh
BD-->>OUT : boot-dualboot-prime-os.img or init_boot-dualboot-prime-os.img
```

**Diagram sources**
- [Makefile:40-53](file://Makefile#L40-L53)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Detailed Component Analysis

### Top-level Makefile Targets
- all: Default alias for build.
- help: Prints available targets and descriptions.
- fetch-kernel: Resolves and downloads the latest stable Linux kernel via scripts/fetch-latest-kernel.sh.
- build-lists: Generates Unbound and nftables blocklists via firewall/lists/build-lists.sh.
- system: Builds Prime OS system libraries and services via system/Makefile.
- install-system: Installs system libraries, services, and assets into /usr (or DESTDIR) via system/Makefile install.
- test-system: Runs tests/test-system.sh to build and validate primed, prime-ctl, and prime-dnsguard.
- build: Depends on build-lists then runs scripts/build-os.sh to create the x86_64 ISO.
- build-android: Depends on build-lists then runs scripts/build-android.sh to create ARM64 Android artifacts.
- build-dualboot: Runs scripts/build-dualboot-image.sh against out/android/stock-boot.img to produce a dual-boot image.
- test-firewall: Depends on build-lists then runs tests/test-firewall.sh to verify generated firewall rules.
- run: Boots the generated ISO in QEMU using scripts/run-qemu.sh.
- clean: Removes the out/ directory.

```mermaid
flowchart TD
Start(["make"]) --> All{"Target?"}
All --> |all| Build["build"]
All --> |build| BL["build-lists"]
BL --> BOS["scripts/build-os.sh"]
BOS --> OutISO["out/prime-os.iso"]
All --> |build-android| BL2["build-lists"]
BL2 --> BAND["scripts/build-android.sh"]
BAND --> OutAndroid["out/android/*"]
All --> |build-dualboot| BD["scripts/build-dualboot-image.sh"]
BD --> OutDual["out/android/boot-dualboot-prime-os.img<br/>or init_boot-dualboot-prime-os.img"]
All --> |system| Sys["system/Makefile"]
Sys --> Libs["libprime-*"]
Sys --> Binaries["primed, prime-ctl, prime-dnsguard, prime-drivers"]
All --> |install-system| Install["system/Makefile install"]
Install --> RootFS["/usr and systemd units"]
All --> |test-system| Tsys["tests/test-system.sh"]
All --> |test-firewall| TFw["tests/test-firewall.sh"]
All --> |run| QEMU["scripts/run-qemu.sh"]
All --> |clean| Clean["rm -rf out/"]
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)

### scripts/build-os.sh (x86_64 ISO)
- Sources global configuration from config/prime-os.conf.
- Ensures output directories exist.
- Calls scripts/fetch-latest-kernel.sh to determine the latest stable kernel and writes it to out/latest-kernel.version.
- Fetches and extracts Buildroot if not cached.
- Configures Buildroot with the Prime OS external tree and x86_64 defconfig.
- Injects the resolved kernel version into .config and applies olddefconfig.
- Compiles kernel, rootfs, and outputs a bootable ISO to out/prime-os.iso.

```mermaid
flowchart TD
Entry(["build-os.sh entry"]) --> Conf["source config/prime-os.conf"]
Conf --> MkDirs["mkdir -p out/ build/"]
MkDirs --> FetchK["fetch-latest-kernel.sh"]
FetchK --> ReadVer["read out/latest-kernel.version"]
ReadVer --> CheckBR{"Buildroot cached?"}
CheckBR --> |No| DownloadBR["download + extract Buildroot"]
CheckBR --> |Yes| ConfigureBR["configure Buildroot with prime_os_x86_64_defconfig"]
DownloadBR --> ConfigureBR
ConfigureBR --> InjectKernel["inject kernel version into .config"]
InjectKernel --> OldDef["olddefconfig"]
OldDef --> Compile["make -j$(nproc)"]
Compile --> Output["out/prime-os.iso"]
```

**Diagram sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

**Section sources**
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### scripts/build-android.sh (ARM64 Android Images)
- Sources global configuration from config/prime-os.conf.
- Ensures output directories exist.
- Calls scripts/fetch-latest-kernel.sh to determine the latest stable kernel.
- Fetches and extracts Buildroot if not cached.
- Configures Buildroot with the Prime OS external tree and ARM64 Android defconfig.
- Injects the resolved kernel version into .config and applies olddefconfig.
- Compiles kernel, rootfs, and outputs Android artifacts under out/android/.

```mermaid
flowchart TD
Entry(["build-android.sh entry"]) --> Conf["source config/prime-os.conf"]
Conf --> MkDirs["mkdir -p out/ build-arm64-android/"]
MkDirs --> FetchK["fetch-latest-kernel.sh"]
FetchK --> ReadVer["read out/latest-kernel.version"]
ReadVer --> CheckBR{"Buildroot cached?"}
CheckBR --> |No| DownloadBR["download + extract Buildroot"]
CheckBR --> |Yes| ConfigureBR["configure Buildroot with prime_os_arm64_android_defconfig"]
DownloadBR --> ConfigureBR
ConfigureBR --> InjectKernel["inject kernel version into .config"]
InjectKernel --> OldDef["olddefconfig"]
OldDef --> Compile["make -j$(nproc)"]
Compile --> Output["out/android/*"]
```

**Diagram sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

**Section sources**
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### scripts/build-dualboot-image.sh (Dual-Boot Repack)
- Accepts a stock Android boot.img or init_boot.img path.
- Validates required tools: unpack_bootimg, mkbootimg, aarch64-linux-gnu-gcc, cpio, gzip.
- Unpacks the stock image and preserves header metadata (version, pagesize, os_version, os_patch_level, cmdline).
- Extracts ramdisk (gzip or lz4), renames original /init to /init.android, and prepares a minimal environment.
- Compiles a static ARM64 prime-bootmenu binary and optionally links busybox applets.
- Creates a new ramdisk cpio archive and rebuilds the image with mkbootimg, preserving header semantics.
- Outputs boot-dualboot-prime-os.img or init_boot-dualboot-prime-os.img depending on input filename.

```mermaid
flowchart TD
Entry(["build-dualboot-image.sh entry"]) --> Validate["validate stock image path"]
Validate --> Tools["check required tools"]
Tools --> Unpack["unpack_bootimg -> unpacked/"]
Unpack --> Header["extract header version, pagesize, os_version, os_patch_level, cmdline"]
Header --> Ramdisk["extract ramdisk (gzip/lz4)"]
Ramdisk --> Init["rename /init to /init.android"]
Init --> Compile["compile prime-bootmenu (aarch64-linux-gnu-gcc)"]
Compile --> Busybox{"busybox-static available?"}
Busybox --> |Yes| LinkApps["link busybox applets"]
Busybox --> |No| SkipBusybox["skip busybox"]
LinkApps --> CPIO["create ramdisk cpio.gz"]
SkipBusybox --> CPIO
CPIO --> Args["build mkbootimg args based on header version"]
Args --> Rebuild["mkbootimg -> out/android/*-dualboot-prime-os.img"]
```

**Diagram sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

**Section sources**
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)

### system/Makefile (System Libraries and Services)
- Builds shared libraries: libprime-common, libprime-config, libprime-sysinfo, libprime-ipc, libprime-net, libprime-apps, libprime-tts, libprime-fs.
- Builds binaries: primed, prime-ctl, prime-dnsguard, prime-drivers.
- Builds gguf-ai-model-runner for offline GGUF model execution.
- Supports cross-compilation via CC, CFLAGS, LDFLAGS.
- install target copies binaries, libraries, headers, configs, systemd units, sysusers, tmpfiles, voice runtimes, and models into DESTDIR/PREFIX.

```mermaid
classDiagram
class SystemMakefile {
+CC : string
+CFLAGS : string
+LDFLAGS : string
+VERSION : string
+SOVERSION : string
+LIB_NAMES : array
+BIN_NAMES : array
+all()
+libs()
+install()
+clean()
}
class Libraries {
+libprime-common
+libprime-config
+libprime-sysinfo
+libprime-ipc
+libprime-net
+libprime-apps
+libprime-tts
+libprime-fs
}
class Binaries {
+primed
+prime-ctl
+prime-dnsguard
+prime-drivers
+gguf-ai-model-runner
}
SystemMakefile --> Libraries : "builds"
SystemMakefile --> Binaries : "builds"
```

**Diagram sources**
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

### Firewall List Generation (firewall/lists/build-lists.sh)
- Loads defaults and optional configuration from etc/prime-firewall.conf.
- Parses allowlist and company/third-party DNS/security threat lists.
- Generates unbound-block.conf with local-zone entries for blocked domains.
- Generates nft-block.nft with CIDR sets for DNS and corporate blocks.
- Honors PRIME_FIREWALL_MODE to adjust blocking behavior.

```mermaid
flowchart TD
Entry(["build-lists.sh entry"]) --> LoadConf["load defaults + prime-firewall.conf"]
LoadConf --> ParseAllow["parse allowlist.conf"]
ParseAllow --> ParseLists["parse third_party_dns.list + security_threats.list + company lists"]
ParseLists --> ModeCheck{"PRIME_FIREWALL_MODE"}
ModeCheck --> Balanced["balanced/audit: clear corp CIDRs"]
ModeCheck --> Strict["strict: include corp CIDRs"]
Balanced --> GenUnbound["generate unbound-block.conf"]
Strict --> GenUnbound
GenUnbound --> GenNFT["generate nft-block.nft"]
GenNFT --> Done(["done"])
```

**Diagram sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Tests
- tests/test-system.sh:
  - Requires a C compiler.
  - Builds system libraries and services into a temporary directory.
  - Starts primed with a temporary socket and config files.
  - Validates status, sysinfo, notify, events, unknown command rejection, invalid firewall mode rejection.
  - Validates prime-dnsguard behavior including resolver restoration and event reporting.
  - Cleans up server process and temp directory.

- tests/test-firewall.sh:
  - Regenerates Unbound and nftables blocklists.
  - Verifies generated files are non-empty.
  - Checks unbound.conf does not configure third-party forward-zone.
  - Asserts expected entries in generated files.
  - Optionally checks nftables syntax with nft -c.

```mermaid
sequenceDiagram
participant Test as "test-system.sh"
participant SysMk as "system/Makefile"
participant Primed as "primed"
participant Ctrl as "prime-ctl"
participant Guard as "prime-dnsguard"
Test->>SysMk : make all (CC, BUILD)
SysMk-->>Test : binaries in temp dir
Test->>Primed : start with socket + configs
Primed-->>Test : socket created
Test->>Ctrl : status/sysinfo/notify/events
Ctrl-->>Test : JSON responses + events
Test->>Guard : run with resolv.conf
Guard-->>Test : resolver restored + events
Test->>Primed : shutdown
Primed-->>Test : socket removed
```

**Diagram sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Dependency Analysis
- build depends on build-lists, which ensures deterministic firewall artifacts are present before OS image creation.
- build-android depends on build-lists for the same reason.
- test-firewall depends on build-lists to regenerate and validate firewall rules.
- build-os.sh and build-android.sh both depend on scripts/fetch-latest-kernel.sh to ensure a consistent kernel version across builds.
- system/Makefile is independent of Buildroot but is invoked by higher-level targets for library/service builds and installation.

```mermaid
graph LR
BuildLists["build-lists"] --> Build["build"]
BuildLists --> BuildAndroid["build-android"]
BuildLists --> TestFirewall["test-firewall"]
FetchKernel["fetch-latest-kernel.sh"] --> BuildOS["build-os.sh"]
FetchKernel --> BuildAndroidScript["build-android.sh"]
BuildOS --> ISO["out/prime-os.iso"]
BuildAndroidScript --> AndroidOut["out/android/*"]
BuildDUAL["build-dualboot-image.sh"] --> DualImg["out/android/*-dualboot-prime-os.img"]
SystemMk["system/Makefile"] --> Install["install-system"]
```

**Diagram sources**
- [Makefile:25-53](file://Makefile#L25-L53)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/build-dualboot-image.sh:1-109](file://scripts/build-dualboot-image.sh#L1-L109)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [Makefile:25-53](file://Makefile#L25-L53)

## Performance Considerations
- Parallel compilation: Both build-os.sh and build-android.sh invoke Buildroot with -j$(nproc) to utilize all CPU cores.
- Incremental builds:
  - Buildroot uses O= build directories to keep separate configurations and outputs per target.
  - system/Makefile uses stamp files (.libs-stamp) to avoid rebuilding unchanged libraries.
  - scripts/fetch-latest-kernel.sh caches downloaded kernel tarballs in out/downloads.
- Avoid unnecessary work:
  - build-lists only regenerates when inputs change.
  - build-dualboot-image.sh skips busybox linking if not available.
- Optimize toolchain selection:
  - Use a proper cross-compiler for ARM64 builds (aarch64-linux-gnu-gcc) to avoid rework.
  - Ensure ccache or similar is installed to speed up repeated compilations.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Missing tools:
  - build-dualboot-image.sh requires unpack_bootimg, mkbootimg, aarch64-linux-gnu-gcc, cpio, gzip. If any are missing, the script exits early with an error message.
- Network issues:
  - scripts/fetch-latest-kernel.sh relies on kernel.org; failures will abort the build. Verify connectivity and DNS.
- Buildroot download/cache:
  - If Buildroot extraction fails, remove the corrupted tarball in out/ and rerun.
- Firewall validation:
  - tests/test-firewall.sh checks for forbidden forward-zone entries and asserts expected entries in generated files. If assertions fail, review firewall/lists/build-lists.sh and etc/prime-firewall.conf.
- System tests:
  - tests/test-system.sh requires a C compiler. If absent, it skips gracefully. Otherwise, it builds and validates primed, prime-ctl, and prime-dnsguard. Review logs in the temporary work directory printed during failure.
- Debugging failed builds:
  - Enable verbose output by running make with shell commands directly (e.g., bash scripts/build-os.sh) to see intermediate steps.
  - Inspect out/build/.config after injection to confirm kernel version and options.
  - For dual-boot issues, inspect out/dualboot-work/boot-info.txt and the generated ramdisk contents.

**Section sources**
- [scripts/build-dualboot-image.sh:19-24](file://scripts/build-dualboot-image.sh#L19-L24)
- [scripts/fetch-latest-kernel.sh:19-25](file://scripts/fetch-latest-kernel.sh#L19-L25)
- [tests/test-firewall.sh:17-29](file://tests/test-firewall.sh#L17-L29)
- [tests/test-system.sh:12-15](file://tests/test-system.sh#L12-L15)

## Conclusion
The Prime Harmattan OS build system provides a cohesive set of make targets that integrate kernel resolution, firewall list generation, Buildroot-based image creation for x86_64 and ARM64, dual-boot repacking, system library/service builds, testing, and cleanup. Understanding the dependency chain and script responsibilities enables reliable, repeatable builds and effective troubleshooting.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Examples of Custom Build Targets
- Add a new target to the top-level Makefile that depends on build-lists and invokes a custom script.
- Example pattern:
  - Define a target that calls a script in scripts/ and passes parameters like ARCH or CONFIG.
  - Ensure the script sources config/prime-os.conf for consistent settings.
  - Use out/ subdirectories to isolate artifacts per target.

[No sources needed since this section provides general guidance]

### Conditional Compilation Flags
- system/Makefile supports CC, CFLAGS, LDFLAGS overrides for cross-compilation.
- Pass flags via environment variables when invoking make:
  - make CC=aarch64-linux-gnu-gcc CFLAGS="-O2 -g" LDFLAGS="-static"
- For Buildroot invocations, pass additional options through the scripts or modify the relevant defconfig.

**Section sources**
- [system/Makefile:10-24](file://system/Makefile#L10-L24)

### Incremental Build Optimization
- Keep out/ directories intact to leverage Buildroot’s O= build trees.
- Preserve out/downloads/kernel tarballs to avoid re-downloads.
- Use system/Makefile stamp files to skip library rebuilds.
- Avoid deleting out/buildroot-*/ unless a full rebuild is required.

**Section sources**
- [scripts/build-os.sh:9-13](file://scripts/build-os.sh#L9-L13)
- [scripts/build-android.sh:9-13](file://scripts/build-android.sh#L9-L13)
- [system/Makefile:32-52](file://system/Makefile#L32-L52)