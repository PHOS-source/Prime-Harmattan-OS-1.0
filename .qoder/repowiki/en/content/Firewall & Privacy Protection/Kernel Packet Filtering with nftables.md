# Kernel Packet Filtering with nftables

<cite>
**Referenced Files in This Document**
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [google.list](file://firewall/lists/companies/google.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [README.md](file://firewall/README.md)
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
This document explains the kernel-level packet filtering strategy implemented by Prime OS using nftables. The firewall enforces a strict zero third-party DNS policy, blocks known DNS-over-TLS and DNS-over-HTTPS resolver endpoints, drops telemetry and corporate CIDR ranges before packets leave the host, and gates all other outbound traffic through an operator approval workflow. The design centers on an `output` hook chain that defaults to drop, allows only essential bootstrap traffic, permits direct root queries from the local Unbound daemon, and logs or drops everything else.

The goal is to prevent silent DNS tunneling, block tracking endpoints at the network layer, and keep DNS resolution under full control of the local recursive resolver.

## Project Structure
The firewall configuration is split into three layers:

- **Runtime nftables ruleset**: defines tables, sets, chains, and match actions.
- **Generated artifacts**: compiled lists of blocked domains and CIDRs injected into the ruleset as nftables set elements.
- **Build-time and service integration**: scripts and systemd units that generate artifacts and load the ruleset early in boot.

```mermaid
graph TB
A["prime-firewall.conf<br/>Firewall mode and toggles"] --> B["build-lists.sh<br/>Parse lists and generate artifacts"]
C["third_party_dns.list<br/>Known public DNS & DoH endpoints"] --> B
D["companies/*.list<br/>Telemetry and tracking CIDRs/domains"] --> B
B --> E["generated/nft-block.nft<br/>nftables define statements"]
F["prime-firewall.nft<br/>Main nftables ruleset"] --> G["inet prime_firewall table"]
E --> F
H["prime-firewall.service<br/>systemd unit"] --> I["prime-firewall reload"]
I --> F
J["post-build.sh<br/>Install files and run build script"] --> B
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.service:1-21](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L21)
- [post-build.sh:1-27](file://buildroot/board/prime-os/post-build.sh#L1-L27)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-firewall.service:1-21](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L21)
- [post-build.sh:1-27](file://buildroot/board/prime-os/post-build.sh#L1-L27)

## Core Components
- **nftables ruleset**: Defines the `inet prime_firewall` table with IPv4/IPv6 address sets for third-party DNS, company telemetry CIDRs, and operator-approved addresses. It contains `input`, `forward`, and `output` filter chains.
- **Output hook policy**: Default drop with explicit allow rules for loopback, established connections, DHCP/NTP/WireGuard bootstrap, and Unbound-only DNS.
- **Anti-DNS-leak rules**: Block UDP/TCP port 53 and DNS-over-TLS port 853 for every process except the `unbound` user.
- **Third-party DNS blocking**: Drop packets destined to known public DNS and DoH resolver IPs on port 443 and beyond.
- **Corporate and telemetry blocking**: Drop packets to tracked CIDR ranges before they leave the interface.
- **Operator approval flow**: Non-allowed outbound packets are logged and dropped; approved destinations are added to temporary operator sets.

**Section sources**
- [prime-firewall.nft:10-117](file://firewall/etc/nftables/prime-firewall.nft#L10-L117)
- [README.md:1-42](file://firewall/README.md#L1-L42)

## Architecture Overview
The firewall operates at the Linux kernel networking stack via nftables. The main entry point for outbound traffic is the `output` chain, which uses a default drop policy. Essential services are allowed first, then strict DNS controls are applied, followed by third-party DNS and telemetry blocking, and finally operator-gated logging and dropping.

```mermaid
flowchart TD
Start(["Outbound packet"]) --> Loopback{"Loopback?"}
Loopback --> |Yes| AcceptLo["Accept"]
Loopback --> |No| Established{"Established/Related?"}
Established --> |Yes| AcceptEst["Accept"]
Established --> |No| Bootstrap{"DHCP/NTP/WireGuard?"}
Bootstrap --> |Yes| AcceptBoot["Accept"]
Bootstrap --> |No| UnboundDNS{"Unbound user and port 53?"}
UnboundDNS --> |Yes| AcceptUnbound["Accept"]
UnboundDNS --> |No| AntiLeak{"Port 53 or 853 non-unbound?"}
AntiLeak --> |Yes| LogDropDNS["Log and Drop DNS/DoT leak"]
AntiLeak --> |No| ThirdParty{"Destination in third-party DNS set?"}
ThirdParty --> |Yes| LogDrop3P["Log and Drop third-party DNS"]
ThirdParty --> |No| CorpBlock{"Destination in corporate CIDR set?"}
CorpBlock --> |Yes| LogDropCorp["Log and Drop telemetry CIDR"]
CorpBlock --> |No| OperatorAllowed{"In operator allowed set?"}
OperatorAllowed --> |Yes| AcceptOp["Accept"]
OperatorAllowed --> |No| LogDropRequest["Log and Drop request"]
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

## Detailed Component Analysis

### Output Hook Chain and Policy
The `output` chain is defined with a default drop policy. Early rules accept loopback and established connections, then allow essential bootstrap traffic (DHCP, NTP, WireGuard). After bootstrap, the chain enforces DNS controls and telemetry blocking.

Key behaviors:
- Default policy: drop.
- Loopback and connection tracking shortcuts reduce rule evaluation cost.
- Bootstrap exceptions ensure system time, IP lease, and VPN connectivity work before application traffic starts.

**Section sources**
- [prime-firewall.nft:74-85](file://firewall/etc/nftables/prime-firewall.nft#L74-L85)

### Unbound-Only DNS Allowance
Direct root DNS queries are permitted only when the socket belongs to the `unbound` user. This ensures applications cannot bypass the local recursive resolver.

Rules:
- Allow UDP and TCP port 53 for `meta skuid "unbound"`.
- All other processes attempting port 53 or 853 are blocked.

**Section sources**
- [prime-firewall.nft:86-89](file://firewall/etc/nftables/prime-firewall.nft#L86-L89)

### Anti-DNS-Leak Rules for Port 53 and DNS-over-TLS Port 853
Every outbound attempt to use standard DNS or DNS-over-TLS is blocked unless it originates from the `unbound` daemon. The rules include rate-limited logging to avoid log flooding while still capturing attempts.

Behavior:
- Match UDP/TCP destination ports 53 and 853.
- Condition: `meta skuid != "unbound"`.
- Action: log with prefix `[PRIME-FW DNS-LEAK]` and drop.
- Duplicate counter-only rules provide deterministic final drop behavior.

**Section sources**
- [prime-firewall.nft:90-95](file://firewall/etc/nftables/prime-firewall.nft#L90-L95)

### Known Third-Party DNS and DNS-over-HTTPS Blocking
Public DNS resolvers and DoH endpoints are explicitly blocked by matching destination addresses against precompiled sets. This prevents browsers and apps from silently tunneling DNS over HTTPS to external providers.

Sets:
- `third_party_dns_v4` and `third_party_dns_v6` contain IPv4 and IPv6 addresses from `third_party_dns.list`.
- Matching rules log with prefix `[PRIME-FW 3P-DNS]` and drop.

Sources:
- `third_party_dns.list` includes Google, Cloudflare, Quad9, OpenDNS/Cisco Umbrella, AdGuard, and NextDNS endpoints.

**Section sources**
- [prime-firewall.nft:11-23](file://firewall/etc/nftables/prime-firewall.nft#L11-L23)
- [prime-firewall.nft:96-101](file://firewall/etc/nftables/prime-firewall.nft#L96-L101)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)

### Telemetry and Corporate CIDR Range Blocking
Company-specific telemetry and analytics endpoints are sinkholed in Unbound and their IP ranges are dropped at the kernel level. This reduces tracking and prevents data exfiltration before packets leave the host.

Sets:
- `blocked_company_v4` and `blocked_company_v6` contain CIDR ranges from company list files.
- Matching rules log with prefix `[PRIME-FW CORP-BLOCK]` and drop.

Examples:
- Google telemetry domains and CIDRs.
- Apple diagnostics and metrics domains and CIDRs.

**Section sources**
- [prime-firewall.nft:25-37](file://firewall/etc/nftables/prime-firewall.nft#L25-L37)
- [prime-firewall.nft:102-108](file://firewall/etc/nftables/prime-firewall.nft#L102-L108)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)

### Operator Approval Flow
All remaining outbound packets are gated by the Prime Operator. Approved destinations are added to temporary sets that expire after one hour unless refreshed. Non-approved packets are logged and dropped.

Flow:
- Check `operator_allowed_v4` and `operator_allowed_v6`.
- If not present, log with prefix `[PRIME-FW REQUEST]` and drop.
- On allow, add destination to operator sets.

**Section sources**
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)
- [README.md:17-26](file://firewall/README.md#L17-L26)

### List Compilation and Generated Artifacts
The build script parses configuration and list files to produce:
- Unbound local-zone sinkhole entries.
- nftables `define` statements containing IPv4/IPv6 sets for DNS and corporate CIDRs.

Modes:
- `strict`: full blocking.
- `balanced`/`audit`: domain sinkholes but no corporate CIDR drops.
- `panic`: minimal functionality.

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Dependency Analysis
The firewall depends on several components working together:

- **Configuration file**: Controls mode and toggles for third-party DNS blocking and per-company blocking.
- **List files**: Provide domain names and CIDR ranges for DNS and telemetry blocking.
- **Build script**: Compiles lists into generated artifacts consumed by the nftables ruleset.
- **Systemd service**: Loads the ruleset early in boot, after Unbound and network-pre target.
- **Post-build hook**: Installs files into the target rootfs and runs the build script during image creation.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Script["build-lists.sh"]
Lists["third_party_dns.list"] --> Script
Companies["companies/*.list"] --> Script
Script --> Gen["generated/nft-block.nft"]
Gen --> Rules["prime-firewall.nft"]
Service["prime-firewall.service"] --> Rules
PostBuild["post-build.sh"] --> Script
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.service:1-21](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L21)
- [post-build.sh:1-27](file://buildroot/board/prime-os/post-build.sh#L1-L27)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.service:1-21](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L21)
- [post-build.sh:1-27](file://buildroot/board/prime-os/post-build.sh#L1-L27)

## Performance Considerations
- **Default drop policy**: Minimizes processing for unauthorized traffic by rejecting early.
- **Connection tracking shortcuts**: `established,related` accept avoids re-evaluating existing flows.
- **Rate-limited logging**: Prevents log storms from repeated blocked requests.
- **Interval sets with auto-merge**: Efficient CIDR matching in kernel space.
- **Early loopback and bootstrap accepts**: Reduces overhead for common and essential traffic.
- **Mode-aware CIDR blocking**: Balanced and audit modes skip heavy corporate CIDR drops to improve performance where appropriate.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and how to diagnose them:

- **DNS resolution failures**:
  - Verify Unbound is running and listening locally.
  - Confirm `meta skuid "unbound"` rules allow direct root queries.
  - Check logs for `[PRIME-FW DNS-LEAK]` indicating blocked attempts.

- **Applications cannot reach DoH endpoints**:
  - Ensure third-party DNS sets are populated from `third_party_dns.list`.
  - Look for `[PRIME-FW 3P-DNS]` log entries showing blocked destinations.

- **Tracking endpoints still reachable**:
  - Confirm company lists are parsed and CIDRs appear in `blocked_company_v4/v6`.
  - Search logs for `[PRIME-FW CORP-BLOCK]` to identify dropped telemetry.

- **Operator approval not triggering**:
  - Check that non-approved packets log with `[PRIME-FW REQUEST]`.
  - Validate operator sets are being updated and have correct timeouts.

- **Bootstrap services failing**:
  - Ensure DHCP, NTP, and WireGuard rules are active.
  - Verify loopback and connection tracking rules are evaluated first.

**Section sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [README.md:1-42](file://firewall/README.md#L1-L42)

## Conclusion
Prime OS uses nftables to enforce a strict, kernel-level packet filtering policy that eliminates third-party DNS leaks, blocks known DNS-over-TLS and DNS-over-HTTPS resolvers, and drops telemetry and corporate CIDR ranges before packets leave the host. The output hook chain prioritizes essential bootstrap traffic, restricts DNS to the local Unbound daemon, and routes all other outbound traffic through an operator approval workflow. Generated artifacts ensure consistent enforcement across builds, while rate-limited logging and interval sets provide both security and performance.

[No sources needed since this section summarizes without analyzing specific files]