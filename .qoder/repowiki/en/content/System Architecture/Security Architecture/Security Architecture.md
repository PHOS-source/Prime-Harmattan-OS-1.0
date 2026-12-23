# Security Architecture

<cite>
**Referenced Files in This Document**
- [README.md](file://README.md)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [google.list](file://firewall/lists/companies/google.list)
- [99-prime-hardening.conf](file://system/etc/sysctl.d/99-prime-hardening.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [config.h](file://system/include/prime/config.h)
- [config.c](file://system/lib/config.c)
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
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
This document describes the multi-layered security architecture of Prime Harmattan OS. It explains the defense-in-depth strategy that combines kernel hardening, DNS protection through a local recursive resolver, and application sandboxing. The firewall policy engine supports four operational modes (strict, balanced, audit, panic) to control network access decisions and operator prompt behavior. A company telemetry blocking system uses compiled blocklists from major tech companies. Kernel security configurations include sysctl hardening parameters, namespace isolation, and capability restrictions. The sandboxing mechanism provides controlled filesystem and network access for applications. IPC communication is secured with a UNIX socket protocol, privilege escalation is prevented by design, and configuration files are handled securely. A threat detection system monitors suspicious activities and notifies the operator. Finally, the security update mechanism refreshes blocklists and applies security patches.

## Project Structure
The security-relevant components are organized across buildroot overlays, firewall rules, system daemons, and configuration:
- Firewall: nftables ruleset, Unbound configuration, compiled blocklists, and mode configuration.
- System: platform daemon primed, DNS guard service, sysctl hardening, sandbox policy, permissions manifest, and secure config library.
- Build-time list compilation merges allowlist entries, third-party DNS endpoints, security threats, and per-company CIDR/domain lists into runtime artifacts consumed by Unbound and nftables.

```mermaid
graph TB
subgraph "Firewall"
FW_CONF["prime-firewall.conf"]
NFT["prime-firewall.nft"]
UNB["unbound.conf"]
BLD["build-lists.sh"]
COMP["companies/*.list"]
THREATS["security_threats.list"]
ALLOW["allowlist.conf"]
end
subgraph "System"
PRIMED["primed.c"]
DNGUARD["prime-dnsguard.c"]
SYSCTL["99-prime-hardening.conf"]
SANDBOX["sandbox.conf"]
PERMS["permissions.conf"]
CONF_LIB["config.c / config.h"]
IPC_LIB["ipc.c / ipc.h"]
PLATFORM["prime.conf"]
end
FW_CONF --> BLD
ALLOW --> BLD
THREATS --> BLD
COMP --> BLD
BLD --> NFT
BLD --> UNB
NFT --> FW_RULES["Kernel nftables output chain"]
UNB --> RESOLVER["Local Unbound resolver"]
PRIMED --> IPC_LIB
DNGUARD --> IPC_LIB
PRIMED --> CONF_LIB
DNGUARD --> CONF_LIB
SYSCTL --> KERNEL["Hardened kernel parameters"]
SANDBOX --> APPS["App sandboxes"]
PERMS --> APPS
PLATFORM --> PRIMED
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

**Section sources**
- [README.md:1-83](file://README.md#L1-L83)

## Core Components
- Firewall policy engine: Operates in strict, balanced, audit, or panic mode. Controls outbound DNS, DoT, DoH, WebRTC probes, corporate CIDRs, and operator-approved endpoints. Logs dropped packets and request attempts.
- DNS protection: Local Unbound resolver bound to loopback, DNSSEC-enabled, with direct root hints and hardened query settings. Blocks third-party DNS resolvers at both DNS and IP layers.
- Company telemetry blocking: Compiled blocklists per company (Google, Meta, Microsoft, Amazon, Apple, ByteDance), merged with allowlist and security threats into Unbound sinkholes and nftables sets.
- Kernel hardening: Sysctl parameters enable ASLR, restrict ptrace, disable unprivileged BPF, protect filesystem links/fifos/regulars, enforce reverse-path filtering, disable redirects/source routing, and enable SYN cookies.
- Sandboxing: Policy-driven backend selection (auto/landlock/bubblewrap/unshare), read-only root, private tmp, memory/CPU/PID limits, environment stripping, and scoped storage.
- Permissions manifest: Per-app controls for storage access mode and hardware sensors (camera, mic, location).
- IPC and configuration: Secure UNIX socket protocol with line-based JSON requests/responses; key=value config parser preserves comments and order; atomic file writes.
- Platform daemon: primed exposes status, sysinfo, events, firewall mode changes, web fetch, contacts, messages, mail, weather, and voices via IPC; persists status.json and pidfile.
- DNS guard: Watches resolv.conf, restores loopback resolver if third-party nameservers appear, and notifies primed for operator alerts.

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

## Architecture Overview
The security architecture enforces least-privilege networking and data access through layered controls:
- Kernel layer: Hardened sysctls, restrictive default policies, anti-spoofing, SYN flood protection, and capability restrictions.
- Network layer: nftables rules drop unauthorized DNS/DoT/DoH, known third-party DNS IPs, WebRTC probes, and corporate tracking ranges; only loopback and approved endpoints pass.
- DNS layer: Unbound runs locally on loopback with DNSSEC validation and direct root resolution; all non-unbound DNS traffic is blocked.
- Application layer: Sandboxing restricts filesystem and network access; permissions manifest governs sensor and storage privileges.
- Control plane: primed centralizes state and events; prime-dnsguard enforces DNS policy; build-time scripts compile blocklists into runtime artifacts.

```mermaid
graph TB
K["Kernel Hardening<br/>sysctl, namespaces, capabilities"]
N["nftables Rules<br/>DNS leak, 3P-DNS, Corp CIDR, STUN"]
U["Unbound Resolver<br/>loopback, DNSSEC, root hints"]
S["App Sandbox<br/>filesystem/network limits"]
P["Permissions Manifest<br/>storage, camera, mic, location"]
C["Config Library<br/>key=value parser, atomic write"]
I["IPC Library<br/>UNIX socket, line JSON"]
D["primed Daemon<br/>status, events, firewall-mode"]
G["prime-dnsguard<br/>resolv.conf monitor"]
L["Blocklist Builder<br/>merge allow/threats/companies"]
K --> N
N --> U
U --> S
S --> P
C --> D
I --> D
G --> D
L --> N
L --> U
```

**Diagram sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)

## Detailed Component Analysis

### Firewall Policy Engine and Operational Modes
The firewall policy engine defines four modes:
- Strict: Every app packet and third-party DNS request is presented to the Prime Operator for approval; only operator-approved endpoints are allowed.
- Balanced: Open apps can send/receive; closed apps ask the Prime Operator; corporate CIDR drops are disabled while domain sinkholes remain active.
- Audit: Open apps are allowed and logged; closed apps and Messages/Mail ask the Prime Operator.
- Panic: All DNS and network packets are blocked except loopback.

The nftables ruleset enforces zero third-party DNS leaks, blocks known third-party DNS IPs, drops WebRTC/STUN probes, blocks corporate CIDR ranges, accepts operator-approved endpoints, and logs rate-limited requests.

```mermaid
flowchart TD
Start(["Outbound Packet"]) --> CheckLoopback{"Is loopback?"}
CheckLoopback --> |Yes| AllowLo["Accept"]
CheckLoopback --> |No| CheckEstablished{"Established/Related?"}
CheckEstablished --> |Yes| AcceptEst["Accept"]
CheckEstablished --> |No| CheckBootstrap{"DHCP/NTP/WireGuard?"}
CheckBootstrap --> |Yes| AcceptBoot["Accept"]
CheckBootstrap --> |No| CheckUnboundDNS{"Owned by unbound and port 53?"}
CheckUnboundDNS --> |Yes| AcceptUnbound["Accept"]
CheckUnboundDNS --> |No| BlockDNSLeak["Drop + Log DNS-LEAK"]
BlockDNSLeak --> CheckThirdPartyDNS{"IP in third-party DNS set?"}
CheckThirdPartyDNS --> |Yes| Drop3PDNS["Drop + Log 3P-DNS"]
CheckThirdPartyDNS --> |No| CheckSTUN{"Port 3478/5349?"}
CheckSTUN --> |Yes| DropSTUN["Drop + Log STUN"]
CheckSTUN --> |No| CheckCorpCIDR{"IP in corp CIDR set?"}
CheckCorpCIDR --> |Yes| DropCorp["Drop + Log CORP-BLOCK"]
CheckCorpCIDR --> |No| CheckOperatorAllowed{"IP in operator-allowed set?"}
CheckOperatorAllowed --> |Yes| AcceptOp["Accept"]
CheckOperatorAllowed --> |No| ModeCheck{"Mode?"}
ModeCheck --> |Strict/Balanced/Audit| AskOp["Drop + Log REQUEST<br/>Prompt Operator"]
ModeCheck --> |Panic| DropAll["Drop All"]
```

**Diagram sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### DNS Protection and Zero Third-Party DNS
Unbound is configured to listen only on loopback interfaces, accept queries from localhost, refuse remote access, enable DNSSEC, use direct root hints, and minimize responses. The firewall ensures only unbound may send DNS/DoT traffic and blocks known third-party DNS endpoints.

```mermaid
sequenceDiagram
participant App as "Application"
participant NF as "nftables Output Chain"
participant UB as "Unbound (127.0.0.1 : 53)"
participant ROOT as "ICANN Root Servers"
App->>NF : Outbound UDP/TCP : 53/ : 853
NF-->>App : Drop if not owned by unbound
App->>UB : DNS query (only unbound permitted)
UB->>ROOT : Recursive query with DNSSEC
ROOT-->>UB : Signed response
UB-->>App : Validated answer
```

**Diagram sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

### Company Telemetry Blocking System
Compiled blocklists aggregate domains and CIDR ranges for Google, Meta, Microsoft, Amazon, Apple, and ByteDance. The builder script merges allowlist exceptions, third-party DNS endpoints, security threats, and per-company lists into Unbound local-zone sinkholes and nftables sets. In balanced/audit modes, corporate CIDR drops are cleared while domain sinkholes remain.

```mermaid
flowchart TD
A["Allowlist Exceptions"] --> M["Merge & Deduplicate"]
T["Security Threats"] --> M
C["Company Lists<br/>Google/Meta/Microsoft/Amazon/Apple/ByteDance"] --> M
D["Third-Party DNS Endpoints"] --> M
M --> U["Unbound local-zone sinkholes"]
M --> N["nftables CIDR sets"]
```

**Diagram sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [google.list:1-19](file://firewall/lists/companies/google.list#L1-L19)

### Kernel Security Configurations
Sysctl hardening enables:
- Memory and exploit mitigations: ASLR, kptr_restrict, dmesg_restrict, unprivileged_bpf_disabled, yama.ptrace_scope, randomize_va_space.
- Filesystem protections: protected_hardlinks, protected_symlinks, protected_fifos, protected_regular.
- Network hardening: rp_filter, accept_redirects/send_redirects disabled, accept_source_route disabled, tcp_syncookies, tcp_rfc1337, IPv6 equivalents.
- Performance tuning: fq qdisc, TCP BBR congestion control, swappiness/page-cluster/vfs_cache_pressure.

Namespace isolation and capability restrictions are enforced by the sandbox backend selection and systemd service hardening referenced in the project documentation.

**Section sources**
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [README.md:1-83](file://README.md#L1-L83)

### Application Sandboxing Mechanism
Sandbox policy controls:
- Backend selection: auto, landlock, bubblewrap, unshare.
- Read-only root filesystem, private tmp, no new privileges.
- Resource limits: memory high watermark, CPU weight, max PIDs.
- Environment stripping: LD_PRELOAD, LD_LIBRARY_PATH, SSH_AUTH_SOCK.
- Shared directory for cross-app data.

Combined with the permissions manifest, apps receive scoped storage and explicit sensor access (camera, mic, location) based on app identity.

**Section sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### IPC Communication Security Model
The IPC library implements a UNIX socket protocol:
- One request line in, one JSON reply line out per connection.
- Connectors support timeouts, non-blocking connect, and error propagation.
- Send/recv helpers ensure complete writes and line-based reads with size checks.

The platform daemon listens on a restricted socket path, validates commands, updates firewall mode, and persists status. Configuration changes are applied atomically.

```mermaid
classDiagram
class IPC {
+listen(path, mode, backlog) int
+accept(listen_fd, timeout_ms) int
+connect(path, timeout_ms) int
+send_all(fd, data, len) int
+recv_line(fd, buf, cap, timeout_ms) int
+request(path, request, reply, cap, timeout_ms) int
+close(fd) void
}
class Primed {
-platform_cfg
-firewall_cfg
+handle_request(fd, request) void
+set_firewall_mode(mode) int
+reload_configs() void
}
class Config {
+load(path) struct prime_config*
+get(cfg, key) const char*
+get_def(cfg, key, fallback) const char*
+set(cfg, key, value) int
+save(cfg) int
}
Primed --> IPC : "uses"
Primed --> Config : "reads/writes"
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)

### Privilege Escalation Prevention
- No new privileges flag enforced in sandbox policy.
- Restricted ptrace scope and disabled unprivileged BPF reduce debugging and eBPF abuse.
- Atomic config writes prevent partial updates; missing configs yield empty defaults rather than errors.
- DNS guard prevents third-party resolver injection by restoring loopback resolver and notifying primed.

**Section sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

### Secure Configuration File Handling
The config library parses key=value lines, preserves comments and blank lines, supports quoted values, and writes back atomically. primed loads platform and firewall configs, updates keys in memory, and saves changes safely.

**Section sources**
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### Threat Detection and Operator Alerts
- primed maintains a circular event buffer and exposes recent events via IPC.
- prime-dnsguard detects third-party DNS changes, restores loopback resolver, and sends notifications to primed for UI display.
- Firewall logging prefixes categorize DNS leaks, third-party DNS hits, STUN probes, corporate blocks, and operator requests.

```mermaid
sequenceDiagram
participant OS as "OS/DHCP/VPN"
participant DG as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant PD as "primed"
OS->>FS : Write third-party nameserver
DG->>FS : Read nameservers
DG->>DG : Detect foreign nameserver
DG->>FS : Restore loopback resolver
DG->>PD : notify "Blocked third-party DNS X"
PD->>PD : Push event to buffer
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

### Security Update Mechanism
- Blocklists are rebuilt by the builder script, which merges allowlist exceptions, third-party DNS endpoints, security threats, and per-company lists into Unbound and nftables artifacts.
- Mode-aware generation ensures balanced/audit modes clear corporate CIDR sets while retaining domain sinkholes.
- primed reloads platform and firewall configs on SIGHUP and persists mode changes to the firewall configuration file.

**Section sources**
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Dependency Analysis
Key dependencies and relationships:
- primed depends on IPC and config libraries to serve state and persist changes.
- prime-dnsguard depends on IPC to notify primed and on config utilities to restore resolv.conf.
- Firewall rules depend on generated artifacts produced by the builder script.
- Unbound depends on generated local-zone sinkholes and root hints.
- Kernel hardening parameters are applied via sysctl configuration.

```mermaid
graph LR
PRIMED["primed.c"] --> IPC["ipc.c"]
PRIMED --> CFG["config.c"]
DNGUARD["prime-dnsguard.c"] --> IPC
DNGUARD --> CFG
BLD["build-lists.sh"] --> NFT["prime-firewall.nft"]
BLD --> UNB["unbound.conf"]
SYSCTL["99-prime-hardening.conf"] --> KERN["Kernel Parameters"]
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [build-lists.sh:1-145](file://firewall/lists/build-lists.sh#L1-L145)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [99-prime-hardening.conf:1-35](file://system/etc/sysctl.d/99-prime-hardening.conf#L1-L35)

## Performance Considerations
- TCP BBR and fq qdisc improve throughput and latency under congestion.
- Unbound caching and prefetch reduce resolver latency and load.
- Rate-limited logging prevents log flooding while preserving visibility.
- Sandbox resource limits (memory, CPU, PIDs) contain noisy or misbehaving apps.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If DNS fails unexpectedly, verify resolv.conf is restored to loopback and check prime-dnsguard logs for third-party nameserver detections.
- If apps cannot reach the internet, confirm firewall mode and whether operator-approved endpoints exist; review nftables logs for DNS-LEAK, 3P-DNS, STUN, CORP-BLOCK, and REQUEST prefixes.
- If configuration changes do not persist, ensure primed saved the firewall config and that atomic writes succeeded.
- For IPC issues, validate socket path permissions and timeout settings when connecting to primed.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.c:1-337](file://system/lib/config.c#L1-L337)

## Conclusion
Prime Harmattan OS implements a comprehensive defense-in-depth model: hardened kernel parameters, strict DNS enforcement via a local resolver, granular firewall policies with operator prompts, compiled company telemetry blocklists, robust application sandboxing, secure IPC and configuration handling, and proactive threat detection with operator alerts. The modular build-time list compilation and daemon-driven control plane ensure maintainability and adaptability while minimizing the attack surface.

[No sources needed since this section summarizes without analyzing specific files]