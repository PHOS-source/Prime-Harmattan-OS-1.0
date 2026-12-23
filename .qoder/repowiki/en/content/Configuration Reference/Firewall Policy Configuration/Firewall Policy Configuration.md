# Firewall Policy Configuration

<cite>
**Referenced Files in This Document**
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [README.md](file://firewall/README.md)
- [primed.c](file://system/daemons/primed.c)
- [test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains the firewall policy configuration for Prime Harmattan OS, focusing on how the main configuration file controls policy modes, company blocklists, allowlist management, and DNS filtering rules. It also documents the security threats list, third-party DNS blocking, the operator prompt system, and how configuration files are compiled into generated nftables rules. Guidance is provided for creating custom blocklists, managing allowlists, configuring exceptions, testing changes, and troubleshooting connectivity while preserving privacy.

## Project Structure
The firewall subsystem consists of:
- A human-readable configuration file that defines policy mode, DNS enforcement, per-company toggles, encryption settings, and logging prefixes.
- A set of lists defining third-party DNS endpoints, security threats, and per-company telemetry/tracking domains.
- A build script that compiles these lists into Unbound and nftables artifacts.
- An nftables ruleset that enforces zero third-party DNS leaks, blocks known corporate CIDRs, and gates outbound traffic through the operator prompt.
- A daemon that validates and applies firewall modes via a CLI wrapper.

```mermaid
graph TB
CFG["prime-firewall.conf"] --> BLD["build-lists.sh"]
L1["third_party_dns.list"] --> BLD
L2["security_threats.list"] --> BLD
L3["allowlist.conf"] --> BLD
C1["companies/google.list"] --> BLD
C2["companies/meta.list"] --> BLD
BLD --> U["generated/unbound-block.conf"]
BLD --> N["generated/nft-block.nft"]
N --> NFT["prime-firewall.nft"]
D["primed.c"] --> CLI["prime-firewall (mode)"]
CLI --> NFT
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Core Components
- Main configuration file: Defines PRIME_FW_MODE, third-party DNS enforcement, per-company block toggles, app request prompting, encryption options, and log prefixes.
- Lists:
  - Third-party DNS endpoints to block.
  - Security threats (malware, phishing, ad-fraud, cross-app telemetry).
  - Per-company tracking domains and CIDRs.
  - User allowlist for exemptions.
- Build script: Compiles lists into Unbound local-zone entries and nftables define sets based on current mode and toggles.
- nftables ruleset: Enforces strict DNS routing through unbound, blocks third-party DNS and corporate CIDRs, and routes all other outbound packets through the operator prompt with rate-limited logging.
- Daemon integration: Validates and applies firewall modes via a CLI wrapper and persists the selected mode back to the configuration.

Key behaviors:
- Mode-aware gating: strict, balanced, audit, panic.
- Zero third-party DNS: Only unbound may send DNS; all other processes are blocked from port 53/853 and known DoH endpoints.
- Corporate CIDR drops: Blocks known telemetry ranges unless explicitly allowed.
- Operator prompt: Outbound requests are logged and dropped until approved; approved addresses are added to temporary allowlists with a timeout.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Architecture Overview
The firewall architecture combines DNS-layer sinkholing with kernel-level packet filtering:
- Unbound resolves domains locally using root servers and authoritative nameservers with DNSSEC and QNAME minimization.
- nftables output chain enforces:
  - Local bootstrap (DHCP/NTP/WireGuard).
  - DNS-only access for unbound.
  - Blocking of third-party DNS and DoH endpoints.
  - Blocking of corporate CIDRs and WebRTC probes.
  - Temporary operator-approved destinations.
  - Rate-limited logging and drop for all other outbound traffic.

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "Kernel nftables"
participant Unb as "Unbound (local)"
participant Auth as "Authentic Nameservers"
participant Op as "Prime Operator UI"
App->>OS : Outbound DNS or Packet
OS->>OS : Check skuid/port/CIDR
alt Allowed by policy
OS-->>App : Accept (bootstrap, unbound, approved)
else Blocked
OS->>Op : Log "[PRIME-FW REQUEST]" and wait
Op-->>OS : Allow/Deny decision
alt Allow
OS->>OS : Add to operator_allowed_v4/v6 (timeout)
OS-->>App : Accept
else Deny
OS-->>App : Drop
end
end
Note over OS,Unb : DNS only permitted from unbound; third-party DNS blocked
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [build-lists.sh:118-142](file://firewall/lists/build-lists.sh#L118-L142)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Detailed Component Analysis

### Main Configuration File (prime-firewall.conf)
Purpose:
- Sets PRIME_FW_MODE to one of strict, balanced, audit, or panic.
- Enforces zero third-party DNS and restricts DNS to local unbound.
- Toggles per-company blocking (Google, Meta, Microsoft, Amazon, Apple, ByteDance).
- Controls app request prompting and global app packet behavior.
- Defines encryption parameters and DNS encryption preference.
- Configures log prefixes for DNS leaks, corporate blocks, and operator requests.

Important keys:
- PRIME_FW_MODE: Selects policy mode.
- BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY: Enforce local DNS resolution only.
- BLOCK_* toggles: Enable/disable per-company blocking.
- PROMPT_APP_REQUESTS, BLOCK_ALL_APP_PACKETS, ALLOW_ONLY_OPERATOR_APPROVED: Control operator prompts and default actions.
- PRIME_ENCRYPTION*, ENCRYPT_DNS: Encryption-related flags.
- LOG_*_PREFIX*: Logging prefixes for different event types.

Operational notes:
- The build script sources this file to determine which lists to include and how to generate artifacts.
- The daemon validates and persists the chosen mode back to this file.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)

### Company Blocklist Toggles and Lists
Behavior:
- When PRIME_FW_MODE is not panic, per-company lists are parsed if their corresponding BLOCK_* flag is enabled.
- In balanced or audit modes, corporate CIDRs are cleared so only domain sinkholing occurs at the DNS layer.
- Domains are sinkholed via Unbound local-zone always_nxdomain entries.
- CIDRs are included in nftables sets to drop matching outbound traffic.

Lists:
- companies/google.list, meta.list, etc., contain DOMAIN and CIDR4/CIDR6 entries.
- The build script aggregates these into UNBOUND_OUT and NFT_OUT artifacts.

Guidance:
- To add a new company, create a .list file under companies/ and add a corresponding BLOCK_* toggle in prime-firewall.conf.
- Rebuild lists to regenerate artifacts.

**Section sources**
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-142](file://firewall/lists/build-lists.sh#L118-L142)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)

### Allowlist Management
Purpose:
- Exempt specific domains or IPv4/IPv6 CIDRs from blocking.

How it works:
- The build script parses allowlist.conf into associative arrays.
- Entries are excluded from both Unbound sinkhole generation and nftables sets.

Usage:
- Add lines like DOMAIN example.org or CIDR4 192.168.1.0/24.
- Rebuild lists to apply changes.

**Section sources**
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:67-91](file://firewall/lists/build-lists.sh#L67-L91)

### DNS Filtering Rules and Third-Party DNS Blocking
Behavior:
- Only the unbound user may send DNS traffic (UDP/TCP 53 and 853).
- Known third-party DNS endpoints (including DoH) are blocked by destination address sets.
- Security threat domains are sinkholed at the DNS layer.

Implementation:
- nftables output chain checks skuid and ports, then matches against third-party DNS sets and corporate CIDRs.
- The build script generates PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6 definitions used by the ruleset.

Third-party DNS list:
- Contains well-known public resolvers and DoH endpoints across IPv4 and IPv6.

Security threats list:
- Contains malware, phishing, ad-fraud, and cross-app telemetry domains.

**Section sources**
- [prime-firewall.nft:86-107](file://firewall/etc/nftables/prime-firewall.nft#L86-L107)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)

### Operator Prompt System
Concept:
- All outbound packets (except bootstrap and unbound DNS) are logged and dropped until the Prime Operator approves them.
- Approved destinations are added to temporary operator_allowed_v4/v6 sets with a 1-hour timeout.
- The mode determines when prompts appear and what is auto-allowed.

Daemon integration:
- The daemon validates mode strings and invokes the CLI wrapper to apply the mode.
- On success, the daemon persists the selected mode back to the configuration file.

CLI usage:
- Commands such as status, mode, disable-company, enable-company, allow, check-domain, rebuild, reload are documented in the README.

**Section sources**
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-402](file://system/daemons/primed.c#L391-L402)
- [README.md:30-42](file://firewall/README.md#L30-L42)

### Relationship Between Configuration Files and Generated nftables Rules
Flow:
- prime-firewall.conf provides mode and toggles.
- build-lists.sh reads the config and lists, producing:
  - unbound-block.conf with local-zone always_nxdomain entries.
  - nft-block.nft with define sets for DNS and corporate CIDRs.
- prime-firewall.nft includes nft-block.nft and uses those defines in its sets and rules.

```mermaid
flowchart TD
Start(["Start"]) --> ReadConf["Read prime-firewall.conf"]
ReadConf --> ParseLists["Parse third_party_dns.list, security_threats.list, allowlist.conf, companies/*.list"]
ParseLists --> GenUnbound["Generate unbound-block.conf"]
ParseLists --> GenNFT["Generate nft-block.nft"]
GenNFT --> IncludeNFT["Include nft-block.nft in prime-firewall.nft"]
IncludeNFT --> Apply["Apply nftables ruleset"]
Apply --> End(["End"])
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:118-142](file://firewall/lists/build-lists.sh#L118-L142)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Dependency Analysis
- prime-firewall.conf influences build-lists.sh behavior via sourced variables.
- build-lists.sh depends on:
  - third_party_dns.list
  - security_threats.list
  - allowlist.conf
  - companies/*.list
- Generated artifacts feed into prime-firewall.nft via include and define substitution.
- primed.c orchestrates mode changes via the CLI wrapper and persists mode to prime-firewall.conf.

```mermaid
graph LR
CFG["prime-firewall.conf"] --> BLD["build-lists.sh"]
LDNS["third_party_dns.list"] --> BLD
LSEC["security_threats.list"] --> BLD
LAL["allowlist.conf"] --> BLD
LG["companies/google.list"] --> BLD
LM["companies/meta.list"] --> BLD
BLD --> U["unbound-block.conf"]
BLD --> N["nft-block.nft"]
N --> NFT["prime-firewall.nft"]
D["primed.c"] --> CLI["prime-firewall (mode)"]
CLI --> NFT
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Performance Considerations
- Rate limiting: DNS leak logs and third-party DNS logs are rate-limited to avoid log storms.
- Set merging: nftables sets use auto-merge and interval flags for efficient matching.
- Mode impact: Balanced and audit modes clear corporate CIDRs to reduce kernel drops and focus on DNS sinkholing.
- Bootstrap allowances: DHCP, NTP, and WireGuard are explicitly allowed to ensure reliable network bootstrapping without compromising privacy.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Connectivity loss after enabling strict mode:
  - Ensure bootstrap ports (DHCP/NTP/WireGuard) remain allowed.
  - Verify unbound is running and only process allowed to send DNS.
- Unexpected blocks:
  - Add necessary domains or CIDRs to allowlist.conf and rebuild lists.
  - Use CLI commands to temporarily allow specific hosts via the operator prompt.
- DNS leaks detected:
  - Confirm BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY are enabled.
  - Validate that third-party DNS IPs are present in generated nft-block.nft.
- Verifying configuration:
  - Run the test script to validate generated artifacts and nftables syntax.

Testing procedures:
- Build generated lists and verify outputs exist.
- Confirm no forward-zone directives point to third-party resolvers.
- Check that expected domains and CIDRs appear in generated files.
- If available, perform a dry-run syntax check on the nftables rules.

**Section sources**
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [prime-firewall.nft:81-107](file://firewall/etc/nftables/prime-firewall.nft#L81-L107)
- [build-lists.sh:118-142](file://firewall/lists/build-lists.sh#L118-L142)

## Conclusion
Prime Firewall integrates DNS-layer sinkholing with kernel-level packet filtering to enforce strong privacy protections. The main configuration file controls policy modes, third-party DNS enforcement, per-company blocklists, and operator prompting. The build script compiles lists into Unbound and nftables artifacts, ensuring consistent enforcement. By understanding the relationship between configuration files and generated rules, users can safely customize blocklists, manage allowlists, configure exceptions, and troubleshoot connectivity while maintaining robust privacy protection.

[No sources needed since this section summarizes without analyzing specific files]