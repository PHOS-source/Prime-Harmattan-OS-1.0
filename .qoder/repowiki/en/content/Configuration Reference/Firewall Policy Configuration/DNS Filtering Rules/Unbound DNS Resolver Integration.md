# Unbound DNS Resolver Integration

<cite>
**Referenced Files in This Document**
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [root resolv.conf](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [prime-os.conf](file://config/prime-os.conf)
- [test-system.sh](file://tests/test-system.sh)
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
This document explains how Prime Firewall integrates the Unbound DNS resolver as a local recursive resolver with custom root hints and strict security settings. It covers configuration, IPv4/IPv6 support, cache tuning, privacy hardening, and how applications are forced to use the local resolver through system defaults and a background guard daemon. It also provides guidance for monitoring and troubleshooting common issues.

## Project Structure
The integration spans several layers:
- Unbound configuration defines a loopback-only, DNSSEC-enabled, root-hints-based resolver.
- System default resolver files point all applications to the local Unbound instance.
- A systemd service starts the firewall early and depends on Unbound.
- A dedicated guard daemon enforces that /etc/resolv.conf remains locked to the local resolver.

```mermaid
graph TB
subgraph "System Defaults"
R["/etc/resolv.conf"]
P["/usr/share/prime/resolv.conf.prime"]
end
subgraph "Unbound Resolver"
U["Unbound<br/>loopback 127.0.0.1 + ::1"]
RH["root.hints"]
RA["auto-trust-anchor-file"]
BLK["unbound-block.conf"]
end
subgraph "Guard & Firewall"
DG["prime-dnsguard"]
FW["prime-firewall (nftables)"]
end
R --> U
P --> DG
DG --> R
FW --> U
U --> RH
U --> RA
U --> BLK
```

**Diagram sources**
- [unbound.conf:4-62](file://firewall/etc/unbound/unbound.conf#L4-L62)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [prime-dnsguard.c:1-197](file://system/daemons/prime-dnsguard.c#L1-L197)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [prime-dnsguard.c:1-197](file://system/daemons/prime-dnsguard.c#L1-L197)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)

## Core Components
- Unbound resolver configuration:
  - Binds to loopback IPv4 and IPv6 addresses and listens on port 53.
  - Enables both UDP and TCP, IPv4 and IPv6 query processing.
  - Uses custom root hints and an auto-trust anchor file for DNSSEC validation without forwarding to third-party resolvers.
  - Applies strong privacy and anti-rebinding protections.
  - Includes compiled block lists for tracking, threats, and company sinkholes.
- System resolver defaults:
  - The root filesystem’s /etc/resolv.conf points to 127.0.0.1 with EDNS0 and trust-ad options.
  - A canonical copy is provided under /usr/share/prime/resolv.conf.prime.
- Guard daemon:
  - prime-dnsguard watches /etc/resolv.conf and restores the canonical loopback-only version if any third-party nameserver is detected.
  - Notifies the central primed daemon via IPC when it blocks a third-party resolver.
- Service orchestration:
  - prime-firewall.service waits for unbound.service before starting.
  - prime-dnsguard.service runs continuously and restarts automatically.

**Section sources**
- [unbound.conf:4-62](file://firewall/etc/unbound/unbound.conf#L4-L62)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Architecture Overview
The design ensures all DNS queries from applications go through Unbound on the loopback interface, which validates responses using DNSSEC and applies firewall-driven block lists. External resolvers are never used directly by the OS or apps.

```mermaid
sequenceDiagram
participant App as "Application"
participant OS as "glibc resolver"
participant Resolv as "/etc/resolv.conf"
participant Guard as "prime-dnsguard"
participant Unbound as "Unbound (127.0.0.1 : 53)"
participant Root as "ICANN Root Servers"
participant Block as "unbound-block.conf"
App->>OS : DNS query
OS->>Resolv : Read nameserver
Resolv-->>OS : 127.0.0.1
OS->>Unbound : Query (UDP/TCP)
Unbound->>Block : Check domain against block list
alt Blocked
Unbound-->>OS : Refused/NXDOMAIN per policy
else Allowed
Unbound->>Root : Resolve via root hints (DNSSEC)
Root-->>Unbound : Signed response
Unbound-->>OS : Validated answer
end
Note over Guard,Resolv : Guard periodically rewrites /etc/resolv.conf to canonical loopback-only config
```

**Diagram sources**
- [unbound.conf:4-62](file://firewall/etc/unbound/unbound.conf#L4-L62)
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)

## Detailed Component Analysis

### Unbound Configuration
Unbound is configured as a local, loopback-only recursive resolver that performs direct root queries with DNSSEC validation. Key aspects include:
- Interface bindings and protocol toggles:
  - Listens on 127.0.0.1 and ::1 on port 53.
  - Supports IPv4/IPv6, UDP, and TCP.
- Access control:
  - Allows loopback networks and refuses all other sources.
- Performance tuning:
  - Thread count, socket reuse, message and RRset caches, TTL bounds, prefetching, minimal responses, and rate limiting.
- Privacy and hardening:
  - Hides identity/version, hardens glue and referral paths, uses CAPS for ID, minimizes QNAME, aggressive NSEC, and cleans additional sections.
  - Blocks private address ranges to prevent rebinding attacks.
- Root recursion and DNSSEC:
  - Uses a custom root.hints file and an auto-trust anchor file for DNSSEC validation.
  - No forward-zone directives; queries go directly to ICANN roots.
- Logging:
  - Low verbosity with only local actions logged.
- Block list inclusion:
  - Includes a generated block list for tracking, threats, and company domains.

```mermaid
flowchart TD
Start(["Unbound server start"]) --> Bind["Bind 127.0.0.1 + ::1 :53"]
Bind --> Protocols["Enable do-ip4/do-ip6/do-udp/do-tcp"]
Protocols --> ACL["Apply access-control allow/refuse"]
ACL --> Cache["Configure msg-cache/rrset-cache/TTL/prefetch/minimal/ratelimit"]
Cache --> Harden["Apply privacy/harden/qname-minimisation/private-address"]
Harden --> Roots["Load root-hints + auto-trust-anchor-file"]
Roots --> Log["Set verbosity and log-local-actions"]
Log --> Include["Include unbound-block.conf"]
Include --> Ready(["Ready to serve queries"])
```

**Diagram sources**
- [unbound.conf:4-62](file://firewall/etc/unbound/unbound.conf#L4-L62)

**Section sources**
- [unbound.conf:4-62](file://firewall/etc/unbound/unbound.conf#L4-L62)

### System Resolver Defaults and Canonical File
- The root filesystem’s /etc/resolv.conf is locked to the local resolver at 127.0.0.1 with EDNS0 and trust-ad options.
- A canonical copy is maintained at /usr/share/prime/resolv.conf.prime and used by the guard daemon to restore the correct state.

```mermaid
flowchart TD
Boot["Boot"] --> WriteResolv["Write /etc/resolv.conf from canonical"]
WriteResolv --> Apps["Applications resolve via glibc"]
Apps --> Local["127.0.0.1 (Unbound)"]
```

**Diagram sources**
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

**Section sources**
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

### DNS Guard Daemon
The guard daemon ensures that no third-party nameserver is ever active in /etc/resolv.conf:
- Scans /etc/resolv.conf for non-loopback nameservers.
- If found, replaces the file with the canonical loopback-only version.
- Notifies primed via IPC so events can be displayed in the UI.
- Runs on a configurable interval and supports a one-shot mode for testing.

```mermaid
sequenceDiagram
participant Timer as "Timer"
participant Guard as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant Primed as "primed IPC"
Timer->>Guard : Poll every N seconds
Guard->>FS : Read nameserver entries
alt Foreign nameserver found
Guard->>FS : Restore canonical loopback-only file
Guard->>Primed : Notify event "Blocked third-party DNS ..."
else Clean file
Guard->>Guard : No action
end
```

**Diagram sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

**Section sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

### Service Orchestration
- prime-firewall.service:
  - Starts after network-pre.target and unbound.service.
  - Ensures firewall rules are applied once the resolver is available.
- prime-dnsguard.service:
  - Starts after network.target and primed.service.
  - Restarts automatically and restricts privileges and capabilities.

```mermaid
graph LR
UNB["unbound.service"] --> FW["prime-firewall.service"]
PRIMED["primed.service"] --> DG["prime-dnsguard.service"]
NET["network.target"] --> DG
```

**Diagram sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

**Section sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

## Dependency Analysis
- Build-time and runtime defaults:
  - Global configuration sets the DNS resolver type to “unbound-root-recursive” and binds to 127.0.0.1 on port 53.
- Runtime dependencies:
  - Firewall service depends on unbound.service.
  - Guard service depends on primed.service and network.target.
- Test coverage:
  - Tests verify that the guard daemon restores the loopback-only resolver and reports blocked third-party resolvers.

```mermaid
graph TB
CFG["prime-os.conf"] --> RES["Resolver defaults"]
RES --> UNB["Unbound (127.0.0.1:53)"]
FW["prime-firewall.service"] --> UNB
DG["prime-dnsguard.service"] --> RES
TEST["test-system.sh"] --> DG
```

**Diagram sources**
- [prime-os.conf:15-20](file://config/prime-os.conf#L15-L20)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

**Section sources**
- [prime-os.conf:15-20](file://config/prime-os.conf#L15-L20)
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

## Performance Considerations
- Caching:
  - Message cache and RRset cache sizes are set to balance memory usage and lookup speed.
  - TTL bounds and prefetching reduce upstream latency and improve hit rates.
- Concurrency:
  - Thread count and socket reuse enable efficient handling of concurrent queries.
- Efficiency:
  - Minimal responses reduce payload size.
  - Rate limiting protects against abuse.
- Validation overhead:
  - DNSSEC validation adds CPU cost but improves security; ensure adequate CPU resources.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and diagnostics:
- Applications bypassing Unbound:
  - Verify /etc/resolv.conf contains only 127.0.0.1 and EDNS0/trust-ad options.
  - Confirm prime-dnsguard is running and not reporting errors.
  - Use the test script behavior to validate restoration logic.
- Unbound not listening:
  - Ensure loopback interfaces are up and port 53 is free.
  - Check access-control allows loopback and denies external sources.
- DNSSEC failures:
  - Validate root.hints and auto-trust-anchor-file paths exist and are readable.
  - Inspect logs for validation errors and adjust trust anchor updates.
- Excessive blocking:
  - Review included block list and ensure legitimate domains are not incorrectly matched.
- Monitoring:
  - Enable appropriate logging levels in Unbound and review local action logs.
  - Watch guard daemon logs for restoration events and IPC notifications.

**Section sources**
- [root resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [unbound.conf:51-62](file://firewall/etc/unbound/unbound.conf#L51-L62)
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

## Conclusion
Prime Firewall integrates Unbound as a secure, loopback-only recursive resolver that validates responses via DNSSEC and applies comprehensive block lists. System defaults and a guard daemon enforce that all applications use the local resolver, preventing DNS leaks and third-party delegation. With careful tuning and monitoring, this setup provides robust privacy, performance, and security for the operating system.

[No sources needed since this section summarizes without analyzing specific files]