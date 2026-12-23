# Company Blocklist System

<cite>
**Referenced Files in This Document**
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [google.list](file://firewall/lists/companies/google.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [microsoft.list](file://firewall/lists/companies/microsoft.list)
- [amazon.list](file://firewall/lists/companies/amazon.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [bytedance.list](file://firewall/lists/companies/bytedance.list)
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
This document explains the modular company blocklist system that protects privacy by blocking telemetry and tracking at two layers:
- DNS layer: domains are sinkholed via Unbound using always_nxdomain.
- Kernel packet layer: corporate CIDR ranges are dropped at the Linux kernel nftables output hook.

The system is driven by per-company list files under firewall/lists/companies/*.list, a build script that compiles these lists into artifacts consumed by Unbound and nftables, and a configuration file that toggles behavior per company and mode. An allowlist mechanism lets users exempt specific domains or CIDRs from blocking.

## Project Structure
The relevant components live under firewall/:
- Lists: source blocklists and allowlist
  - firewall/lists/companies/*.list (per-company tracking domains and telemetry CIDRs)
  - firewall/lists/third_party_dns.list (known third-party DNS endpoints)
  - firewall/lists/security_threats.list (malware/phishing/ad-fraud/cross-app telemetry)
  - firewall/lists/allowlist.conf (user exemptions)
- Build tool:
  - firewall/lists/build-lists.sh (compiles lists into generated artifacts)
- Generated artifacts (consumed by services):
  - firewall/generated/unbound-block.conf (Unbound local-zone rules)
  - firewall/generated/nft-block.nft (nftables set definitions)
- Service configurations:
  - firewall/etc/unbound/unbound.conf (includes generated unbound-block.conf)
  - firewall/etc/nftables/prime-firewall.nft (includes generated nft-block.nft)
- Runtime configuration:
  - firewall/etc/prime-firewall.conf (mode and per-company toggles)

```mermaid
graph TB
subgraph "Lists"
A["companies/*.list"]
B["third_party_dns.list"]
C["security_threats.list"]
D["allowlist.conf"]
end
subgraph "Build"
E["build-lists.sh"]
end
subgraph "Generated"
F["generated/unbound-block.conf"]
G["generated/nft-block.nft"]
end
subgraph "Services"
H["unbound.conf"]
I["prime-firewall.nft"]
end
A --> E
B --> E
C --> E
D --> E
E --> F
E --> G
H --> F
I --> G
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-10](file://firewall/etc/nftables/prime-firewall.nft#L1-L10)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Core Components
- Per-company blocklists: Each file contains DOMAIN entries for tracking endpoints and CIDR4/CIDR6 entries for telemetry networks.
- Allowlist: Exempts specific domains or CIDRs from being blocked.
- Build script: Parses all inputs, applies toggles and mode logic, and emits:
  - unbound-block.conf with local-zone always_nxdomain rules for domains
  - nft-block.nft with define statements for IPv4/IPv6 sets used by nftables
- Unbound configuration: Includes the generated unbound-block.conf to sinkhole domains.
- nftables ruleset: Includes the generated nft-block.nft and drops packets to known third-party DNS and corporate CIDRs at the output hook.
- Runtime configuration: Controls mode and per-company toggles.

Key behaviors:
- In strict/balanced/audit modes, company lists are parsed unless PRIME_FW_MODE=panic.
- In balanced/audit modes, corporate CIDRs are intentionally cleared so only domain sinkholes apply.
- Third-party DNS blocking can be enabled/disabled via BLOCK_THIRD_PARTY_DNS.
- Security threats are always included as corp targets.

**Section sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
The system uses a two-layer approach:
- DNS sinkholing: Unbound resolves listed domains to NXDOMAIN via local-zone always_nxdomain.
- Packet dropping: nftables drops outbound traffic to known third-party DNS endpoints and corporate CIDRs.

```mermaid
sequenceDiagram
participant App as "Application"
participant Unbound as "Unbound Resolver"
participant NF as "nftables Output Hook"
participant Net as "Network"
App->>Unbound : DNS query for tracked domain
Unbound->>Unbound : Check local-zone always_nxdomain
Unbound-->>App : NXDOMAIN (sinkhole)
App->>NF : Outbound TCP/UDP to corporate CIDR
NF->>NF : Match @blocked_company_v4/v6
NF-->>App : Drop (logged if rate-limited)
App->>NF : Outbound DNS to third-party resolver
NF->>NF : Match @third_party_dns_v4/v6
NF-->>App : Drop (logged if rate-limited)
```

**Diagram sources**
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:86-119](file://firewall/etc/nftables/prime-firewall.nft#L86-L119)

## Detailed Component Analysis

### Build Pipeline and Compilation Logic
The build script:
- Loads defaults and overrides from prime-firewall.conf.
- Parses allowlist.conf into associative arrays for domains and CIDRs.
- Parses third-party DNS and security threats lists.
- Conditionally parses per-company lists based on PRIME_FW_MODE and per-company toggles.
- Clears corporate CIDRs in balanced/audit modes.
- Emits:
  - unbound-block.conf with local-zone always_nxdomain lines for each domain.
  - nft-block.nft with define statements for IPv4/IPv6 sets.

```mermaid
flowchart TD
Start(["Start build-lists.sh"]) --> LoadConf["Load prime-firewall.conf"]
LoadConf --> ParseAllow["Parse allowlist.conf"]
ParseAllow --> ParseThird["Parse third_party_dns.list (if enabled)"]
ParseThird --> ParseThreats["Parse security_threats.list"]
ParseThreats --> ModeCheck{"PRIME_FW_MODE != panic?"}
ModeCheck --> |Yes| ParseCompanies["Parse companies/*.list based on toggles"]
ModeCheck --> |No| SkipCompanies["Skip company lists"]
ParseCompanies --> ModeFilter{"Mode == balanced or audit?"}
SkipCompanies --> ModeFilter
ModeFilter --> |Yes| ClearCorp["Clear corporate CIDRs"]
ModeFilter --> |No| KeepCorp["Keep corporate CIDRs"]
ClearCorp --> EmitUnbound["Emit unbound-block.conf"]
KeepCorp --> EmitUnbound
EmitUnbound --> EmitNFT["Emit nft-block.nft"]
EmitNFT --> End(["Done"])
```

**Diagram sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)

**Section sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)

### Unbound Sinkhole Integration
Unbound includes the generated unbound-block.conf which contains local-zone always_nxdomain directives for every domain collected from the lists. This ensures queries for tracked domains resolve to NXDOMAIN without contacting external servers.

```mermaid
graph LR
U["unbound.conf"] --> G["generated/unbound-block.conf"]
G --> Z["local-zone always_nxdomain"]
```

**Diagram sources**
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)

**Section sources**
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [build-lists.sh:118-123](file://firewall/lists/build-lists.sh#L118-L123)

### nftables Corporate CIDR Blocking
nftables includes the generated nft-block.nft which defines sets for third-party DNS and corporate CIDRs. The output chain drops packets destined to these sets before leaving the interface.

```mermaid
graph TB
N["prime-firewall.nft"] --> S1["set third_party_dns_v4/v6"]
N --> S2["set blocked_company_v4/v6"]
N --> O["output chain"]
O --> D1["Drop to third_party_dns_*"]
O --> D2["Drop to blocked_company_*"]
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [build-lists.sh:136-142](file://firewall/lists/build-lists.sh#L136-L142)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [build-lists.sh:136-142](file://firewall/lists/build-lists.sh#L136-L142)

### Per-Company Blocklists
Each company file contains DOMAIN entries for tracking endpoints and CIDR4/CIDR6 entries for telemetry networks. These are parsed and compiled into the generated artifacts according to runtime toggles.

- Google/Alphabet: analytics, ads, crash reporting, connectivity checks, and associated IP ranges.
- Meta: Facebook/Instagram tracking endpoints and associated IP ranges.
- Microsoft: telemetry, diagnostics, advertising, and associated IP ranges.
- Amazon: ad systems, metrics, and associated IP ranges.
- Apple: metrics, diagnostics, ad attribution, and associated IP ranges.
- ByteDance: TikTok analytics and telemetry, and associated IP ranges.

```mermaid
classDiagram
class CompanyList {
+string name
+string[] domains
+string[] cidr4
+string[] cidr6
}
class Google {
+domains : analytics, ads, crash, connectivity
+cidr4 : google ranges
+cidr6 : google ipv6
}
class Meta {
+domains : facebook, instagram
+cidr4 : meta ranges
+cidr6 : meta ipv6
}
class Microsoft {
+domains : telemetry, diagnostics, ads
+cidr4 : microsoft ranges
+cidr6 : microsoft ipv6
}
class Amazon {
+domains : ads, metrics
+cidr4 : amazon ranges
+cidr6 : amazon ipv6
}
class Apple {
+domains : metrics, diagnostics, ads
+cidr4 : apple ranges
+cidr6 : apple ipv6
}
class ByteDance {
+domains : tiktok analytics
+cidr4 : bytedance ranges
}
CompanyList <|-- Google
CompanyList <|-- Meta
CompanyList <|-- Microsoft
CompanyList <|-- Amazon
CompanyList <|-- Apple
CompanyList <|-- ByteDance
```

**Diagram sources**
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

**Section sources**
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

### Allowlist Management
The allowlist allows exact domain or CIDR exemptions. The build script parses allowlist.conf and excludes any matching entries from being added to the generated artifacts.

Usage patterns:
- Add DOMAIN entries to exempt specific hostnames.
- Add CIDR4 or CIDR6 entries to exempt network ranges.

```mermaid
flowchart TD
A["allowlist.conf"] --> P["parse_list()"]
P --> M{"Match ALLOW_DOMAINS or ALLOW_CIDRS?"}
M --> |Yes| X["Exclude from DOMAINS/CORP_*"]
M --> |No| K["Include in DOMAINS/CORP_*"]
```

**Diagram sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

**Section sources**
- [build-lists.sh:33-92](file://firewall/lists/build-lists.sh#L33-L92)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

### CLI Toggles and Modes
Runtime behavior is controlled by prime-firewall.conf:
- PRIME_FW_MODE: strict, balanced, audit, panic.
- Per-company toggles: BLOCK_GOOGLE, BLOCK_META, BLOCK_MICROSOFT, BLOCK_AMAZON, BLOCK_APPLE, BLOCK_BYTEDANCE.
- BLOCK_THIRD_PARTY_DNS: enables third-party DNS blocking.

CLI commands documented in README include status, mode changes, enable/disable company blocks, allowlist additions, rebuild, and reload.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [README.md:30-42](file://firewall/README.md#L30-L42)

## Dependency Analysis
The build script depends on:
- prime-firewall.conf for runtime toggles.
- third_party_dns.list when enabled.
- security_threats.list always included as corp targets.
- companies/*.list files conditionally based on mode and toggles.
- allowlist.conf for exemptions.

The generated artifacts are consumed by:
- unbound.conf via include directive.
- prime-firewall.nft via include directive.

```mermaid
graph LR
C["prime-firewall.conf"] --> B["build-lists.sh"]
T["third_party_dns.list"] --> B
S["security_threats.list"] --> B
L["companies/*.list"] --> B
A["allowlist.conf"] --> B
B --> U["unbound-block.conf"]
B --> N["nft-block.nft"]
U --> UC["unbound.conf"]
N --> NF["prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-10](file://firewall/etc/nftables/prime-firewall.nft#L1-L10)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:55-63](file://firewall/etc/unbound/unbound.conf#L55-L63)
- [prime-firewall.nft:1-10](file://firewall/etc/nftables/prime-firewall.nft#L1-L10)

## Performance Considerations
- Unbound caching and prefetch settings reduce repeated lookups and improve resolution performance.
- nftables interval sets with auto-merge optimize large CIDR collections.
- Rate-limited logging prevents log flooding while still capturing key events.
- Balanced/audit modes clear corporate CIDRs to minimize kernel-level drops and focus on DNS sinkholing.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Services blocked unexpectedly:
  - Add the affected domain or CIDR to allowlist.conf and rebuild.
  - Temporarily disable the relevant company toggle in prime-firewall.conf and rebuild.
- DNS leaks detected:
  - Ensure BLOCK_THIRD_PARTY_DNS=1 and ENFORCE_UNBOUND_ONLY=1.
  - Verify nftables output chain rules for port 53/853 and third-party DNS sets.
- Corporate telemetry still reaching network:
  - Confirm corporate CIDRs are present in generated nft-block.nft.
  - Ensure PRIME_FW_MODE is not balanced/audit if you need CIDR blocking.
- Rebuild and reload:
  - Run the rebuild command to regenerate artifacts.
  - Reload the firewall to apply new rules.

**Section sources**
- [build-lists.sh:15-145](file://firewall/lists/build-lists.sh#L15-L145)
- [prime-firewall.nft:86-119](file://firewall/etc/nftables/prime-firewall.nft#L86-L119)
- [README.md:30-42](file://firewall/README.md#L30-L42)

## Conclusion
The modular company blocklist system provides robust privacy protection through DNS sinkholing and kernel-level packet dropping. It is configurable per company, supports allowlisting, and integrates cleanly with Unbound and nftables. Use the provided CLI commands and configuration toggles to tailor behavior to your needs, and maintain list accuracy by regularly updating the company and threat lists.

[No sources needed since this section summarizes without analyzing specific files]