# Security Threats Management

<cite>
**Referenced Files in This Document**
- [security_threats.list](file://firewall/lists/security_threats.list)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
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
This document explains the security threats management system used by Prime Firewall. It focuses on the format and structure of the security_threats.list file, how threat entries are integrated into the firewall ruleset, their priority relative to other blocking rules, and best practices for maintaining an up-to-date threat database. It also clarifies how this component fits into the overall privacy protection strategy.

## Project Structure
The security threats list is part of the firewall subsystem that compiles domain and IP blocklists into runtime artifacts consumed by Unbound (DNS sinkholing) and nftables (packet-level blocking). The key files involved are:

- firewall/lists/security_threats.list — threat definitions
- firewall/lists/build-lists.sh — list compiler producing Unbound and nftables artifacts
- firewall/etc/prime-firewall.conf — global firewall mode and toggles
- firewall/etc/nftables/prime-firewall.nft — hardened nftables ruleset including generated includes

```mermaid
graph TB
A["security_threats.list"] --> B["build-lists.sh"]
C["third_party_dns.list"] --> B
D["companies/*.list"] --> B
E["allowlist.conf"] --> B
B --> F["generated/unbound-block.conf"]
B --> G["generated/nft-block.nft"]
H["prime-firewall.conf"] --> B
G --> I["prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Core Components
- security_threats.list defines domains associated with malware, phishing, ad-fraud, and cross-app telemetry. These entries are always processed and sinkholed at DNS level and treated as corporate tracking endpoints for IP-based blocking when applicable.
- build-lists.sh parses all lists, respects allowlist exemptions, and emits:
  - unbound-block.conf: local-zone sinkholes for blocked domains
  - nft-block.nft: defines for IPv4/IPv6 CIDR sets used by nftables
- prime-firewall.conf controls modes and toggles such as third-party DNS blocking and per-company blocking.
- prime-firewall.nft enforces zero third-party DNS leaks, blocks known third-party DNS providers, drops WebRTC/STUN probes, applies company tracking CIDRs, and requires operator approval for outbound traffic.

**Section sources**
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The security threats list is compiled into both DNS and packet-level protections. The compilation pipeline ensures that threat domains are always sinkholed via Unbound and that any associated IP ranges are included in the corporate blocking set used by nftables.

```mermaid
sequenceDiagram
participant Admin as "Admin"
participant Builder as "build-lists.sh"
participant Unbound as "Unbound Config"
participant NFTables as "nftables Ruleset"
Admin->>Builder : Run rebuild
Builder->>Builder : Parse security_threats.list
Builder->>Unbound : Emit local-zone sinkholes
Builder->>NFTables : Emit PRIME_CORP_BLOCK_V4/V6 definitions
Admin->>NFTables : Reload ruleset
NFTables-->>Admin : Active policy applied
```

**Diagram sources**
- [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Detailed Component Analysis

### security_threats.list Format and Structure
- File purpose: Centralized blocklist for known malicious or privacy-invasive domains.
- Supported record types:
  - DOMAIN <name>: Adds a domain to be sinkholed at DNS level and considered for corporate tracking IP blocking.
  - CIDR4 <address/prefix>: Adds an IPv4 range to the corporate blocking set.
  - CIDR6 <address/prefix>: Adds an IPv6 range to the corporate blocking set.
- Comments: Lines beginning with # are ignored.
- Current content: The file contains only DOMAIN entries targeting mining scripts, ad networks, analytics, and telemetry services.

Notes:
- There is no explicit severity field in the file; severity is managed externally through operational processes and categorization conventions.
- Entries are always processed regardless of firewall mode, ensuring baseline protection against high-risk domains.

**Section sources**
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:56-101](file://firewall/lists/build-lists.sh#L56-L101)

### Integration With Main Firewall Rules and Priority
- DNS integration:
  - All parsed domains from security_threats.list are emitted as local-zone sinkholes in the generated Unbound configuration. This prevents resolution of threat domains even if they are reached via alternative paths.
- Packet-level integration:
  - Any CIDR entries from security_threats.list are merged into the corporate blocking sets (PRIME_CORP_BLOCK_V4/V6), which are referenced by nftables output chain rules to drop traffic to those ranges.
- Priority relative to other rules:
  - The nftables output chain applies multiple ordered checks:
    1) Allow loopback and established connections
    2) Essential bootstrap (DHCP/NTP/WireGuard)
    3) Strict enforcement of Unbound-only DNS and block third-party DNS IPs
    4) Block WebRTC/STUN and apply corporate tracking CIDRs (includes security threats CIDRs)
    5) Operator-approved endpoints and WireGuard interface
    6) Default deny with rate-limited logging
  - As a result, security threat CIDRs are enforced before general operator approval, ensuring high-priority blocking of known bad destinations.
  - Domain sinkholing via Unbound occurs at resolution time, effectively preceding any network attempt.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> Local["Allow loopback & established"]
Local --> Bootstrap["Allow DHCP/NTP/WireGuard"]
Bootstrap --> DNSLeak["Enforce Unbound-only DNS<br/>Block third-party DNS IPs"]
DNSLeak --> STUN["Block STUN/WebRTC probes"]
STUN --> CorpBlock["Apply corporate CIDRs<br/>(includes security threats)"]
CorpBlock --> Operator["Operator-approved endpoints / wg0"]
Operator --> DefaultDeny["Default deny + log"]
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [build-lists.sh:118-145](file://firewall/lists/build-lists.sh#L118-L145)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)

### Adding New Threat Entries
Recommended workflow:
1. Classify the threat:
   - Malware distribution
   - Phishing infrastructure
   - Ad-fraud and monetization networks
   - Cross-app telemetry and analytics
2. Add entries to security_threats.list using supported formats:
   - DOMAIN <name> for domain sinkholing
   - CIDR4 <address/prefix> or CIDR6 <address/prefix> for IP ranges
3. Validate syntax:
   - Ensure lines follow the expected format and avoid comments or blank lines where not intended.
4. Rebuild and reload:
   - Run the firewall rebuild command to regenerate Unbound and nftables artifacts.
   - Reload the firewall to apply changes.

Operational notes:
- If a domain must remain allowed despite being in a blocklist, add it to the allowlist so the builder excludes it from the generated outputs.
- In balanced or audit modes, corporate IP CIDRs are intentionally cleared; domain sinkholing still applies.

**Section sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [README.md:30-42](file://firewall/README.md#L30-L42)

### Categorizing Different Types of Security Risks
While the file does not enforce categories programmatically, maintain clear organization and comments within the file to reflect risk categories:
- Group related domains together under descriptive comments.
- Use consistent naming for subdomains and parent domains.
- Keep entries minimal and precise to reduce false positives.

Best practices:
- Prefer specific domains over broad wildcards.
- Include evidence or source references in comments for traceability.
- Review entries periodically to remove obsolete or low-impact targets.

[No sources needed since this section provides general guidance]

### Maintaining an Up-to-Date Threat Database
- Regularly review and update security_threats.list based on new intelligence and observed telemetry.
- Use the allowlist to temporarily or permanently exempt trusted domains while preserving overall protection.
- Monitor logs for blocked requests to identify emerging threats and refine entries.
- Rebuild and reload after updates to ensure active enforcement.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:94-145](file://firewall/lists/build-lists.sh#L94-L145)

### Relationship to Overall Privacy Protection Strategy
- Zero third-party DNS: The firewall enforces Unbound-only DNS and blocks known third-party DNS providers, complementing domain sinkholing from security_threats.list.
- Anti-tracking: Corporate tracking CIDRs include security threat ranges, reducing exposure to telemetry and ad-fraud networks.
- Mode-aware gating: Modes control strictness; in panic mode, all non-loopback traffic is blocked, providing maximum isolation.
- Encryption and secure bootstrapping: LUKS encryption settings and essential bootstrap rules ensure secure operation without leaking data.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Dependency Analysis
The security threats list depends on the builder script to produce runtime artifacts. The nftables ruleset consumes generated definitions for corporate blocking sets.

```mermaid
graph LR
S["security_threats.list"] --> B["build-lists.sh"]
T["third_party_dns.list"] --> B
C["companies/*.list"] --> B
A["allowlist.conf"] --> B
B --> U["unbound-block.conf"]
B --> N["nft-block.nft"]
N --> R["prime-firewall.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- Rate limiting: DNS leak and request logs are rate-limited to prevent log flooding.
- Set merging: nftables sets use auto-merge for efficient updates.
- Balanced/audit modes: Corporate CIDRs are cleared in these modes to reduce overhead while retaining DNS sinkholing.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Invalid rule syntax: Ensure each line follows the supported format (DOMAIN, CIDR4, CIDR6). Comments start with #.
- Changes not applied: Rebuild and reload the firewall after editing lists.
- Exemptions required: Add trusted domains or CIDRs to the allowlist to exclude them from generated outputs.
- Mode-specific behavior: In balanced or audit modes, corporate IP CIDRs are intentionally empty; rely on DNS sinkholing for domain-level protection.

**Section sources**
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:112-116](file://firewall/lists/build-lists.sh#L112-L116)
- [README.md:30-42](file://firewall/README.md#L30-L42)

## Conclusion
The security threats management system provides robust, layered protection by sinkholing malicious domains at DNS resolution and blocking associated IP ranges at the packet level. Its integration with the main firewall rules ensures high-priority enforcement, aligning with the broader privacy strategy of zero third-party DNS leaks, anti-tracking, and mode-aware gating. Following the recommended workflows for adding, categorizing, and maintaining threat entries helps keep the system effective and responsive to evolving risks.

[No sources needed since this section summarizes without analyzing specific files]