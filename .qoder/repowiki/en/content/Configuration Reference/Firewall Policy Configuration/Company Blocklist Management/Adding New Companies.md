# Adding New Companies

<cite>
**Referenced Files in This Document**
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [README.md](file://firewall/README.md)
- [verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This guide explains how to add a new company to the Prime Firewall blocklist system. You will learn:
- How to create a properly formatted company list file under firewall/lists/companies
- How to update the build script and configuration to include your new company toggle
- How to choose the correct blocking mode for your use case
- How to research, collect, validate, and test company IP ranges and domains
- Templates, naming conventions, and maintenance procedures
- Common pitfalls such as overlapping CIDRs, false positives, and unintended side effects

The process is designed to be safe and incremental so you can validate changes before enabling them broadly.

## Project Structure
The relevant parts of the project are:
- Company lists live under firewall/lists/companies
- The build script compiles lists into Unbound and nftables artifacts
- Configuration controls which companies are blocked and the firewall mode
- Tests validate that list files parse correctly

```mermaid
graph TB
A["Company List<br/>firewall/lists/companies/*.list"] --> B["Build Script<br/>firewall/lists/build-lists.sh"]
C["Config<br/>firewall/etc/prime-firewall.conf"] --> B
D["Allowlist<br/>firewall/lists/allowlist.conf"] --> B
E["Security Threats<br/>firewall/lists/security_threats.list"] --> B
B --> F["Unbound Config<br/>generated/unbound-block.conf"]
B --> G["nftables Defines<br/>generated/nft-block.nft"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [allowlist.conf:1-5](file://firewall/lists/allowlist.conf#L1-L5)
- [security_threats.list:1-19](file://firewall/lists/security_threats.list#L1-L19)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [allowlist.conf:1-5](file://firewall/lists/allowlist.conf#L1-L5)
- [security_threats.list:1-19](file://firewall/lists/security_threats.list#L1-L19)

## Core Components
- Company list files: Each company has a .list file containing DOMAIN entries and optional CIDR4/CIDR6 entries.
- Build script: Parses allowlist, third-party DNS, security threats, and company lists; generates Unbound sinkhole rules and nftables sets.
- Configuration: Controls firewall mode and per-company toggles.
- Allowlist: Exempts specific domains or CIDRs from blocking.
- Security threats: Always included telemetry/malware/phishing domains.

Key behaviors:
- In strict mode, both domain sinkholes and corporate CIDR blocks are active.
- In balanced or audit modes, corporate CIDRs are cleared (only domain sinkholes remain).
- Panic mode disables all company parsing.

**Section sources**
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-144](file://firewall/lists/build-lists.sh#L118-L144)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
Adding a new company involves three steps:
1. Create a company list file with validated entries
2. Update the build script and config to enable the new company
3. Rebuild and test the generated artifacts

```mermaid
sequenceDiagram
participant Dev as "Developer"
participant List as "company.list"
participant Build as "build-lists.sh"
participant Conf as "prime-firewall.conf"
participant Gen as "Generated Artifacts"
Dev->>List : Add DOMAIN / CIDR4 / CIDR6 entries
Dev->>Conf : Set BLOCK_<COMPANY>=1
Dev->>Build : Run build script
Build->>Conf : Read PRIME_FW_MODE and toggles
Build->>List : Parse entries
Build->>Gen : Write unbound-block.conf and nft-block.nft
Dev->>Gen : Validate outputs and test
```

**Diagram sources**
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:103-116](file://firewall/lists/build-lists.sh#L103-L116)
- [build-lists.sh:118-144](file://firewall/lists/build-lists.sh#L118-L144)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Detailed Component Analysis

### Step-by-Step: Add a New Company

#### 1. Research and Collect Data
- Identify tracking endpoints, analytics, ads, and telemetry domains used by the company’s apps and services.
- Gather authoritative IPv4 and IPv6 address ranges (CIDR) associated with those services.
- Prefer official sources (company documentation, public ASN/IP allocations, and reputable threat intelligence feeds).
- Keep a changelog of sources and dates for each entry.

Validation checklist:
- Domain names must be valid hostnames without wildcards.
- CIDR notation must be valid IPv4 or IPv6 with correct prefix length.
- Avoid overly broad ranges that could overlap with other networks.

Common tools:
- nslookup/dig for resolving known endpoints
- WHOIS/RIR databases for IP ownership
- Public IP range datasets (e.g., ARIN, RIPE, APNIC)

#### 2. Create the Company List File
- Place a new file at firewall/lists/companies/<company>.list using lowercase kebab-case naming.
- Use one entry per line with a leading keyword:
  - DOMAIN <name>
  - CIDR4 <ipv4/prefix>
  - CIDR6 <ipv6/prefix>
- Start with a comment header describing the scope and source date.
- Include only what is necessary to block telemetry/tracking.

Template structure:
- Header comment with company name and purpose
- DOMAIN entries for tracking/analytics endpoints
- Optional CIDR4/CIDR6 entries for telemetry servers
- Trailing newline

Naming convention:
- Use lowercase kebab-case filenames, e.g., acme-corp.list
- Group related subdomains under the same file unless there is a strong reason to split

Example references:
- See existing company list format and comments for guidance.

**Section sources**
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

#### 3. Update the Build Script
- Add a default toggle variable for the new company near the top where defaults are defined.
- Add a conditional parse_list call for the new company file inside the non-panic block.
- Ensure the file path matches the new filename.

What to change:
- Default toggle declaration
- Conditional parse_list invocation

Keep the pattern consistent with existing companies.

**Section sources**
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:103-116](file://firewall/lists/build-lists.sh#L103-L116)

#### 4. Configure Blocking Mode and Toggle
- Open firewall/etc/prime-firewall.conf
- Add a new toggle like BLOCK_<COMPANY>=1 to enable blocking by default
- Choose the appropriate PRIME_FW_MODE:
  - strict: full blocking including corporate CIDRs
  - balanced: domain sinkholes only; corporate CIDRs disabled
  - audit: domain sinkholes only; corporate CIDRs disabled
  - panic: everything blocked; no company parsing

Mode behavior:
- Balanced and audit clear corporate CIDRs after parsing
- Panic skips company parsing entirely

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:112-116](file://firewall/lists/build-lists.sh#L112-L116)

#### 5. Rebuild and Validate
- Run the build script to regenerate artifacts
- Confirm output includes your company’s domains and CIDRs
- Verify Unbound sinkhole entries and nftables set definitions
- Test in a controlled environment before enabling broadly

Validation steps:
- Check generated unbound-block.conf for local-zone sinkholes
- Check generated nft-block.nft for PRIME_CORP_BLOCK_V4/V6 and PRIME_DNS_BLOCK_V4/V6
- Use tests to verify list parsing

**Section sources**
- [build-lists.sh:118-144](file://firewall/lists/build-lists.sh#L118-L144)
- [verify-prime-os.ps1:166-177](file://tests/verify-prime-os.ps1#L166-L177)

#### 6. Test Effectiveness
- Enable the company toggle in a test environment
- Monitor logs for blocked requests and ensure expected traffic is dropped
- Validate that legitimate services still work
- If false positives occur, add exceptions to the allowlist or refine CIDR ranges

Testing tips:
- Use strict mode first for maximum visibility
- Gradually move to balanced or audit if needed
- Use the allowlist to temporarily exempt critical domains while testing

**Section sources**
- [allowlist.conf:1-5](file://firewall/lists/allowlist.conf#L1-L5)
- [README.md:30-41](file://firewall/README.md#L30-L41)

### Data Flow and Processing Logic
The build script processes inputs in this order:
- Load configuration and defaults
- Parse allowlist exemptions
- Parse third-party DNS (if enabled)
- Parse security threats (always)
- Parse company lists based on toggles and mode
- Generate Unbound sinkhole rules and nftables sets

```mermaid
flowchart TD
Start(["Start"]) --> LoadConf["Load prime-firewall.conf"]
LoadConf --> Defaults["Set defaults and toggles"]
Defaults --> Allowlist["Parse allowlist.conf"]
Allowlist --> ThirdParty{"BLOCK_THIRD_PARTY_DNS?"}
ThirdParty --> |Yes| ParseTP["Parse third_party_dns.list"]
ThirdParty --> |No| SkipTP["Skip third-party DNS"]
ParseTP --> Security["Parse security_threats.list"]
SkipTP --> Security
Security --> Companies{"PRIME_FW_MODE != panic?"}
Companies --> |Yes| ParseCompanies["Parse company lists based on toggles"]
Companies --> |No| SkipCompanies["Skip company lists"]
ParseCompanies --> ModeCheck{"Mode == balanced or audit?"}
ModeCheck --> |Yes| ClearCorp["Clear corporate CIDRs"]
ModeCheck --> |No| KeepCorp["Keep corporate CIDRs"]
ClearCorp --> Generate["Generate unbound-block.conf and nft-block.nft"]
KeepCorp --> Generate
SkipCompanies --> Generate
Generate --> End(["End"])
```

**Diagram sources**
- [build-lists.sh:15-28](file://firewall/lists/build-lists.sh#L15-L28)
- [build-lists.sh:33-48](file://firewall/lists/build-lists.sh#L33-L48)
- [build-lists.sh:56-92](file://firewall/lists/build-lists.sh#L56-L92)
- [build-lists.sh:94-116](file://firewall/lists/build-lists.sh#L94-L116)
- [build-lists.sh:118-144](file://firewall/lists/build-lists.sh#L118-L144)

## Dependency Analysis
- Company lists depend on correct formatting and valid CIDR notation
- Build script depends on configuration toggles and mode
- Generated artifacts depend on parsed data and mode-specific logic
- Tests validate list parsing and rule generation

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Build["build-lists.sh"]
Allow["allowlist.conf"] --> Build
TP["third_party_dns.list"] --> Build
Sec["security_threats.list"] --> Build
Co["companies/*.list"] --> Build
Build --> U["unbound-block.conf"]
Build --> N["nft-block.nft"]
T["verify-prime-os.ps1"] --> Build
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [verify-prime-os.ps1:166-177](file://tests/verify-prime-os.ps1#L166-L177)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [verify-prime-os.ps1:166-177](file://tests/verify-prime-os.ps1#L166-L177)

## Performance Considerations
- Keep company lists focused on telemetry and tracking to minimize impact on app functionality
- Prefer precise CIDR ranges over broad ones to reduce false positives
- Use balanced or audit modes during rollout to avoid kernel-level CIDR drops until confident
- Monitor log volume and adjust exclusions via allowlist when necessary

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Overlapping CIDRs: Narrow ranges to avoid blocking unrelated networks; check RIR allocations and ASN mappings
- False positives: Add temporary exemptions to allowlist; refine domain patterns; prefer domain sinkholes over broad CIDRs
- System impact: Start in balanced or audit mode; switch to strict only after validation
- Invalid entries: Ensure DOMAIN, CIDR4, and CIDR6 formats are correct; run tests to catch parse errors

Validation and debugging:
- Run the verification tests to confirm list parsing
- Inspect generated artifacts for expected entries
- Use logs to identify blocked requests and adjust accordingly

**Section sources**
- [allowlist.conf:1-5](file://firewall/lists/allowlist.conf#L1-L5)
- [verify-prime-os.ps1:166-177](file://tests/verify-prime-os.ps1#L166-L177)
- [README.md:30-41](file://firewall/README.md#L30-L41)

## Conclusion
Adding a new company requires careful research, precise list formatting, and incremental validation. Follow the steps to create the list, update the build script and configuration, rebuild artifacts, and test thoroughly. Use the allowlist for temporary exemptions and choose the appropriate firewall mode to balance privacy and functionality. Maintain clear documentation and keep ranges narrow to minimize risk.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Naming Conventions and Templates
- Filename: lowercase kebab-case, e.g., acme-corp.list
- Entries:
  - DOMAIN <name>
  - CIDR4 <ipv4/prefix>
  - CIDR6 <ipv6/prefix>
- Header: comment with company name, purpose, and source date
- Scope: focus on telemetry, analytics, ads, and tracking endpoints

References:
- Existing company list format and comments

**Section sources**
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

### Maintenance Procedures
- Periodically review and update CIDR ranges as companies reassign IPs
- Remove obsolete domains and consolidate related entries
- Keep sources documented and dated
- Re-run tests after any change and validate generated artifacts

**Section sources**
- [build-lists.sh:118-144](file://firewall/lists/build-lists.sh#L118-L144)
- [verify-prime-os.ps1:166-177](file://tests/verify-prime-os.ps1#L166-L177)