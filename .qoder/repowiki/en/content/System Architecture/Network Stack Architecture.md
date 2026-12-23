# Network Stack Architecture

<cite>
**Referenced Files in This Document**
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [sysinfo.c](file://system/lib/sysinfo.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [BrowserApp.qml](file://ui/qml/apps/BrowserApp.qml)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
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
This document explains the network stack architecture in Prime Harmattan OS, from application networking calls through libprime-net to kernel-level packet filtering via nftables. It details the DNS resolution pipeline that redirects all requests to a local Unbound resolver at 127.0.0.1 for privacy-focused DNS with ICANN root servers and DNSSEC validation. The firewall integration shows how outbound traffic is gated by policy before reaching external networks. Network monitoring capabilities include RX/TX counters, online/offline detection, and last-error tracking. HTTP client behavior includes timeout handling, URL fetching, and web history management. Finally, it covers security policies, operator prompts for blocked connections, offline mode behavior, and the relationship between network access control and the broader privacy protection system.

## Project Structure
The network stack spans user-space libraries, daemons, UI components, and kernel-level firewall rules:
- Application layer: QML apps (e.g., BrowserApp) initiate network actions and display status.
- Library layer: libprime-net provides URL parsing, HTTP GET, online detection, and error tracking.
- System daemon: primed exposes system state, including firewall mode and net counters.
- DNS guard: prime-dnsguard enforces loopback-only DNS configuration.
- Resolver: Unbound runs locally on 127.0.0.1 with direct ICANN root hints and DNSSEC trust anchors.
- Firewall: nftables rules enforce zero third-party DNS leaks, block known trackers, and gate app packets via operator approval.

```mermaid
graph TB
App["Apps (QML)"] --> Lib["libprime-net (net.c)"]
Lib --> Primed["primed daemon"]
Lib --> Kernel["Linux Networking"]
Kernel --> Nft["nftables (prime-firewall.nft)"]
Lib --> Unbound["Unbound (127.0.0.1:53)"]
Unbound --> Roots["ICANN Root Servers"]
Primed --> UI["FirewallPanel.qml"]
Primed --> NetMon["Network Counters (/proc/net/dev)"]
```

**Diagram sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [primed.c:1-200](file://system/daemons/primed.c#L1-L200)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [BrowserApp.qml:128-156](file://ui/qml/apps/BrowserApp.qml#L128-L156)
- [FirewallPanel.qml:1-200](file://ui/qml/components/FirewallPanel.qml#L1-L200)

## Core Components
- libprime-net API: URL parsing, HTTP GET, online check, offline error tracking.
- primed daemon: JSON IPC for system state, firewall mode, events, and net counters.
- prime-dnsguard: Enforces resolv.conf to point only to 127.0.0.1; notifies primed when corrected.
- Unbound: Local DNS resolver bound to 127.0.0.1 with DNSSEC and ICANN root hints.
- nftables: Zero third-party DNS leak policy, company tracking blocks, operator-approved allowlist, and per-app gating.
- UI: Firewall panel displays pending requests and allows operator decisions; browser integrates request checks and history.

Key responsibilities:
- Privacy: All DNS goes to local Unbound; no external resolvers allowed.
- Security: Outbound packets are filtered and optionally require operator approval.
- Monitoring: RX/TX bytes exposed via primed; online/offline detection via route table.
- Reliability: Timeouts for HTTPS via curl; HTTP GET uses non-blocking I/O with poll-based waits.

**Section sources**
- [net.h:10-26](file://system/include/prime/net.h#L10-L26)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [BrowserApp.qml:128-156](file://ui/qml/apps/BrowserApp.qml#L128-L156)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Architecture Overview
The network stack follows a layered approach:
- Applications call libprime-net functions for HTTP operations and status checks.
- libprime-net performs URL parsing, resolves hostnames via the system resolver (pointing to 127.0.0.1), and either uses sockets for HTTP or invokes curl for HTTPS.
- All DNS queries are confined to Unbound on 127.0.0.1; nftables drops any non-Unbound DNS traffic and blocks known third-party DNS providers.
- Outbound packets pass through nftables output chain, which applies anti-leak rules, company blocks, operator allowlist, and per-app gating.
- primed aggregates system state and exposes net counters; prime-dnsguard ensures DNS remains local and informs primed of corrections.

```mermaid
sequenceDiagram
participant App as "Application"
participant Lib as "libprime-net"
participant Res as "System Resolver"
participant Unb as "Unbound (127.0.0.1)"
participant FW as "nftables Output Chain"
participant Net as "External Network"
App->>Lib : prime_http_get(url, timeout_ms)
Lib->>Res : getaddrinfo(host)
Res-->>Lib : IP(s)
Lib->>FW : connect() / send()
FW-->>Lib : allow/drop (policy)
alt Allowed
Lib->>Net : TCP connection & HTTP(S)
Net-->>Lib : Response body
Lib-->>App : body, len
else Blocked
Lib-->>App : Error (ENETUNREACH or EIO)
end
```

**Diagram sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)

## Detailed Component Analysis

### libprime-net: HTTP Client and Status APIs
- URL parsing validates scheme, host, port, path, and TLS flag; rejects invalid inputs.
- Online detection reads /proc/net/route to find default route presence.
- HTTP GET uses non-blocking sockets with poll-based timeouts; parses headers and returns body for 2xx/3xx responses.
- HTTPS GET delegates to curl with max-time derived from timeout_ms; enforces https protocol.
- Offline error tracking sets last_offline flag and ENETUNREACH when no route or connection fails.

```mermaid
flowchart TD
Start(["prime_http_get"]) --> Parse["Parse URL (host/port/path/tls)"]
Parse --> TLS{"TLS?"}
TLS --> |Yes| Curl["Invoke curl with --max-time"]
TLS --> |No| CheckOnline["Check default route"]
CheckOnline --> Online{"Online?"}
Online --> |No| OfflineErr["Set last_offline=1<br/>Return ENETUNREACH"]
Online --> |Yes| Resolve["getaddrinfo(host)"]
Resolve --> Connect["Non-blocking connect + poll"]
Connect --> SendReq["Send HTTP/1.0 GET"]
SendReq --> ReadResp["Read response until header/body"]
ReadResp --> Validate["Validate status line (2xx/3xx)"]
Validate --> ReturnBody["Return body buffer"]
Curl --> ReturnCurl["Return curl output"]
ReturnBody --> End(["Exit"])
ReturnCurl --> End
OfflineErr --> End
```

**Diagram sources**
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

**Section sources**
- [net.h:10-26](file://system/include/prime/net.h#L10-L26)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

### DNS Resolution Pipeline and Unbound Integration
- prime-dnsguard monitors /etc/resolv.conf; if any nameserver is not loopback, it restores the canonical file pointing to 127.0.0.1 and notifies primed.
- Unbound binds to 127.0.0.1 and ::1, enables DNSSEC, caches aggressively, and queries ICANN root servers directly using root-hints and auto-trust-anchor-file.
- nftables enforces that only the unbound user can send DNS over UDP/TCP :53 and DoT :853; all other processes’ DNS attempts are logged and dropped.

```mermaid
sequenceDiagram
participant App as "App"
participant Sys as "Resolver Config"
participant Guard as "prime-dnsguard"
participant Primed as "primed"
participant Unb as "Unbound (127.0.0.1)"
participant FW as "nftables"
App->>Sys : Query DNS
Guard->>Sys : Watch resolv.conf
Guard->>Guard : Detect foreign nameserver
Guard->>Sys : Restore 127.0.0.1
Guard->>Primed : notify "Blocked third-party DNS"
App->>Unb : DNS query (UDP/TCP : 53)
Unb->>FW : Outbound DNS (allowed for unbound)
FW-->>Unb : Allow
Unb->>Roots : Query ICANN roots (DNSSEC)
Roots-->>Unb : Signed response
Unb-->>App : Answer
```

**Diagram sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)

### Firewall Integration and Operator Prompts
- nftables output chain implements:
  - Anti-DNS-leak: Only unbound may use :53/:853; others are rate-limited and dropped.
  - Third-party DNS sinkholes: Blocks known DoH/DoT provider IPs.
  - WebRTC/STUN probes and big-company tracking CIDRs are blocked.
  - Operator-approved endpoints and WireGuard interface are allowed.
  - All other outbound packets are logged and dropped unless approved.
- prime-firewall.conf defines modes (strict, balanced, audit, panic), encryption settings, and logging prefixes.
- UI FirewallPanel displays pending requests and allows operator decisions; BrowserApp integrates request checks and updates tab state accordingly.

```mermaid
flowchart TD
Outbound["Outbound Packet"] --> DNSCheck{"Is DNS (:53/:853)?"}
DNSCheck --> |Yes| UIDCheck{"Owner is unbound?"}
UIDCheck --> |No| DropDNS["Drop + Log [PRIME-FW DNS-LEAK]"]
UIDCheck --> |Yes| AllowDNS["Allow"]
DNSCheck --> |No| CompanyBlock{"Known company/tracker?"}
CompanyBlock --> |Yes| DropCorp["Drop + Log [PRIME-FW CORP-BLOCK]"]
CompanyBlock --> |No| OperatorAllowed{"In operator allowlist?"}
OperatorAllowed --> |Yes| Allow["Allow"]
OperatorAllowed --> |No| Gate["Log + Drop (rate-limited)<br/>Notify primed for operator decision"]
```

**Diagram sources**
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)
- [BrowserApp.qml:128-156](file://ui/qml/apps/BrowserApp.qml#L128-L156)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [FirewallPanel.qml:1-200](file://ui/qml/components/FirewallPanel.qml#L1-L200)
- [BrowserApp.qml:128-156](file://ui/qml/apps/BrowserApp.qml#L128-L156)

### Network Monitoring Capabilities
- Online/offline detection: prime_net_is_online reads /proc/net/route and checks for a default route entry.
- RX/TX byte counters: prime_net_counters parses /proc/net/dev for specified interface or aggregates non-lo interfaces; primed exposes these values in sysinfo JSON.
- Last error tracking: prime_net_last_error_offline reports whether the last HTTP GET failed due to offline state.

```mermaid
classDiagram
class NetAPI {
+prime_url_parse(url, host, port, path, tls) int
+prime_net_is_online() int
+prime_http_get(url, body, len, timeout_ms) int
+prime_net_last_error_offline() int
}
class SysInfo {
+prime_net_counters(iface, rx_bytes, tx_bytes) int
}
class Primed {
+status_json() size_t
+sysinfo_json() size_t
}
NetAPI --> SysInfo : "uses counters indirectly"
Primed --> SysInfo : "reads counters"
```

**Diagram sources**
- [net.h:10-26](file://system/include/prime/net.h#L10-L26)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)

**Section sources**
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [primed.c:148-169](file://system/daemons/primed.c#L148-L169)

### HTTP Client Implementation and Web History Management
- Timeout handling: HTTPS uses curl with --max-time derived from timeout_ms; HTTP GET uses poll-based waits with the same effective timeout.
- URL fetching: prime_http_get returns body for successful responses; errors set errno appropriately (EHOSTUNREACH, ENETUNREACH, EPROTO, EIO).
- Web history: prime_web_history_add records URL, title, timestamp, and success flag; prime_web_history_json serializes history entries; primed extracts titles from HTML bodies and adds them to history.

```mermaid
sequenceDiagram
participant Browser as "BrowserApp"
participant Lib as "libprime-net"
participant Primed as "primed"
participant FS as "Filesystem"
Browser->>Lib : prime_http_get(url, timeout_ms)
Lib-->>Browser : body, len or error
Browser->>Primed : Report request (host, kind)
Primed->>FS : prime_web_history_add(url, title, ok)
FS-->>Primed : Append history.tsv
Primed-->>Browser : Update UI state
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:308-330](file://system/daemons/primed.c#L308-L330)

**Section sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:308-330](file://system/daemons/primed.c#L308-L330)

### Network Security Policies and Offline Mode Behavior
- Modes: strict, balanced, audit, panic defined in prime-firewall.conf; primed validates and applies mode changes.
- Encryption: LUKS2 with AES-256-XTS and Argon2id KDF; DNS encryption enabled.
- Offline behavior: When no default route exists, prime_http_get sets last_offline and returns ENETUNREACH; UI reflects blocked status and messages.
- Permissions: permissions.conf controls device/hardware access; network access is additionally gated by firewall policies.

```mermaid
stateDiagram-v2
[*] --> Online
Online --> Offline : "No default route"
Offline --> Online : "Route restored"
Online --> Gated : "Packet requires operator approval"
Gated --> Online : "Operator allows"
Gated --> Offline : "Operator blocks"
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [net.c:271-275](file://system/lib/net.c#L271-L275)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [net.c:271-275](file://system/lib/net.c#L271-L275)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Dependency Analysis
- libprime-net depends on system resolver configuration (resolv.conf) and kernel networking; it does not perform DNS itself but relies on the system resolver pointed to Unbound.
- primed depends on sysinfo and net counters; it exposes JSON state consumed by UI.
- prime-dnsguard depends on filesystem access to resolv.conf and IPC to primed.
- nftables rules depend on generated lists and Unbound user identity to permit DNS.

```mermaid
graph LR
NetC["net.c"] --> Proc["/proc/net/*"]
NetC --> Curl["curl (HTTPS)"]
Primed["primed.c"] --> SysInfo["sysinfo.c"]
Primed --> IPC["IPC socket"]
Guard["prime-dnsguard.c"] --> Resolv["resolv.conf"]
Guard --> Primed
Unbound["unbound.conf"] --> Nft["prime-firewall.nft"]
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)

**Section sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [sysinfo.c:73-124](file://system/lib/sysinfo.c#L73-L124)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- DNS caching: Unbound configures message and RRset caches with prefetch and serve-expired to reduce latency and improve resilience.
- Rate limiting: nftables applies rate limits to logs and drops to prevent abuse while preserving visibility.
- Non-blocking I/O: HTTP GET uses poll-based waits to avoid blocking threads during connect/read cycles.
- Memory bounds: HTTPS output is capped to 4 MiB; HTTP response buffers grow up to 4 MiB before stopping.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- DNS leaks: If applications attempt external DNS, nftables logs "[PRIME-FW DNS-LEAK]" and drops; ensure resolv.conf points to 127.0.0.1 and prime-dnsguard is running.
- Offline errors: prime_http_get returns ENETUNREACH when no default route; verify connectivity and route table.
- HTTPS failures: curl invocation errors map to ENOSYS (missing curl) or EIO; confirm curl availability and network reachability.
- Operator prompts: In strict/balanced/audit modes, blocked requests appear in FirewallPanel; approve or deny to adjust policy.

**Section sources**
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)
- [net.c:271-275](file://system/lib/net.c#L271-L275)
- [net.c:227-233](file://system/lib/net.c#L227-L233)
- [FirewallPanel.qml:61-85](file://ui/qml/components/FirewallPanel.qml#L61-L85)

## Conclusion
Prime Harmattan OS enforces a privacy-first network stack by centralizing DNS through a local Unbound resolver, hardening outbound traffic with nftables, and providing operator-driven access control. libprime-net offers robust HTTP functionality with timeouts and offline error tracking, while primed and prime-dnsguard maintain system integrity and visibility. The combination of strict DNS policies, company tracking blocks, and per-app gating ensures strong security without sacrificing usability.

[No sources needed since this section summarizes without analyzing specific files]