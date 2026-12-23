# DNS Protection & Unbound Configuration

<cite>
**Referenced Files in This Document**
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [resolv.conf (rootfs overlay)](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
- [resolv.conf.prime (canonical template)](file://system/share/resolv.conf.prime)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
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
This document explains Prime Firewall’s DNS protection system and how it enforces a strict zero third-party DNS policy. The system forces all DNS queries to the local Unbound resolver on loopback, configures Unbound to query ICANN root servers directly with QNAME minimization and DNSSEC validation, and blocks any attempt by non-unbound processes to use external DNS or DNS-over-TLS endpoints. It also documents anti-DNS-leak enforcement, security benefits, configuration references, troubleshooting steps, and performance tuning guidance for the local resolver setup.

## Project Structure
The DNS protection stack is composed of:
- A locked `/etc/resolv.conf` that points only to `127.0.0.1`.
- A local Unbound resolver configured as a root-recursive, DNSSEC-validating server.
- An nftables ruleset that allows only the unbound process to send DNS traffic and blocks all other outbound DNS and known third-party DNS providers.
- A background guard daemon that watches `/etc/resolv.conf` and restores the loopback-only configuration if any third-party nameserver appears.
- A curated list of public DNS provider addresses and domains that are blocked at the network layer.

```mermaid
graph TB
App["Applications"] --> Resolv["/etc/resolv.conf<br/>nameserver 127.0.0.1"]
Resolv --> Unbound["Unbound Resolver<br/>127.0.0.1:53"]
Unbound --> Root["ICANN Root Servers<br/>Direct recursive resolution"]
Guard["prime-dnsguard"] --> Resolv
FW["nftables Output Chain"] --> |Block skuid != unbound :53/:853| Drop["Drop DNS Leaks"]
FW --> |Block third-party CIDR| Drop
Unbound --> |DNSSEC + QNAME Minimization| Root
```

**Diagram sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Core Components
- Local resolver lock: `/etc/resolv.conf` is set to `nameserver 127.0.0.1` with EDNS and trust-ad options.
- Unbound configuration: listens on loopback, enables UDP/TCP, uses root hints and auto-trust anchor for DNSSEC, enables QNAME minimization, privacy hardening, caching, prefetching, and minimal responses.
- Anti-DNS-leak firewall: output chain drops UDP/TCP port 53 and DoT port 853 from any process except unbound; also blocks known third-party DNS provider IPs and domains.
- DNS guard daemon: periodically checks `/etc/resolv.conf`, detects foreign nameservers, restores the canonical loopback-only file, and notifies the UI via IPC.
- Third-party DNS blocklist: includes Google, Cloudflare, Quad9, OpenDNS/Cisco Umbrella, AdGuard/NextDNS IPv4/IPv6 addresses and domain names.

**Section sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Architecture Overview
The DNS protection architecture ensures that every DNS query originates from the local Unbound resolver, which performs direct recursive resolution against ICANN root servers with DNSSEC validation and QNAME minimization. No forwarding zones or upstream resolvers are used. Network-layer enforcement prevents any application from bypassing this path.

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "glibc / System Resolver"
participant Resolv as "/etc/resolv.conf"
participant Unbound as "Unbound (127.0.0.1 : 53)"
participant Root as "ICANN Root Servers"
participant FW as "nftables Output Chain"
participant Guard as "prime-dnsguard"
App->>OS : Resolve hostname
OS->>Resolv : Read nameserver
Resolv-->>OS : 127.0.0.1
OS->>Unbound : UDP/TCP DNS query
Unbound->>Root : Recursive query (DNSSEC + QNAME min)
Root-->>Unbound : Signed response
Unbound-->>OS : Validated answer
OS-->>App : Result
Note over FW : Blocks UDP/TCP : 53 and : 853 unless skuid == unbound
Note over Guard : Watches resolv.conf and restores loopback-only config
```

**Diagram sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Detailed Component Analysis

### Locked Local Resolver (/etc/resolv.conf)
- The rootfs overlay sets a single `nameserver 127.0.0.1` entry with EDNS and trust-ad options.
- A canonical template exists under `/usr/share/prime/resolv.conf.prime` and is used by the guard daemon to restore the correct configuration when needed.

Security implications:
- All applications resolve through the local resolver.
- EDNS and trust-ad enable modern DNS features and signal DNSSEC validation expectations.

Operational notes:
- If DHCP or VPN tools overwrite the file, the guard daemon restores the loopback-only version automatically.

**Section sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

### Unbound Root-Recursive Resolver
Key behaviors:
- Listens on loopback interfaces (`127.0.0.1` and `::1`) on port 53.
- Access control allows only loopback clients and refuses all others.
- Enables both UDP and TCP for robustness.
- Uses root hints and an auto-trust anchor file for DNSSEC validation.
- Enables QNAME minimization to reduce information leakage during recursion.
- Applies multiple hardening options (hide identity/version, harden glue/referral/algo downgrade, aggressive NSEC, clean additional).
- Caching tuned with message and RRset cache sizes, TTL bounds, prefetch, serve-expired, minimal responses, and rate limiting.

Zero third-party DNS policy:
- No forward-zone directives are present; Unbound queries ICANN root servers directly.
- Privacy settings minimize exposure and strengthen DNSSEC validation.

Configuration references:
- Interface, access-control, UDP/TCP toggles, performance tuning, privacy/hardening, root-hints, auto-trust-anchor-file, logging, and included blocklist.

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### Anti-DNS-Leak Enforcement (nftables)
The output chain implements strict egress filtering:
- Allows essential bootstrap traffic (DHCP, NTP, WireGuard).
- Explicitly permits DNS only from the unbound user for UDP and TCP port 53.
- Drops all UDP/TCP port 53 and DoT port 853 from any process not owned by unbound, with rate-limited logging.
- Blocks packets destined to known third-party DNS provider IP ranges and domains.
- Blocks WebRTC/STUN probes and corporate tracking CIDRs.
- Requires operator-approved endpoints for other outbound traffic.

Security benefits:
- Prevents DNS leaks even if applications attempt to bypass the local resolver.
- Blocks DNS-over-TLS to public providers, ensuring no covert channel to external resolvers.
- Rate-limited logging helps detect attempts without overwhelming logs.

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### DNS Guard Daemon (prime-dnsguard)
Responsibilities:
- Periodically reads `/etc/resolv.conf` and scans for any non-loopback nameserver entries.
- When a foreign nameserver is detected, writes back the canonical loopback-only configuration.
- Notifies the UI via IPC so events can be displayed.
- Supports command-line options for interval, paths, socket, and one-shot testing.

Service integration:
- Runs as a systemd service after networking and primed.
- Restrictive sandboxing flags limit privileges and capabilities.

Operational behavior:
- Default check interval is 5 seconds.
- Graceful shutdown via SIGTERM/SIGINT.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### Third-Party DNS Blocklist
The curated list includes:
- Google Public DNS IPv4/IPv6 addresses and associated domains.
- Cloudflare DNS IPv4/IPv6 addresses and associated domains.
- Quad9 IPv4/IPv6 addresses and associated domains.
- OpenDNS/Cisco Umbrella IPv4 addresses and associated domains.
- AdGuard/NextDNS IPv4 addresses and associated domains.

These entries are consumed by the nftables ruleset to block outbound connections to these providers, closing potential DNS leak channels.

**Section sources**
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [prime-firewall.nft:10-37](file://firewall/etc/nftables/prime-firewall.nft#L10-L37)

## Dependency Analysis
The DNS protection components depend on each other as follows:
- Applications rely on `/etc/resolv.conf`, which must point to `127.0.0.1`.
- The guard daemon enforces the correctness of `/etc/resolv.conf`.
- Unbound provides local resolution and DNSSEC validation.
- nftables enforces that only unbound can send DNS traffic and blocks known third-party DNS endpoints.

```mermaid
graph LR
Resolv["/etc/resolv.conf"] --> Unbound["Unbound (127.0.0.1:53)"]
Guard["prime-dnsguard"] --> Resolv
FW["nftables Output Chain"] --> Unbound
FW --> |Block| ThirdParty["Third-Party DNS Providers"]
Unbound --> Root["ICANN Root Servers"]
```

**Diagram sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [resolv.conf (rootfs overlay):1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Performance Considerations
- Unbound caching: Message cache and RRset cache sizes are sized to balance memory usage and hit rates.
- Prefetch and serve-expired: Improve responsiveness and resilience while maintaining freshness.
- Minimal responses: Reduce bandwidth by stripping unnecessary records.
- Thread count and reuseport: Tune concurrency for the host CPU profile.
- Rate limiting: Protect against abuse and mitigate noisy failures.
- DNSSEC validation overhead: Enabled for security; monitor latency and adjust cache sizes if needed.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- DNS resolution fails:
  - Verify `/etc/resolv.conf` contains only `nameserver 127.0.0.1`.
  - Ensure Unbound is running and listening on loopback port 53.
  - Check nftables output chain allows unbound UDP/TCP :53 and blocks non-unbound DNS.
- Unexpected DNS leaks:
  - Confirm no third-party DNS IPs or domains appear in outbound traffic.
  - Review nftables logs for `[PRIME-FW DNS-LEAK]` and `[PRIME-FW 3P-DNS]` prefixes.
- resolv.conf overwritten:
  - The guard daemon should restore the loopback-only configuration within its check interval.
  - Inspect guard logs and ensure the systemd service is active.
- DNSSEC validation errors:
  - Ensure root hints and auto-trust anchor files are present and readable by unbound.
  - Validate that Unbound is querying root servers directly without forward zones.

Diagnostic steps:
- Check Unbound configuration for presence of root-hints and auto-trust-anchor-file.
- Confirm nftables rules include anti-DNS-leak entries for UDP/TCP :53 and :853.
- Validate third-party DNS blocklist entries are loaded into nftables sets.
- Use the guard daemon’s one-shot mode to test detection and restoration logic.

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Conclusion
Prime Firewall’s DNS protection enforces a strict zero third-party DNS policy by locking `/etc/resolv.conf` to the local Unbound resolver, configuring Unbound for direct root-recursive resolution with DNSSEC and QNAME minimization, and blocking all non-unbound DNS and DoT traffic alongside known third-party DNS providers. This design maximizes privacy, reduces attack surface, and ensures consistent, validated DNS resolution across the system.

[No sources needed since this section summarizes without analyzing specific files]