# Company Blocklist Management

<cite>
**Referenced Files in This Document**
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [google.list](file://firewall/lists/companies/google.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [amazon.list](file://firewall/lists/companies/amazon.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [microsoft.list](file://firewall/lists/companies/microsoft.list)
- [bytedance.list](file://firewall/lists/companies/bytedance.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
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
This document explains the company blocklist management system used by Prime Firewall. It covers how per-company blocking toggles are configured, the structure and format of company-specific blocklist files, and how the build process compiles these lists into nftables rules and Unbound DNS sinkholes. It also documents CIDR notation support, comment handling, adding new companies, maintaining IP ranges, and testing effectiveness.

## Project Structure
The blocklist system lives under the firewall module:
- Configuration for runtime behavior and toggles is in the firewall configuration file.
- Per-company blocklists are stored as individual list files.
- A build script aggregates lists into generated artifacts consumed by nftables and Unbound.
- The nftables ruleset includes generated definitions to enforce blocking at the kernel level.

```mermaid
graph TB
CFG["prime-firewall.conf"] --> BLD["build-lists.sh"]
L1["google.list"] --> BLD
L2["meta.list"] --> BLD
L3["amazon.list"] --> BLD
L4["apple.list"] --> BLD
L5["microsoft.list"] --> BLD
L6["bytedance.list"] --> BLD
TP["third_party_dns.list"] --> BLD
SEC["security_threats.list"] --> BLD
ALW["allowlist.conf"] --> BLD
BLD --> GEN_NFT["generated/nft-block.nft"]
BLD --> GEN_UNB["generated/unbound-block.conf"]
NFT["prime-firewall.nft"] --> |includes| GEN_NFT
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Core Components
- Per-company blocking toggles: Boolean flags that enable or disable inclusion of each company’s list during build.
- Company list files: Text files with entries for domains and IP ranges (CIDR).
- Build script: Reads configuration and lists, filters allowlist exceptions, and generates Unbound and nftables artifacts.
- nftables ruleset: Includes generated definitions and enforces blocking rules for DNS leaks, third-party DNS endpoints, and corporate tracking CIDRs.

Key responsibilities:
- prime-firewall.conf defines mode and per-company toggles.
- build-lists.sh parses lists, applies allowlist exemptions, and outputs generated artifacts.
- prime-firewall.nft consumes generated artifacts to define sets and apply blocking rules.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The system follows a clear pipeline:
- Configuration and toggles determine which company lists are included.
- The build script reads all relevant lists, strips comments, deduplicates, and separates entries by type (domain vs IPv4/IPv6 CIDR).
- Generated artifacts include:
  - Unbound configuration with local-zone sinkholes for blocked domains.
  - nftables definitions for DNS and corporate CIDR sets.
- The nftables ruleset uses these sets to drop traffic to known bad endpoints and track telemetry ranges.

```mermaid
sequenceDiagram
participant User as "Operator"
participant Conf as "prime-firewall.conf"
participant Builder as "build-lists.sh"
participant Lists as "Company & System Lists"
participant GenNFT as "generated/nft-block.nft"
participant GenUnb as "generated/unbound-block.conf"
participant NFTrules as "prime-firewall.nft"
User->>Conf : Set PRIME_FW_MODE and BLOCK_* toggles
User->>Builder : Run build-lists.sh
Builder->>Conf : Source configuration
Builder->>Lists : Parse DOMAIN/CIDR4/CIDR6 entries
Builder->>GenUnb : Write unbound-block.conf
Builder->>GenNFT : Write nft-block.nft
NFTrules->>GenNFT : Include generated definitions
NFTrules-->>User : Enforce blocking via nftables sets
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Detailed Component Analysis

### Configuration File: prime-firewall.conf
- Defines firewall mode and per-company blocking toggles.
- Toggles control whether each company’s list is parsed and included in generated artifacts.
- Also controls third-party DNS enforcement and logging prefixes.

Important fields:
- PRIME_FW_MODE: strict, balanced, audit, panic.
- BLOCK_THIRD_PARTY_DNS: enables third-party DNS blocking.
- BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE: per-company toggles.

Behavioral notes:
- In non-panic modes, only enabled company lists are parsed.
- In balanced or audit modes, corporate CIDR arrays are cleared so only domain sinkholes are applied.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Build Script: build-lists.sh
Responsibilities:
- Load defaults and source configuration.
- Parse allowlist exemptions.
- Parse input lists (company, third-party DNS, security threats).
- Generate Unbound local-zone entries for blocked domains.
- Generate nftables definitions for DNS and corporate CIDR sets.
- Respect mode-based behavior (e.g., clearing corp CIDRs in balanced/audit).

Parsing logic:
- Comments are stripped before processing lines.
- Lines are split into kind and value; supported kinds:
  - DOMAIN: added to domain list unless allowed.
  - CIDR4: added to IPv4 arrays depending on target (dns or corp).
  - CIDR6: added to IPv6 arrays depending on target (dns or corp).
- Allowlist exemptions:
  - Exact domains and CIDR4/CIDR6 values can be exempted from blocking.

Generated outputs:
- unbound-block.conf: local-zone sinkholes for blocked domains.
- nft-block.nft: defines PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6 sets.

Mode effects:
- Panic mode skips company parsing entirely.
- Balanced/audit modes clear corporate CIDR arrays after parsing.

```mermaid
flowchart TD
Start(["Start build-lists.sh"]) --> LoadConf["Load defaults and source config"]
LoadConf --> ParseAllow["Parse allowlist.conf"]
ParseAllow --> ParseThird{"BLOCK_THIRD_PARTY_DNS?"}
ParseThird --> |Yes| ParseTP["Parse third_party_dns.list"]
ParseThird --> |No| SkipTP["Skip third-party DNS"]
ParseTP --> ParseSec["Parse security_threats.list"]
SkipTP --> ParseSec
ParseSec --> ModeCheck{"PRIME_FW_MODE == panic?"}
ModeCheck --> |Yes| SkipCorp["Skip company lists"]
ModeCheck --> |No| ParseCorp["Parse enabled company lists"]
ParseCorp --> ModeEffect{"Mode == balanced or audit?"}
ModeEffect --> |Yes| ClearCorp["Clear corporate CIDR arrays"]
ModeEffect --> |No| KeepCorp["Keep corporate CIDR arrays"]
ClearCorp --> GenUnb["Generate unbound-block.conf"]
KeepCorp --> GenUnb
GenUnb --> GenNFT["Generate nft-block.nft"]
GenNFT --> End(["Done"])
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Company List Format
Each company list file contains:
- Comment lines starting with # (ignored by parser).
- Entries with a kind prefix followed by a space and value:
  - DOMAIN <name>: Adds a domain to be sinkholed in Unbound.
  - CIDR4 <ipv4/cidr>: Adds an IPv4 range to corporate or DNS set depending on context.
  - CIDR6 <ipv6/cidr>: Adds an IPv6 range similarly.

Examples of supported entries:
- Domain entries for analytics, telemetry, and ad networks.
- IPv4 CIDR blocks for telemetry and tracking ranges.
- IPv6 CIDR blocks for modern stacks.

Comment preservation:
- Comments are stripped during parsing and do not appear in generated artifacts.
- The generator writes its own header comment indicating mode and origin.

CIDR notation support:
- Both IPv4 and IPv6 CIDR ranges are supported.
- Ranges are aggregated into nftables sets with interval flags for efficient matching.

**Section sources**
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)

### nftables Integration: prime-firewall.nft
- Includes generated nft-block.nft to load PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6.
- Defines sets with interval flags and auto-merge for efficient CIDR matching.
- Applies blocking rules:
  - Anti-DNS-leak: Only unbound may send DNS; others are logged and dropped.
  - Third-party DNS: Drops packets to known public DNS endpoints.
  - Corporate CIDRs: Drops packets to tracked company ranges.
  - Operator-approved endpoints: Allows explicitly approved addresses.

```mermaid
classDiagram
class NftRules {
+include "generated/nft-block.nft"
+set third_party_dns_v4
+set third_party_dns_v6
+set blocked_company_v4
+set blocked_company_v6
+chain output
}
class GeneratedDefs {
+define PRIME_DNS_BLOCK_V4
+define PRIME_DNS_BLOCK_V6
+define PRIME_CORP_BLOCK_V4
+define PRIME_CORP_BLOCK_V6
}
NftRules --> GeneratedDefs : "uses"
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [build-lists.sh:136-142](file://firewall/lists/build-lists.sh#L136-L142)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Allowlist and Exceptions: allowlist.conf
- Provides exact domain and CIDR exemptions.
- Parser loads allowlist into associative arrays and excludes matching entries from blocking.
- Useful for whitelisting specific services or internal ranges.

**Section sources**
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)

### Third-Party DNS and Security Threats
- third_party_dns.list enumerates known public DNS endpoints and DoH resolvers.
- security_threats.list adds malware/phishing/ad-fraud domains always sinkholed.
- These are parsed alongside company lists and contribute to Unbound and nftables outputs.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:94-101](file://firewall/lists/build-lists.sh#L94-L101)

## Dependency Analysis
- prime-firewall.conf influences which company lists are parsed and what mode is active.
- build-lists.sh depends on:
  - prime-firewall.conf for toggles and mode.
  - allowlist.conf for exemptions.
  - third_party_dns.list and security_threats.list for additional entries.
  - company list files for per-company data.
- prime-firewall.nft depends on generated nft-block.nft for set definitions.

```mermaid
graph LR
CFG["prime-firewall.conf"] --> BLD["build-lists.sh"]
ALW["allowlist.conf"] --> BLD
TP["third_party_dns.list"] --> BLD
SEC["security_threats.list"] --> BLD
G["google.list"] --> BLD
M["meta.list"] --> BLD
A["amazon.list"] --> BLD
AP["apple.list"] --> BLD
MS["microsoft.list"] --> BLD
BY["bytedance.list"] --> BLD
BLD --> GEN["nft-block.nft / unbound-block.conf"]
NFT["prime-firewall.nft"] --> GEN
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- nftables sets use interval flags and auto-merge for efficient CIDR matching.
- Rate limiting is applied to log-heavy rules to avoid excessive logging overhead.
- In balanced/audit modes, corporate CIDR arrays are cleared to reduce rule complexity while retaining domain sinkholes.
- Deduplication and sorting ensure minimal set sizes and predictable performance.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Company list not applied:
  - Ensure the corresponding BLOCK_* toggle is set to 1 in prime-firewall.conf.
  - Verify the list file exists and has valid entries.
- Unexpected allowlisting:
  - Check allowlist.conf for matching DOMAIN or CIDR entries.
- No effect in balanced/audit mode:
  - Corporate CIDRs are intentionally cleared; only domain sinkholes are active.
- DNS still leaking:
  - Confirm ENFORCE_UNBOUND_ONLY and BLOCK_THIRD_PARTY_DNS are enabled.
  - Validate third_party_dns.list includes external resolvers you expect to block.
- Testing effectiveness:
  - Re-run the build script to regenerate artifacts.
  - Inspect generated nft-block.nft for expected PRIME_*_BLOCK_V4/V6 definitions.
  - Use network tools to confirm drops to blocked IPs/domains and logs with configured prefixes.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Conclusion
The company blocklist system provides fine-grained control over blocking major tech companies’ telemetry and tracking endpoints. By configuring per-company toggles, maintaining accurate list entries, and leveraging the build pipeline, operators can enforce strong privacy protections through both DNS sinkholes and kernel-level CIDR blocking. Regular updates and careful allowlisting ensure accuracy and usability.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### How to Add a New Company
Steps:
- Create a new list file under firewall/lists/companies/<company>.list.
- Add entries using supported formats:
  - DOMAIN <name>
  - CIDR4 <ipv4/cidr>
  - CIDR6 <ipv6/cidr>
- Add a corresponding toggle in prime-firewall.conf (e.g., BLOCK_<COMPANY>=1).
- Update build-lists.sh to parse the new list when the toggle is enabled.
- Re-run the build script to generate updated artifacts.
- Test by verifying generated nft-block.nft includes new CIDR sets and that traffic is blocked as expected.

**Section sources**
- [build-lists.sh:103-110](file://firewall/lists/build-lists.sh#L103-L110)
- [prime-firewall.conf:14-20](file://firewall/etc/prime-firewall.conf#L14-L20)

### Maintaining Accuracy of IP Ranges
- Periodically review and update CIDR entries based on vendor announcements and network changes.
- Remove obsolete ranges and add new ones to keep lists precise.
- Use allowlist.conf to temporarily exempt critical services while validating changes.
- Validate generated artifacts after updates to ensure correctness.

**Section sources**
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [prime-firewall.nft:10-37](file://firewall/etc/nftables/prime-firewall.nft#L10-L37)

### Testing Blocklist Effectiveness
- Rebuild lists to refresh generated artifacts.
- Inspect generated nft-block.nft for expected PRIME_*_BLOCK_V4/V6 definitions.
- Monitor logs with configured prefixes to verify drops.
- Use network diagnostics to confirm blocked domains resolve to NXDOMAIN via Unbound and blocked IPs are dropped by nftables.

**Section sources**
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)