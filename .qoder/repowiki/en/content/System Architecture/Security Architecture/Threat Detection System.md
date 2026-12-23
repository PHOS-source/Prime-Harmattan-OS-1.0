# Threat Detection System

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [prime-dnsguard.c](file://system/daemons/prime-dnsguard.c)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [main.qml](file://ui/qml/main.qml)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
- [security_threats.list](file://firewall/lists/security_threats.list)
- [build-lists.sh](file://firewall/lists/build-lists.sh)
- [prime.conf](file://system/etc/prime/prime.conf)
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [common.h](file://system/include/prime/common.h)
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
This document explains the real-time threat detection and monitoring system in Prime Harmattan OS. It covers:
- Event monitoring for suspicious activities such as unauthorized network access attempts, privilege escalation risks, and filesystem tampering indicators
- Alerting through the Prime Operator interface (UI EventsView)
- Log analysis and event correlation across components
- Threat classification by severity and response requirements
- Integration with the UI’s EventsView component
- Common threat scenarios and recommended responses

The system is built around a platform daemon that centralizes events, a DNS guard that enforces local-only DNS resolution, kernel firewall rules that block leaks and telemetry, and a QML-based operator interface that displays alerts and allows user interaction.

## Project Structure
The threat detection and monitoring system spans several layers:
- System daemons: primed (platform state and event bus), prime-dnsguard (DNS integrity enforcement)
- Firewall layer: nftables rules and Unbound configuration to block third-party DNS and telemetry
- Configuration: platform, permissions, sandbox policies
- User interface: QML shell and EventsView for alert display and operator actions

```mermaid
graph TB
subgraph "System Daemons"
PRIMED["primed<br/>Event bus & status"]
DNSGUARD["prime-dnsguard<br/>resolv.conf monitor"]
end
subgraph "Firewall Layer"
NFTABLES["nftables rules<br/>block DNS leaks & telemetry"]
UNBOUND["Unbound resolver<br/>local recursive"]
BLOCKLISTS["Blocklists<br/>security_threats.list"]
end
subgraph "Configuration"
PLATFORM_CONF["prime.conf"]
PERMISSIONS["permissions.conf"]
SANDBOX["sandbox.conf"]
end
subgraph "User Interface"
MAIN_QML["main.qml<br/>Shell state & event feed"]
EVENTS_VIEW["EventsView.qml<br/>Alert list & swipe-to-dismiss"]
end
DNSGUARD --> PRIMED
NFTABLES --> BLOCKLISTS
NFTABLES --> UNBOUND
PLATFORM_CONF --> PRIMED
PERMISSIONS --> PRIMED
SANDBOX --> PRIMED
PRIMED --> MAIN_QML
MAIN_QML --> EVENTS_VIEW
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

## Core Components
- primed: Central event bus and status service. Accepts IPC requests, maintains an in-memory event ring buffer, exposes status/sysinfo/events endpoints, and can change firewall mode via a child process call.
- prime-dnsguard: Watches /etc/resolv.conf for third-party nameservers; restores loopback-only resolver and notifies primed to surface an alert.
- Firewall layer (nftables + Unbound): Blocks DNS leaks, third-party DNS, DoH/DoQ to known providers, WebRTC/STUN probes, and big-company telemetry CIDRs. Uses blocklists to sinkhole domains and drop packets at the kernel level.
- UI integration: main.qml manages the event feed and firewall request flow; EventsView.qml renders the event list and supports swipe-to-dismiss.

Key responsibilities:
- Event collection and distribution (primed)
- DNS integrity enforcement (prime-dnsguard)
- Network policy enforcement (nftables + Unbound)
- Operator visibility and control (main.qml + EventsView.qml)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

## Architecture Overview
The system uses a layered approach:
- Kernel-level filtering via nftables prevents unauthorized network activity and DNS leaks.
- Unbound provides a local recursive resolver with DNSSEC and QNAME minimization.
- prime-dnsguard ensures resolv.conf remains secure and alerts when it changes.
- primed aggregates events and exposes them to the UI.
- The QML shell and EventsView present alerts and allow operator decisions.

```mermaid
sequenceDiagram
participant App as "App"
participant NF as "nftables"
participant UB as "Unbound"
participant DG as "prime-dnsguard"
participant PD as "primed"
participant UI as "EventsView.qml"
App->>NF : Outbound DNS/TCP/UDP
NF-->>App : Drop if third-party or blocked domain
Note over NF,UB : Local-only DNS enforced
DG->>DG : Poll /etc/resolv.conf
DG->>PD : notify "Blocked third-party DNS X, restored 127.0.0.1"
PD-->>UI : events JSON includes new alert
UI->>UI : Render alert in event feed
```

**Diagram sources**
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [prime-dnsguard.c:86-113](file://system/daemons/prime-dnsguard.c#L86-L113)
- [primed.c:383-390](file://system/daemons/primed.c#L383-L390)
- [EventsView.qml:70-183](file://ui/qml/components/EventsView.qml#L70-L183)

## Detailed Component Analysis

### primed: Platform State Daemon and Event Bus
- Maintains a fixed-size circular buffer of events with timestamps and text.
- Exposes JSON endpoints for status, sysinfo, events, and notifications.
- Supports changing firewall mode by invoking the external firewall tool and persisting the selected mode.
- Provides logging utilities and safe JSON escaping.

```mermaid
classDiagram
class Primed {
+status_json()
+sysinfo_json()
+events_json()
+handle_request(cmd, args)
-push_event(text)
-set_firewall_mode(mode)
-reload_configs()
}
class Config {
+load(path)
+get_def(key, default)
+set(key, value)
+save()
}
class IPC {
+listen(path, perms, backlog)
+accept(fd, timeout)
+recv_line(fd, buf, cap, timeout)
+send_all(fd, line, len)
}
Primed --> Config : "uses"
Primed --> IPC : "uses"
```

**Diagram sources**
- [primed.c:103-187](file://system/daemons/primed.c#L103-L187)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)

### prime-dnsguard: DNS Integrity Monitor
- Scans /etc/resolv.conf for non-loopback nameservers.
- Restores canonical loopback resolver and notifies primed to emit an event.
- Runs on a configurable interval and supports single-run testing.

```mermaid
flowchart TD
Start(["Start"]) --> CheckResolv["Read /etc/resolv.conf"]
CheckResolv --> HasForeign{"Non-loopback nameserver?"}
HasForeign --> |Yes| Restore["Write canonical resolv.conf"]
Restore --> Notify["notify primed 'Blocked third-party DNS ...'"]
HasForeign --> |No| Sleep["Sleep interval"]
Notify --> Sleep
Sleep --> End(["Loop or exit"])
```

**Diagram sources**
- [prime-dnsguard.c:29-84](file://system/daemons/prime-dnsguard.c#L29-L84)
- [prime-dnsguard.c:86-113](file://system/daemons/prime-dnsguard.c#L86-L113)
- [prime-dnsguard.c:139-198](file://system/daemons/prime-dnsguard.c#L139-L198)

**Section sources**
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)

### Firewall Layer: nftables and Blocklists
- Anti-DNS-leak rules block UDP/TCP port 53 and DoT port 853 except for the unbound daemon.
- Known third-party DNS and DoH/DoQ destinations are dropped with rate-limited logging.
- WebRTC/STUN ports and company telemetry CIDR ranges are blocked.
- Blocklists include malware/phishing/ad-fraud domains and analytics trackers.

```mermaid
flowchart TD
Packet["Outbound packet"] --> PortCheck{"Port 53/853?"}
PortCheck --> |Yes| UIDCheck{"UID == unbound?"}
UIDCheck --> |No| LogDrop["Log prefix '[PRIME-FW DNS-LEAK]' and drop"]
UIDCheck --> |Yes| AllowDNS["Allow DNS to local resolver"]
PortCheck --> |No| ThirdParty{"Destination in third-party DNS list?"}
ThirdParty --> |Yes| LogDrop2["Log prefix '[PRIME-FW 3P-DNS]' and drop"]
ThirdParty --> |No| STUNCheck{"Port 3478/5349?"}
STUNCheck --> |Yes| LogDrop3["Log prefix '[PRIME-FW STUN]' and drop"]
STUNCheck --> |No| CorpCheck{"CIDR in blocked company list?"}
CorpCheck --> |Yes| LogDrop4["Log prefix '[PRIME-FW CORP-BLOCK]' and drop"]
CorpCheck --> |No| Pass["Allow"]
```

**Diagram sources**
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)

**Section sources**
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)

### UI Integration: EventsView and Shell State
- main.qml maintains the event feed and firewall request state, updates counts, and handles operator decisions.
- EventsView.qml renders the event list, shows per-event tags, and supports swipe-to-dismiss.
- The shell integrates firewall mode selection and displays pending operator prompts.

```mermaid
sequenceDiagram
participant UI as "main.qml"
participant EV as "EventsView.qml"
participant PD as "primed"
UI->>EV : Bind events array and firewallMode
EV->>UI : eventDismissed(index)
UI->>UI : dismissEvent(index)
UI->>PD : events JSON (poll)
PD-->>UI : {ok : true, events : [...]}
UI->>EV : Update model with new events
```

**Diagram sources**
- [main.qml:114-195](file://ui/qml/main.qml#L114-L195)
- [main.qml:202-207](file://ui/qml/main.qml#L202-L207)
- [EventsView.qml:70-183](file://ui/qml/components/EventsView.qml#L70-L183)
- [primed.c:171-187](file://system/daemons/primed.c#L171-L187)

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

### Threat Classification and Response Requirements
Threats are categorized by their source and impact, with corresponding response modes:
- Unauthorized network access attempts: Detected by nftables rules blocking third-party DNS, DoH/DoQ, and telemetry CIDRs. Response: Immediate block and log; operator review in strict mode.
- Privilege escalation risks: Mitigated by sandbox policies and seccomp defaults; restricted device permissions manifest. Response: Enforce sandbox, deny elevated access, alert via events.
- Filesystem tampering indicators: Monitored via atomic writes and read-only root policies; sandbox private tmp and no-new-privs. Response: Prevent writes outside allowed paths, alert on anomalies.

Severity levels and response mapping:
- Critical: Active DNS leak or telemetry exfiltration → Panic mode blocks all DNS/network; immediate operator intervention.
- High: Suspicious app network request → Strict mode requires operator decision; audit logs retained.
- Medium: Closed app attempting outbound traffic → Audit mode logs and prompts operator; balanced mode auto-allows open apps.
- Low: Routine system events (boot, battery saver) → Logged and displayed without blocking.

**Section sources**
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)

### Common Threat Scenarios and Detection Methods
- Scenario: App attempts direct DNS to 8.8.8.8
  - Detection: nftables anti-DNS-leak rule drops UDP/TCP 53 unless from unbound; logs "[PRIME-FW DNS-LEAK]"
  - Response: Block immediately; restore resolv.conf; alert via primed; operator sees event in EventsView
- Scenario: App tries DoH to third-party provider
  - Detection: nftables drops destination IPs in third-party DNS lists; logs "[PRIME-FW 3P-DNS]"
  - Response: Block and log; Unbound sinkholes known domains; operator notified
- Scenario: WebRTC/STUN probe
  - Detection: nftables blocks UDP 3478/5349; logs "[PRIME-FW STUN]"
  - Response: Block and log; reduces IP leakage risk
- Scenario: Telemetry to big-company CIDR
  - Detection: nftables drops packets to blocked CIDRs; logs "[PRIME-FW CORP-BLOCK]"
  - Response: Block and log; Unbound NXDOMAIN for listed domains

**Section sources**
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)

## Dependency Analysis
Component coupling and cohesion:
- primed depends on config and IPC libraries; it orchestrates firewall mode changes and event distribution.
- prime-dnsguard depends on common helpers and IPC to notify primed.
- Firewall rules depend on blocklists and Unbound configuration.
- UI depends on primed’s events endpoint and maintains local state for operator interactions.

```mermaid
graph TB
PRIMED["primed.c"] --> COMMON["common.h"]
PRIMED --> CONFIG["prime.conf"]
PRIMED --> IPC["IPC helpers"]
DNSGUARD["prime-dnsguard.c"] --> COMMON
DNSGUARD --> PRIMED
FIREWALL["prime-firewall.nft"] --> BLOCKLISTS["security_threats.list"]
FIREWALL --> BUILD["build-lists.sh"]
UI_MAIN["main.qml"] --> EVENTS["EventsView.qml"]
UI_MAIN --> PRIMED
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [prime-dnsguard.c:1-198](file://system/daemons/prime-dnsguard.c#L1-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [security_threats.list:1-20](file://firewall/lists/security_threats.list#L1-L20)
- [build-lists.sh:50-101](file://firewall/lists/build-lists.sh#L50-L101)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

## Performance Considerations
- Event ring buffer size is fixed; ensure EVENT_MAX accommodates peak event rates to avoid overwrites.
- nftables rules use rate limiting for logging to prevent log flooding during high-volume attacks.
- prime-dnsguard polling interval should balance responsiveness with CPU usage; default is conservative.
- UI event feed is bounded; older entries are pruned to maintain responsiveness.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If DNS leaks occur:
  - Verify prime-dnsguard is running and resolv.conf points to 127.0.0.1.
  - Check nftables rules for anti-DNS-leak prefixes and counters.
  - Confirm Unbound is listening locally and blocklists are loaded.
- If events do not appear in UI:
  - Ensure primed is reachable and events endpoint returns data.
  - Confirm EventsView is bound to the event feed and not filtered out.
- If firewall mode changes fail:
  - Validate valid modes and check primed’s set_firewall_mode invocation.
  - Inspect logs for errors when spawning the external firewall tool.

**Section sources**
- [prime-dnsguard.c:139-198](file://system/daemons/prime-dnsguard.c#L139-L198)
- [prime-firewall.nft:90-107](file://firewall/etc/nftables/prime-firewall.nft#L90-L107)
- [primed.c:189-243](file://system/daemons/primed.c#L189-L243)
- [EventsView.qml:70-183](file://ui/qml/components/EventsView.qml#L70-L183)

## Conclusion
Prime Harmattan OS implements a cohesive threat detection and monitoring system combining kernel-level firewall rules, a DNS integrity monitor, a centralized event bus, and an operator-focused UI. The architecture enables rapid detection of unauthorized network access, telemetry leaks, and potential privilege escalation risks, while providing clear alerts and actionable controls for the Prime Operator. Recommended practices include maintaining strict firewall modes, regularly updating blocklists, and reviewing events for emerging patterns.

[No sources needed since this section summarizes without analyzing specific files]