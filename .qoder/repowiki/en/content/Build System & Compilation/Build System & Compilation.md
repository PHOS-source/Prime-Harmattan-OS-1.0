# Build System & Compilation

<cite>
**Referenced Files in This Document**
- [Makefile](file://Makefile)
- [config/prime-os.conf](file://config/prime-os.conf)
- [scripts/build-os.sh](file://scripts/build-os.sh)
- [scripts/build-android.sh](file://scripts/build-android.sh)
- [scripts/fetch-latest-kernel.sh](file://scripts/fetch-latest-kernel.sh)
- [buildroot/external.desc](file://buildroot/external.desc)
- [buildroot/external.mk](file://buildroot/external.mk)
- [buildroot/package/prime-system/Config.in](file://buildroot/package/prime-system/Config.in)
- [buildroot/package/prime-system/prime-system.mk](file://buildroot/package/prime-system/prime-system.mk)
- [buildroot/configs/prime_os_x86_64_defconfig](file://buildroot/configs/prime_os_x86_64_defconfig)
- [buildroot/configs/prime_os_arm64_android_defconfig](file://buildroot/configs/prime_os_arm64_android_defconfig)
- [buildroot/board/prime-os/post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [config/kernel/prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [config/kernel/prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
- [system/Makefile](file://system/Makefile)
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

## Introduction
This document explains the Prime Harmattan OS build system, focusing on the Buildroot external tree configuration, kernel compilation with fragmentation support for x86_64 and ARM64 targets, cross-compilation setup, package definitions, post-build hooks, rootfs overlays, top-level Makefile targets, configuration management, dependency resolution, incremental builds, CI/CD integration, automated testing, and distribution packaging.

## Project Structure
The build system is centered around a top-level Makefile that delegates to scripts which orchestrate Buildroot, kernel downloads, and target-specific configurations. The Buildroot external tree provides custom packages, defconfigs, overlays, and post-build hooks. Kernel configuration fragments apply security, networking, graphics, storage, and performance options per architecture.

```mermaid
graph TB
A["Top-level Makefile"] --> B["scripts/build-os.sh"]
A --> C["scripts/build-android.sh"]
B --> D["scripts/fetch-latest-kernel.sh"]
B --> E["Buildroot x86_64 defconfig"]
C --> F["Buildroot ARM64 Android defconfig"]
E --> G["Kernel fragment: prime-x86_64.fragment"]
F --> H["Kernel fragment: prime-arm64-android.fragment"]
E --> I["post-build.sh hook"]
F --> I
I --> J["RootFS overlay"]
E --> K["Package: prime-system"]
F --> K
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

## Core Components
- Top-level Makefile: Provides high-level targets such as build, build-android, system, install-system, test-system, test-firewall, run, clean, fetch-kernel, and build-lists. It delegates to scripts and sub-makefiles.
- Global configuration: config/prime-os.conf defines OS identity, kernel channel, kernel fragment path, Buildroot version, firewall defaults, and UI shell/style.
- Buildroot external tree: buildroot/external.desc and buildroot/external.mk register the PRIME_OS external tree and include all package makefiles under buildroot/package/.
- Defconfigs: buildroot/configs/prime_os_x86_64_defconfig and buildroot/configs/prime_os_arm64_android_defconfig configure toolchain, kernel, packages, overlays, and post-build hooks.
- Kernel fragments: config/kernel/prime-x86_64.fragment and config/kernel/prime-arm64-android.fragment add security, networking, graphics, storage, and performance options.
- Post-build hook: buildroot/board/prime-os/post-build.sh installs Prime Firewall, UI assets, Android runtime tools, services, and device profiles into the target rootfs.
- Package definition: buildroot/package/prime-system/Config.in and prime-system.mk define the prime-system package, building shared libraries and services via system/Makefile.
- System layer build: system/Makefile compiles libprime-* libraries, primed daemon, prime-ctl client, prime-dnsguard service, and related artifacts.

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [buildroot/external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [buildroot/external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/package/prime-system/Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

## Architecture Overview
The build flow integrates kernel fetching, Buildroot configuration injection, package building, and post-build customization.

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant MK as "Top-level Makefile"
participant BO as "scripts/build-os.sh"
participant FL as "scripts/fetch-latest-kernel.sh"
participant BR as "Buildroot"
participant PKG as "prime-system package"
participant SYS as "system/Makefile"
participant PB as "post-build.sh"
Dev->>MK : make build
MK->>BO : bash scripts/build-os.sh
BO->>FL : fetch latest stable kernel
FL-->>BO : latest-kernel.version
BO->>BR : configure with prime_os_x86_64_defconfig + BR2_EXTERNAL
BO->>BR : inject kernel version into .config
BO->>BR : make -j(nproc)
BR->>PKG : build prime-system
PKG->>SYS : make CC/TARGET_CC etc.
SYS-->>PKG : libs and binaries
BR->>PB : run post-build hook
PB-->>BR : install firewall, UI, services, overlays
BR-->>Dev : ISO or Android image artifacts
```

**Diagram sources**
- [Makefile:40-44](file://Makefile#L40-L44)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Detailed Component Analysis

### Top-level Makefile Targets
- build: Prepares firewall lists and invokes scripts/build-os.sh to produce an x86_64 ISO.
- build-android: Prepares firewall lists and invokes scripts/build-android.sh to produce ARM64 Android artifacts.
- system: Builds Prime OS system libraries and services by invoking system/Makefile.
- install-system: Installs built system components into /usr (requires root).
- test-system: Runs tests for primed and DNS guard using tests/test-system.sh.
- test-firewall: Validates Unbound and nftables rules via tests/test-firewall.sh.
- run: Boots the generated ISO in QEMU.
- clean: Removes out/ directory artifacts.
- fetch-kernel: Resolves and downloads the latest stable Linux kernel from kernel.org.
- build-lists: Compiles Prime Firewall domain and CIDR blocklists.

```mermaid
flowchart TD
Start(["make target"]) --> CheckTarget{"Which target?"}
CheckTarget --> |build| BuildOS["scripts/build-os.sh"]
CheckTarget --> |build-android| BuildAndroid["scripts/build-android.sh"]
CheckTarget --> |system| SysBuild["system/Makefile"]
CheckTarget --> |install-system| SysInstall["system/Makefile install"]
CheckTarget --> |test-system| TestSys["tests/test-system.sh"]
CheckTarget --> |test-firewall| TestFW["tests/test-firewall.sh"]
CheckTarget --> |run| RunQEMU["scripts/run-qemu.sh"]
CheckTarget --> |clean| CleanOut["rm -rf out/"]
BuildOS --> Done(["ISO artifact"])
BuildAndroid --> DoneA(["Android artifacts"])
SysBuild --> DoneS(["Libraries and services"])
SysInstall --> DoneI["Installed under /usr"]
TestSys --> DoneT["Test results"]
TestFW --> DoneF["Firewall validation"]
RunQEMU --> DoneQ["QEMU boot"]
CleanOut --> DoneC["Clean state"]
```

**Diagram sources**
- [Makefile:1-57](file://Makefile#L1-L57)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

**Section sources**
- [Makefile:1-57](file://Makefile#L1-L57)

### Buildroot External Tree Configuration
- external.desc declares the external tree name and description.
- external.mk includes all package makefiles under buildroot/package/*.mk.
- Defconfigs set architecture, init system, toolchain, kernel source/version, kernel fragments, packages, overlays, and post-build hooks.
- RootFS overlay path and post-build/post-image scripts are configured per defconfig.

```mermaid
classDiagram
class ExternalDesc {
+name : "PRIME_OS"
+desc : "Prime Harmattan OS description"
}
class ExternalMk {
+include_package_makefiles()
}
class X86Defconfig {
+BR2_x86_64=y
+BR2_LINUX_KERNEL_USE_ARCH_DEFAULT_CONFIG=y
+BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES="prime-x86_64.fragment"
+BR2_ROOTFS_OVERLAY="..."
+BR2_ROOTFS_POST_BUILD_SCRIPT="post-build.sh"
+BR2_ROOTFS_POST_IMAGE_SCRIPT="post-image.sh"
}
class Arm64Defconfig {
+BR2_aarch64=y
+BR2_LINUX_KERNEL_USE_ARCH_DEFAULT_CONFIG=y
+BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES="prime-arm64-android.fragment"
+BR2_TARGET_ROOTFS_CPIO=y
+BR2_TARGET_ROOTFS_EXT2=y
+BR2_ROOTFS_OVERLAY="..."
+BR2_ROOTFS_POST_BUILD_SCRIPT="post-build.sh"
+BR2_ROOTFS_POST_IMAGE_SCRIPT="post-image-android.sh"
}
ExternalDesc --> ExternalMk : "declares"
ExternalMk --> X86Defconfig : "used by"
ExternalMk --> Arm64Defconfig : "used by"
```

**Diagram sources**
- [buildroot/external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [buildroot/external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)

**Section sources**
- [buildroot/external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [buildroot/external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)

### Kernel Compilation Process with Fragmentation Support
- Kernel version resolution: scripts/fetch-latest-kernel.sh queries kernel.org, writes latest version to out/latest-kernel.version, and caches tarball in out/downloads.
- Version injection: scripts/build-os.sh and scripts/build-android.sh update BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE in .config and re-run olddefconfig.
- Fragment application: defconfigs reference architecture-specific fragments that enable security hardening, networking (nftables), graphics (DRM/KMS/FB), storage (NVMe/SATA/UFS), performance tuning (zRAM, BBR, PREEMPT), and Android container features.

```mermaid
flowchart TD
FetchStart(["Fetch kernel"]) --> Resolve["Query kernel.org releases.json"]
Resolve --> WriteVersion["Write latest-kernel.version"]
WriteVersion --> CacheTarball["Cache linux-VERSION.tar.xz"]
CacheTarball --> Inject["Inject BR2_LINUX_KERNEL_CUSTOM_VERSION_VALUE"]
Inject --> Olddefconfig["Run olddefconfig"]
Olddefconfig --> ApplyFragment["Apply kernel fragment files"]
ApplyFragment --> CompileKernel["Compile kernel and modules"]
CompileKernel --> OutputKernel["Output kernel artifacts"]
```

**Diagram sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Cross-Compilation Setup
- Toolchain selection: Both defconfigs use BR2_TOOLCHAIN_BUILDROOT_GLIBC and BR2_TOOLCHAIN_BUILDROOT_CXX.
- Target environment: The prime-system package passes TARGET_CC, TARGET_CFLAGS, and TARGET_LDFLAGS to system/Makefile via $(TARGET_MAKE_ENV).
- Architecture differences: x86_64 defconfig enables GRUB2 EFI and ISO output; ARM64 Android defconfig enables Image.gz, CPIO, and ext2 rootfs for Android packaging.

```mermaid
graph LR
BR["Buildroot Toolchain"] --> PKG["prime-system package"]
PKG --> SYS["system/Makefile"]
SYS --> LIBS["libprime-*.so"]
SYS --> BINARIES["primed, prime-ctl, prime-dnsguard, prime-drivers"]
BR --> KERNEL["Linux Kernel"]
BR --> ROOTFS["RootFS Overlay + Post-Build"]
```

**Diagram sources**
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

### Package Definition System in buildroot/package/prime-system/
- Config.in defines BR2_PACKAGE_PRIME_SYSTEM, enabling the package and describing its contents.
- prime-system.mk sets version, site, license, and build/install commands that invoke system/Makefile with cross-compilation variables.
- system/Makefile compiles shared libraries and binaries, installs headers, systemd units, sysusers/tmpfiles entries, and voice/runtime assets.

```mermaid
classDiagram
class ConfigIn {
+BR2_PACKAGE_PRIME_SYSTEM : bool
+help : "Builds libprime-* and services"
}
class PrimeSystemMk {
+PRIME_SYSTEM_VERSION
+PRIME_SYSTEM_SITE
+PRIME_SYSTEM_BUILD_CMDS
+PRIME_SYSTEM_INSTALL_TARGET_CMDS
}
class SystemMakefile {
+CC/CFLAGS/LDFLAGS
+libs
+binaries
+install
}
ConfigIn --> PrimeSystemMk : "enables"
PrimeSystemMk --> SystemMakefile : "invokes"
```

**Diagram sources**
- [buildroot/package/prime-system/Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [buildroot/package/prime-system/Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

### Post-Build Hooks for System Customization
- post-build.sh installs Prime Firewall binaries, configs, and generated lists into the target rootfs.
- It copies UI assets, Android runtime tools, device profiles, permissions, sandbox config, and sysctl hardening.
- It enables systemd units for prime-firewall and prime-ui, and links primed and prime-dnsguard if present.
- It optionally installs AI model files and locks resolv.conf against DHCP overwrite.

```mermaid
flowchart TD
HookStart(["post-build.sh"]) --> CreateDirs["Create directories"]
CreateDirs --> InstallFW["Install firewall binaries and configs"]
InstallFW --> GenLists["Generate blocklists"]
GenLists --> CopyUI["Copy UI assets and tools"]
CopyUI --> EnableUnits["Enable systemd units"]
EnableUnits --> InstallModels["Install AI models (optional)"]
InstallModels --> LockResolv["Lock resolv.conf"]
LockResolv --> HookEnd(["Hook complete"])
```

**Diagram sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

**Section sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### RootFS Overlay Mechanisms
- Defconfigs set BR2_ROOTFS_OVERLAY to point at board/prime-os/rootfs-overlay.
- Overlay files provide base system files such as systemd unit templates and resolv.conf.
- post-build.sh augments the overlay with additional files and services.

```mermaid
graph TB
Overlay["rootfs-overlay/etc/systemd/system/*"] --> RootFS["Target RootFS"]
PostBuild["post-build.sh"] --> RootFS
Defconfig["BR2_ROOTFS_OVERLAY"] --> Overlay
```

**Diagram sources**
- [buildroot/configs/prime_os_x86_64_defconfig:58-62](file://buildroot/configs/prime_os_x86_64_defconfig#L58-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:58-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L58-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

**Section sources**
- [buildroot/configs/prime_os_x86_64_defconfig:58-62](file://buildroot/configs/prime_os_x86_64_defconfig#L58-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:58-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L58-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Configuration Management through config/prime-os.conf and Kernel Fragments
- prime-os.conf centralizes OS metadata, kernel channel, kernel fragment path, Buildroot version, firewall defaults, and UI settings.
- Kernel fragments encapsulate per-architecture feature sets, ensuring consistent security and performance across builds.

```mermaid
graph LR
Conf["config/prime-os.conf"] --> BuildOS["scripts/build-os.sh"]
Conf --> BuildAndroid["scripts/build-android.sh"]
FragX["kernel/prime-x86_64.fragment"] --> BRX["x86_64 defconfig"]
FragA["kernel/prime-arm64-android.fragment"] --> BRA["ARM64 defconfig"]
```

**Diagram sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [scripts/build-os.sh:1-42](file://scripts/build-os.sh#L1-L42)
- [scripts/build-android.sh:1-37](file://scripts/build-android.sh#L1-L37)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

**Section sources**
- [config/prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)

### Dependency Resolution and Incremental Build Optimization
- Dependency resolution: Buildroot resolves packages based on defconfig selections (e.g., nftables, unbound, qt6, mesa3d). The prime-system package depends on system/Makefile outputs.
- Incremental optimization: system/Makefile uses stamps and per-library build rules to avoid rebuilding unchanged sources. Buildroot’s O= directory isolates per-target builds, and olddefconfig minimizes config churn. Parallelism is enabled via -j$(nproc).

```mermaid
flowchart TD
Defconfig["Defconfig selections"] --> Deps["Resolve dependencies"]
Deps --> Buildroot["Buildroot build graph"]
Buildroot --> PrimePkg["prime-system package"]
PrimePkg --> SysMake["system/Makefile"]
SysMake --> Stamps["Incremental stamps"]
Stamps --> Artifacts["Libraries and binaries"]
Buildroot -.-> Kernel["Kernel compile with fragments"]
Buildroot -.-> RootFS["RootFS + overlays + hooks"]
```

**Diagram sources**
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/package/prime-system/prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

### Automated Testing During Build
- test-system.sh builds the system layer, starts primed, validates protocol responses, checks DNS guard behavior, and ensures cleanup.
- test-firewall.sh generates blocklists, verifies Unbound and nftables outputs, and optionally syntax-checks nftables rules.

```mermaid
sequenceDiagram
participant T as "tests/test-system.sh"
participant S as "system/Makefile"
participant P as "primed"
participant D as "prime-dnsguard"
T->>S : make all
S-->>T : libs and binaries
T->>P : start with socket and config
T->>P : query status/sysinfo/events
T->>D : run with resolv.conf and config
D-->>T : verify loopback resolver
T->>P : shutdown and cleanup
```

**Diagram sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [system/Makefile:1-128](file://system/Makefile#L1-L128)

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Distribution Packaging Processes
- x86_64 packaging: defconfig enables GRUB2 EFI and ISO9660 hybrid images, producing a bootable ISO.
- ARM64 Android packaging: defconfig produces Image.gz, CPIO initramfs, and ext2 rootfs suitable for Android boot.img packaging.
- Post-image scripts: x86_64 uses post-image.sh; ARM64 Android uses post-image-android.sh to finalize artifacts.

```mermaid
graph TB
X86["x86_64 defconfig"] --> GRUB["GRUB2 EFI"]
X86 --> ISO["ISO9660 Hybrid"]
X86 --> PostImgX["post-image.sh"]
ARM["ARM64 Android defconfig"] --> IMG["Image.gz"]
ARM --> CPIO["CPIO initramfs"]
ARM --> EXT2["ext2 rootfs"]
ARM --> PostImgA["post-image-android.sh"]
```

**Diagram sources**
- [buildroot/configs/prime_os_x86_64_defconfig:50-62](file://buildroot/configs/prime_os_x86_64_defconfig#L50-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:51-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L51-L62)

**Section sources**
- [buildroot/configs/prime_os_x86_64_defconfig:50-62](file://buildroot/configs/prime_os_x86_64_defconfig#L50-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:51-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L51-L62)

## Dependency Analysis
Key dependencies include:
- Kernel fragments for security, networking, graphics, storage, and performance.
- Buildroot packages: nftables, unbound, ca-certificates, curl, iproute2, mesa3d, wayland, qt6, dejavu.
- System layer libraries and services built via system/Makefile.
- Post-build hook dependencies: firewall lists generator, UI assets, Android runtime tools, systemd units.

```mermaid
graph TB
KernelFrag["Kernel fragments"] --> Kernel["Linux Kernel"]
DefX["x86_64 defconfig"] --> PkgX["Packages (nftables, unbound, qt6, mesa3d)"]
DefA["ARM64 Android defconfig"] --> PkgA["Packages (nftables, unbound, wpa_supplicant, iw)"]
PkgX --> RootFS["RootFS"]
PkgA --> RootFS
RootFS --> PostBuild["post-build.sh"]
PostBuild --> Artifacts["Final images"]
```

**Diagram sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

**Section sources**
- [config/kernel/prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [config/kernel/prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [buildroot/configs/prime_os_x86_64_defconfig:1-62](file://buildroot/configs/prime_os_x86_64_defconfig#L1-L62)
- [buildroot/configs/prime_os_arm64_android_defconfig:1-62](file://buildroot/configs/prime_os_arm64_android_defconfig#L1-L62)
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Performance Considerations
- Parallel builds: Use -j$(nproc) in Buildroot invocations to maximize throughput.
- Kernel tuning: Fragments enable PREEMPT, NO_HZ_IDLE, zRAM, BBR, and transparent huge pages for responsiveness and memory efficiency.
- Storage: NVMe, SATA, UFS, and F2FS compression reduce latency and improve throughput.
- Graphics: DRM/KMS and framebuffer/console options ensure efficient display paths for Wayland/QML UI.
- Incremental builds: system/Makefile stamps and per-library rules minimize rebuild time; Buildroot O= directories isolate per-target builds.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing C compiler: tests/test-system.sh skips when cc is unavailable; install a Linux toolchain or set CC explicitly.
- Kernel download failures: scripts/fetch-latest-kernel.sh requires network access; ensure connectivity and retry.
- Firewall list generation errors: tests/test-firewall.sh validates generated files; check network and list sources.
- Service unit missing warnings: post-build.sh warns if BR2_PACKAGE_PRIME_SYSTEM is not enabled; ensure the package is selected in defconfig.
- ISO or Android artifacts not found: verify defconfig outputs and post-image scripts; confirm O= directories and build completion logs.

**Section sources**
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [scripts/fetch-latest-kernel.sh:1-35](file://scripts/fetch-latest-kernel.sh#L1-L35)
- [buildroot/board/prime-os/post-build.sh:54-67](file://buildroot/board/prime-os/post-build.sh#L54-L67)

## Conclusion
The Prime Harmattan OS build system integrates Buildroot external tree configuration, kernel fragmentation, cross-compilation, package definitions, post-build customization, and robust testing. By leveraging defconfigs, kernel fragments, and well-defined hooks, it supports both desktop x86_64 ISO distribution and ARM64 Android phone packaging while maintaining security, performance, and maintainability.

[No sources needed since this section summarizes without analyzing specific files]