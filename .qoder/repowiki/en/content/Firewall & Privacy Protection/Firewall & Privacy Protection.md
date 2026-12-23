# Firewall & Privacy Protection

<cite>
**Referenced Files in This Document**
- [README.md](file://firewall/README.md)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [google.list](file://firewall/lists/companies/google.list)
- [meta.list](file://firewall/lists/companies/meta.list)
- [microsoft.list](file://firewall/lists/companies/microsoft.list)
- [amazon.list](file://firewall/lists/companies/amazon.list)
- [apple.list](file://firewall/lists/companies/apple.list)
- [bytedance.list](file://firewall/lists/companies/bytedance.list)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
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
Prime Firewall is a dual-layer privacy and security system that combines kernel-level packet filtering with DNS-level protection. It enforces a zero third-party DNS policy by routing all resolution through a local Unbound resolver that queries ICANN root servers directly with DNSSEC, while nftables blocks any attempt to bypass this path. A modular company blocklist system provides toggleable per-company controls for major tech companies, and an operator prompt system gives users explicit authorization over network requests. The design balances strong privacy protections with operational flexibility across multiple policy modes.

## Project Structure
The firewall subsystem is organized into configuration, rule sets, list sources, and system daemons:
- Configuration files define policy mode, encryption settings, logging prefixes, and per-company toggles.
- nftables rules enforce anti-DNS-leak, third-party DNS blocking, corporate CIDR drops, and operator-approved endpoints.
- Unbound is configured as a local root-recursive resolver with DNSSEC and privacy hardening.
- List compilation transforms domain and CIDR inputs into Unbound sinkholes and nftables sets.
- System daemons protect the resolver configuration and provide CLI control.

```mermaid
graph TB
subgraph "Firewall Config"
CFG["prime-firewall.conf"]
NFT["prime-firewall.nft"]
UCONF["unbound.conf"]
end
subgraph "Lists"
TP["third_party_dns.list"]
SEC["security_threats.list"]
AL["allowlist.conf"]
G["companies/google.list"]
M["companies/meta.list"]
MS["companies/microsoft.list"]
A["companies/amazon.list"]
AP["companies/apple.list"]
B["companies/bytedance.list"]
end
subgraph "Build"
BL["build-lists.sh"]
GEN_U["generated/unbound-block.conf"]
GEN_N["generated/nft-block.nft"]
end
subgraph "System"
DG["prime-dnsguard"]
CTL["prime-ctl"]
end
TP --> BL
SEC --> BL
AL --> BL
G --> BL
M --> BL
MS --> BL
A --> BL
AP --> BL
B --> BL
BL --> GEN_U
BL --> GEN_N
CFG --> BL
CFG --> NFT
CFG --> UCONF
GEN_U --> UCONF
GEN_N --> NFT
UCONF --> DG
CTL --> DG
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

**Section sources**
- [README.md:1-42](file://firewall/README.md#L1-L42)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Core Components
- Zero third-party DNS policy: resolv.conf points to 127.0.0.1; Unbound performs direct root-recursive queries with DNSSEC and QNAME minimization.
- Kernel anti-DNS-leak: nftables blocks UDP/TCP port 53 and DoT port 853 for non-unbound processes, and drops known third-party DNS IPs on port 443.
- Modular company blocklist: domains and CIDRs for Google/Alphabet, Meta, Microsoft, Amazon, Apple, and ByteDance are compiled into Unbound sinkholes and nftables drops.
- Operator prompt system: policy modes (strict, balanced, audit, panic) determine when user authorization is required; allowlisted hosts are added to temporary operator-approved sets.
- CLI commands: status, mode switching, company toggles, allowlist management, domain checks, rebuild, and reload.

Key responsibilities:
- prime-firewall.conf defines policy mode, DNS enforcement flags, per-company toggles, logging, and encryption metadata.
- prime-firewall.nft implements output hook filtering, rate-limited logging, and set-based blocking.
- unbound.conf configures local resolver behavior, caching, privacy hardening, and includes generated blocklist.
- build-lists.sh parses lists and allowlist, applies mode-specific logic, and generates artifacts consumed by Unbound and nftables.
- prime-dnsguard watches resolv.conf and restores loopback-only configuration if third-party resolvers are detected.
- prime-ctl provides a client interface to primed for status, events, and firewall mode changes.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Architecture Overview
The system uses two complementary layers:
- DNS layer: Unbound resolves names locally against ICANN roots with DNSSEC, sinkholing blocked domains via generated configuration.
- Packet layer: nftables enforces strict outbound policies, preventing DNS leaks and dropping corporate tracking endpoints.

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "Linux Kernel"
participant NF as "nftables Output Hook"
participant U as "Unbound Resolver"
participant Root as "ICANN Root Servers"
App->>OS : Resolve domain / Send packet
OS->>NF : Outbound packet
NF->>NF : Check skuid, ports, sets
alt DNS allowed (skuid=unbound)
NF-->>U : Allow UDP/TCP : 53
U->>Root : Query with DNSSEC
Root-->>U : Signed response
U-->>App : Resolved address
else Non-unbound DNS or blocked endpoint
NF-->>App : Drop + Log "[PRIME-FW ...]"
end
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Detailed Component Analysis

### nftables Rule Set
The nftables ruleset defines tables, sets, and chains that implement anti-DNS-leak, third-party DNS blocking, corporate CIDR drops, and operator-approved exceptions. Key elements include:
- Sets for third-party DNS addresses and blocked company CIDRs with interval support and auto-merge.
- Operator-approved sets with timeout-based expiration.
- Output chain rules that accept essential bootstrap traffic (DHCP, NTP, WireGuard), allow unbound DNS, drop non-unbound DNS/DoT, block third-party DNS endpoints, block STUN and corporate ranges, accept operator-approved destinations, and log/drop remaining packets.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> Local{"Interface is lo?"}
Local --> |Yes| AcceptLo["Accept"]
Local --> |No| Established{"State established/related?"}
Established --> |Yes| AcceptEst["Accept"]
Established --> |No| Bootstrap{"Essential services<br/>DHCP/NTP/WireGuard?"}
Bootstrap --> |Yes| AcceptBoot["Accept"]
Bootstrap --> |No| UnboundDNS{"skuid == unbound AND dport 53?"}
UnboundDNS --> |Yes| AcceptUDNS["Accept"]
UnboundDNS --> |No| BlockDNS{"Non-unbound DNS/DoT?"}
BlockDNS --> |Yes| LogDropDNS["Log '[PRIME-FW DNS-LEAK]' Drop"]
BlockDNS --> |No| ThirdParty{"Destination in third-party DNS set?"}
ThirdParty --> |Yes| LogDrop3P["Log '[PRIME-FW 3P-DNS]' Drop"]
ThirdParty --> |No| CorpBlock{"Destination in corp CIDR set?"}
CorpBlock --> |Yes| LogDropCorp["Log '[PRIME-FW CORP-BLOCK]' Drop"]
CorpBlock --> |No| OperatorAllowed{"Destination in operator-approved set?"}
OperatorAllowed --> |Yes| AcceptOp["Accept"]
OperatorAllowed --> |No| RequestPrompt["Log '[PRIME-FW REQUEST]' Drop"]
AcceptLo --> End(["Exit"])
AcceptEst --> End
AcceptBoot --> End
AcceptUDNS --> End
LogDropDNS --> End
LogDrop3P --> End
LogDropCorp --> End
AcceptOp --> End
RequestPrompt --> End
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Unbound Resolver Configuration
Unbound is configured as a local root-recursive resolver bound to loopback interfaces, enabling DNSSEC validation, QNAME minimization, and privacy hardening. It includes generated blocklist entries for sinkholing blocked domains.

Key behaviors:
- Listen on IPv4 and IPv6 loopback only.
- Enable UDP/TCP, prefetch, minimal responses, and ratelimiting.
- Harden identity/version, glue, referral paths, algorithm downgrade, and additional sections.
- Use root hints and trust anchors for DNSSEC.
- Include generated blocklist for always_nxdomain sinkholes.

```mermaid
classDiagram
class UnboundConfig {
+interface 127.0.0.1
+interface : : 1
+port 53
+do-ip4 yes
+do-ip6 yes
+do-udp yes
+do-tcp yes
+num-threads 2
+msg-cache-size 32m
+rrset-cache-size 64m
+cache-min-ttl 60
+cache-max-ttl 86400
+prefetch yes
+serve-expired yes
+minimal-responses yes
+ratelimit 1000
+hide-identity yes
+hide-version yes
+harden-glue yes
+harden-dnssec-stripped yes
+harden-referral-path yes
+harden-algo-downgrade yes
+use-caps-for-id yes
+qname-minimisation yes
+aggressive-nsec yes
+val-clean-additional yes
+private-addresses [...]
+root-hints "/etc/unbound/root.hints"
+auto-trust-anchor-file "/var/lib/unbound/root.key"
+include "/etc/prime-firewall/generated/unbound-block.conf"
}
```

**Diagram sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### Blocklist Compilation Process
The build script aggregates domains and CIDRs from third-party DNS, security threats, and per-company lists, respects the allowlist, and generates artifacts for Unbound and nftables. Mode-specific logic ensures balanced/audit modes do not apply broad corporate IP drops at the kernel level.

```mermaid
flowchart TD
Start(["Start build-lists.sh"]) --> LoadConf["Load prime-firewall.conf"]
LoadConf --> ParseAllow["Parse allowlist.conf"]
ParseAllow --> ParseThird["Parse third_party_dns.list"]
ParseThird --> ParseThreats["Parse security_threats.list"]
ParseThreats --> ParseCompanies{"Mode != panic?"}
ParseCompanies --> |Yes| ParseGoogle["Parse google.list"]
ParseCompanies --> |Yes| ParseMeta["Parse meta.list"]
ParseCompanies --> |Yes| ParseMicrosoft["Parse microsoft.list"]
ParseCompanies --> |Yes| ParseAmazon["Parse amazon.list"]
ParseCompanies --> |Yes| ParseApple["Parse apple.list"]
ParseCompanies --> |Yes| ParseByteDance["Parse bytedance.list"]
ParseCompanies --> |No| SkipCompanies["Skip company lists"]
ParseGoogle --> ApplyMode["Apply mode-specific filters"]
ParseMeta --> ApplyMode
ParseMicrosoft --> ApplyMode
ParseAmazon --> ApplyMode
ParseApple --> ApplyMode
ParseByteDance --> ApplyMode
SkipCompanies --> ApplyMode
ApplyMode --> GenUnbound["Generate unbound-block.conf"]
ApplyMode --> GenNft["Generate nft-block.nft"]
GenUnbound --> Done(["Done"])
GenNft --> Done
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [meta.list:1-12](file://firewall/lists/companies/meta.list#L1-L12)
- [microsoft.list:1-15](file://firewall/lists/companies/microsoft.list#L1-L15)
- [amazon.list:1-12](file://firewall/lists/companies/amazon.list#L1-L12)
- [apple.list:1-11](file://firewall/lists/companies/apple.list#L1-L11)
- [bytedance.list:1-10](file://firewall/lists/companies/bytedance.list#L1-L10)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

### Operator Prompt System and Policy Modes
Policy modes control how the firewall interacts with applications and the Prime Operator:
- Strict: Every app packet and third-party DNS request requires operator approval.
- Balanced: Open apps can send/receive; closed apps require operator decisions.
- Audit: Open apps are allowed and logged; closed apps and Messages/Mail require operator decisions.
- Panic: All DNS and network packets are blocked except loopback.

Operator-approved endpoints are added to temporary sets with one-hour timeouts. Requests that do not match allowlists are logged and dropped until approved.

**Section sources**
- [README.md:17-26](file://firewall/README.md#L17-L26)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-117](file://firewall/etc/nftables/prime-firewall.nft#L109-L117)

### CLI Commands and Control Interface
CLI commands provide operational control:
- Status and system info retrieval.
- Firewall mode switching.
- Company enable/disable toggles.
- Allowlist management and domain checks.
- Rebuild and reload operations.

The control client communicates with the primed daemon via IPC to execute commands and receive replies.

**Section sources**
- [README.md:30-42](file://firewall/README.md#L30-L42)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Dependency Analysis
The firewall components depend on each other as follows:
- prime-firewall.conf influences build-lists.sh behavior and nftables/unbound outputs.
- build-lists.sh consumes list files and generate artifacts consumed by unbound.conf and prime-firewall.nft.
- prime-dnsguard protects resolv.conf integrity and notifies primed for event display.
- prime-ctl provides a user-facing interface to change firewall mode and query status.

```mermaid
graph LR
CFG["prime-firewall.conf"] --> BL["build-lists.sh"]
TP["third_party_dns.list"] --> BL
SEC["security_threats.list"] --> BL
AL["allowlist.conf"] --> BL
G["google.list"] --> BL
M["meta.list"] --> BL
MS["microsoft.list"] --> BL
A["amazon.list"] --> BL
AP["apple.list"] --> BL
B["bytedance.list"] --> BL
BL --> GEN_U["unbound-block.conf"]
BL --> GEN_N["nft-block.nft"]
GEN_U --> UCONF["unbound.conf"]
GEN_N --> NFT["prime-firewall.nft"]
CFG --> NFT
CFG --> UCONF
DG["prime-dnsguard"] --> UCONF
CTL["prime-ctl"] --> DG
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)

## Performance Considerations
- Unbound tuning: thread count, socket reuse, cache sizes, TTL bounds, prefetch, serve-expired, minimal responses, and ratelimit improve throughput and reduce latency under load.
- nftables optimization: interval sets with auto-merge reduce memory overhead; rate-limited logging prevents log flooding; targeted accept rules minimize evaluation cost.
- Mode selection: balanced and audit modes avoid broad corporate CIDR drops at the kernel level, reducing false positives and improving performance for legitimate traffic.
- DNSSEC validation: aggressive NSEC and hardened algorithms add CPU overhead but strengthen integrity; ensure sufficient CPU resources and cache sizing.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- DNS resolution failures: verify resolv.conf points to 127.0.0.1; ensure prime-dnsguard is running and has restored canonical configuration.
- Blocked legitimate sites: add DOMAIN or CIDR entries to allowlist.conf and rebuild lists; check operator-approved sets for temporary allowances.
- Connectivity problems in specific modes: switch to balanced or audit to reduce strict gating; review logs for “[PRIME-FW REQUEST]” entries indicating pending approvals.
- Excessive logging: confirm rate limits are active; adjust verbosity in Unbound if necessary.
- VPN or DHCP interactions: ensure essential bootstrap rules accept DHCP/NTP/WireGuard traffic; validate wg0 interface acceptance.

**Section sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-firewall.nft:81-85](file://firewall/etc/nftables/prime-firewall.nft#L81-L85)
- [prime-firewall.nft:114-117](file://firewall/etc/nftables/prime-firewall.nft#L114-L117)
- [unbound.conf:18-31](file://firewall/etc/unbound/unbound.conf#L18-L31)

## Conclusion
Prime Firewall delivers robust privacy and security through coordinated DNS and kernel filtering. Its zero third-party DNS policy, modular blocklists, and operator prompt system provide granular control while maintaining strong protections. Proper configuration, list maintenance, and mode selection ensure optimal performance and usability without compromising privacy guarantees.

[No sources needed since this section summarizes without analyzing specific files]