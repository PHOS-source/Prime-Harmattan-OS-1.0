# Company List File Formats

<cite>
**Referenced Files in This Document**
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [amazon.list](file://firewall/lists/companies/amazon.list)
- [google.list](file://firewall/lists/companies/google.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [microsoft.list](file://firewall/lists/companies/microsoft.list)
- [bytedance.list](file://firewall/lists/companies/bytedance.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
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
This document explains the company blocklist file formats used by Prime Firewall to block tracking domains and corporate IP ranges at both DNS and kernel packet layers. It covers:
- The supported entry types: DOMAIN, CIDR4, and CIDR6
- Comment syntax using # characters
- Proper formatting for IPv4 and IPv6 addresses and CIDR notation
- Examples from actual company lists
- How the build script parses and validates entries
- Best practices for maintaining accurate company IP ranges

## Project Structure
Company blocklists live under firewall/lists/companies/*.list. The build script aggregates these lists into Unbound sinkhole rules and nftables sets that enforce blocking.

```mermaid
graph TB
subgraph "Lists"
A["companies/amazon.list"]
B["companies/google.list"]
C["companies/apple.list"]
D["companies/meta.list"]
E["companies/microsoft.list"]
F["companies/bytedance.list"]
G["third_party_dns.list"]
H["allowlist.conf"]
end
S["build-lists.sh"]
U["generated/unbound-block.conf"]
N["generated/nft-block.nft"]
A --> S
B --> S
C --> S
D --> S
E --> S
F --> S
G --> S
H --> S
S --> U
S --> N
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [README.md:1-42](file://firewall/README.md#L1-L42)

## Core Components
- Entry types:
  - DOMAIN <name>: Adds a domain to be sinkholed in Unbound (always_nxdomain).
  - CIDR4 <ipv4/cidr>: Adds an IPv4 range to be blocked at the kernel output hook via nftables.
  - CIDR6 <ipv6/cidr>: Adds an IPv6 range to be blocked at the kernel output hook via nftables.
- Comments: Lines beginning with # are comments; inline comments after content are stripped during parsing.
- Allowlist: allowlist.conf can exempt specific domains or CIDRs from being added to blocks.

Parsing behavior:
- Each line is trimmed and split into kind and value.
- Comments (#) are removed before processing.
- Empty lines are skipped.
- Entries are deduplicated across all processed lists.
- In balanced/audit modes, corporate CIDRs are intentionally cleared so only DNS sinkholing occurs.

Output artifacts:
- unbound-block.conf: local-zone directives for each unique domain.
- nft-block.nft: defines PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6 as nftables set elements.

**Section sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

## Architecture Overview
The build script reads configuration and lists, then generates two outputs consumed by Unbound and nftables.

```mermaid
sequenceDiagram
participant Admin as "Operator"
participant Script as "build-lists.sh"
participant Lists as "company & third-party lists"
participant Unbound as "unbound-block.conf"
participant NFT as "nft-block.nft"
Admin->>Script : Run build-lists.sh
Script->>Lists : Read *.list files
Script->>Script : Parse lines, strip comments, deduplicate
Script->>Unbound : Emit local-zone always_nxdomain per domain
Script->>NFT : Emit define PRIME_*_BLOCK_V{4,6} sets
Script-->>Admin : Report counts and generated files
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Detailed Component Analysis

### File Format Specification
- Supported entries:
  - DOMAIN <domain-name>
  - CIDR4 <IPv4/CIDR>
  - CIDR6 <IPv6/CIDR>
- Comments:
  - Full-line comments start with #
  - Inline comments are stripped by removing everything after the first #
- Whitespace:
  - Leading/trailing whitespace is trimmed
  - Exactly one space separates kind and value
- Deduplication:
  - Duplicate entries across all lists are collapsed into unique values

Examples from real company lists:
- amazon.list includes DOMAIN entries for ad/tracking endpoints and CIDR4/CIDR6 ranges for Amazon infrastructure.
- google.list includes Google analytics, ads, and telemetry domains plus multiple IPv4 ranges and an IPv6 prefix.
- apple.list includes Apple metrics/diagnostics domains and their IPv4/IPv6 ranges.
- meta.list includes Facebook/Instagram tracking domains and associated IPv4/IPv6 ranges.
- microsoft.list includes Microsoft telemetry/advertising domains and IPv4/IPv6 ranges.
- bytedance.list includes TikTok analytics/telemetry domains and IPv4 ranges.

Best practices for formatting:
- Use canonical forms:
  - IPv4: dotted-decimal with /prefix length (e.g., 142.250.0.0/15)
  - IPv6: compressed or expanded hex with /prefix length (e.g., 2607:f8b0::/32)
- Keep one entry per line
- Avoid trailing spaces
- Place comments above the relevant group of entries for clarity
- Validate CIDR boundaries:
  - Ensure network address matches the mask (no host bits set)
  - Use appropriate prefix lengths (/32 for single IPv4, /128 for single IPv6)

Common patterns in corporate allocations:
- Large IPv4 blocks often use /16 or larger prefixes for broad service families
- IPv6 allocations frequently use /32 or larger for global routing blocks
- Domain names commonly follow subdomain conventions for telemetry/analytics endpoints

**Section sources**
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

### Build Script Parsing and Validation Flow
The build script performs the following steps:
- Loads defaults and optional config overrides
- Reads allowlist exemptions
- Parses each list file:
  - Strips comments and trims whitespace
  - Extracts kind and value
  - Categorizes entries into domains, DNS CIDRs, and corporate CIDRs
  - Applies allowlist exemptions
  - Deduplicates entries
- Generates outputs:
  - unbound-block.conf with local-zone always_nxdomain directives
  - nft-block.nft with define statements for IPv4/IPv6 sets

```mermaid
flowchart TD
Start(["Start parse_list(file, target)"]) --> ReadLine["Read next line"]
ReadLine --> StripComment["Strip inline comment (#...)"]
StripComment --> Trim["Trim whitespace"]
Trim --> Empty{"Empty?"}
Empty --> |Yes| ReadLine
Empty --> |No| Split["Split into kind and value"]
Split --> KindCheck{"kind == DOMAIN | CIDR4 | CIDR6 ?"}
KindCheck --> |DOMAIN| CheckAllowDomain{"In allowlist?"}
CheckAllowDomain --> |Yes| SkipDomain["Skip"]
CheckAllowDomain --> |No| AddDomain["Add to DOMAINS"]
KindCheck --> |CIDR4| CheckAllowCIDR{"In allowlist?"}
CheckAllowCIDR --> |Yes| SkipCIDR4["Skip"]
CheckAllowCIDR --> |No| TargetDNS{"target == dns ?"}
TargetDNS --> |Yes| AddDNSV4["Add to DNS_V4"]
TargetDNS --> |No| AddCorpV4["Add to CORP_V4"]
KindCheck --> |CIDR6| CheckAllowCIDR6{"In allowlist?"}
CheckAllowCIDR6 --> |Yes| SkipCIDR6["Skip"]
CheckAllowCIDR6 --> |No| TargetDNS6{"target == dns ?"}
TargetDNS6 --> |Yes| AddDNSV6["Add to DNS_V6"]
TargetDNS6 --> |No| AddCorpV6["Add to CORP_V6"]
AddDomain --> ReadLine
AddDNSV4 --> ReadLine
AddCorpV4 --> ReadLine
AddDNSV6 --> ReadLine
AddCorpV6 --> ReadLine
SkipDomain --> ReadLine
SkipCIDR4 --> ReadLine
SkipCIDR6 --> ReadLine
```

**Diagram sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)

Validation characteristics:
- No explicit numeric validation of IP addresses or CIDR masks is performed in the parser; correctness relies on correct input formatting.
- Deduplication ensures no duplicate entries appear in outputs.
- Mode-aware filtering clears corporate CIDRs in balanced/audit modes.

**Section sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [build-lists.sh:112-116](file://firewall/lists/build-lists.sh#L112-L116)

### Integration with Unbound and nftables
- Unbound sinkhole:
  - Domains are emitted as local-zone directives returning always_nxdomain
- nftables sets:
  - PRIME_DNS_BLOCK_V4/V6: Third-party DNS endpoints
  - PRIME_CORP_BLOCK_V4/V6: Corporate CIDRs to drop at the output hook

```mermaid
graph LR
U["unbound-block.conf<br/>local-zone always_nxdomain"] --> UNB["Unbound Resolver"]
N["nft-block.nft<br/>define PRIME_*_BLOCK_V{4,6}"] --> NFT["nftables Ruleset"]
NFT --> OUT["Kernel Output Hook<br/>Drop packets to blocked IPs"]
```

**Diagram sources**
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Dependency Analysis
- Configuration toggles control which company lists are included:
  - prime-firewall.conf defines BLOCK_* flags and PRIME_FW_MODE
- The build script conditionally includes company lists based on these flags
- Balanced/audit modes clear corporate CIDRs to avoid kernel-level blocking while still sinkholing domains

```mermaid
graph TB
CFG["prime-firewall.conf"]
BL["build-lists.sh"]
L1["amazon.list"]
L2["google.list"]
L3["apple.list"]
L4["meta.list"]
L5["microsoft.list"]
L6["bytedance.list"]
TPD["third_party_dns.list"]
AL["allowlist.conf"]
UO["unbound-block.conf"]
NO["nft-block.nft"]
CFG --> BL
BL --> L1
BL --> L2
BL --> L3
BL --> L4
BL --> L5
BL --> L6
BL --> TPD
BL --> AL
BL --> UO
BL --> NO
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Performance Considerations
- Deduplication reduces set sizes, improving nftables performance.
- Using interval sets with auto-merge allows efficient matching of CIDR ranges.
- Rate limiting is applied to logging paths to prevent log storms.
- Keeping CIDR ranges appropriately sized avoids overly broad blocks that could impact legitimate traffic.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Invalid CIDR format:
  - Ensure network address aligns with the mask (no host bits set)
  - Verify IPv4 uses dotted-decimal and IPv6 uses hexadecimal notation
- Unexpected blocking:
  - Review allowlist.conf for missing exemptions
  - Confirm PRIME_FW_MODE and BLOCK_* flags in prime-firewall.conf
- Missing entries in outputs:
  - Check for typos in kind (DOMAIN, CIDR4, CIDR6)
  - Ensure no stray characters around # comments
- Mode-specific behavior:
  - In balanced/audit modes, corporate CIDRs are intentionally cleared; only DNS sinkholing applies

Operational tips:
- Rebuild lists after editing any .list file
- Reload nftables ruleset after rebuild
- Monitor logs for DNS leak and corp block prefixes to verify enforcement

**Section sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Conclusion
Company blocklist files use a simple, robust format with DOMAIN, CIDR4, and CIDR6 entries and # comments. The build script parses these files, enforces allowlist exemptions, deduplicates entries, and generates Unbound sinkhole rules and nftables sets. Following proper formatting and CIDR best practices ensures accurate blocking of tracking domains and corporate IP ranges while minimizing unintended side effects.

[No sources needed since this section summarizes without analyzing specific files]