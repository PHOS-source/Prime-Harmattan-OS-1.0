# Network Access (libprime-net)

<cite>
**Referenced Files in This Document**
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [primed.c](file://system/daemons/primed.c)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [third_party_dns.list](file://firewall/lists/third_party_dns.list)
- [google.list](file://firewall/lists/companies/google.list)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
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
This document provides API documentation for libprime-net, the network access layer used by Prime OS applications and services. It covers HTTP client functionality, DNS resolution through a local Unbound resolver, secure connection handling via curl, firewall integration for packet filtering and privacy protection, and how requests are intercepted, filtered, and logged according to firewall policies. It also explains error handling, timeout management, and the operator prompt workflow that governs blocking decisions and user consent.

## Project Structure
The networking stack is composed of:
- A small C library exposing URL parsing, online detection, and HTTP GET.
- A daemon primed that exposes IPC commands including web fetching and status queries.
- A DNS guard service ensuring only the local Unbound resolver is used.
- A hardened nftables ruleset enforcing zero third-party DNS leaks and operator-controlled outbound traffic.
- Unbound configured as a root-recursive, DNSSEC-enabled resolver bound to loopback.

```mermaid
graph TB
App["Application"] --> Lib["libprime-net<br/>prime_http_get()"]
Lib --> |HTTP| Socket["Raw TCP socket"]
Lib --> |HTTPS| Curl["System curl process"]
Lib --> DNS["getaddrinfo()"]
DNS --> Unbound["Unbound 127.0.0.1:53"]
Unbound --> Roots["ICANN Root Servers"]
App --> Primed["primed IPC"]
Primed --> Lib
Primed --> FW["prime-firewall mode"]
FW --> NFTables["nftables output chain"]
NFTables --> Operator["Operator Prompt / Allowed Sets"]
NFTables --> Drop["Drop / Log"]
Guard["prime-dnsguard"] --> Resolv["/etc/resolv.conf"]
Resolv --> Unbound
```

**Diagram sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)

**Section sources**
- [net.h:1-26](file://system/include/prime/net.h#L1-L26)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Core Components
- prime_url_parse(): Parses URLs into host, port, path, and TLS flag. Supports http://, https://, and host/path forms. Returns 0 on success, -1 on invalid input.
- prime_net_is_online(): Checks for a default route via /proc/net/route.
- prime_http_get(): Performs an HTTP GET over raw sockets for plain HTTP; delegates HTTPS to the system curl binary. Applies timeouts and returns body content or errors.
- prime_net_last_error_offline(): Reports whether the last failure was due to being offline.

These functions provide a minimal but robust HTTP client suitable for app-level fetches while routing all DNS through the local Unbound resolver.

**Section sources**
- [net.h:10-24](file://system/include/prime/net.h#L10-L24)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

## Architecture Overview
The system enforces strict control over DNS and outbound traffic:
- DNS resolution goes exclusively to a local Unbound instance listening on 127.0.0.1.
- The kernel nftables ruleset blocks any non-Unbound process from sending DNS packets and drops known third-party DNS endpoints.
- Outbound application packets are dropped unless explicitly allowed by the operator or matching essential bootstrap rules.
- The operator prompt workflow allows or denies requests based on firewall mode and app state.

```mermaid
sequenceDiagram
participant App as "App"
participant Net as "libprime-net"
participant DNS as "Unbound 127.0.0.1"
participant Curl as "curl (HTTPS)"
participant FW as "nftables output"
participant Op as "Operator Prompt"
App->>Net : prime_http_get(url)
Net->>DNS : getaddrinfo(host)
DNS-->>Net : IP(s)
alt HTTPS
Net->>Curl : fork + exec curl --proto =https
Curl-->>Net : response body
else HTTP
Net->>FW : connect to remote host
FW-->>Op : ask allow/block (if not allowed)
Op-->>FW : allow -> add to operator_allowed set
FW-->>Net : permit
Net-->>App : body
end
```

**Diagram sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)

## Detailed Component Analysis

### HTTP Client API
- prime_url_parse(url, host, host_cap, port, path, path_cap, tls):
  - Accepts http://host[:port]/path, https://host[:port]/path, and host/path.
  - Validates host characters, port range, and path composition.
  - Populates host, port, path, and tls flags.
- prime_http_get(url, body, len, timeout_ms):
  - For HTTPS: forks curl with --max-time and --proto =https; reads stdout into a buffer up to 4 MiB.
  - For HTTP: resolves via getaddrinfo(), connects using non-blocking sockets with poll-based waits, sends HTTP/1.0 GET, parses headers, and returns body.
  - Enforces timeouts; sets last offline error when no default route exists.
  - Returns 0 on success; sets errno and last offline flag on failure.

```mermaid
flowchart TD
Start(["prime_http_get entry"]) --> Parse["Parse URL with prime_url_parse"]
Parse --> TLS{"TLS?"}
TLS --> |Yes| HTTPS["https_get: fork curl<br/>pipe stdout, max-time"]
TLS --> |No| Online["Check default route"]
Online --> |Offline| OfflineErr["Set last_offline=1,<br/>errno=ENETUNREACH"]
Online --> |Online| Resolve["getaddrinfo(host)"]
Resolve --> Connect["Non-blocking connect + poll"]
Connect --> SendReq["Send HTTP/1.0 GET"]
SendReq --> ReadResp["Read headers + body"]
ReadResp --> Status{"Status >= 400?"}
Status --> |Yes| Fail["Return error"]
Status --> |No| ReturnBody["Strip headers, return body"]
HTTPS --> ReturnBody
OfflineErr --> End(["Exit"])
ReturnBody --> End
Fail --> End
```

**Diagram sources**
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

**Section sources**
- [net.h:10-24](file://system/include/prime/net.h#L10-L24)
- [net.c:32-104](file://system/lib/net.c#L32-L104)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

### DNS Resolution Through Unbound
- resolv.conf is locked to 127.0.0.1 with EDNS0 and trust-ad options.
- Unbound runs as a root-recursive resolver with DNSSEC, QNAME minimization, and direct ICANN root queries.
- prime-dnsguard monitors /etc/resolv.conf and restores the canonical loopback-only configuration if a third-party nameserver is detected, notifying primed.

```mermaid
flowchart TD
Watch["prime-dnsguard watches /etc/resolv.conf"] --> Check{"Foreign nameserver?"}
Check --> |Yes| Restore["Write canonical resolv.conf<br/>notify primed"]
Check --> |No| Sleep["Sleep interval"]
Restore --> Sleep
Sleep --> Watch
```

**Diagram sources**
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

**Section sources**
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [resolv.conf.prime:1-3](file://system/share/resolv.conf.prime#L1-L3)

### Secure Connection Handling
- HTTPS requests are delegated to the system curl binary with explicit protocol constraints and timeouts.
- curl is invoked with --proto =https and --max-time derived from timeout_ms.
- Output is piped back to the caller and validated against exit codes.

```mermaid
sequenceDiagram
participant Net as "libprime-net"
participant Proc as "curl process"
participant Remote as "Remote HTTPS server"
Net->>Proc : fork + execlp("curl", "-fsSL", "--max-time", "--proto", "=https", url)
Proc->>Remote : TLS handshake + GET
Remote-->>Proc : Response
Proc-->>Net : stdout stream
Net-->>Net : validate exit status, parse body
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)

**Section sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)

### Firewall Integration and Packet Filtering
- nftables output chain policy is drop; essential bootstrap traffic (DHCP, NTP, WireGuard) and loopback are accepted.
- All outbound DNS (:53) and DoT (:853) are blocked except for the unbound user; known third-party DNS IPs are dropped.
- Corporate tracking CIDRs and domains are sinkholed in Unbound and dropped at the kernel level.
- Operator-approved endpoints are added to temporary sets with auto-expire; other packets log and drop.

```mermaid
flowchart TD
Out["Outbound packet"] --> Essential{"Essential?"}
Essential --> |Yes| Allow["Accept"]
Essential --> |No| DNSRule{"DNS/DoT?"}
DNSRule --> |Yes| BlockDNS["Block unless skuid=unbound"]
DNSRule --> |No| ThirdParty{"Known 3P DNS?"}
ThirdParty --> |Yes| Drop3P["Drop + log"]
ThirdParty --> |No| Corp{"Corporate CIDR/Domain?"}
Corp --> |Yes| DropCorp["Drop + log"]
Corp --> |No| Operator{"Allowed set?"}
Operator --> |Yes| Allow["Accept"]
Operator --> |No| Ask["Log + Drop (ask operator)"]
```

**Diagram sources**
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [third_party_dns.list:1-37](file://firewall/lists/third_party_dns.list#L1-L37)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

### Interception, Filtering, Logging, and Operator Workflow
- Every outbound packet from apps passes the nftables output chain.
- In strict mode, each request asks the Prime Operator to allow or block.
- In balanced/audit modes, open apps may be allowed or logged depending on mode; closed apps ask the operator.
- When allowed, the destination is added to operator_allowed_v4/v6 sets with a 1-hour timeout.
- Logs use prefixes like [PRIME-FW REQUEST], [PRIME-FW DNS-LEAK], and [PRIME-FW CORP-BLOCK].

```mermaid
stateDiagram-v2
[*] --> Idle
Idle --> Asking : "app packet arrives"
Asking --> Allowed : "operator allows"
Asking --> Blocked : "operator blocks"
Allowed --> Expired : "timeout 1h"
Expired --> Idle
Blocked --> Idle
```

**Diagram sources**
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:109-118](file://firewall/etc/nftables/prime-firewall.nft#L109-L118)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### IPC and Web Fetching via primed
- primed exposes IPC commands including net-check and web fetch.
- web fetch uses prime_http_get and returns JSON with ok, url, bytes, title, and body fields.
- Errors include offline detection and firewall/network failures.

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed"
participant Net as "libprime-net"
Client->>Primed : web fetch <url>
Primed->>Net : prime_http_get(url, &body, &len, 12000)
alt Success
Net-->>Primed : body, len
Primed-->>Client : {"ok" : true,"url" : "...","bytes" : N,"title" : "...","body" : "..."}
else Failure
Net-->>Primed : error
Primed-->>Client : {"ok" : false,"offline" : bool,"error" : "..."}
end
```

**Diagram sources**
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

**Section sources**
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [ipc.h:1-29](file://system/include/prime/ipc.h#L1-L29)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

### Error Handling, Timeouts, and Retry Logic
- Timeouts:
  - prime_http_get uses wait_fd with poll-based waits; default timeout is 15000 ms when timeout_ms < 0.
  - HTTPS uses curl --max-time derived from timeout_ms.
- Offline detection:
  - If no default route exists and /proc/net/route is readable, last_offline is set and ENETUNREACH is returned.
- Error propagation:
  - Invalid URLs, malformed responses, and curl failures set errno appropriately.
  - primed’s web fetch reports offline vs general failure in JSON.
- Retry logic:
  - No automatic retries are implemented in libprime-net; callers should implement retry strategies if needed.

**Section sources**
- [net.c:133-145](file://system/lib/net.c#L133-L145)
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)

### Redirect Handling
- HTTP/1.0 GET does not follow redirects automatically.
- The implementation checks the status line and treats 2xx/3xx as acceptable for returning the body; it does not perform automatic Location redirection.
- Callers must handle redirects manually if required.

**Section sources**
- [net.c:375-386](file://system/lib/net.c#L375-L386)

### Connection Pooling
- There is no persistent connection pooling in libprime-net; each request opens a new socket or spawns curl.
- Applications requiring pooling should implement their own connection reuse around these primitives.

**Section sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)

## Dependency Analysis
- libprime-net depends on:
  - Standard POSIX APIs (socket, poll, getaddrinfo).
  - System curl for HTTPS.
  - Kernel networking interfaces (/proc/net/route).
- primed depends on:
  - libprime-net for web fetching.
  - IPC helpers for command/response handling.
  - Configuration loader for platform and firewall settings.
- Firewall depends on:
  - nftables for packet filtering.
  - Unbound for DNS resolution.
  - Lists for domain/CIDR blocking.

```mermaid
graph LR
Net["libprime-net"] --> Curl["curl"]
Net --> Kernel["Kernel networking"]
Primed["primed"] --> Net
Primed --> IPC["IPC helpers"]
Primed --> Config["Config loader"]
FW["nftables"] --> Lists["Block lists"]
DNS["Unbound"] --> Roots["Root servers"]
Guard["prime-dnsguard"] --> Resolv["resolv.conf"]
```

**Diagram sources**
- [net.c:188-235](file://system/lib/net.c#L188-L235)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-dnsguard.c:96-113](file://system/daemons/prime-dnsguard.c#L96-L113)

**Section sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Performance Considerations
- DNS caching:
  - Unbound caches messages and RRsets with configurable TTLs and prefetch enabled.
- Rate limiting:
  - nftables applies rate-limited logging and drops for DNS leaks and corporate blocks.
- Memory limits:
  - HTTPS reads up to 4 MiB; HTTP buffers grow up to 4 MiB before stopping.
- CPU usage:
  - Non-blocking I/O with poll avoids busy-wait loops.
- Recommendations:
  - Implement application-level retries with exponential backoff.
  - Use primed’s sysinfo endpoint to monitor network counters and adjust behavior.
  - Keep Unbound cache sizes appropriate for device memory.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Device offline:
  - Check prime_net_is_online(); if false, verify default route and interface status.
  - Last offline error can be retrieved via prime_net_last_error_offline().
- DNS resolution failures:
  - Ensure /etc/resolv.conf points to 127.0.0.1 and Unbound is running.
  - Confirm nftables allows unbound user to send DNS; check logs for [PRIME-FW DNS-LEAK].
- HTTPS failures:
  - Verify curl is installed and reachable; check exit status mapping (127 means not found).
  - Inspect timeout values; increase timeout_ms for slow networks.
- Firewall blocking:
  - Review operator prompt decisions and allowed sets; ensure necessary destinations are approved.
  - Check corporate block lists and third-party DNS lists for unintended blocks.
- primed web fetch errors:
  - Examine JSON error fields for offline vs general failure.
  - Validate URL format and permissions.

**Section sources**
- [net.c:106-131](file://system/lib/net.c#L106-L131)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)
- [prime-firewall.nft:74-118](file://firewall/etc/nftables/prime-firewall.nft#L74-L118)

## Conclusion
libprime-net provides a focused HTTP client integrated with a hardened networking stack. DNS resolution is confined to a local Unbound resolver, and outbound traffic is strictly controlled by nftables with operator-driven approvals. The API offers clear error reporting and timeout handling, while higher-level components like primed expose convenient IPC commands for web fetching and status queries. Applications should implement retries and redirect handling as needed, and leverage the firewall and operator workflows to maintain privacy and security.

[No sources needed since this section summarizes without analyzing specific files]