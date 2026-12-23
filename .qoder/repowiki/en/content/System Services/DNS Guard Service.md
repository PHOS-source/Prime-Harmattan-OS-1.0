# DNS Guard Service

<cite>
**Referenced Files in This Document**
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [prime-dnsguard.service](file://system/etc/systemd/system/prime-dnsguard.service)
- [resolv.conf.prime](file://system/share/resolv.conf.prime)
- [common.h](file://system/include/prime/common.h)
- [ipc.h](file://system/include/prime/ipc.h)
- [primed.service](file://system/etc/systemd/system/primed.service)
- [unbound.conf](file://firewall/etc/unbound/unbound.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [resolv.conf](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf)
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
The DNS Guard service protects the integrity of /etc/resolv.conf by ensuring that all DNS resolution routes through the local Unbound resolver on 127.0.0.1. It periodically inspects resolv.conf, detects unauthorized third-party nameserver entries introduced by DHCP clients, VPN tools, or applications, and restores a canonical loopback-only configuration. The service integrates with systemd for lifecycle management, communicates with the primed platform daemon via UNIX IPC to surface events, and complements the firewall subsystem that blocks any non-Unbound DNS traffic at the kernel level.

## Project Structure
The DNS Guard is implemented as a small C daemon with supporting libraries and systemd integration:
- Daemon source: system/daemons/prime-dnsguard.c
- Systemd unit: system/etc/systemd/system/prime-dnsguard.service
- Canonical resolv template: system/share/resolv.conf.prime
- Common helpers (logging, atomic file write, read-all, trim): system/include/prime/common.h and system/lib/common.c
- IPC helpers for communicating with primed: system/include/prime/ipc.h
- Platform daemon unit: system/etc/systemd/system/primed.service
- Local Unbound configuration: firewall/etc/unbound/unbound.conf
- Firewall rules enforcing zero DNS leaks: firewall/etc/nftables/prime-firewall.nft
- Initial resolv.conf overlay: buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf

```mermaid
graph TB
A["prime-dnsguard daemon"] --> B["/etc/resolv.conf"]
A --> C["/usr/share/prime/resolv.conf.prime"]
A --> D["UNIX socket /run/prime/primed.sock"]
D --> E["primed platform daemon"]
F["systemd unit prime-dnsguard.service"] --> A
G["Unbound local resolver"] --> H["/etc/unbound/unbound.conf"]
I["nftables firewall"] --> J["Block non-unbound DNS"]
K["Initial resolv.conf"] --> B
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [resolv.conf:1-3](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L3)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [resolv.conf:1-3](file://buildroot/board/prime-os/rootfs-overlay/etc/resolv.conf#L1-L3)

## Core Components
- prime-dnsguard daemon: Polls /etc/resolv.conf, detects foreign nameservers, restores canonical loopback config, logs events, and notifies primed via IPC.
- systemd unit: Starts the daemon after network and primed, enforces security profiles, and restarts automatically.
- Canonical resolv template: Provides the trusted loopback-only configuration used for restoration.
- Common library: Provides logging, atomic file writes, full-file reads, and string trimming utilities.
- IPC layer: Enables one-shot request/response over UNIX sockets to notify primed about blocked DNS changes.
- Unbound local resolver: Listens only on loopback interfaces and performs root-recursive DNSSEC validation without forwarding to external resolvers.
- Firewall subsystem: Blocks outbound DNS unless owned by unbound, preventing DNS leaks even if resolv.conf is tampered with.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The DNS Guard operates as a polling monitor rather than an inotify watcher. Each cycle it opens /etc/resolv.conf, scans lines for nameserver directives, identifies any non-loopback address, and replaces the file with the canonical loopback-only content. After restoration, it sends a notification to primed via a UNIX socket so the UI can display the event. The firewall ensures that even if resolv.conf were changed, no process other than unbound could send DNS queries off-host.

```mermaid
sequenceDiagram
participant SD as "systemd"
participant DG as "prime-dnsguard"
participant FS as "/etc/resolv.conf"
participant CT as "canonical resolv.conf.prime"
participant PD as "primed (IPC)"
participant UB as "Unbound (127.0.0.1 : 53)"
participant FW as "nftables"
SD->>DG : Start service (After=network.target, primed.service)
loop Every N seconds
DG->>FS : Open and read lines
alt Foreign nameserver found
DG->>CT : Load canonical content
DG->>FS : Atomic write (loopback-only)
DG->>PD : Notify "Blocked third-party DNS ... restored 127.0.0.1"
DG-->>SD : Log warning and continue
else All loopback or unreadable
DG-->>SD : Debug log and continue
end
end
Note over FW,UB : Firewall allows only unbound to send DNS; others are dropped
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Detailed Component Analysis

### prime-dnsguard Daemon
The daemon implements a simple polling loop:
- Parses command-line options for interval, watched path, canonical path, IPC socket, and verbose mode.
- Opens syslog-style logging and registers signal handlers for graceful shutdown.
- Scans /etc/resolv.conf line-by-line for nameserver directives, trims whitespace, extracts addresses, and checks whether they are loopback.
- If a non-loopback nameserver is detected, loads the canonical loopback-only configuration and atomically writes it back to /etc/resolv.conf.
- Logs a warning and notifies primed via IPC with a human-readable message identifying the offending address.
- Sleeps for the configured interval and repeats until stopped.

Key behaviors:
- Detection algorithm: Iterates lines, matches nameserver prefix, skips loopback addresses, returns first non-loopback address found.
- Restoration procedure: Reads canonical file; falls back to embedded default if missing; uses atomic write to avoid partial reads.
- Notification: Sends a single-line request to primed’s UNIX socket; failure is logged but does not stop monitoring.
- Graceful exit: SIGTERM/SIGINT set a flag checked during sleep and loop conditions.

```mermaid
flowchart TD
Start(["Start daemon"]) --> Parse["Parse CLI args<br/>interval, paths, socket, verbose"]
Parse --> InitLog["Open logging"]
InitLog --> Loop{"Stop requested?"}
Loop --> |No| ReadResolv["Open /etc/resolv.conf"]
ReadResolv --> ScanLines["Scan lines for 'nameserver'"]
ScanLines --> CheckAddr{"Address loopback?"}
CheckAddr --> |Yes| NextLine["Next line"]
NextLine --> ScanLines
CheckAddr --> |No| FoundForeign["Found foreign nameserver"]
FoundForeign --> LoadCanonical["Load canonical resolv.conf.prime"]
LoadCanonical --> WriteAtomic["Atomic write to /etc/resolv.conf"]
WriteAtomic --> Notify["Notify primed via IPC"]
Notify --> Sleep["Sleep interval"]
Sleep --> Loop
CheckAddr --> |All loopback| Sleep
ReadResolv --> |Error| DebugLog["Debug log error"]
DebugLog --> Sleep
Loop --> |Yes| End(["Exit"])
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

### Systemd Service Configuration
The systemd unit defines:
- Startup dependencies: After network.target and primed.service; Wants primed.service.
- Execution: ExecStart runs the daemon with a 5-second check interval.
- Resilience: Restart=always with RestartSec=5.
- Security hardening: NoNewPrivileges, ProtectSystem=full, PrivateTmp, RestrictAddressFamilies=AF_UNIX, SystemCallFilter=@system-service, MemoryDenyWriteExecute, LockPersonality.
- Filesystem access: ReadWritePaths=/etc to allow writing /etc/resolv.conf.

This configuration ensures the DNS guard starts after networking and the platform daemon, restricts its capabilities, and provides robust restart behavior.

**Section sources**
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

### Canonical resolv Template
The canonical template contains:
- A comment indicating Prime OS keeps DNS on the local Unbound root resolver.
- nameserver 127.0.0.1
- options edns0 trust-ad

This file is loaded during restoration to ensure all DNS goes through the local resolver with EDNS and trust-ad enabled.

**Section sources**
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)

### Common Library Helpers
- Logging macros and levels: debug, info, warn, error.
- Atomic file write: Creates a temp file, writes data, fsyncs, then renames to target path to prevent readers from seeing partial content.
- Full-file read: Allocates a buffer, reads in chunks, resizes as needed, and returns a NUL-terminated string.
- String trimming: Removes leading/trailing whitespace in place.

These utilities underpin safe file operations and consistent logging across daemons.

**Section sources**
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

### IPC Integration with primed
The daemon uses a one-shot request helper to connect to primed’s UNIX socket and send a notification line. If primed is unreachable, the daemon logs a debug message and continues monitoring. This decouples event reporting from core protection logic.

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [prime-dnsguard.c:86-94](file://system/daemons/prime-dnsguard.c#L86-L94)

### Unbound Local Resolver
Unbound listens only on loopback interfaces (127.0.0.1 and ::1), denies access from all other sources, and performs direct root-recursive queries with DNSSEC validation. It includes compiled blocklists and privacy hardening options. This ensures that even if resolv.conf is compromised, DNS queries cannot leak to third parties because only unbound is allowed to send DNS packets.

**Section sources**
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)

### Firewall Subsystem Integration
The nftables ruleset:
- Allows only the unbound user to send DNS (UDP/TCP :53 and DoT :853).
- Drops all other outbound DNS with rate-limited logging.
- Blocks known third-party DNS provider addresses and corporate tracking CIDRs.
- Requires operator-approved endpoints for other outbound traffic.

This provides a second layer of defense: even if resolv.conf is modified, non-unbound processes cannot reach external DNS servers.

**Section sources**
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Dependency Analysis
The DNS Guard depends on:
- Network stack and resolv.conf filesystem path.
- primed UNIX socket for event notifications.
- Canonical resolv template for restoration.
- Systemd for lifecycle and security confinement.
- Unbound for local DNS resolution.
- nftables for enforcing zero-DNS-leak policy.

```mermaid
graph LR
DG["prime-dnsguard"] --> RESOLV["/etc/resolv.conf"]
DG --> CANON["resolv.conf.prime"]
DG --> IPC["primed UNIX socket"]
DG --> SYS["systemd unit"]
UNB["Unbound"] --> NET["Loopback DNS :53/:853"]
FW["nftables"] --> NET
RESOLV --> NET
```

**Diagram sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Performance Considerations
- Polling interval: Default 5 seconds; can be tuned via -i. Shorter intervals increase CPU usage but reduce detection latency.
- File I/O: Each cycle opens and reads resolv.conf; use minimal intervals only when necessary.
- Atomic writes: Avoid partial file visibility; slight overhead but ensures consistency.
- IPC call: One-shot request per detection; timeout prevents blocking the loop.
- Firewall logging: Rate-limited to avoid log storms; consider adjusting rates if needed.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Permission problems:
  - Symptom: Cannot restore /etc/resolv.conf.
  - Cause: Insufficient privileges or restrictive SELinux/AppArmor policies.
  - Resolution: Ensure the service has ReadWritePaths=/etc and runs with appropriate privileges. Verify file modes and ownership.

- File lock conflicts:
  - Symptom: Frequent failures to write resolv.conf.
  - Cause: Another process holds a lock or is actively updating the file.
  - Resolution: Identify conflicting processes (DHCP client, VPN tool), adjust their update behavior, or increase the polling interval to reduce contention.

- Monitoring failures:
  - Symptom: No events logged; DNS still leaking.
  - Cause: primed unreachable, IPC socket missing, or daemon not running.
  - Resolution: Check primed.service status, verify /run/prime/primed.sock exists, review daemon logs for “primed not reachable”.

- Unauthorized modifications:
  - Symptom: Third-party nameserver appears repeatedly.
  - Cause: External program rewrites resolv.conf.
  - Resolution: Detect offender address in logs, identify the program, and either configure it to use the local resolver or block it via firewall/operator approval.

- Manual intervention when automatic restoration fails:
  - Steps:
    - Stop conflicting services temporarily.
    - Restore manually using the canonical template content.
    - Set correct permissions (read-only for most users).
    - Restart prime-dnsguard and primed.
    - Monitor logs for successful restoration and IPC notifications.

- Verifying DNS routing:
  - Confirm resolv.conf contains nameserver 127.0.0.1.
  - Ensure Unbound is listening on loopback and DNSSEC validation is active.
  - Check nftables rules allow only unbound to send DNS.

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-dnsguard.service:1-26](file://system/etc/systemd/system/prime-dnsguard.service#L1-L26)
- [resolv.conf.prime:1-4](file://system/share/resolv.conf.prime#L1-L4)
- [unbound.conf:1-62](file://firewall/etc/unbound/unbound.conf#L1-L62)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Conclusion
The DNS Guard service provides robust protection for resolv.conf integrity by continuously monitoring for unauthorized changes and restoring a trusted loopback-only configuration. Combined with Unbound’s local root-recursive resolver and the firewall’s strict DNS egress policy, it ensures DNS resolution remains private and secure. The systemd unit enforces startup dependencies and security confinement, while IPC integration surfaces events to the platform UI. Operators should tune intervals, monitor logs, and address permission or lock conflicts to maintain reliable operation.

[No sources needed since this section summarizes without analyzing specific files]