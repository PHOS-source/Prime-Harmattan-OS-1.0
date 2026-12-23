# CLI Commands & Management

<cite>
**Referenced Files in This Document**
- [firewall/README.md](file://firewall/README.md)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [firewall/lists/build-lists.sh](file://firewall/lists/build-lists.sh)
- [buildroot/board/prime-os/post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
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
This document provides comprehensive CLI reference documentation for the prime-firewall command-line interface used to manage Prime OS privacy firewall policies, modes, company blocklists, domain allowlisting, domain checks, and firewall reload/rebuild operations. It explains available commands, parameters, return codes, practical usage examples, automation integration patterns, batch operations, and common workflows for monitoring and troubleshooting while preserving privacy protections.

## Project Structure
The prime-firewall tool is installed into the target root filesystem during build and managed by systemd. The configuration, nftables rules, Unbound configuration, and list-building scripts are packaged under the firewall directory and copied to the target at /etc/prime-firewall and related locations.

```mermaid
graph TB
subgraph "Build-time"
A["post-build.sh"] --> B["Install prime-firewall binary<br/>and configs"]
A --> C["Copy lists and build-lists.sh"]
A --> D["Run build-lists.sh to generate artifacts"]
end
subgraph "Target Rootfs"
E["/usr/bin/prime-firewall"]
F["/etc/prime-firewall/prime-firewall.conf"]
G["/etc/prime-firewall/nftables/prime-firewall.nft"]
H["/etc/unbound/unbound.conf"]
I["/etc/prime-firewall/lists/*"]
J["/etc/prime-firewall/generated/*"]
end
K["systemd: prime-firewall.service"] --> E
E --> L["nftables (kernel)"]
E --> M["Unbound (DNS)"]
A --> E
A --> F
A --> G
A --> H
A --> I
A --> J
```

**Diagram sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

**Section sources**
- [buildroot/board/prime-os/post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Core Components
- Command set: status, mode, disable-company, enable-company, allow, check-domain, rebuild, reload
- Configuration file: /etc/prime-firewall/prime-firewall.conf defines PRIME_FW_MODE and per-company toggles
- List builder: firewall/lists/build-lists.sh compiles allowlist, third-party DNS, security threats, and company lists into Unbound and nftables artifacts
- Systemd service: starts on boot with ExecStart=/usr/bin/prime-firewall reload

Key behaviors:
- Modes: strict, balanced, audit, panic
- Company blocklist toggles: BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE
- Zero third-party DNS enforcement via Unbound and nftables
- Operator prompt policy for app packets and third-party DNS requests

**Section sources**
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Architecture Overview
The CLI interacts with two core subsystems:
- Unbound DNS: local recursive resolver configured to avoid third-party DNS; sinkholes domains from blocklists
- nftables kernel firewall: blocks outbound DNS ports, known third-party DNS IPs, and corporate CIDRs based on generated lists

```mermaid
sequenceDiagram
participant User as "Operator"
participant CLI as "prime-firewall"
participant Builder as "build-lists.sh"
participant Unbound as "Unbound DNS"
participant Nft as "nftables"
User->>CLI : "rebuild"
CLI->>Builder : "Compile lists (allowlist, third-party DNS, security threats, companies)"
Builder-->>CLI : "Generated unbound-block.conf and nft-block.nft"
CLI->>Unbound : "Apply unbound-block.conf"
CLI->>Nft : "Load nft-block.nft"
CLI-->>User : "Success or error message"
User->>CLI : "reload"
CLI->>Nft : "Flush and reload nftables ruleset"
CLI->>Unbound : "Reload Unbound config"
CLI-->>User : "Status summary"
```

**Diagram sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Detailed Component Analysis

### Command Reference

#### prime-firewall status
- Purpose: Display current firewall status including active mode, DNS enforcement, and key toggles
- Syntax: `prime-firewall status`
- Parameters: none
- Return codes:
  - 0: Success
  - Non-zero: Failure (e.g., missing config or permissions)
- Example:
  - `prime-firewall status`

Notes:
- Status reflects PRIME_FW_MODE and per-company toggles from /etc/prime-firewall/prime-firewall.conf

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

#### prime-firewall mode <strict|balanced|audit|panic>
- Purpose: Set the firewall operating mode
- Syntax: `prime-firewall mode <mode>`
- Parameters:
  - strict: Every DNS request and packet requires operator approval
  - balanced: Open apps allowed; closed apps ask operator; tracking domains sinkholed in Unbound
  - audit: Open apps allowed and logged; closed apps ask operator; Messages/Mail not auto-allowed
  - panic: Block all DNS and network traffic except loopback
- Return codes:
  - 0: Mode updated successfully
  - Non-zero: Invalid mode or permission error
- Examples:
  - `prime-firewall mode strict`
  - `prime-firewall mode balanced`
  - `prime-firewall mode audit`
  - `prime-firewall mode panic`

Behavioral notes:
- Mode changes affect how the operator prompt behaves and which lists are compiled
- Balanced and audit modes clear corporate IP CIDRs from nftables to reduce blocking impact

**Section sources**
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/build-lists.sh:103-116](file://firewall/lists/build-lists.sh#L103-L116)

#### prime-firewall disable-company <company>
- Purpose: Disable a specific company’s telemetry/tracking blocklist entry
- Syntax: `prime-firewall disable-company <company>`
- Parameters:
  - company: One of google, meta, microsoft, amazon, apple, bytedance
- Return codes:
  - 0: Toggle updated
  - Non-zero: Unknown company or permission error
- Examples:
  - `prime-firewall disable-company apple`
  - `prime-firewall disable-company google`

Behavioral notes:
- Disabling a company updates per-company toggles in /etc/prime-firewall/prime-firewall.conf
- Rebuild may be required to regenerate generated lists

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/etc/prime-firewall.conf:14-20](file://firewall/etc/prime-firewall.conf#L14-L20)

#### prime-firewall enable-company <company>
- Purpose: Enable a specific company’s telemetry/tracking blocklist entry
- Syntax: `prime-firewall enable-company <company>`
- Parameters:
  - company: One of google, meta, microsoft, amazon, apple, bytedance
- Return codes:
  - 0: Toggle updated
  - Non-zero: Unknown company or permission error
- Examples:
  - `prime-firewall enable-company google`

Behavioral notes:
- Enabling a company updates per-company toggles in /etc/prime-firewall/prime-firewall.conf
- Rebuild may be required to regenerate generated lists

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/etc/prime-firewall.conf:14-20](file://firewall/etc/prime-firewall.conf#L14-L20)

#### prime-firewall allow <domain>
- Purpose: Add a domain to the allowlist so it bypasses blocking/sinkholing
- Syntax: `prime-firewall allow <domain>`
- Parameters:
  - domain: Fully qualified domain name to allow
- Return codes:
  - 0: Allowlist updated
  - Non-zero: Permission error or invalid input
- Examples:
  - `prime-firewall allow example.org`

Behavioral notes:
- Allowlist entries are parsed by build-lists.sh and excluded from generated blocklists
- After adding an allowlist entry, run rebuild to apply changes

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/lists/build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)

#### prime-firewall check-domain <domain>
- Purpose: Check whether a domain is blocked or allowed by current lists
- Syntax: `prime-firewall check-domain <domain>`
- Parameters:
  - domain: Fully qualified domain name to check
- Return codes:
  - 0: Domain is allowed or not present in blocklists
  - Non-zero: Domain found in blocklists (blocked)
- Examples:
  - `prime-firewall check-domain analytics.google.com`

Behavioral notes:
- Checks against allowlist and generated blocklists produced by build-lists.sh

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/lists/build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)

#### prime-firewall rebuild
- Purpose: Regenerate Unbound and nftables artifacts from current configuration and lists
- Syntax: `prime-firewall rebuild`
- Parameters: none
- Return codes:
  - 0: Generated files created successfully
  - Non-zero: Build failure (missing inputs or permissions)
- Examples:
  - `prime-firewall rebuild`

Behavioral notes:
- Invokes build-lists.sh to produce unbound-block.conf and nft-block.nft
- Applies allowlist exclusions and mode-specific behavior

**Section sources**
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

#### prime-firewall reload
- Purpose: Reload firewall rules and services without reboot
- Syntax: `prime-firewall reload`
- Parameters: none
- Return codes:
  - 0: Reload successful
  - Non-zero: Error reloading nftables or Unbound
- Examples:
  - `prime-firewall reload`

Behavioral notes:
- Systemd unit uses ExecStart=/usr/bin/prime-firewall reload to start on boot
- Ensures nftables ruleset and Unbound configuration are applied consistently

**Section sources**
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [firewall/README.md:30-42](file://firewall/README.md#L30-L42)

### Automation Scripts Integration
- Android runtime setup calls prime-firewall to adjust company toggles during initialization
- Use prime-firewall commands in CI/CD or provisioning scripts to enforce consistent policy across devices

Examples:
- `prime-firewall disable-company google || true`
- `prime-firewall mode strict && prime-firewall rebuild && prime-firewall reload`

**Section sources**
- [android-runtime/prime-android-setup.sh:27-28](file://android-runtime/prime-android-setup.sh#L27-L28)

### Batch Operations
- Combine multiple commands in a single script for batch management:
  - `prime-firewall mode balanced`
  - `prime-firewall allow example.org`
  - `prime-firewall rebuild`
  - `prime-firewall reload`

Error handling pattern:
- Use `set -euo pipefail` in bash scripts to fail fast on errors
- Append `|| true` where non-fatal failures are acceptable

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Dependency Analysis
The CLI depends on configuration files, list-building scripts, and system services:

```mermaid
graph LR
CLI["prime-firewall"] --> CFG["/etc/prime-firewall/prime-firewall.conf"]
CLI --> LISTB["build-lists.sh"]
LISTB --> ALLOW["allowlist.conf"]
LISTB --> TPDNS["third_party_dns.list"]
LISTB --> SEC["security_threats.list"]
LISTB --> COMP["companies/*.list"]
CLI --> NFT["nftables rules"]
CLI --> UNB["Unbound config"]
SVC["prime-firewall.service"] --> CLI
```

**Diagram sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Performance Considerations
- Rebuilding lists can be CPU-intensive when many domains/CIDRs are present; schedule during maintenance windows
- Avoid frequent reloads in high-throughput environments; batch changes and reload once
- Balanced and audit modes reduce nftables CIDR sets to improve performance while maintaining DNS-level blocking

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Verify generated artifacts exist after rebuild:
  - Ensure unbound-block.conf and nft-block.nft are present and non-empty
- Validate nftables syntax:
  - Run `nft -c -f <generated-nft-file>` to check syntax before applying
- Confirm no third-party forward-zone in Unbound:
  - Ensure unbound.conf does not configure external forward zones
- Check mode and toggles:
  - Review /etc/prime-firewall/prime-firewall.conf for PRIME_FW_MODE and per-company flags

Verification steps:
- Run the test script to validate generated lists and nftables syntax
- Use status and check-domain to confirm expected behavior

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Conclusion
The prime-firewall CLI provides a concise interface to manage Prime OS privacy firewall policies, modes, company blocklists, domain allowlisting, and firewall reload/rebuild operations. By combining these commands with robust scripting practices, operators can automate firewall management, maintain strong privacy protections, and troubleshoot connectivity issues effectively.

[No sources needed since this section summarizes without analyzing specific files]