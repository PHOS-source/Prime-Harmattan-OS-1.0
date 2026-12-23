# Blocklist Build Process

<cite>
**Referenced Files in This Document**
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [microsoft.list](file://firewall/lists/companies/microsoft.list)
- [amazon.list](file://firewall/lists/companies/amazon.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [bytedance.list](file://firewall/lists/companies/bytedance.list)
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
This document explains the blocklist compilation process used by Prime Firewall to generate DNS sinkholes and kernel packet filters. It focuses on how build-lists.sh processes company lists, applies configuration toggles (BLOCK_GOOGLE, BLOCK_META, etc.), integrates an allowlist, handles different entry types (DOMAIN, CIDR4, CIDR6), and produces mode-specific outputs for Unbound DNS and nftables. It also covers troubleshooting, verification, and performance considerations for large blocklists.

## Project Structure
The blocklist build pipeline is centered around a single Bash script that reads multiple input lists and a configuration file, then emits two artifacts:
- An Unbound include file with domain sinkhole directives
- A small nftables snippet defining sets populated from parsed IP ranges

```mermaid
graph TB
subgraph "Inputs"
CFG["prime-firewall.conf"]
ALLOW["allowlist.conf"]
TPDNS["third_party_dns.list"]
SEC["security_threats.list"]
COMP_G["companies/google.list"]
COMP_M["companies/meta.list"]
COMP_MS["companies/microsoft.list"]
COMP_A["companies/amazon.list"]
COMP_AP["companies/apple.list"]
COMP_B["companies/bytedance.list"]
end
subgraph "Build Script"
BLS["build-lists.sh"]
end
subgraph "Outputs"
UNB["generated/unbound-block.conf"]
NFT["generated/nft-block.nft"]
end
CFG --> BLS
ALLOW --> BLS
TPDNS --> BLS
SEC --> BLS
COMP_G --> BLS
COMP_M --> BLS
COMP_MS --> BLS
COMP_A --> BLS
COMP_AP --> BLS
COMP_B --> BLS
BLS --> UNB
BLS --> NFT
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Core Components
- build-lists.sh: Orchestrates parsing, filtering, deduplication, and output generation.
- prime-firewall.conf: Provides runtime toggles such as PRIME_FW_MODE and per-company BLOCK_* flags.
- third_party_dns.list: Defines known public DNS endpoints to sinkhole at the DNS layer.
- security_threats.list: Contains malware/phishing/telemetry domains always included.
- companies/*.list: Per-company tracking and telemetry entries (domains and CIDRs).
- allowlist.conf: User-defined exemptions for domains and CIDRs.
- unbound.conf: Includes the generated Unbound block list.
- prime-firewall.nft: Includes the generated nftables set definitions and enforces blocking rules.

Key responsibilities:
- Parse DOMAIN, CIDR4, and CIDR6 entries consistently across all lists.
- Respect allowlist exemptions before adding entries to outputs.
- Apply mode-specific behavior (strict, balanced, audit, panic).
- Generate Unbound local-zone sinkholes and nftables set definitions.

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The build process transforms multiple flat lists into two targeted artifacts consumed by Unbound and nftables. The script normalizes inputs, applies user allowlist exemptions, and respects configuration toggles and firewall mode.

```mermaid
flowchart TD
Start(["Start build-lists.sh"]) --> LoadCfg["Load defaults and source prime-firewall.conf"]
LoadCfg --> InitAllow["Parse allowlist.conf into associative arrays"]
InitAllow --> ParseTP["If BLOCK_THIRD_PARTY_DNS=1, parse third_party_dns.list (dns targets)"]
ParseTP --> ParseSec["Always parse security_threats.list (corp targets)"]
ParseSec --> ModeCheck{"PRIME_FW_MODE == 'panic'?"}
ModeCheck --> |Yes| SkipCorp["Skip company corp lists"]
ModeCheck --> |No| CheckToggles["For each company, check BLOCK_* toggle and parse if enabled"]
CheckToggles --> ModeBalAudit{"Mode is 'balanced' or 'audit'?"}
ModeBalAudit --> |Yes| ClearCorp["Clear CORP_V4/CORP_V6 (no corp CIDRs)"]
ModeBalAudit --> |No| KeepCorp["Keep corp CIDRs"]
SkipCorp --> GenUnbound["Generate unbound-block.conf (sorted unique domains)"]
ClearCorp --> GenUnbound
KeepCorp --> GenUnbound
GenUnbound --> GenNFT["Generate nft-block.nft (define sets for DNS and corp CIDRs)"]
GenNFT --> End(["Done"])
```

**Diagram sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Detailed Component Analysis

### build-lists.sh: Parsing, Filtering, and Output Generation
- Configuration loading: Defaults are defined and then overridden by sourcing prime-firewall.conf when present.
- Allowlist integration: Reads allowlist.conf into associative arrays keyed by value; supports DOMAIN, CIDR4, and CIDR6.
- Entry parsing: parse_list() normalizes lines, strips comments, trims whitespace, and categorizes entries by kind and target (dns vs corp).
- Third-party DNS: If BLOCK_THIRD_PARTY_DNS=1, adds DNS endpoint CIDRs and related domains to DNS sets.
- Security threats: Always parsed as corp entries to ensure sinkholing of known bad domains.
- Company lists: Conditionally parsed based on per-company BLOCK_* toggles unless PRIME_FW_MODE=panic.
- Mode behavior:
  - strict: All collected entries are used.
  - balanced/audit: Corp CIDRs are cleared; only DNS sinkholes remain.
  - panic: Company corp lists are skipped entirely.
- Outputs:
  - unbound-block.conf: Sorted unique DOMAIN entries converted to local-zone always_nxdomain directives.
  - nft-block.nft: Define statements for PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6 using formatted element lists.

```mermaid
sequenceDiagram
participant User as "Operator"
participant Script as "build-lists.sh"
participant Cfg as "prime-firewall.conf"
participant Lists as "Input lists"
participant OutU as "unbound-block.conf"
participant OutN as "nft-block.nft"
User->>Script : Execute build-lists.sh
Script->>Cfg : Source config (defaults + overrides)
Script->>Lists : Parse allowlist.conf, third_party_dns.list, security_threats.list, companies/*.list
Script->>Script : Apply allowlist exemptions and mode logic
Script->>OutU : Write sorted unique DOMAIN sinkholes
Script->>OutN : Write define statements for DNS and corp CIDR sets
Script-->>User : Print summary counts
```

**Diagram sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Input List Formats and Parsing Logic
All input files follow a simple line format:
- Kind prefix followed by a space and value:
  - DOMAIN <name>
  - CIDR4 <ipv4/cidr>
  - CIDR6 <ipv6/cidr>
- Lines beginning with # are treated as comments and ignored.
- Whitespace is trimmed; empty lines are skipped.

Parsing targets:
- dns: Used for third-party DNS endpoints (CIDRs and associated domains).
- corp: Used for corporate/telemetry CIDRs and security threat domains.

Allowlist precedence:
- Entries present in allowlist.conf are excluded from final outputs regardless of source list.

```mermaid
flowchart TD
LStart(["Read line"]) --> Strip["Strip comment and trim"]
Strip --> Empty{"Empty?"}
Empty --> |Yes| NextLine["Next line"]
Empty --> |No| Split["Split kind and value"]
Split --> Kind{"Kind"}
Kind --> |DOMAIN| AddDomain["Add to DOMAINS if not in allowlist"]
Kind --> |CIDR4| AddV4["Add to DNS_V4 or CORP_V4 depending on target"]
Kind --> |CIDR6| AddV6["Add to DNS_V6 or CORP_V6 depending on target"]
AddDomain --> NextLine
AddV4 --> NextLine
AddV6 --> NextLine
NextLine --> LEnd(["Continue until EOF"])
```

**Diagram sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

**Section sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

### Mode-Specific Behavior
- strict: Collects all entries (DNS and corp) and generates both Unbound sinkholes and nftables sets.
- balanced: Generates Unbound sinkholes but clears corp CIDRs so no kernel-level blocking of corporate ranges occurs.
- audit: Same as balanced regarding corp CIDRs; intended for logging and operator decisions.
- panic: Skips company corp lists entirely; only third-party DNS and security threats may be included depending on other toggles.

These behaviors are enforced directly in the script’s control flow after parsing.

**Section sources**
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Unbound DNS Sinkhole Generation
- The script writes local-zone directives for each unique DOMAIN entry.
- Each directive uses always_nxdomain to sinkhole the domain.
- The resulting file is included by unbound.conf, enabling zero-trust resolution without external resolvers.

```mermaid
flowchart TD
Domains["Unique DOMAINS"] --> Format["Format as 'local-zone: \"domain.\" always_nxdomain'"]
Format --> Write["Write to unbound-block.conf"]
Write --> Include["unbound.conf includes generated file"]
```

**Diagram sources**
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)

**Section sources**
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### nftables Rule Set Integration
- The script generates define statements for four sets:
  - PRIME_DNS_BLOCK_V4
  - PRIME_DNS_BLOCK_V6
  - PRIME_CORP_BLOCK_V4
  - PRIME_CORP_BLOCK_V6
- These defines are consumed by prime-firewall.nft via include and referenced in set elements.
- The nftables ruleset enforces:
  - Zero third-party DNS leaks (only unbound can use port 53/853)
  - Blocking of known third-party DNS IPs
  - Blocking of corporate CIDRs for anti-tracking
  - Operator-approved exceptions and WireGuard tunnel allowance

```mermaid
graph LR
Gen["nft-block.nft (defines)"] --> Inc["prime-firewall.nft include"]
Inc --> Sets["Sets: third_party_dns_v4/v6, blocked_company_v4/v6"]
Sets --> Rules["Rules: DNS leak prevention, 3P-DNS drop, corp CIDR drop"]
```

**Diagram sources**
- [build-lists.sh:125-142](file://firewall/lists/build-lists.sh#L125-L142)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:125-142](file://firewall/lists/build-lists.sh#L125-L142)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Dependency Analysis
- build-lists.sh depends on:
  - prime-firewall.conf for mode and toggles
  - allowlist.conf for exemptions
  - third_party_dns.list for DNS endpoint blocking
  - security_threats.list for always-included threat domains
  - companies/*.list for per-company blocking
- Generated outputs depend on:
  - unbound.conf including unbound-block.conf
  - prime-firewall.nft including nft-block.nft and referencing set names

```mermaid
graph TB
BLS["build-lists.sh"] --> CFG["prime-firewall.conf"]
BLS --> ALLOW["allowlist.conf"]
BLS --> TP["third_party_dns.list"]
BLS --> SEC["security_threats.list"]
BLS --> G["google.list"]
BLS --> M["meta.list"]
BLS --> MS["microsoft.list"]
BLS --> A["amazon.list"]
BLS --> AP["apple.list"]
BLS --> B["bytedance.list"]
BLS --> U["unbound-block.conf"]
BLS --> N["nft-block.nft"]
U --> UC["unbound.conf"]
N --> NF["prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- Deduplication and sorting:
  - Unique domain sinkholes are produced via sort -u to minimize Unbound directives.
  - Large numbers of entries increase memory usage in associative arrays and shell pipelines.
- I/O patterns:
  - Sequential read of each list file; consider concatenating and pre-sorting for very large datasets to reduce repeated passes.
- Shell overhead:
  - xargs trimming and while-read loops add CPU cost; for massive lists, consider awk/sed preprocessing to normalize and filter once.
- nftables set size:
  - Very large CIDR sets can impact rule evaluation time; keep corp CIDRs minimal and precise.
- Tuning recommendations:
  - Preprocess lists offline to remove duplicates and normalize formats.
  - Use balanced/audit modes to avoid large corp CIDR sets when not needed.
  - Monitor generated file sizes and adjust list granularity accordingly.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Build fails due to missing config:
  - Ensure prime-firewall.conf exists in the expected path or set PRIME_FW_CONF environment variable.
  - Verify file permissions and that the script has read access.
- No entries appear in outputs:
  - Confirm BLOCK_* toggles are set to 1 in prime-firewall.conf.
  - Check allowlist.conf for accidental exemptions matching your entries.
  - Validate list syntax: each line must start with DOMAIN, CIDR4, or CIDR6 followed by a space and value.
- Unexpected behavior in balanced/audit modes:
  - Corp CIDRs are intentionally cleared; verify this is desired.
- Panic mode effects:
  - Company corp lists are skipped; confirm PRIME_FW_MODE setting.
- Verifying generated outputs:
  - Inspect unbound-block.conf for local-zone directives corresponding to expected domains.
  - Inspect nft-block.nft for define statements containing expected CIDR sets.
  - Confirm unbound.conf includes the generated file and prime-firewall.nft includes the generated nft snippet.
- Debugging list processing:
  - Temporarily echo intermediate arrays or write debug logs to trace which lists were parsed and filtered.
  - Test individual lists by running parse_list manually with a specific target.

**Section sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Conclusion
The blocklist build process centralizes privacy controls by compiling multiple curated lists into targeted DNS sinkholes and kernel packet filters. It respects user allowlist exemptions, per-company toggles, and firewall modes to produce consistent, auditable outputs for Unbound and nftables. By understanding the parsing logic, mode behavior, and integration points, operators can confidently maintain and optimize their blocklists for maximum privacy and performance.

[No sources needed since this section summarizes without analyzing specific files]