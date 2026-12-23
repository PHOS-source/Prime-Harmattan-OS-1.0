# Third-Party DNS Blocklist Management

<cite>
**Referenced Files in This Document**
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains how Prime Firewall manages third-party DNS blocklists to ensure applications cannot bypass the local root-recursive Unbound resolver. It details the format of the third-party DNS list, how the build script compiles entries into nftables and Unbound artifacts, and provides guidance for adding new providers, testing effectiveness, and maintaining the lists safely.

## Project Structure
The DNS blocking system spans a small set of focused files:
- A declarative list of third-party DNS endpoints (IPs and domains).
- A build script that parses lists and generates Unbound sinkhole rules and nftables sets.
- The nftables ruleset that enforces zero DNS leaks and blocks known third-party resolvers.
- Configuration toggles controlling which lists are included.
- Tests that validate generated outputs and syntax.

```mermaid
graph TB
A["third_party_dns.list"] --> B["build-lists.sh"]
C["companies/*.list"] --> B
D["allowlist.conf"] --> B
B --> E["generated/unbound-block.conf"]
B --> F["generated/nft-block.nft"]
F --> G["prime-firewall.nft"]
H["prime-firewall.conf"] --> B
```

**Diagram sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Core Components
- third_party_dns.list: Declares third-party DNS endpoints using three entry types: CIDR4, CIDR6, and DOMAIN.
- build-lists.sh: Parses allowlist and company/DNS lists, filters by mode, and emits Unbound sinkholes and nftables variable definitions.
- prime-firewall.nft: Includes generated variables and applies output hooks to enforce DNS-only via unbound and drop third-party DNS IPs.
- prime-firewall.conf: Controls modes and toggles for blocking third-party DNS and per-company lists.
- allowlist.conf: Exemptions for specific domains or CIDRs.
- google.list: Example company list showing both DOMAIN and CIDR entries.
- test-firewall.sh: Validates generated outputs and nftables syntax.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Architecture Overview
The pipeline is simple and deterministic:
- Input lists define what to block.
- build-lists.sh reads configuration and lists, then writes:
  - Unbound sinkhole rules for domains.
  - nftables variable definitions for IPv4/IPv6 CIDRs.
- prime-firewall.nft includes those variables and enforces:
  - Only unbound may use port 53/TCP+UDP and DoT 853.
  - Known third-party DNS IPs are dropped on all ports (including DoH :443).
  - Corporate tracking ranges are blocked.
  - Operator-approved exceptions are allowed.

```mermaid
sequenceDiagram
participant Admin as "Admin"
participant Script as "build-lists.sh"
participant Lists as "Lists & Config"
participant Gen as "Generated Artifacts"
participant NFTables as "nftables Ruleset"
Admin->>Script : Run build-lists.sh
Script->>Lists : Read third_party_dns.list, companies/*.list, allowlist.conf, prime-firewall.conf
Script->>Gen : Write unbound-block.conf (local-zone sinkholes)
Script->>Gen : Write nft-block.nft (define PRIME_DNS_BLOCK_V4/V6, PRIME_CORP_BLOCK_V4/V6)
NFTables->>Gen : Include nft-block.nft
NFTables->>NFTables : Enforce output hook rules (DNS leak prevention, 3P DNS drops)
Admin-->>Admin : Verify with tests/test-firewall.sh
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Detailed Component Analysis

### third_party_dns.list Format
- Supported entry types:
  - CIDR4: IPv4 address with prefix length (e.g., /32).
  - CIDR6: IPv6 address with prefix length (e.g., /128).
  - DOMAIN: Fully qualified domain name used for Unbound sinkhole.
- Comments start with # and are ignored.
- Entries are grouped by provider for readability; grouping has no effect on parsing.

Examples present in the file include Google Public DNS, Cloudflare DNS, Quad9, OpenDNS/Cisco Umbrella, and AdGuard/NextDNS. Each provider typically lists both IPv4 and IPv6 addresses plus one or more domain names.

Rationale: Blocking these endpoints ensures apps cannot bypass the local Unbound resolver, preventing DNS history leakage and enabling consistent policy enforcement at the kernel layer.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)

### build-lists.sh Processing Logic
Key behaviors:
- Loads defaults and optional overrides from prime-firewall.conf.
- Reads allowlist.conf to exempt specific domains or CIDRs.
- Parses input lists (third-party DNS and company lists) into arrays:
  - DOMAINS for Unbound sinkholes.
  - DNS_V4/DNS_V6 for third-party DNS CIDRs.
  - CORP_V4/CORP_V6 for corporate/tracking CIDRs.
- Applies mode-aware logic:
  - In balanced/audit modes, corporate CIDR arrays are cleared so only domains are sinkholed.
  - Company lists are included unless PRIME_FW_MODE is panic.
- Generates:
  - unbound-block.conf with local-zone always_nxdomain entries for each domain.
  - nft-block.nft with define statements for PRIME_DNS_BLOCK_V4/V6 and PRIME_CORP_BLOCK_V4/V6.

```mermaid
flowchart TD
Start(["Start"]) --> LoadConf["Load prime-firewall.conf"]
LoadConf --> ParseAllow["Parse allowlist.conf"]
ParseAllow --> ParseThird["Parse third_party_dns.list (if enabled)"]
ParseThird --> ParseCorp["Parse companies/*.list (mode-dependent)"]
ParseCorp --> ModeCheck{"Mode == balanced|audit?"}
ModeCheck --> |Yes| ClearCorp["Clear CORP_V4/V6"]
ModeCheck --> |No| KeepCorp["Keep CORP arrays"]
ClearCorp --> EmitUnbound["Emit unbound-block.conf"]
KeepCorp --> EmitUnbound
EmitUnbound --> EmitNFT["Emit nft-block.nft"]
EmitNFT --> End(["End"])
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)

### prime-firewall.nft Enforcement
- Includes generated nft-block.nft.
- Defines sets for third-party DNS and corporate CIDRs using auto-merge intervals.
- Output chain:
  - Accepts loopback and established connections.
  - Allows essential bootstrap traffic (DHCP, NTP, WireGuard).
  - Restricts DNS (port 53 TCP/UDP and DoT 853) to the unbound user only.
  - Drops packets to third-party DNS IPs on any port (including DoH :443).
  - Drops corporate tracking CIDRs.
  - Allows operator-approved endpoints and wg0 interface.
  - Logs and drops other outbound requests.

```mermaid
flowchart TD
OutStart(["Output Chain Entry"]) --> Loopback["Accept loopback"]
Loopback --> Established["Accept established/related"]
Established --> Bootstrap["Allow DHCP/NTP/WireGuard"]
Bootstrap --> DNSRule["Only unbound may use :53/:853"]
DNSRule --> Drop3P["Drop packets to third-party DNS IPs"]
Drop3P --> DropCorp["Drop corporate tracking CIDRs"]
DropCorp --> AllowOp["Allow operator-approved + wg0"]
AllowOp --> LogDrop["Log and drop remaining"]
LogDrop --> OutEnd(["Exit"))
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Adding New DNS Providers
Steps:
1. Identify the provider’s public resolver IPs and associated domains (both IPv4 and IPv6 where available).
2. Add entries to third_party_dns.list using:
   - CIDR4 <ip>/<prefix>
   - CIDR6 <ipv6>/<prefix>
   - DOMAIN <fqdn>
3. If you need to exempt a specific endpoint, add it to allowlist.conf using DOMAIN or CIDR4/CIDR6.
4. Rebuild the lists:
   - Run the build script to regenerate artifacts.
5. Validate:
   - Ensure generated files exist and contain expected entries.
   - Optionally run nft syntax check if nft is available.

Validation references:
- Generated Unbound sinkholes should include your added domains.
- Generated nftables variables should include your added CIDRs.
- Tests assert presence of known entries like 8.8.8.8/32 and 1.1.1.1/32.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Testing Rule Effectiveness
- Build step: Execute the build script to generate artifacts.
- File checks: Confirm generated files are non-empty and contain expected entries.
- Syntax check: If nft is installed, validate the generated nftables file syntax.
- Functional checks:
  - Ensure no forward-zone directives exist in Unbound configuration.
  - Confirm known third-party DNS entries appear in generated outputs.

**Section sources**
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Maintaining the List
- Keep entries grouped by provider for clarity.
- Use comments to explain rationale for new entries.
- Regularly review and update IP prefixes as providers change infrastructure.
- Use allowlist.conf sparingly for legitimate exemptions.
- Rebuild after changes and re-run validation.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Dependency Analysis
- build-lists.sh depends on:
  - prime-firewall.conf for mode and toggles.
  - allowlist.conf for exemptions.
  - third_party_dns.list for DNS endpoints.
  - companies/*.list for corporate tracking domains and CIDRs.
- prime-firewall.nft depends on generated nft-block.nft for variable definitions.
- Tests depend on generated files and optionally nft binary.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Script["build-lists.sh"]
Allow["allowlist.conf"] --> Script
DNSList["third_party_dns.list"] --> Script
CorpList["companies/*.list"] --> Script
Script --> UnboundOut["unbound-block.conf"]
Script --> NFTOut["nft-block.nft"]
NFTOut --> NFTRules["prime-firewall.nft"]
Tests["test-firewall.sh"] --> UnboundOut
Tests --> NFTOut
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

## Performance Considerations
- nftables interval sets with auto-merge efficiently match large CIDR ranges.
- Rate-limited logging prevents log storms while still capturing anomalies.
- Keeping lists concise reduces memory usage and improves rule evaluation speed.
- Avoid overly broad CIDRs; prefer precise prefixes to minimize collateral drops.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Missing generated files:
  - Ensure the build script runs successfully and creates generated/unbound-block.conf and generated/nft-block.nft.
- Unexpected app connectivity:
  - Verify third_party_dns.list contains the provider’s IPs/domains.
  - Check allowlist.conf for accidental exemptions.
- nftables syntax errors:
  - Validate generated nft-block.nft with nft -c -f when available.
- Unbound misconfiguration:
  - Ensure no forward-zone directives exist in unbound.conf.
- Mode-related behavior:
  - In balanced/audit modes, corporate CIDRs are intentionally excluded from blocking; verify expectations.

**Section sources**
- [test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Conclusion
Prime Firewall’s third-party DNS blocklist system uses a clear, declarative format and a deterministic build process to enforce strict DNS policies. By maintaining accurate entries in third_party_dns.list, leveraging allowlist.conf for targeted exemptions, and validating through automated tests, operators can reliably prevent DNS leaks and maintain privacy-preserving network behavior across devices.

[No sources needed since this section summarizes without analyzing specific files]