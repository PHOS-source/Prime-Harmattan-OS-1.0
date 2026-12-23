# DNS Guard Service

<cite>
**Referenced Files in This Document**
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [resolv.conf](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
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
The DNS Guard service protects DNS resolution by ensuring that the system resolver configuration always points to the local, hardened Unbound resolver at 127.0.0.1. It continuously monitors /etc/resolv.conf and automatically restores a secure baseline when any third-party nameserver is detected. Combined with nftables rules and Unbound’s root-hints configuration, it prevents DNS leaks and enforces privacy-preserving resolution through a zero-trust, loopback-only design.

## Project Structure
The DNS Guard implementation spans a small daemon, its systemd unit, canonical configuration files, and related firewall and resolver components:

- Daemon: prime-dnsguard.c implements polling, detection, restoration, and event notification.
- Systemd unit: prime-dnsguard.service starts the daemon with strict sandboxing and restart policies.
- Canonical resolver file: resolv.conf.prime defines the secure baseline.
- Active resolver file: resolv.conf is the monitored target.
- Local resolver: unbound.conf configures Unbound to listen only on loopback and query ICANN roots directly.
- Firewall: prime-firewall.nft blocks all non-Unbound DNS traffic and known third-party providers.
- Tests: test-system.sh validates detection and restoration behavior.

```mermaid
graph TB
A["prime-dnsguard.c<br/>Polls /etc/resolv.conf"] --> B["resolv.conf<br/>Monitored file"]
A --> C["resolv.conf.prime<br/>Canonical baseline"]
A --> D["primed IPC socket<br/>Event notification"]
E["prime-dnsguard.service<br/>Systemd unit"] --> A
F["unbound.conf<br/>Local resolver 127.0.0.1"] --> G["Applications"]
H["prime-firewall.nft<br/>Block non-Unbound DNS"] --> G
B --> F
A --> B
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

## Core Components
- prime-dnsguard daemon: Polls /etc/resolv.conf for foreign nameservers, restores the canonical loopback-only configuration, and notifies primed via IPC.
- prime-dnsguard systemd unit: Starts the daemon with minimal privileges, restricts address families to AF_UNIX, and ensures restart behavior.
- Canonical baseline: resolv.conf.prime contains the secure default pointing to 127.0.0.1 with EDNS and trust-ad options.
- Unbound resolver: Listens on loopback interfaces, queries ICANN root servers directly, and applies hardening and caching settings.
- nftables firewall: Blocks all outbound DNS unless owned by the unbound user, drops known third-party DNS addresses, and rate-limits logs.

Key responsibilities:
- Detection: Parse nameserver lines and identify any non-loopback address.
- Restoration: Atomically write the canonical baseline to /etc/resolv.conf.
- Notification: Send an event message to primed for UI visibility.
- Hardening: Enforce loopback-only resolver and block external DNS at the network layer.

**Section sources**
- [prime-dnsguard.c:29-113](file://system/daemons/prime-dnsguard.c#L29-L113)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

## Architecture Overview
DNS Guard integrates into the privacy stack as follows:
- Applications resolve names through /etc/resolv.conf, which must point to 127.0.0.1.
- Unbound runs locally on loopback and performs direct root-hints resolution with DNSSEC.
- nftables enforces that only the unbound process can send DNS packets; all other processes are blocked from port 53 and DoT 853.
- prime-dnsguard watches /etc/resolv.conf and restores the secure baseline if tampered.

```mermaid
sequenceDiagram
participant App as "Application"
participant Resolv as "/etc/resolv.conf"
participant Guard as "prime-dnsguard"
participant Base as "resolv.conf.prime"
participant Primed as "primed (IPC)"
participant Unbound as "Unbound (127.0.0.1 : 53)"
participant FW as "nftables"
App->>Resolv : Read nameserver
Resolv-->>App : 127.0.0.1
App->>FW : DNS packet (port 53/853)
FW-->>App : Drop unless skuid=unbound
Note over FW,App : Only unbound may send DNS
Guard->>Resolv : Poll every N seconds
alt Foreign nameserver found
Guard->>Base : Load canonical baseline
Guard->>Resolv : Atomic restore (127.0.0.1)
Guard->>Primed : notify "Blocked third-party DNS X, restored 127.0.0.1"
else All loopback or unreadable
Guard->>Guard : Continue polling
end
App->>Unbound : Resolve via 127.0.0.1
Unbound->>Unbound : Root hints + DNSSEC
Unbound-->>App : Secure response
```

**Diagram sources**
- [prime-dnsguard.c:37-113](file://system/daemons/prime-dnsguard.c#L37-L113)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:86-117](file://firewall/etc/nftables/prime-firewall.nft#L86-L117)

## Detailed Component Analysis

### prime-dnsguard Daemon
The daemon implements a simple polling loop that:
- Parses nameserver entries in /etc/resolv.conf.
- Detects any non-loopback address (not starting with 127. or not ::1).
- Restores the canonical baseline atomically.
- Logs a warning and notifies primed via IPC.

```mermaid
flowchart TD
Start(["Start prime-dnsguard"]) --> Init["Open log, register signals"]
Init --> Loop{"Poll interval"}
Loop --> Read["Read /etc/resolv.conf"]
Read --> Parse["Parse nameserver lines"]
Parse --> Check{"Any non-loopback?"}
Check --> |Yes| Restore["Load canonical baseline<br/>Write atomic /etc/resolv.conf"]
Restore --> Notify["Notify primed via IPC"]
Notify --> Sleep["Sleep interval"]
Check --> |No| Sleep
Sleep --> Loop
Loop --> |Stop signal| End(["Exit"])
```

**Diagram sources**
- [prime-dnsguard.c:21-27](file://system/daemons/prime-dnsguard.c#L21-L27)
- [prime-dnsguard.c:37-113](file://system/daemons/prime-dnsguard.c#L37-L113)
- [prime-dnsguard.c:115-125](file://system/daemons/prime-dnsguard.c#L115-L125)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

Key behaviors:
- Change detection algorithm: Scans each line for nameserver directives, trims whitespace, extracts the address token, and checks whether it is loopback. If any address is non-loopback, the first such address is recorded as the offender.
- Restoration procedure: Loads the canonical baseline text and writes it atomically to /etc/resolv.conf with read-only permissions.
- Event notification: Sends a structured message to primed so the Events pane shows the block action.

Security considerations:
- Uses atomic writes to avoid partial configurations.
- Restricts logging to debug level when requested.
- Integrates with systemd sandboxing to limit privileges and syscalls.

Operational notes:
- Default check interval is 5 seconds.
- Supports -1 mode for single-check testing.
- Accepts custom paths for resolv.conf, canonical file, and IPC socket.

**Section sources**
- [prime-dnsguard.c:29-113](file://system/daemons/prime-dnsguard.c#L29-L113)
- [prime-dnsguard.c:127-137](file://system/daemons/prime-dnsguard.c#L127-L137)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

### prime-dnsguard Systemd Unit
The unit ensures:
- The service starts after networking and primed.
- The daemon runs with restricted privileges and minimal capabilities.
- Restart policy guarantees resilience.
- Filesystem access is limited to /etc for writing resolv.conf.

Hardening features:
- NoNewPrivileges, ProtectSystem=full, ProtectHome=yes, PrivateTmp=yes.
- RestrictAddressFamilies=AF_UNIX limits IPC to Unix sockets.
- SystemCallFilter=@system-service with EPERM error handling.
- MemoryDenyWriteExecute=yes and LockPersonality=yes reduce exploit surface.

Startup sequence dependencies:
- After=network.target primed.service
- Wants=primed.service
- WantedBy=multi-user.target

Restart behavior:
- Restart=always with RestartSec=5 ensures quick recovery.

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)

### Canonical Resolver Baseline
The canonical file defines the secure default:
- nameserver 127.0.0.1
- options edns0 trust-ad

This baseline is used by the daemon to restore /etc/resolv.conf whenever a foreign nameserver is detected.

**Section sources**
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

### Active Resolver Configuration
The active /etc/resolv.conf is locked to the Prime Firewall local root-recursive Unbound resolver:
- nameserver 127.0.0.1
- options edns0 trust-ad

This ensures applications use the local resolver exclusively.

**Section sources**
- [resolv.conf:1-4](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L4)

### Unbound Local Resolver
Unbound is configured to:
- Listen only on loopback interfaces (127.0.0.1 and ::1).
- Allow access from loopback networks and refuse all others.
- Enable both UDP and TCP on port 53.
- Use root hints and auto-trust anchors for DNSSEC validation.
- Apply hardening options (hide identity/version, qname minimization, aggressive NSEC).
- Include compiled blocklists for tracking domains and third-party sinkholes.

This complements DNS Guard by providing a secure, local resolution path that cannot be bypassed by applications due to firewall enforcement.

**Section sources**
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)

### nftables Firewall Rules
The firewall enforces:
- Only the unbound user may send DNS packets (UDP/TCP port 53 and DoT 853).
- Known third-party DNS provider addresses are blocked.
- WebRTC/STUN probes and big-company tracking CIDRs are dropped.
- Operator-approved endpoints and WireGuard tunnel interface are allowed.
- All other outbound traffic asks the Prime Operator (rate-limited logging).

These rules ensure that even if /etc/resolv.conf were compromised, no application could leak DNS to third parties.

**Section sources**
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

### Testing and Validation
Tests verify:
- When a third-party nameserver is present, prime-dnsguard restores the loopback resolver.
- The third-party entry is removed from the monitored file.
- primed receives the block event containing the offending IP.
- Clean loopback-only files are left untouched.

These tests confirm correct detection, restoration, and event reporting behavior.

**Section sources**
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

## Dependency Analysis
The DNS Guard service depends on:
- Network stack readiness (After=network.target).
- primed IPC availability (Wants=primed.service).
- Canonical baseline file (/usr/share/prime/resolv.conf.prime).
- Write access to /etc for restoring resolv.conf.
- nftables and Unbound for enforcing and completing the privacy stack.

```mermaid
graph LR
Service["prime-dnsguard.service"] --> Daemon["prime-dnsguard daemon"]
Daemon --> Resolv["/etc/resolv.conf"]
Daemon --> Base["resolv.conf.prime"]
Daemon --> Primed["primed IPC"]
Resolv --> Unbound["Unbound (127.0.0.1)"]
Unbound --> FW["nftables"]
FW --> Apps["Applications"]
```

**Diagram sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-63](file://firewall/etc/unbound/unbound.conf#L1-L63)
- [prime-firewall.nft:74-117](file://firewall/etc/nftables/prime-firewall.nft#L74-L117)

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)

## Performance Considerations
- Polling interval: Default 5 seconds balances responsiveness and CPU usage. Lower intervals increase detection speed but raise overhead.
- File I/O: Reading resolv.conf per cycle is lightweight; atomic writes occur only on detection.
- Logging: Debug-level logging should be enabled only during troubleshooting to avoid excessive output.
- IPC: Notifications to primed are short messages and occur only on events.
- Firewall: Rate-limited logging prevents log flooding while still capturing anomalies.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and steps:
- DNS resolution failures:
  - Verify /etc/resolv.conf contains nameserver 127.0.0.1.
  - Confirm Unbound is running and listening on loopback.
  - Check nftables rules allow unbound user DNS traffic.
- Unexpected restoration:
  - Inspect logs for “Blocked third-party DNS” messages.
  - Identify which process modified /etc/resolv.conf (DHCP client, VPN tool, app).
  - Validate canonical baseline file exists and is readable.
- primed not reachable:
  - Ensure primed.service started before prime-dnsguard.
  - Confirm IPC socket path matches PRIME_SOCK_PATH.
- Test behavior:
  - Run prime-dnsguard in single-check mode against a temporary resolv.conf to validate detection and restoration.
  - Confirm events appear in primed’s event list.

Operational tips:
- Adjust check interval with -i if needed for specific environments.
- Use -v to enable debug logging temporarily.
- Use -1 for one-shot testing without continuous polling.

**Section sources**
- [prime-dnsguard.c:86-113](file://system/daemons/prime-dnsguard.c#L86-L113)
- [prime-dnsguard.c:127-137](file://system/daemons/prime-dnsguard.c#L127-L137)
- [prime-dnsguard.c:139-197](file://system/daemons/prime-dnsguard.c#L139-L197)
- [test-system.sh:94-108](file://tests/test-system.sh#L94-L108)

## Conclusion
The DNS Guard service is a critical component of Prime OS’s privacy architecture. By continuously monitoring /etc/resolv.conf and enforcing a loopback-only resolver, it prevents DNS exfiltration and mitigates attacks that attempt to redirect resolution to third-party servers. Combined with Unbound’s root-hints configuration and nftables’ strict DNS gating, it ensures that all DNS queries remain local, authenticated via DNSSEC, and free from external interference. The systemd integration provides resilient operation with strong sandboxing, while IPC notifications keep operators informed of security events.

[No sources needed since this section summarizes without analyzing specific files]