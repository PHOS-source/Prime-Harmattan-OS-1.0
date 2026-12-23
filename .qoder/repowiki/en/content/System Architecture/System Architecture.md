# System Architecture

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [prime.conf](file://system/etc/prime/prime.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [primed.c](file://system/daemons/primed.c)
- [net.h](file://system/include/prime/net.h)
- [net.c](file://system/lib/net.c)
- [main.qml](file://ui/qml/main.qml)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [prime-firewall.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service)
- [prime-ui.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [post-build.sh](file://buildroot/board/prime-os/post-build.sh)
- [prime-x86_64.fragment](file://config/kernel/prime-x86_64.fragment)
- [prime-arm64-android.fragment](file://config/kernel/prime-arm64-android.fragment)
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
Prime Harmattan OS is a privacy-first Linux operating system that layers a hardened mainline kernel, a local recursive DNS resolver with DNSSEC, kernel-level packet filtering, and a MeeGo Harmattan 1.2-inspired Qt6/QML user interface. The system enforces zero third-party DNS by routing all name resolution through a local Unbound instance and blocking outbound DNS to external resolvers at the kernel level. A platform daemon exposes state and events over a UNIX socket, while the Prime Shell UI synchronizes firewall policy and operator prompts through IPC.

This document explains the layered architecture from the Linux kernel through system services to the user interface, documents component interactions between primed, libprime-net, Prime Shell, and firewall services, and details data flows for network requests, DNS resolution, UI state synchronization, and event propagation. It also covers the security model, systemd service management, configuration hierarchy, hardware abstraction differences for x86_64 desktop and ARM64 Android targets, and technology stack decisions including Qt6/QML, C libraries, and Buildroot packaging.

## Project Structure
The repository organizes the OS into clear layers:
- Kernel and boot configuration fragments for x86_64 and ARM64 targets
- Buildroot integration for rootfs overlay, systemd units, and post-build steps
- Firewall subsystem with nftables rules, Unbound configuration, and blocklist generation
- System daemons and shared C libraries under system/
- Qt6/QML Prime Shell UI under ui/
- Scripts for building, flashing, and running on desktop or Android devices

```mermaid
graph TB
subgraph "Kernel"
K["Linux Kernel<br/>nftables + Netfilter"]
end
subgraph "System Services"
U["Unbound<br/>Local Recursive DNS"]
F["prime-firewall<br/>nftables Ruleset"]
D["primed<br/>Platform Daemon"]
G["prime-dnsguard<br/>resolv.conf Guard"]
end
subgraph "Libraries"
LNET["libprime-net<br/>HTTP/DNS via curl"]
end
subgraph "UI"
Q["Prime Shell<br/>Qt6/QML"]
end
K --> F
K --> U
D --> LNET
D --> F
G --> D
Q --> D
LNET --> U
F --> K
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)

## Core Components
- primed: Platform daemon exposing JSON commands over a UNIX socket for status, sysinfo, events, firewall mode changes, web fetch, contacts, mail, weather, and voices. It persists /run/prime/status.json and coordinates with prime-firewall and libprime-net.
- libprime-net: Network library providing URL parsing, online detection, HTTP GET (plain sockets), and HTTPS via curl. All requests flow through the local Unbound resolver enforced by nftables.
- Prime Shell UI: Qt6/QML application implementing the Harmattan 3-pane home, status drawer, app launcher, open-app switcher, and firewall panel. It updates firewall mode locally and shows operator prompts and events.
- Prime Firewall: nftables ruleset enforcing zero third-party DNS, company blocklists, STUN/WebRTC probes drop, WireGuard tunnel allow, and operator-approved endpoints. Mode-aware gating controls whether packets are allowed, logged, or blocked.
- Unbound: Local recursive DNS resolver bound to loopback, configured with DNSSEC trust anchors, private-address hardening, and included blocklists.
- prime-dnsguard: Watches /etc/resolv.conf, restores loopback-only resolver if a foreign nameserver appears, and notifies primed to update events.

Key configuration files:
- system/etc/prime/prime.conf: Platform settings such as shell command, power save, internet access, voice runtimes, encryption, firewall prompt behavior, AI models, and runner paths.
- firewall/etc/prime-firewall.conf: Firewall modes (strict, balanced, audit, panic), third-party DNS enforcement, per-company toggles, logging prefixes, and encryption flags.

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)

## Architecture Overview
The OS follows a layered design:
- Kernel layer: Hardened mainline kernel with nftables, netfilter, DRM/KMS, input drivers, storage, and optional Android container support.
- Service layer: systemd-managed services prime-firewall (nftables reload), prime-ui (Prime Shell), primed (platform daemon), and prime-dnsguard (DNS guard).
- Library layer: libprime-* provides config, IPC, sysinfo, apps, fs, tts, and net utilities used by primed and other components.
- UI layer: Prime Shell built with Qt6/QML, presenting the Harmattan experience and integrating firewall controls and event feeds.

```mermaid
graph TB
subgraph "Target Platforms"
X86["x86_64 Desktop"]
ARM["ARM64 Android"]
end
subgraph "Kernel Layer"
KX["x86_64 Kernel Fragment"]
KA["ARM64 Kernel Fragment"]
end
subgraph "Service Layer"
SF["prime-firewall.service"]
SU["prime-ui.service"]
SD["primed.service"]
SG["prime-dnsguard.service"]
end
subgraph "Runtime"
NF["nftables Ruleset"]
UB["Unbound Resolver"]
PD["primed Daemon"]
LN["libprime-net"]
UI["Prime Shell UI"]
end
X86 --> KX
ARM --> KA
KX --> SF
KA --> SF
SF --> NF
SF --> UB
SD --> PD
SG --> PD
SU --> UI
UI --> PD
PD --> LN
LN --> UB
NF --> KX
NF --> KA
```

**Diagram sources**
- [prime-x86_64.fragment:1-153](file://config/kernel/prime-x86_64.fragment#L1-L153)
- [prime-arm64-android.fragment:1-184](file://config/kernel/prime-arm64-android.fragment#L1-L184)
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

## Detailed Component Analysis

### primed Platform Daemon
primed owns the UNIX socket at /run/prime/primed.sock and serves JSON responses for commands like status, sysinfo, events, notify, firewall-mode, reload, net-check, net-get, web history, contacts, messages, mail, weather, and voices. It loads platform and firewall configurations, writes /run/prime/status.json periodically, and can spawn prime-firewall to change modes.

```mermaid
sequenceDiagram
participant Client as "CLI or UI"
participant Primed as "primed Daemon"
participant FW as "prime-firewall CLI"
participant Net as "libprime-net"
participant DNS as "Unbound"
Client->>Primed : "firewall-mode <mode>"
Primed->>FW : "prime-firewall mode <mode>"
FW-->>Primed : "exit status"
Primed->>Primed : "update firewall config"
Primed-->>Client : "{\"ok\" : true,\"mode\" : \"...\"}"
Client->>Primed : "net-get <url>"
Primed->>Net : "prime_http_get(url)"
Net->>DNS : "resolve via 127.0.0.1"
DNS-->>Net : "IP address"
Net-->>Primed : "body + length"
Primed-->>Client : "{\"ok\" : true,\"url\" : \"...\",\"bytes\" : N,...}"
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### libprime-net Network Library
libprime-net parses URLs, checks online status via /proc/net/route, performs non-blocking TCP connects, reads HTTP responses, and delegates HTTPS to curl. Offline detection sets an error flag so callers can distinguish network failures from firewall blocks.

```mermaid
flowchart TD
Start(["prime_http_get Entry"]) --> Parse["Parse URL host/port/path/tls"]
Parse --> TLS{"TLS?"}
TLS --> |Yes| Curl["Spawn curl via pipe"]
TLS --> |No| Online["Check /proc/net/route"]
Online --> HasRoute{"Default route present?"}
HasRoute --> |No| Offline["Set offline flag, return ENETUNREACH"]
HasRoute --> |Yes| Resolve["getaddrinfo(host)"]
Resolve --> Connect["Non-blocking connect + poll"]
Connect --> SendReq["Send HTTP/1.0 GET"]
SendReq --> ReadResp["Read headers + body"]
ReadResp --> Status["Validate HTTP status line"]
Status --> Return(["Return body + length"])
Curl --> Return
Offline --> Return
```

**Diagram sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

**Section sources**
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)

### Prime Shell UI and Firewall Panel
Prime Shell implements the Harmattan 3-pane home, status drawer, app launcher, and open-app switcher. It maintains local properties for firewall mode, blocked counts, and event feed. The FirewallPanel displays pending requests and allows the operator to allow or block them, updating the event feed accordingly.

```mermaid
classDiagram
class MainQML {
+property firewallMode
+property blockedPacketsCount
+property eventFeed
+function addFirewallRequest(app, host, kind)
+function answerFirewallRequest(id, allow)
}
class FirewallPanel {
+property firewallMode
+property requests
+signal modeChangedByUser(mode)
+signal requestAnswered(id, allow)
}
MainQML --> FirewallPanel : "displays and binds"
```

**Diagram sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

### Prime Firewall and Unbound Integration
The nftables ruleset enforces strict output policies: only loopback, established connections, essential bootstrap traffic, unbound-owned DNS, operator-approved endpoints, and WireGuard tunnels are accepted. All other outbound packets are logged and dropped, prompting operator review when enabled. Unbound listens on loopback, uses DNSSEC trust anchors, and includes generated blocklists for third-party DNS and company domains.

```mermaid
flowchart TD
Outbound["Outbound Packet"] --> CheckOwner{"skuid == unbound?"}
CheckOwner --> |Yes| AllowDNS["Allow UDP/TCP :53"]
CheckOwner --> |No| BlockDNS["Drop :53/:853 with rate-limited log"]
Outbound --> ThirdPartyDNS{"Destination in third-party DNS set?"}
ThirdPartyDNS --> |Yes| Drop3P["Drop with log prefix PRIME-FW 3P-DNS"]
ThirdPartyDNS --> |No| CorpBlock{"Destination in corp blockset?"}
CorpBlock --> |Yes| DropCorp["Drop with log prefix PRIME-FW CORP-BLOCK"]
CorpBlock --> |No| OperatorAllowed{"In operator_allowed set or wg0?"}
OperatorAllowed --> |Yes| Accept["Accept"]
OperatorAllowed --> |No| RequestPrompt["Log PRIME-FW REQUEST and Drop"]
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### DNS Guard and resolv.conf Enforcement
prime-dnsguard watches /etc/resolv.conf, detects foreign nameservers, restores the canonical loopback resolver, and notifies primed to update the event feed. This prevents DHCP clients, VPN tools, or apps from bypassing the local Unbound resolver.

```mermaid
sequenceDiagram
participant Sys as "DHCP/VPN/App"
participant Guard as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant Primed as "primed Daemon"
Sys->>FS : "Write nameserver X.X.X.X"
Guard->>FS : "Read resolv.conf"
Guard->>Guard : "Detect foreign nameserver"
Guard->>FS : "Restore canonical 127.0.0.1"
Guard->>Primed : "notify Blocked third-party DNS ..."
Primed-->>Guard : "acknowledge"
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Dependency Analysis
System dependencies and relationships:
- systemd units:
  - prime-firewall.service starts after unbound.service and before network.target; it runs prime-firewall reload and flushes rules on stop.
  - prime-ui.service starts after prime-firewall.service and launches prime-shell with eglfs.
- primed depends on libprime-* for config, IPC, sysinfo, apps, fs, tts, and net. It spawns prime-firewall to apply mode changes and writes status.json.
- libprime-net depends on system curl for HTTPS and resolves hosts via the local Unbound resolver enforced by nftables.
- UI depends on primed for status, sysinfo, events, and firewall mode control.

```mermaid
graph TB
PF["prime-firewall.service"] --> NF["nftables Ruleset"]
PF --> UB["Unbound"]
PU["prime-ui.service"] --> UI["Prime Shell"]
PD["primed.service"] --> LIB["libprime-*"]
PD --> FWCLI["prime-firewall CLI"]
UI --> PD
LIB --> NET["libprime-net"]
NET --> UB
NF --> K["Kernel Netfilter"]
```

**Diagram sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [net.c:1-393](file://system/lib/net.c#L1-L393)

**Section sources**
- [prime-firewall.service:1-22](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-firewall.service#L1-L22)
- [prime-ui.service:1-15](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L15)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [net.c:1-393](file://system/lib/net.c#L1-L393)

## Performance Considerations
- Kernel tuning: Preemptible kernel, zRAM with ZSTD compression, BBR congestion control, and CPU frequency governor tuned for low-latency performance.
- DNS caching: Unbound caches messages and RRsets with configurable TTLs and prefetch enabled to reduce resolver latency.
- Network I/O: libprime-net uses non-blocking sockets and poll-based waits with timeouts to avoid blocking the daemon loop.
- Logging limits: nftables rate-limits logs for DNS leaks, third-party DNS, corporate blocks, and operator requests to prevent log storms.
- UI responsiveness: Qt6/QML animations use easing and reduced motion options; event feed updates are batched and limited in size.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and diagnostics:
- DNS leak prevention: If /etc/resolv.conf is overwritten by DHCP or VPN, prime-dnsguard restores the loopback resolver and notifies primed. Verify the canonical file path and permissions.
- Firewall mode changes: primed validates modes and spawns prime-firewall; check exit status and firewall config persistence. Ensure prime-firewall binary exists in expected paths.
- Network connectivity: libprime-net reports offline errors when no default route exists; verify /proc/net/route and nftables output chain policies.
- UI state sync: Prime Shell updates firewall mode locally; ensure primed is reachable on the UNIX socket and status.json is written.

Operational tips:
- Use `prime-ctl status` and `prime-ctl sysinfo` to inspect daemon state.
- Inspect nftables counters and logs for blocked packets and DNS leaks.
- Confirm systemd unit dependencies and enablement via post-build hooks.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [net.c:1-393](file://system/lib/net.c#L1-L393)
- [post-build.sh:1-92](file://buildroot/board/prime-os/post-build.sh#L1-L92)

## Conclusion
Prime Harmattan OS integrates a hardened kernel, local DNSSEC-enabled resolver, kernel-level packet filtering, and a responsive Harmattan-style UI into a cohesive privacy-focused system. The architecture ensures that all network activity is mediated by primed and libprime-net, enforced by nftables, and resolved exclusively through Unbound. Systemd manages service lifecycle, while Buildroot packages the rootfs and enables critical units. Configuration files centralize policy and runtime parameters, and target-specific kernel fragments tailor hardware support for x86_64 desktop and ARM64 Android deployments.

[No sources needed since this section summarizes without analyzing specific files]