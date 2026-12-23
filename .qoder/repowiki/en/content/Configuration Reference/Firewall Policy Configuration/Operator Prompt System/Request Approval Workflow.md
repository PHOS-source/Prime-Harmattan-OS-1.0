# Request Approval Workflow

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [prime-ctl.c](file://system/daemons/prime-ctl.c)
- [net.c](file://system/lib/net.c)
- [net.h](file://system/include/prime/net.h)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [index.html](file://preview/index.html)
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
This document explains the request approval workflow that processes network access requests through the Prime Operator. It covers the complete flow from initial network request detection to final approval or denial, including validation, policy evaluation, and user notification. It also details how open vs closed apps are handled differently, message passing between components, timeout handling, error recovery, and debugging guidance for tracking and resolving issues.

## Project Structure
The request approval workflow spans several layers:
- Kernel firewall rules enforce DNS security, block third-party DNS, and gate outbound traffic until approved by the operator.
- The preview UI implements policy evaluation and presents pending requests to the operator.
- The platform daemon primed exposes system state and commands via a UNIX socket.
- A small CLI client prime-ctl communicates with primed.
- Network helpers provide HTTP(S) fetching with timeouts and offline detection.

```mermaid
graph TB
subgraph "Kernel Firewall"
nft["nftables rules<br/>prime-firewall.nft"]
conf["Config<br/>prime-firewall.conf"]
end
subgraph "Preview UI"
html["Browser/App logic<br/>index.html"]
fwpanel["Prime Firewall Panel<br/>FirewallPanel.qml"]
end
subgraph "System Services"
primed["Platform Daemon<br/>primed.c"]
ctl["CLI Client<br/>prime-ctl.c"]
netlib["Network Library<br/>net.c / net.h"]
end
html --> fwpanel
fwpanel --> primed
ctl --> primed
primed --> netlib
nft --> html
conf --> nft
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

## Core Components
- Kernel firewall (nftables): Enforces zero third-party DNS, blocks known corporate trackers, and drops all non-approved outbound packets while logging requests for the operator. Approved endpoints are added to sets that allow traffic for a limited time.
- Preview UI: Implements mode-based policy decisions (strict, balanced, audit, panic), tracks open/closed app states, logs events, and shows pending requests for operator approval.
- Platform daemon (primed): Provides status, sysinfo, events, and firewall-mode control over a UNIX socket. It can invoke the firewall tool to change modes and persist configuration.
- CLI client (prime-ctl): A simple command-line interface to primed for querying status, changing firewall mode, and performing web fetches.
- Network library: Parses URLs, checks online status, performs HTTP GETs with timeouts, and uses curl for HTTPS when available.

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

## Architecture Overview
The request approval workflow integrates kernel-level enforcement with UI-driven operator decisions and system services.

```mermaid
sequenceDiagram
participant App as "App/Browser"
participant FW as "Kernel Firewall<br/>nftables"
participant UI as "Preview UI<br/>index.html"
participant Panel as "Firewall Panel<br/>FirewallPanel.qml"
participant Primed as "Platform Daemon<br/>primed.c"
participant NetLib as "Network Library<br/>net.c"
App->>FW : Outbound packet/DNS
FW-->>UI : Log request (pending)
UI->>Panel : Show pending request
Panel->>Primed : Change firewall mode or query status
Primed-->>Panel : Status/config response
Note over FW : If not allowed, drop and log "[PRIME-FW REQUEST]"
Panel->>UI : Operator chooses Allow/Block
UI->>FW : Update operator_allowed sets on Allow
FW-->>App : Allow if endpoint is approved
App->>NetLib : Fetch URL (HTTP/HTTPS)
NetLib-->>App : Response or error with offline flag
```

**Diagram sources**
- [prime-firewall.nft:74-119](file://firewall/etc/nftables/prime-firewall.nft#L74-L119)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [net.c:237-393](file://system/lib/net.c#L237-L393)

## Detailed Component Analysis

### Kernel Firewall Rules and Policy Enforcement
- DNS security: Only the unbound process may send DNS; all other processes’ DNS and DoT traffic are blocked and logged.
- Third-party DNS blocking: Known resolver IPs are dropped.
- Corporate tracking CIDRs: Blocked at the output hook.
- Operator approval: Non-approved destinations are dropped and logged; approved endpoints are added to temporary sets allowing traffic for up to 1 hour.
- Logging prefixes: DNS leak, corporate block, and request logs help track flows.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> CheckDNS{"Is it DNS/DoT?"}
CheckDNS --> |Yes| BlockDNS["Drop & Log '[PRIME-FW DNS-LEAK]'"]
CheckDNS --> |No| Check3P{"Third-party DNS IP?"}
Check3P --> |Yes| Drop3P["Drop & Log '[PRIME-FW 3P-DNS]'"]
Check3P --> |No| CheckCorp{"Corporate CIDR?"}
CheckCorp --> |Yes| DropCorp["Drop & Log '[PRIME-FW CORP-BLOCK]'"]
CheckCorp --> |No| CheckAllowed{"In operator_allowed set?"}
CheckAllowed --> |Yes| Allow["Accept"]
CheckAllowed --> |No| LogReq["Log '[PRIME-FW REQUEST]' and Drop"]
LogReq --> Notify["Notify UI for approval"]
```

**Diagram sources**
- [prime-firewall.nft:86-119](file://firewall/etc/nftables/prime-firewall.nft#L86-L119)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Preview UI Policy Evaluation and Open/Closed Apps Handling
- Mode-based rules:
  - Strict: Always ask the operator.
  - Balanced: Phone always allowed; Messages/Mail allowed when open; open apps allowed; closed apps ask.
  - Audit: Phone allowed and logged; Messages/Mail ask; open apps allowed and logged; closed apps ask.
  - Panic: All DNS and packets blocked.
- Open vs closed apps:
  - The UI determines whether an app is active or in the background.
  - In balanced/audit modes, open apps get auto-allow or allow+log; closed apps trigger operator review.
- Pending requests:
  - Each request includes id, app, host, kind, policy, reason, status, time, and optional meta.
  - The UI renders pending items with Allow/Block buttons and updates state accordingly.

```mermaid
flowchart TD
Entry(["App Request"]) --> ModeCheck{"Mode?"}
ModeCheck --> |Strict| Ask["Ask Operator"]
ModeCheck --> |Balanced| OpenCheck{"App open?"}
OpenCheck --> |Yes| AllowB["Allow"]
OpenCheck --> |No| Ask
ModeCheck --> |Audit| OpenCheck2{"App open?"}
OpenCheck2 --> |Yes| AllowLog["Allow + Log"]
OpenCheck2 --> |No| Ask
ModeCheck --> |Panic| BlockAll["Block All"]
Ask --> Render["Render Pending Request"]
Render --> Decision{"Operator Action"}
Decision --> |Allow| UpdateSet["Update operator_allowed set"]
Decision --> |Block| Drop["Drop & Log"]
```

**Diagram sources**
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)

**Section sources**
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

### Message Passing Between Components
- UI to daemon:
  - The Firewall Panel emits signals for mode changes and request answers.
  - The CLI client sends commands to primed over a UNIX socket and receives JSON responses.
- Daemon operations:
  - primed handles commands like status, sysinfo, events, notify, firewall-mode, reload, net-check, and web fetch.
  - For firewall-mode, primed invokes the firewall tool and persists the new mode in config.
- Network library:
  - prime_http_get parses URLs, checks online status, performs HTTP GETs with timeouts, and uses curl for HTTPS.
  - Offline detection sets a flag for callers to distinguish offline errors from network failures.

```mermaid
sequenceDiagram
participant Panel as "FirewallPanel.qml"
participant Primed as "primed.c"
participant NetLib as "net.c"
participant Curl as "curl (HTTPS)"
Panel->>Primed : Command (e.g., firewall-mode, status)
Primed-->>Panel : JSON reply
Panel->>Primed : Command (web fetch)
Primed->>NetLib : prime_http_get(url, timeout)
alt TLS
NetLib->>Curl : Execute curl with --max-time
Curl-->>NetLib : Body or error
else Plain HTTP
NetLib->>NetLib : Socket connect, send GET, recv
end
NetLib-->>Primed : Body or error with offline flag
Primed-->>Panel : JSON result
```

**Diagram sources**
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [net.c:237-393](file://system/lib/net.c#L237-L393)

**Section sources**
- [primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

### Timeout Handling and Error Recovery
- Network timeouts:
  - prime_http_get accepts a timeout_ms parameter; defaults to 15000 ms when negative.
  - HTTPS uses curl with --max-time derived from timeout_ms.
  - HTTP path uses poll-based waits for connection and data reads.
- Offline detection:
  - Checks default route presence; sets last_offline flag on failure.
  - Callers can use prime_net_last_error_offline to differentiate offline conditions.
- Error paths:
  - Invalid URLs, DNS resolution failures, connection timeouts, and protocol errors return appropriate errno values.
  - primed wraps network errors into JSON replies indicating offline or general failure.

```mermaid
flowchart TD
Start(["HTTP GET"]) --> Parse["Parse URL"]
Parse --> TLS{"TLS?"}
TLS --> |Yes| CurlExec["Execute curl with --max-time"]
TLS --> |No| OnlineCheck{"Online?"}
OnlineCheck --> |No| OfflineErr["Set offline flag & return ENETUNREACH"]
OnlineCheck --> |Yes| Resolve["Resolve host"]
Resolve --> Connect["Connect with timeout"]
Connect --> SendRecv["Send GET & receive with timeout"]
CurlExec --> ReturnBody["Return body or error"]
SendRecv --> ReturnBody
ReturnBody --> End(["Done"])
```

**Diagram sources**
- [net.c:237-393](file://system/lib/net.c#L237-L393)

**Section sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [primed.c:284-351](file://system/daemons/primed.c#L284-L351)

### Debugging Information and Tracking
- Kernel logs:
  - Prefixes: "[PRIME-FW DNS-LEAK]", "[PRIME-FW 3P-DNS]", "[PRIME-FW CORP-BLOCK]", "[PRIME-FW REQUEST]".
  - Rate-limited logging prevents log flooding.
- UI logs:
  - The preview UI maintains a list of firewall requests with id, app, host, kind, policy, status, time, and meta.
  - Events pane records allowed/blocked actions and reasons.
- Daemon events:
  - primed maintains a circular buffer of recent events accessible via the events command.
  - Status and sysinfo commands expose load, uptime, memory, CPU count, and network counters.

**Section sources**
- [prime-firewall.nft:90-119](file://firewall/etc/nftables/prime-firewall.nft#L90-L119)
- [index.html:1827-1978](file://preview/index.html#L1827-L1978)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)
- [primed.c:103-169](file://system/daemons/primed.c#L103-L169)

## Dependency Analysis
- Kernel firewall depends on generated block lists and configuration flags to enforce policies.
- Preview UI depends on mode settings and app state to decide whether to ask the operator.
- primed depends on config files and the firewall tool to change modes and persist settings.
- prime-ctl depends on primed’s UNIX socket protocol for system queries and commands.
- net.c depends on system tools (curl) for HTTPS and on OS interfaces for routing and sockets.

```mermaid
graph LR
Conf["prime-firewall.conf"] --> Nft["prime-firewall.nft"]
Nft --> UI["index.html"]
UI --> Panel["FirewallPanel.qml"]
Panel --> Primed["primed.c"]
CTL["prime-ctl.c"] --> Primed
Primed --> Net["net.c / net.h"]
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [index.html:1835-1978](file://preview/index.html#L1835-L1978)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-ctl.c:1-95](file://system/daemons/prime-ctl.c#L1-L95)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

## Performance Considerations
- Rate-limited logging in nftables reduces overhead during high-volume requests.
- Temporary operator_allowed sets expire after 1 hour, balancing convenience and security.
- Network timeouts prevent long hangs; HTTPS delegates to curl which manages its own timeouts.
- primed writes status files periodically to avoid frequent disk I/O.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Verify firewall mode:
  - Use the CLI to check current mode and update it if necessary.
  - Confirm the daemon responds with correct mode and persists configuration.
- Inspect kernel logs:
  - Look for prefixes indicating DNS leaks, corporate blocks, and operator requests.
  - Ensure rate limits are not masking excessive logging.
- Validate network connectivity:
  - Use the daemon’s net-check command to determine online status.
  - For HTTP fetches, check offline flags and error messages returned by the daemon.
- Review UI events:
  - The preview UI logs allowed/blocked actions with reasons and timestamps.
  - Pending requests should appear in the Firewall Panel; ensure Allow/Block buttons function.

**Section sources**
- [prime-ctl.c:12-44](file://system/daemons/prime-ctl.c#L12-L44)
- [primed.c:195-221](file://system/daemons/primed.c#L195-L221)
- [prime-firewall.nft:90-119](file://firewall/etc/nftables/prime-firewall.nft#L90-L119)
- [index.html:1827-1978](file://preview/index.html#L1827-L1978)

## Conclusion
The request approval workflow combines strict kernel enforcement with flexible, mode-aware UI policies. Operators can approve or deny requests based on app context (open vs closed), with clear logging and timeouts ensuring reliability. The integration between nftables, the preview UI, primed, and the network library provides a robust, auditable system for managing network access securely.

[No sources needed since this section summarizes without analyzing specific files]