# Buildroot Configuration & External Tree

<cite>
**Referenced Files in This Document**
- [external.desc](file://buildroot/external.desc)
- [external.mk](file://buildroot/external.mk)
- [Config.in](file://buildroot/Config.in)
- [prime-system Config.in](file://buildroot/package/prime-system/Config.in)
- [prime-system.mk](file://buildroot/package/prime-system/prime-system.mk)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [post-image.sh](file://buildroot/board/prime-os/post-image.sh)
- [post-image-android.sh](file://buildroot/board/prime-os/post-image-android.sh)
- [grub.cfg](file://buildroot/board/prime-os/grub.cfg)
- [prime-os.conf](file://config/prime-os.conf)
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
This document explains how the project integrates with Buildroot as an external tree, defines its configuration options, and packages the Prime OS system components. It covers:
- The buildroot directory layout and how Buildroot discovers external packages
- The prime-system package definition and build rules
- Post-build customization via post-build hooks
- Root filesystem overlay usage
- Post-image processing for ISO and Android boot images
- Practical examples for adding new packages, configuring builds, and customizing the rootfs
- Common patterns, troubleshooting tips, and performance guidance

## Project Structure
The Buildroot integration lives under buildroot/. Key elements include:
- An external tree descriptor and Makefile that auto-discovers package definitions
- A top-level menu config that sources package-specific configs
- A package definition for prime-system
- Board-specific post-build and post-image hooks
- A rootfs overlay for static files such as systemd units and resolv.conf

```mermaid
graph TB
BR["Buildroot"] --> EXT["External Tree<br/>buildroot/"]
EXT --> DESC["external.desc"]
EXT --> MK["external.mk"]
EXT --> CFG["Config.in"]
EXT --> PKG["package/prime-system/*"]
EXT --> BOARD["board/prime-os/*"]
BOARD --> PB["post-build.sh"]
BOARD --> PI["post-image.sh"]
BOARD --> PIA["post-image-android.sh"]
BOARD --> RO["rootfs-overlay/etc/*"]
PKG --> PCFG["Config.in"]
PKG --> PMK["prime-system.mk"]
```

**Diagram sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)

## Core Components
- External tree metadata and discovery
  - external.desc declares the external tree name and description
  - external.mk includes all package/*.mk files under the external tree path
- Top-level configuration menu
  - Config.in adds a “Prime OS Customizations” menu and sources package configs
  - Defines PRIME_FIREWALL and PRIME_SHELL options that select underlying packages
- prime-system package
  - Config.in exposes BR2_PACKAGE_PRIME_SYSTEM
  - prime-system.mk builds and installs shared libraries, daemons, clients, and services from the sibling system/ directory

**Section sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)

## Architecture Overview
The Buildroot external tree integrates with the main Buildroot build by:
- Declaring itself as an external tree
- Auto-discovering package definitions
- Providing board-specific post-build and post-image hooks to customize the target rootfs and produce final images

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant BR as "Buildroot"
participant EXT as "External Tree"
participant PKG as "prime-system Package"
participant HOOKS as "Board Hooks"
participant OUT as "Output Artifacts"
Dev->>BR : Configure and build
BR->>EXT : Load external.desc and external.mk
EXT-->>BR : Discover package/*.mk
BR->>PKG : Evaluate BR2_PACKAGE_PRIME_SYSTEM
PKG-->>BR : Build and install to TARGET_DIR
BR->>HOOKS : Run post-build.sh
HOOKS-->>OUT : Customize rootfs (firewall, UI, services)
BR->>HOOKS : Run post-image.sh / post-image-android.sh
HOOKS-->>OUT : Produce ISO or Android boot image
```

**Diagram sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Detailed Component Analysis

### Buildroot External Tree Setup
- external.desc
  - Declares the external tree name and human-readable description
- external.mk
  - Uses wildcard inclusion to discover all package subdirectories’ .mk files
- Config.in
  - Adds a menu entry and sources package-specific Config.in files
  - Defines feature toggles that select dependencies

```mermaid
flowchart TD
Start(["Buildroot starts"]) --> ReadDesc["Read external.desc"]
ReadDesc --> IncludeMK["Include external.mk"]
IncludeMK --> ScanPkgs["Scan package/*/*.mk"]
ScanPkgs --> SourceCfg["Source Config.in"]
SourceCfg --> Menu["Show 'Prime OS Customizations'"]
Menu --> End(["Ready for configuration"])
```

**Diagram sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)

**Section sources**
- [external.desc:1-3](file://buildroot/external.desc#L1-L3)
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)

### prime-system Package Definition
- Config.in
  - Exposes BR2_PACKAGE_PRIME_SYSTEM
  - Describes what is built and installed (libraries, daemon, client, service, systemd units, runtime directories)
- prime-system.mk
  - Sets version, site, license
  - Builds using the repository’s Makefile with cross-compilation variables
  - Installs into TARGET_DIR with PREFIX=/usr

```mermaid
classDiagram
class PrimeSystemPackage {
+string VERSION
+string SITE
+string METHOD
+string LICENSE
+build()
+install()
}
class GenericPackage {
+eval()
}
PrimeSystemPackage --> GenericPackage : "uses"
```

**Diagram sources**
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)

**Section sources**
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)
- [prime-system.mk:1-31](file://buildroot/package/prime-system/prime-system.mk#L1-L31)

### Post-Build Hook: post-build.sh
Purpose: Customize the target rootfs after Buildroot finishes building packages.

Key responsibilities:
- Install Prime Firewall binaries, configuration, nftables rules, and Unbound configuration
- Generate blocklists into the target
- Optionally download ICANN root hints if curl is available
- Install Prime Shell UI assets and Android runtime tools
- Copy device profiles, permissions, sandbox config, sysctl hardening, and helper binaries
- Enable systemd units for firewall and UI; enable primed and prime-dnsguard if present
- Place AI model artifacts into sdcard/PrimeOS/models when available
- Lock resolv.conf against DHCP overwrite

```mermaid
flowchart TD
Entry(["post-build.sh"]) --> PrepDirs["Create directories"]
PrepDirs --> InstallFW["Install firewall binaries/config/lists"]
InstallFW --> GenLists["Generate blocklists"]
GenLists --> FetchHints{"curl available?"}
FetchHints --> |Yes| DownloadRootHints["Download named.root"]
FetchHints --> |No| SkipHints["Skip"]
DownloadRootHints --> InstallUI["Install Prime Shell & Android tools"]
SkipHints --> InstallUI
InstallUI --> InstallSys["Copy device profiles, permissions, sysctl, helpers"]
InstallSys --> EnableUnits["Enable systemd units"]
EnableUnits --> Models{"Models present?"}
Models --> |Yes| CopyModels["Copy models to sdcard/PrimeOS/models"]
Models --> |No| WarnModels["Warn about missing models"]
CopyModels --> LockResolv["Lock resolv.conf"]
WarnModels --> LockResolv
LockResolv --> Exit(["Done"])
```

**Diagram sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Root Filesystem Overlay
- Location: buildroot/board/prime-os/rootfs-overlay/etc
- Purpose: Provide static files that should be present on the target rootfs before post-build runs
- Current contents include:
  - systemd unit files for prime-firewall.service and prime-ui.service
  - resolv.conf

Usage pattern:
- Place files under rootfs-overlay following the target filesystem layout
- Buildroot merges these files into the target rootfs prior to running post-build hooks

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

### Post-Image Hooks
- post-image.sh
  - Copies rootfs.iso9660 to out/prime-os.iso if present
- post-image-android.sh
  - Copies kernel, initramfs, and optional rootfs.ext4 to out/android
  - Optionally creates an Android boot image using mkbootimg with configurable header version and cmdline
  - Supports passing a device-specific DTB via PRIME_DEVICE_DTB

```mermaid
flowchart TD
Start(["Post-image hook"]) --> CheckISO{"rootfs.iso9660 exists?"}
CheckISO --> |Yes| CopyISO["Copy to out/prime-os.iso"]
CheckISO --> |No| SkipISO["Skip ISO"]
CopyISO --> Done(["Done"])
SkipISO --> Done
StartA(["Android post-image"]) --> CopyArtifacts["Copy kernel/initramfs/rootfs"]
CopyArtifacts --> CheckMkbootimg{"mkbootimg available?"}
CheckMkbootimg --> |Yes| BuildBootImg["Build boot-prime-os.img"]
CheckMkbootimg --> |No| Fallback["Leave raw artifacts"]
BuildBootImg --> DoneA(["Done"])
Fallback --> DoneA
```

**Diagram sources**
- [post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

**Section sources**
- [post-image.sh:1-16](file://buildroot/board/prime-os/post-image.sh#L1-L16)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

### Example: Adding a New Package to the External Tree
Steps:
1. Create a new package directory under buildroot/package/<your-package>/
2. Add a Config.in defining a BR2_PACKAGE_ option and selecting dependencies
3. Add a <your-package>.mk file that sets version, site, license, and build/install commands
4. Ensure external.mk will pick it up automatically (it includes all package/*/*.mk)
5. If needed, add files to board/prime-os/rootfs-overlay/ to place them in the rootfs
6. Use post-build.sh to perform any additional runtime setup

Guidance:
- Keep package names consistent with BR2_PACKAGE_<NAME>
- Use $(TARGET_CC), $(TARGET_CFLAGS), $(TARGET_LDFLAGS) for cross-compilation
- Install to $(TARGET_DIR) with appropriate PREFIX

[No sources needed since this section provides general guidance]

### Example: Configuring Build Options
- Toggle features via the “Prime OS Customizations” menu:
  - BR2_PACKAGE_PRIME_FIREWALL enables firewall-related packages
  - BR2_PACKAGE_PRIME_SHELL enables the Qt6/QML shell
- Global build/runtime settings are defined in config/prime-os.conf:
  - OS identity, architecture, kernel channel and fragment
  - Buildroot version
  - Default firewall mode and DNS resolver settings
  - UI shell and style

Practical steps:
- Select desired options in the Buildroot menuconfig
- Verify selections propagate to generated .config
- Confirm that selected packages appear in the dependency graph

**Section sources**
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [prime-os.conf:1-24](file://config/prime-os.conf#L1-L24)

### Example: Customizing the Root Filesystem
- Use rootfs-overlay to ship static files (e.g., systemd units, resolv.conf)
- Use post-build.sh to:
  - Install binaries and configs
  - Generate data files (blocklists)
  - Enable systemd units
  - Place optional content (AI models) into the target
- For persistent changes across rebuilds, prefer overlay or post-build logic over manual edits

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Dependency Analysis
- External tree discovery
  - external.mk scans package/*/*.mk and includes them
- Package selection
  - Config.in sources package/prime-system/Config.in
  - BR2_PACKAGE_PRIME_SYSTEM controls whether prime-system is built
- Feature toggles
  - BR2_PACKAGE_PRIME_FIREWALL selects nftables and unbound
  - BR2_PACKAGE_PRIME_SHELL selects qt6base and qt6declarative
- Runtime enabling
  - post-build.sh enables systemd units for firewall, UI, primed, and prime-dnsguard

```mermaid
graph LR
EXT["external.mk"] --> PKGS["package/*/*.mk"]
CFG["Config.in"] --> PS["package/prime-system/Config.in"]
PS --> PRIME["BR2_PACKAGE_PRIME_SYSTEM"]
CFG --> FW["BR2_PACKAGE_PRIME_FIREWALL"]
CFG --> SHELL["BR2_PACKAGE_PRIME_SHELL"]
FW --> NFT["BR2_PACKAGE_NFTABLES"]
FW --> UNB["BR2_PACKAGE_UNBOUND"]
SHELL --> QT6B["BR2_PACKAGE_QT6BASE"]
SHELL --> QT6D["BR2_PACKAGE_QT6DECLARATIVE"]
```

**Diagram sources**
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)

**Section sources**
- [external.mk:1-3](file://buildroot/external.mk#L1-L3)
- [Config.in:1-23](file://buildroot/Config.in#L1-L23)
- [prime-system Config.in:1-9](file://buildroot/package/prime-system/Config.in#L1-L9)

## Performance Considerations
- Incremental builds
  - Keep source trees clean; avoid unnecessary reconfiguration
  - Reuse toolchain and downloaded sources where possible
- Parallelism
  - Use parallel make jobs to speed up compilation
- Network operations
  - Avoid repeated downloads by caching sources and mirrors
  - In post-build.sh, network-dependent steps (like downloading root hints) are guarded and non-fatal
- Image generation
  - Only generate ISO or Android boot image when needed
  - Pre-generate large assets (models, lists) once and reuse

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing prime-system services
  - Symptom: post-build warns that primed.service or prime-dnsguard.service is missing
  - Resolution: Ensure BR2_PACKAGE_PRIME_SYSTEM=y so those units are installed
- Optional model files not found
  - Symptom: warnings about missing Phi-4-mini-instruct or Ministral models
  - Resolution: Place the expected .gguf files in the referenced paths or adjust post-build logic
- Android boot image not created
  - Symptom: message indicating mkbootimg is not installed
  - Resolution: Install mkbootimg or rely on raw kernel/initramfs artifacts
- resolv.conf overwritten
  - Symptom: DNS settings revert after boot
  - Resolution: post-build.sh locks resolv.conf; ensure the hook runs successfully

**Section sources**
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [post-image-android.sh:1-42](file://buildroot/board/prime-os/post-image-android.sh#L1-L42)

## Conclusion
The Buildroot external tree cleanly integrates Prime OS components:
- External metadata and auto-discovery simplify package management
- The prime-system package encapsulates core libraries and services
- Post-build hooks provide robust rootfs customization and service enablement
- Post-image hooks produce both ISO and Android boot artifacts
Following the patterns here makes it straightforward to add packages, configure features, and tailor the root filesystem while maintaining a reproducible build.