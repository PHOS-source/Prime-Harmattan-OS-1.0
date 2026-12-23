# Network Access & Firewall Integration

<cite>
**Referenced Files in This Document**
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [allowlist.conf](file://firewall/lists/allowlist.conf)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [test-firewall.sh](file://tests/test-firewall.sh)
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
This document explains how Prime OS applications access the network through the integrated firewall system. It covers:
- The libprime-net API used by apps to perform HTTP and HTTPS requests.
- DNS resolution via a local Unbound resolver that queries ICANN root servers directly.
- Packet filtering enforced by nftables, including third-party DNS blocking, company blocklists, and operator-approved endpoints.
- Operator prompt integration for blocked connections.
- Request lifecycle, timeout handling, error reporting, retry guidance, performance tuning, security considerations, certificate validation, and debugging techniques.

## Project Structure
The networking stack is split between user-space libraries and kernel-level firewall rules:
- libprime-net provides URL parsing, online detection, plain HTTP over sockets, and HTTPS via curl.
- Unbound runs locally on loopback and performs DNSSEC-validated recursive resolution against ICANN roots.
- nftables enforces strict output policies, blocks third-party DNS, tracks operator approvals, and logs blocked traffic.
- prime-dnsguard ensures /etc/resolv.conf always points to the local resolver.

```mermaid
graph TB
App["Prime OS App"] --> Lib["libprime-net<br/>prime_http_get()"]
Lib --> |HTTP| Socket["Raw TCP Socket"]
Lib --> |HTTPS| Curl["System curl"]
Lib --> DNS["Local Unbound<br/>127.0.0.1:53"]
DNS --> Root["ICANN Root Servers"]
Socket --> FW["nftables Output Chain"]
Curl --> FW
FW --> Net["External Network"]
FW -.-> Logs["Rate-limited Logs<br/>DNS-LEAK / CORP-BLOCK / REQUEST"]
subgraph "Firewall Policy"
BlockDNS["Block non-Unbound DNS"]
BlockCorp["Block Company CIDRs"]
AllowOp["Allow Operator Approved IPs"]
end
FW --- BlockDNS
FW --- BlockCorp
FW --- AllowOp
```

**Diagram sources**
- [net.c:237-393](file://system/lib/net.c#L237-L393)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Core Components
- libprime-net API:
  - URL parsing with scheme, host, port, path, and TLS flag.
  - Online detection via default route inspection.
  - GET request implementation for HTTP and HTTPS.
  - Offline error tracking.
- DNS resolution:
  - Local Unbound resolver bound to loopback.
  - Direct root-hints resolution with DNSSEC trust anchors.
  - Compiled blocklist inclusion for privacy and threat protection.
- Firewall enforcement:
  - Strict output policy with explicit allow rules for essential services.
  - Blocking of non-Unbound DNS and known third-party DNS endpoints.
  - Company blocklist CIDR drops and WebRTC/STUN probing protection.
  - Operator-approved endpoint sets with auto-expiry.
  - Rate-limited logging for DNS leaks, corporate blocks, and operator requests.

**Section sources**
- [net.h:10-24](file://system/include/prime/net.h#L10-L24)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-393](file://system/lib/net.c#L237-L393)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:10-52](file://firewall/etc/nftables/prime-firewall.nft#L10-L52)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

## Architecture Overview
The network request lifecycle flows from application code through libprime-net into either raw HTTP sockets or curl for HTTPS. All DNS queries are forced through the local Unbound resolver. The nftables output chain enforces policy before packets leave the device. Blocked traffic is logged at a limited rate to avoid log flooding.

```mermaid
sequenceDiagram
participant App as "App"
participant Net as "libprime-net"
participant DNS as "Unbound (127.0.0.1)"
participant FW as "nftables Output"
participant Ext as "External Server"
App->>Net : prime_http_get(url, timeout_ms)
Net->>Net : prime_url_parse(url)
alt HTTPS
Net->>Ext : curl --max-time ... https : //...
Note over Net,Ext : TLS handshake and certificate validation handled by curl
else HTTP
Net->>DNS : getaddrinfo(host)
DNS-->>Net : IP(s)
Net->>FW : connect + send HTTP request
FW-->>Net : allow if approved or essential
Net->>Ext : TCP GET
Ext-->>Net : HTTP response headers + body
Net-->>App : body buffer + length
end
Note over FW : Blocks non-Unbound DNS, third-party DNS, company CIDRs,<br/>and logs operator-requested packets
```

**Diagram sources**
- [net.c:237-393](file://system/lib/net.c#L237-L393)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

## Detailed Component Analysis

### libprime-net API
Key responsibilities:
- Parse URLs into host, port, path, and TLS flag.
- Detect online state by inspecting the default route.
- Implement HTTP GET using non-blocking sockets with poll-based timeouts.
- Delegate HTTPS to curl with max-time enforcement.
- Track offline errors for callers.

```mermaid
flowchart TD
Start(["prime_http_get(url, timeout_ms)"]) --> Parse["prime_url_parse(url)"]
Parse --> TLS{"TLS?"}
TLS --> |Yes| HTTPS["https_get(url)<br/>curl --max-time"]
TLS --> |No| Online["prime_net_is_online()"]
Online --> |Offline| ErrOffline["Set last_offline=1<br/>errno=ENETUNREACH"]
Online --> |Online| Resolve["getaddrinfo(host)"]
Resolve --> Connect["Non-blocking connect + poll"]
Connect --> SendReq["Send HTTP/1.0 GET"]
SendReq --> ReadResp["Read headers + body"]
ReadResp --> Status{"Status >= 400?"}
Status --> |Yes| ErrIO["errno=EIO"]
Status --> |No| ReturnBody["Return body buffer + len"]
HTTPS --> ReturnBody
ErrOffline --> End(["Exit"])
ErrIO --> End
ReturnBody --> End
```

**Diagram sources**
- [net.c:237-393](file://system/lib/net.c#L237-L393)

API summary:
- URL parsing supports http://, https://, optional port, and path segments. Invalid inputs return an error.
- Online detection reads the routing table and returns true when a default route exists.
- HTTP GET uses a fixed HTTP/1.0 request template and parses the header/body boundary.
- HTTPS delegates to curl with protocol restriction and timeout propagation.
- Error reporting includes ENETUNREACH for offline states, EHOSTUNREACH for DNS failures, EPROTO for malformed responses, and EIO for server status codes >= 400.

Usage patterns:
- For HTTP, construct a URL string and pass it to the GET function. On success, receive a malloc’d body buffer and its length; free the buffer after use.
- For HTTPS, ensure curl is installed; otherwise, the call fails with a specific error indicating the tool is unavailable.
- Use the offline error helper to distinguish connectivity issues from other failures.

**Section sources**
- [net.h:10-24](file://system/include/prime/net.h#L10-L24)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-393](file://system/lib/net.c#L237-L393)

### DNS Resolution Through Unbound
Unbound is configured to:
- Bind only to loopback addresses.
- Perform recursive resolution directly against ICANN root hints.
- Enable DNSSEC trust anchors for validated responses.
- Harden privacy settings and minimize query leakage.
- Include compiled blocklists for domains and sinkholes.

Operational notes:
- Only the unbound process may send outbound DNS; all other processes are blocked by nftables.
- Logging is restricted to local actions to prevent telemetry.
- Cache sizes and prefetch settings optimize performance while maintaining privacy.

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-99](file://firewall/etc/nftables/prime-firewall.nft#L86-L99)

### Packet Filtering via nftables
The nftables ruleset implements:
- Default drop policy for input and forward chains.
- Essential bootstrap allowances for DHCP, NTP, and WireGuard.
- Strict enforcement that only the unbound process can perform DNS queries.
- Blocking of known third-party DNS endpoints across IPv4 and IPv6.
- WebRTC/STUN probing protection.
- Company blocklist CIDR drops.
- Operator-approved endpoint sets with automatic expiry.
- Rate-limited logging for DNS leaks, corporate blocks, and operator requests.

Policy evaluation order:
1. Loopback and established connections accepted.
2. Essential services allowed.
3. Non-Unbound DNS blocked and logged.
4. Third-party DNS endpoints blocked and logged.
5. WebRTC/STUN and company CIDRs blocked and logged.
6. Operator-approved addresses accepted.
7. Remaining packets ask the Prime Operator (logged and dropped).

```mermaid
flowchart TD
In(["Outbound Packet"]) --> Lo["Loopback?"]
Lo --> |Yes| Accept["Accept"]
Lo --> |No| Estab["Established/Related?"]
Estab --> |Yes| Accept
Estab --> |No| Bootstrap["DHCP/NTP/WireGuard?"]
Bootstrap --> |Yes| Accept
Bootstrap --> |No| DNSCheck["Non-Unbound DNS?"]
DNSCheck --> |Yes| DropLog["Drop + Log DNS-LEAK"]
DNSCheck --> |No| ThirdParty["Third-Party DNS Endpoint?"]
ThirdParty --> |Yes| DropLog2["Drop + Log 3P-DNS"]
ThirdParty --> |No| Corp["Company CIDR Match?"]
Corp --> |Yes| DropLog3["Drop + Log CORP-BLOCK"]
Corp --> |No| OpAllowed["Operator Approved?"]
OpAllowed --> |Yes| Accept
OpAllowed --> |No| AskOp["Ask Prime Operator<br/>Rate-limited Log REQUEST"]
AskOp --> DropAll["Drop"]
```

**Diagram sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Operator Prompt Integration
The Prime Operator controls per-app and per-host decisions:
- Modes define behavior: strict, balanced, audit, panic.
- In strict mode, every app packet and third-party DNS request asks the Operator.
- Operator-approved endpoints are added to nftables sets with a one-hour timeout unless refreshed.
- UI components log events and display firewall panels for transparency.

Configuration toggles:
- PROMPT_APP_REQUESTS enables prompting for app packets.
- BLOCK_ALL_APP_PACKETS defaults to blocking until approval.
- ALLOW_ONLY_OPERATOR_APPROVED restricts outbound to approved endpoints.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)

### Firewall Policy Evaluation and Blocklists
Lists are compiled into Unbound and nftables artifacts:
- Third-party DNS list defines known public resolvers and DoH endpoints.
- Security threats list includes malware, phishing, ad-fraud, and cross-app telemetry domains.
- Company blocklists provide CIDR ranges for major vendors.
- User allowlist permits exact domain or CIDR exemptions.

Build process:
- build-lists.sh loads configuration, parses allowlist, aggregates domains and CIDRs, and generates Unbound local-zone entries and nftables set definitions.
- Tests verify generated files exist, no third-party forward zones are configured, and expected entries appear.

Privacy protections:
- Unbound hides identity and version.
- Query minimization and aggressive NSEC reduce fingerprinting.
- Private address ranges are hardened.
- DNSSEC trust anchors validate responses.

**Section sources**
- [build-lists.sh:1-144](file://firewall/lists/build-lists.sh#L1-L144)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [allowlist.conf:1-6](file://firewall/lists/allowlist.conf#L1-L6)
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)

### DNS Guard Daemon
prime-dnsguard monitors /etc/resolv.conf and restores the canonical loopback-only resolver if a foreign nameserver is detected:
- Scans for non-loopback nameserver entries.
- Writes the canonical resolv file atomically.
- Notifies primed via IPC so the Events pane reflects the action.
- Supports configurable intervals and paths.

This daemon prevents apps or system tools from bypassing the local resolver.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Dependency Analysis
High-level dependencies:
- libprime-net depends on standard POSIX networking APIs and optionally curl for HTTPS.
- Unbound depends on root hints and trust anchors for DNSSEC validation.
- nftables depends on generated blocklists and configuration variables.
- prime-dnsguard depends on primed IPC for event notifications.

```mermaid
graph LR
Lib["libprime-net"] --> Posix["POSIX Sockets"]
Lib --> Curl["curl (optional)"]
Lib --> DNS["Unbound"]
DNS --> Roots["Root Hints + Trust Anchors"]
FW["nftables"] --> Gen["Generated Lists"]
Gen --> Build["build-lists.sh"]
Guard["prime-dnsguard"] --> IPC["primed IPC"]
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [unbound.conf:51-63](file://firewall/etc/unbound/unbound.conf#L51-L63)
- [build-lists.sh:1-144](file://firewall/lists/build-lists.sh#L1-L144)
- [prime-dnsguard.c:86-113](file://system/daemons/prime-dnsguard.c#L86-L113)

**Section sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-144](file://firewall/lists/build-lists.sh#L1-L144)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Performance Considerations
- DNS caching: Unbound caches messages and RRsets with configurable TTLs and prefetch enabled. Tune cache sizes based on memory constraints.
- Connection reuse: libprime-net uses HTTP/1.0 with Connection: close; consider implementing connection pooling at the application layer if frequent small requests occur.
- Timeout tuning: Default HTTP timeout is 15 seconds; adjust per operation criticality. For HTTPS, curl’s --max-time propagates the same value.
- Rate limiting: nftables limits logging to avoid overwhelming logs during bursts. Keep prefixes consistent for easier filtering.
- Memory growth: Response buffers grow up to 4 MB; cap values appropriately for constrained devices.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- DNS leaks:
  - Check logs for "[PRIME-FW DNS-LEAK]" entries. Ensure only unbound sends DNS traffic.
  - Verify Unbound is listening on loopback and root hints are present.
- Corporate blocks:
  - Review "[PRIME-FW CORP-BLOCK]" logs. Confirm company CIDRs in generated nftables sets.
  - Add exemptions via allowlist.conf if necessary.
- Operator prompts:
  - Inspect "[PRIME-FW REQUEST]" logs. Approve required endpoints in the Prime Operator UI.
  - Confirm operator-approved sets have correct timeouts.
- Connectivity errors:
  - Use prime_net_last_error_offline to detect offline states.
  - Validate default route existence and interface availability.
- HTTPS failures:
  - Ensure curl is installed and reachable. Errors indicate missing tool or transport failure.
  - Certificate validation is delegated to curl; check system CA bundle availability.
- DNS guard alerts:
  - If primed reports third-party DNS restoration, confirm resolv.conf contains only loopback nameservers.

Debugging steps:
- Rebuild generated lists and verify syntax with tests.
- Inspect nftables sets and chains for expected elements.
- Monitor Unbound logs for local actions and validation errors.
- Use prime-dnsguard verbose mode to trace resolv.conf changes.

**Section sources**
- [prime-firewall.nft:90-117](file://firewall/etc/nftables/prime-firewall.nft#L90-L117)
- [test-firewall.sh:1-31](file://tests/test-firewall.sh#L1-L31)
- [prime-dnsguard.c:127-198](file://system/daemons/prime-dnsguard.c#L127-L198)

## Conclusion
Prime OS integrates a hardened networking stack that prioritizes privacy and control:
- libprime-net offers a simple API for HTTP and HTTPS with clear error semantics.
- Unbound provides secure, local DNS resolution with DNSSEC validation and minimal telemetry.
- nftables enforces strict policies, blocks third-party DNS and corporate tracking ranges, and integrates with the Prime Operator for granular control.
- prime-dnsguard safeguards resolver configuration to prevent bypasses.

For robust applications:
- Handle timeouts and offline states explicitly.
- Implement retry logic with exponential backoff for transient failures.
- Respect operator approvals and avoid hardcoding external endpoints.
- Monitor logs and use the provided tests to validate firewall configurations.

[No sources needed since this section summarizes without analyzing specific files]