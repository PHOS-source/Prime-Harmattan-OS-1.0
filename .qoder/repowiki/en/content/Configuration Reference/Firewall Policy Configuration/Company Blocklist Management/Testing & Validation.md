# Testing & Validation

<cite>
**Referenced Files in This Document**
- [firewall/README.md](file://firewall/README.md)
- [firewall/etc/nftables/prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [firewall/etc/unbound/unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [firewall/lists/build-lists.sh](file://firewall/lists/build-lists.sh)
- [firewall/lists/third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [firewall/lists/companies/google.list](file://firewall/lists/companies/google.list)
- [firewall/lists/companies/meta.list](file://firewall/lists/companies/meta.list)
- [firewall/lists/companies/amazon.list](file://firewall/lists/companies/amazon.list)
- [firewall/lists/companies/apple.list](file://firewall/lists/companies/apple.list)
- [firewall/lists/companies/microsoft.list](file://firewall/lists/companies/microsoft.list)
- [firewall/lists/companies/bytedance.list](file://firewall/lists/companies/bytedance.list)
- [firewall/etc/prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [tests/test-firewall.sh](file://tests/test-firewall.sh)
- [tests/test-system.sh](file://tests/test-system.sh)
- [tests/verify-prime-os.ps1](file://tests/verify-prime-os.ps1)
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
This document explains how to test and validate the effectiveness of company blocklists in Prime OS. It covers verifying that blocked domains resolve to NXDOMAIN, testing IP range blocking through network diagnostics, monitoring for false positives, validating generated nftables rules, checking Unbound DNS configuration, and running automated tests. It also provides debugging techniques for specific company blocks and resolving conflicts with legitimate services.

## Project Structure
The firewall subsystem consists of:
- Unbound local resolver configuration that sinkholes tracked domains via always_nxdomain.
- nftables kernel rules that enforce anti-DNS-leak policies, block third-party DNS endpoints, drop corporate CIDR ranges, and gate outbound traffic by mode.
- A list builder that compiles DOMAIN and CIDR entries into Unbound and nftables artifacts.
- Test scripts that verify generated files, syntax, and system behavior.

```mermaid
graph TB
subgraph "Lists"
L1["third_party_dns.list"]
L2["companies/*.list"]
BLD["build-lists.sh"]
end
subgraph "Generated Artifacts"
U["unbound-block.conf"]
N["nft-block.nft"]
end
subgraph "Runtime"
UB["Unbound (unbound.conf)"]
NF["nftables (prime-firewall.nft)"]
end
L1 --> BLD
L2 --> BLD
BLD --> U
BLD --> N
U --> UB
N --> NF
```

**Diagram sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Core Components
- Company blocklists define tracking domains and telemetry CIDRs per vendor.
- The list builder parses allowlists and company lists, then emits:
  - Unbound local-zone always_nxdomain entries for sinkholing.
  - nftables defines for third-party DNS and corporate CIDR sets.
- Unbound is configured as a root-recursive resolver with DNSSEC and no forward-zone to external resolvers.
- nftables enforces:
  - Anti-DNS-leak by dropping non-unbound DNS and DoT on :53/:853.
  - Blocking known third-party DNS IPs.
  - Dropping corporate CIDR ranges.
  - Operator-approved allowlist and WireGuard interface exceptions.
  - Mode-aware gating and logging prefixes.

**Section sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The validation pipeline ensures that domain sinkholing and IP blocking are correctly compiled and enforced at runtime.

```mermaid
sequenceDiagram
participant Dev as "Developer/Test"
participant Builder as "build-lists.sh"
participant Unbound as "Unbound (unbound.conf)"
participant Kernel as "nftables (prime-firewall.nft)"
participant App as "App/DNS Client"
Dev->>Builder : Run build-lists.sh
Builder-->>Dev : Generated unbound-block.conf
Builder-->>Dev : Generated nft-block.nft
Dev->>Unbound : Load unbound-block.conf
Dev->>Kernel : Load nft-block.nft
App->>Unbound : Query blocked domain
Unbound-->>App : NXDOMAIN (always_nxdomain)
App->>Kernel : Outbound packet to blocked CIDR
Kernel-->>App : Drop (CORP-BLOCK log)
```

**Diagram sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Detailed Component Analysis

### Domain Sinkhole Verification (NXDOMAIN)
Goal: Confirm that listed domains resolve to NXDOMAIN via Unbound.

- Ensure Unbound includes the generated block file and has no forward-zone to third parties.
- Rebuild lists and confirm local-zone entries exist for target domains.
- Use dig or nslookup against 127.0.0.1 to assert NXDOMAIN responses.

```mermaid
flowchart TD
Start(["Start"]) --> Build["Run build-lists.sh"]
Build --> CheckConf["Verify unbound.conf has no forward-zone<br/>and includes generated block"]
CheckConf --> AssertLocalZone["Assert local-zone always_nxdomain present"]
AssertLocalZone --> QueryDNS["Query blocked domain via 127.0.0.1"]
QueryDNS --> Result{"Response NXDOMAIN?"}
Result --> |Yes| Pass["PASS: Domain sinkholed"]
Result --> |No| Fail["FAIL: Missing rule or misconfiguration"]
Fail --> Debug["Check generated unbound-block.conf and logs"]
Pass --> End(["End"])
Debug --> End
```

**Diagram sources**
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

**Section sources**
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### IP Range Blocking Validation (CIDR Drops)
Goal: Validate that corporate CIDR ranges are dropped by nftables.

- Rebuild lists and confirm PRIME_CORP_BLOCK_V4/V6 definitions include expected CIDRs.
- Verify nftables output chain policy is drop and corporate set references exist.
- Use network diagnostics to send packets to blocked CIDRs and confirm drops and logs.

```mermaid
flowchart TD
S(["Start"]) --> Gen["Generate nft-block.nft"]
Gen --> CheckSets["Check PRIME_CORP_BLOCK_V4/V6 populated"]
CheckSets --> CheckChain["Verify output chain policy=drop and set usage"]
CheckChain --> Diag["Send probe to blocked CIDR"]
Diag --> Log{"Log contains CORP-BLOCK?"}
Log --> |Yes| OK["PASS: CIDR blocked"]
Log --> |No| Fix["Fix list or reload nftables"]
OK --> E(["End"])
Fix --> E
```

**Diagram sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Firewall Modes and Operator Gating
Modes control whether app requests are allowed, logged, or prompted:
- Strict: Every request shown to operator.
- Balanced: Open apps allowed; closed apps prompted.
- Audit: Open apps allowed and logged; closed apps prompted.
- Panic: All DNS and packets blocked except loopback.

Validation steps:
- Set mode in prime-firewall.conf.
- Rebuild lists and reload nftables.
- Observe logs for REQUEST prefix and operator allowlist behavior.

```mermaid
stateDiagram-v2
[*] --> Idle
Idle --> Strict : "mode=strict"
Idle --> Balanced : "mode=balanced"
Idle --> Audit : "mode=audit"
Idle --> Panic : "mode=panic"
Strict --> Balanced : "change mode"
Balanced --> Audit : "change mode"
Audit --> Panic : "change mode"
Panic --> Strict : "change mode"
```

**Diagram sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)

### Validating Generated nftables Rules
Automated checks:
- Ensure generated nft-block.nft exists and is non-empty.
- Optionally run nft syntax check if available.
- Confirm anti-DNS-leak rules reference skuid != unbound for :53/:853.
- Confirm third-party DNS and corporate CIDR sets are referenced.

Manual checks:
- Inspect output chain policy and set definitions.
- Verify log prefixes for DNS leak, 3P-DNS, and CORP-BLOCK.

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Checking Unbound DNS Configuration
Key validations:
- No forward-zone to third parties.
- Includes generated unbound-block.conf.
- Root hints and trust anchor configured.
- qname-minimisation enabled.

Automated checks:
- Script asserts absence of forward-zone and presence of local-zone entries.
- PowerShell verification checks root-hints and qname-minimisation.

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/verify-prime-os.ps1:152-164](file://tests/verify-prime-os.ps1#L152-L164)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### Automated Testing Approaches
- Linux verification script builds lists, asserts generated files, checks for forbidden forward-zone, verifies sample local-zone and CIDR entries, and optionally runs nft syntax check.
- System layer test starts primed, validates status/sysinfo/events, and exercises DNS guard to ensure resolv.conf is corrected and events reported.
- PowerShell verification inspects Unbound config and nftables rules for required patterns and validates list parsing.

Recommended automation flow:
- Run build-lists.sh.
- Execute test-firewall.sh.
- If applicable, run test-system.sh in a container or VM with required toolchain.
- Optionally run verify-prime-os.ps1 on Windows host for static checks.

**Section sources**
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)
- [tests/test-system.sh:1-119](file://tests/test-system.sh#L1-L119)
- [tests/verify-prime-os.ps1:152-177](file://tests/verify-prime-os.ps1#L152-L177)

### Manual Verification Steps
- Domain sinkhole:
  - Rebuild lists.
  - Query blocked domain via 127.0.0.1 and expect NXDOMAIN.
- IP blocking:
  - Send UDP/TCP probes to blocked CIDRs from a non-unbound process.
  - Expect drops and logs with CORP-BLOCK prefix.
- Anti-DNS-leak:
  - Attempt direct DNS to public resolvers from a non-unbound process.
  - Expect drops and logs with DNS-LEAK prefix.
- Mode behavior:
  - Switch modes and observe REQUEST logs and operator allowlist updates.

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)

### Tools for Analyzing Blocklist Performance
- nft counters and rate-limited logs to measure drops and leaks.
- Unbound verbosity and local actions logging to track sinkholes.
- List builder output counts for domains, DNS endpoints, and corp CIDRs.

Practical tips:
- Monitor log prefixes: DNS-LEAK, 3P-DNS, CORP-BLOCK, REQUEST.
- Use nft list sets to inspect active elements.
- Compare generated artifact sizes across builds to detect regressions.

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Dependency Analysis
The list builder depends on allowlist and company lists to produce Unbound and nftables artifacts. Runtime enforcement depends on these artifacts being included by Unbound and loaded by nftables.

```mermaid
graph LR
ALLOW["allowlist.conf"] --> BLD["build-lists.sh"]
TP["third_party_dns.list"] --> BLD
COMP_G["google.list"] --> BLD
COMP_M["meta.list"] --> BLD
COMP_A["amazon.list"] --> BLD
COMP_AP["apple.list"] --> BLD
COMP_MS["microsoft.list"] --> BLD
COMP_BD["bytedance.list"] --> BLD
BLD --> UCONF["unbound-block.conf"]
BLD --> NCONF["nft-block.nft"]
UCONF --> UNB["unbound.conf"]
NCONF --> NFT["prime-firewall.nft"]
```

**Diagram sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/lists/third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [firewall/lists/companies/google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [firewall/lists/companies/meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [firewall/lists/companies/amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [firewall/lists/companies/apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [firewall/lists/companies/microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [firewall/lists/companies/bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

## Performance Considerations
- Keep Unbound caches tuned (msg-cache-size, rrset-cache-size) and enable prefetch for performance.
- Use interval sets with auto-merge in nftables to reduce memory overhead.
- Apply rate limits on logging to avoid log storms during high-volume probing.
- Prefer CIDR aggregation where possible to minimize set size.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide

### Blocked Domain Not Resolving to NXDOMAIN
- Rebuild lists and confirm local-zone entry exists for the domain.
- Ensure unbound.conf includes the generated block file and has no forward-zone.
- Query via 127.0.0.1 and check Unbound local actions logs.

**Section sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [firewall/etc/unbound/unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [tests/test-firewall.sh:1-32](file://tests/test-firewall.sh#L1-L32)

### Corporate CIDR Not Being Dropped
- Confirm PRIME_CORP_BLOCK_V4/V6 definitions include the CIDR after rebuild.
- Verify nftables output chain policy is drop and set references exist.
- Check logs for CORP-BLOCK prefix and nft counters.

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### False Positives with Legitimate Services
- Add the offending domain or CIDR to allowlist.conf using DOMAIN or CIDR4/CIDR6 entries.
- Rebuild lists and reload Unbound and nftables.
- Validate that the allowlisted item is excluded from sinkhole and drop rules.

**Section sources**
- [firewall/lists/build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### DNS Leak Detected
- Ensure only unbound can send DNS on :53/:853.
- Confirm third-party DNS IPs are blocked and DoH endpoints are denied.
- Check DNS-LEAK and 3P-DNS logs.

**Section sources**
- [firewall/etc/nftables/prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [firewall/lists/third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)

### Mode-Specific Issues
- Verify PRIME_FW_MODE setting and corresponding behavior.
- In strict/balanced/audit modes, ensure operator allowlist refreshes and logs appear.
- In panic mode, confirm only loopback and essential services work.

**Section sources**
- [firewall/etc/prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [firewall/README.md:1-42](file://firewall/README.md#L1-L42)

## Conclusion
Use the provided automated scripts to validate generated Unbound and nftables artifacts, then perform manual checks to confirm domain sinkholing, IP blocking, anti-DNS-leak enforcement, and mode-specific behavior. Maintain allowlists to mitigate false positives and monitor logs and counters to assess blocklist effectiveness and performance.