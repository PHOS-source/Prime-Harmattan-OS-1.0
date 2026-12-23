# Allowlist Configuration

<cite>
**Referenced Files in This Document**
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [google.list](file://firewall/lists/companies/google.list)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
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
This document explains the allowlist configuration system used by Prime Firewall to exempt specific domains and IP ranges from blocking. It covers the syntax for entries, how allowlist entries override company blocklists and global policies, common scenarios (service whitelisting, temporary access, exceptions), priority rules between allowlist and blocklist, and troubleshooting guidance for conflicts.

## Project Structure
The allowlist is a user-editable file that feeds into a build-time script which generates artifacts consumed by Unbound and nftables. The key files are:
- User allowlist: firewall/lists/allowlist.conf
- List builder: firewall/lists/build-lists.sh
- Global block sources: firewall/lists/third_party_dns.list, firewall/lists/security_threats.list, and per-company lists under firewall/lists/companies/*.list
- Runtime configuration: firewall/etc/prime-firewall.conf
- Kernel policy: firewall/etc/nftables/prime-firewall.nft

```mermaid
graph TB
A["User Allowlist<br/>firewall/lists/allowlist.conf"] --> B["List Builder<br/>firewall/lists/build-lists.sh"]
C["Third-party DNS list<br/>firewall/lists/third_party_dns.list"] --> B
D["Security threats list<br/>firewall/lists/security_threats.list"] --> B
E["Company lists<br/>firewall/lists/companies/*.list"] --> B
B --> F["Unbound block config<br/>generated/unbound-block.conf"]
B --> G["nftables block definitions<br/>generated/nft-block.nft"]
H["Firewall mode & toggles<br/>firewall/etc/prime-firewall.conf"] --> B
G --> I["Kernel nftables ruleset<br/>firewall/etc/nftables/prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Core Components
- Allowlist file format: Each line begins with a keyword followed by a value. Supported keywords:
  - DOMAIN <exact-domain>
  - CIDR4 <IPv4/CIDR>
  - CIDR6 <IPv6/CIDR>
- The builder parses the allowlist into associative arrays and filters out any domain or CIDR present in the allowlist before adding them to block sets.
- Global block sources include third-party DNS endpoints, security threat domains, and per-company telemetry/tracking domains. These are conditionally included based on firewall mode and toggles.
- The generated artifacts are consumed by:
  - Unbound: local-zone always_nxdomain for blocked domains
  - nftables: IP sets for blocked DNS endpoints and corporate CIDRs

**Section sources**
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)

## Architecture Overview
The allowlist overrides block sources during list compilation. The resulting artifacts enforce policy at both DNS and packet layers.

```mermaid
sequenceDiagram
participant Admin as "Administrator"
participant Builder as "build-lists.sh"
participant Unbound as "Unbound Config"
participant NFTables as "nftables Sets"
participant Kernel as "Kernel Output Hook"
Admin->>Builder : Edit allowlist.conf and rebuild
Builder->>Builder : Parse allowlist into ALLOW_DOMAINS / ALLOW_CIDRS
Builder->>Builder : Load third-party DNS, security threats, company lists
Builder->>Builder : Filter out allowed domains/CIDRs
Builder-->>Unbound : Write unbound-block.conf (local-zone always_nxdomain)
Builder-->>NFTables : Write nft-block.nft (PRIME_DNS_BLOCK_V{4,6}, PRIME_CORP_BLOCK_V{4,6})
Kernel->>NFTables : Evaluate output chain rules
NFTables->>Kernel : Drop packets to blocked DNS/corp CIDRs unless allowed
```

**Diagram sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)
- [prime-firewall.nft:10-52](file://firewall/etc/nftables/prime-firewall.nft#L10-L52)
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)

## Detailed Component Analysis

### Allowlist Syntax and Format
- Lines starting with # are comments.
- Supported entry types:
  - DOMAIN <exact-domain>
  - CIDR4 <IPv4 address/mask>
  - CIDR6 <IPv6 address/mask>
- Entries must be one per line; leading whitespace is trimmed.

Examples (conceptual):
- Whitelist a service domain: DOMAIN example-service.com
- Whitelist an IPv4 range: CIDR4 10.0.0.0/24
- Whitelist an IPv6 range: CIDR6 2001:db8::/32

These entries are parsed into allow arrays and used to filter block sources.

**Section sources**
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)

### How Allowlist Overrides Company Blocklists and Global Policies
- The builder loads multiple block sources:
  - Third-party DNS endpoints (if enabled)
  - Security threat domains
  - Per-company lists (Google, Meta, Microsoft, Amazon, Apple, ByteDance) depending on mode and toggles
- For each source, if a domain or CIDR appears in the allowlist, it is excluded from the corresponding block set.
- In balanced/audit modes, corporate IP CIDRs are intentionally cleared, but allowlist still prevents those domains/CIDRs from being added to DNS sinkholes or nftables sets.

```mermaid
flowchart TD
Start(["Start Build"]) --> LoadAllow["Load allowlist.conf<br/>into ALLOW_DOMAINS / ALLOW_CIDRS"]
LoadAllow --> LoadSources["Load block sources:<br/>third-party DNS, security threats, company lists"]
LoadSources --> Iterate{"For each entry in sources"}
Iterate --> |DOMAIN| CheckDomain{"Is DOMAIN in allowlist?"}
CheckDomain --> |Yes| SkipDomain["Skip adding to block set"]
CheckDomain --> |No| AddDomain["Add to DOMAINS array"]
Iterate --> |CIDR4| CheckV4{"Is CIDR4 in allowlist?"}
CheckV4 --> |Yes| SkipV4["Skip adding to block set"]
CheckV4 --> |No| AddV4["Add to DNS or CORP V4 array"]
Iterate --> |CIDR6| CheckV6{"Is CIDR6 in allowlist?"}
CheckV6 --> |Yes| SkipV6["Skip adding to block set"]
CheckV6 --> |No| AddV6["Add to DNS or CORP V6 array"]
AddDomain --> GenUnbound["Generate unbound-block.conf"]
AddV4 --> GenNFT["Generate nft-block.nft"]
AddV6 --> GenNFT
SkipDomain --> Next["Next entry"]
SkipV4 --> Next
SkipV6 --> Next
Next --> Iterate
GenUnbound --> End(["End"])
GenNFT --> End
```

**Diagram sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)

**Section sources**
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)

### Priority Order: Allowlist vs Blocklist Rules
- Allowlist has highest precedence during list compilation:
  - Any domain or CIDR present in allowlist.conf is removed from all block sets (DNS sinkholes and nftables IP sets).
- After compilation, enforcement occurs at two layers:
  - DNS layer: Unbound returns NXDOMAIN for blocked domains not in allowlist.
  - Packet layer: nftables drops traffic to blocked DNS endpoints and corporate CIDRs.
- Operator-approved endpoints (runtime allow via UI) are evaluated after these blocks in the kernel output chain.

Priority summary:
1. Allowlist (compile-time exclusion)
2. DNS sinkhole (Unbound) and nftables blocked sets (compiled from block sources minus allowlist)
3. Operator-approved runtime allows (evaluated later in output chain)

**Section sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)

### Common Allowlist Scenarios
- Whitelisting a specific service:
  - Add DOMAIN example-service.com to allowlist.conf.
  - Rebuild lists so Unbound does not sinkhole and nftables does not drop related traffic.
- Temporary access grants:
  - Use operator-approved endpoints via the UI for short-lived access; these are added to operator_allowed_v4/v6 and expire after 1 hour unless refreshed.
  - For persistent exceptions, add entries to allowlist.conf and rebuild.
- Exception handling for telemetry or analytics:
  - If a domain like analytics.example.com is blocked by a company list, add DOMAIN analytics.example.com to allowlist.conf to exempt it.
  - If a corporate CIDR is blocked, add CIDR4 or CIDR6 to allowlist.conf to exempt that range.

Operational notes:
- After editing allowlist.conf, run the rebuild step to regenerate artifacts.
- Ensure firewall mode and toggles are correct; some modes clear corporate CIDRs, but allowlist still prevents their inclusion.

**Section sources**
- [README.md:30-42](file://firewall/README.md#L30-L42)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)

## Dependency Analysis
The allowlist interacts with several components:
- Input: allowlist.conf
- Processing: build-lists.sh reads allowlist and block sources, filters allowed entries, and writes outputs
- Outputs:
  - Unbound block config (local-zone always_nxdomain)
  - nftables block definitions (IP sets for DNS and corporate CIDRs)
- Runtime configuration influences which block sources are loaded and whether corporate CIDRs are included

```mermaid
graph LR
AL["allowlist.conf"] --> BL["build-lists.sh"]
TP["third_party_dns.list"] --> BL
ST["security_threats.list"] --> BL
CL["companies/*.list"] --> BL
CFG["prime-firewall.conf"] --> BL
BL --> UO["unbound-block.conf"]
BL --> NO["nft-block.nft"]
NO --> NF["prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- Allowlist filtering happens once during list generation; runtime impact is minimal.
- nftables sets use interval flags and auto-merge for efficient matching.
- Rate-limited logging applies to blocked DNS leaks and requests to avoid log storms.
- Balanced/audit modes reduce corporate CIDR sets, lowering set size and improving match performance.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Allowlisted domain still blocked:
  - Verify the exact domain spelling matches the block source entry.
  - Rebuild lists after editing allowlist.conf.
  - Confirm the domain is not being resolved differently by applications (e.g., DoH bypass attempts are blocked by nftables unless explicitly allowed).
- CIDR exception not working:
  - Ensure you use CIDR4 or CIDR6 with correct mask length.
  - Rebuild lists and confirm the generated nft-block.nft does not include the CIDR.
- Corporate CIDRs missing in balanced/audit modes:
  - This is expected; corporate CIDRs are cleared in these modes. Use allowlist to prevent inclusion if needed.
- Operator-approved endpoint expired:
  - Operator-approved addresses expire after 1 hour; refresh via the UI or add a persistent allowlist entry.

Verification steps:
- Rebuild lists and inspect generated artifacts for presence/absence of your entries.
- Check firewall logs for prefixes indicating DNS leak, third-party DNS, corporate block, or request prompts.

**Section sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)

## Conclusion
The allowlist provides precise control over exemptions from Prime Firewall’s DNS and packet-layer blocking. By using DOMAIN, CIDR4, and CIDR6 entries, administrators can whitelist services, grant temporary access, and handle exceptions. The allowlist takes precedence during list compilation, ensuring that specified domains and ranges are excluded from block sets. Proper rebuilding and verification are essential to maintain intended behavior across DNS and kernel enforcement layers.