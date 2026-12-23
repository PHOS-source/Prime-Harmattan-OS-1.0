# Permission Management

<cite>
**Referenced Files in This Document**
- [permissions.conf](file://system/etc/prime/permissions.conf)
- [prime.conf](file://system/etc/prime/prime.conf)
- [sandbox.conf](file://system/etc/prime/sandbox.conf)
- [config.c](file://system/lib/config.c)
- [config.h](file://system/include/prime/config.h)
- [primed.c](file://system/daemons/primed.c)
- [net.c](file://system/lib/net.c)
- [net.h](file://system/include/prime/net.h)
- [apps.c](file://system/lib/apps.c)
- [apps.h](file://system/include/prime/apps.h)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [prime-firewall.nft](file://firewall/etc/nftables/prime-firewall.nft)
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
This document explains the permission management system that controls app network access and device capabilities on Prime Harmattan OS. It covers:
- The permissions.conf file format and how it defines per-app storage, camera, microphone, and location policies.
- How sandboxing and firewall modes complement permissions to enforce network access rules.
- The relationship between operator approvals and persistent permissions, including persistence across updates and reinstallation.
- Guidance for bulk operations, auditing, and troubleshooting.
- The security model behind permission storage and access controls.

## Project Structure
The permission system spans configuration files, a platform daemon, a general config library, networking helpers, and the firewall layer:
- Device and app capability policy is declared in permissions.conf.
- Platform configuration points to the permissions file and other security components.
- The primed daemon loads and serves runtime state and can update firewall mode settings persistently.
- A generic key-value config loader supports reading and writing configuration files while preserving comments and order.
- Network helpers provide HTTP/HTTPS access checks and online detection used by higher layers.
- The firewall enforces DNS and packet-level policies with nftables sets and operator-approved allowlists.

```mermaid
graph TB
subgraph "Configuration"
PCONF["permissions.conf"]
CONF["prime.conf"]
SCONF["sandbox.conf"]
end
subgraph "Runtime"
PRIMED["primed (daemon)"]
CFG["config.c / config.h"]
NET["net.c / net.h"]
end
subgraph "Firewall"
FWCONF["prime-firewall.conf"]
NFT["prime-firewall.nft"]
end
CONF --> PRIMED
PCONF --> PRIMED
SCONF --> PRIMED
PRIMED --> CFG
PRIMED --> NET
PRIMED --> FWCONF
FWCONF --> NFT
```

**Diagram sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Core Components
- permissions.conf: Declares per-app device and hardware permissions such as storage access level, camera, microphone, and location behavior.
- prime.conf: Points to the permissions manifest and enables firewall prompts and blocking behaviors.
- sandbox.conf: Controls sandbox backend, memory limits, environment stripping, and whether Android/APK apps require an active sandbox.
- primed: Loads platform and firewall configs, exposes status, and persists firewall mode changes.
- config.c/config.h: Generic key=value parser and writer that preserves comments and line order; used to read/write configuration files safely.
- net.c/net.h: Provides URL parsing, online detection, and HTTP/HTTPS fetching used by services that need internet access.
- apps.c/apps.h: Stores app data (contacts, messages, mail, web history) under a dedicated root directory, enabling offline-first operation.
- Firewall: Enforces DNS and packet policies via nftables, with operator-approved allowlists and company/third-party DNS blocks.

Key responsibilities:
- Define and store app-level permissions (permissions.conf).
- Apply sandbox constraints (sandbox.conf).
- Enforce network policies at the kernel level (nftables) and user-space decisions (prime-firewall.conf).
- Persist configuration changes atomically and preserve formatting.

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [net.h:1-27](file://system/include/prime/net.h#L1-L27)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)

## Architecture Overview
The permission system combines declarative app policies, sandboxing, and a strict firewall:
- App policies are defined in permissions.conf and referenced by the platform configuration.
- The primed daemon loads these configurations and exposes runtime state.
- The firewall uses nftables to block unauthorized DNS and packets, allowing only approved endpoints or operator-decided traffic based on mode.
- Network utilities ensure requests go through the local Unbound resolver and respect online/offline states.

```mermaid
sequenceDiagram
participant App as "App Process"
participant Net as "libprime-net"
participant FW as "Prime Firewall (nftables)"
participant Primed as "primed"
participant Cfg as "config.c"
App->>Net : "HTTP(S) request"
Net->>FW : "DNS resolution via Unbound"
FW-->>Net : "Allow/Deny based on mode and allowlist"
Net-->>App : "Response or error"
Primed->>Cfg : "Load/Save platform and firewall config"
Primed-->>Primed : "Persist PRIME_FW_MODE if changed"
```

**Diagram sources**
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [prime-firewall.nft:74-119](file://firewall/etc/nftables/prime-firewall.nft#L74-L119)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [config.c:279-317](file://system/lib/config.c#L279-L317)

## Detailed Component Analysis

### Permissions Manifest (permissions.conf)
- Purpose: Declare per-app device and hardware permissions.
- Format: Each entry begins with APP followed by an identifier and key=value pairs for storage, camera, mic, and location.
- Storage values: rw, ro, scoped, none.
- Camera/mic values: allow, deny, ask.
- Location values: ask, allow, deny.
- Examples include gallery, music, camera, browser, installer, recorder, scanner, prime-assistant, vault, sysmon, and waydroid-apk.

```mermaid
flowchart TD
Start(["Parse permissions.conf"]) --> ReadLine["Read line"]
ReadLine --> IsComment{"Is comment or blank?"}
IsComment --> |Yes| Skip["Skip line"]
IsComment --> |No| ParseAPP["Parse 'APP <id>' and key=value pairs"]
ParseAPP --> ValidateKeys{"Valid keys?"}
ValidateKeys --> |No| Error["Reject line"]
ValidateKeys --> |Yes| Store["Store per-app policy"]
Store --> Next["Next line"]
Skip --> Next
Next --> End(["Done"])
```

**Diagram sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Platform Configuration and Persistence (prime.conf, primed, config.c)
- prime.conf references the permissions manifest path and enables firewall prompts and blocking behaviors.
- primed loads both platform and firewall configurations at startup and on reload.
- primed can change firewall mode and persist the new mode back to the firewall configuration using the config library.
- config.c provides robust key=value parsing and atomic save, preserving comments and line order.

```mermaid
classDiagram
class Config {
+load(path)
+get(key)
+set(key, value)
+save()
}
class Primed {
+reload_configs()
+set_firewall_mode(mode)
+status_json()
}
class PlatformConf {
+PRIME_PERMISSIONS_CONF
+PRIME_FIREWALL_PROMPT
+PRIME_FIREWALL_BLOCK_APP_PACKETS
}
Primed --> Config : "uses"
Primed --> PlatformConf : "reads"
```

**Diagram sources**
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [config.c:126-337](file://system/lib/config.c#L126-L337)

**Section sources**
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [config.c:126-337](file://system/lib/config.c#L126-L337)

### Sandbox Policy (sandbox.conf)
- Controls sandbox backend selection, memory limits, CPU weight, PID limits, and environment stripping.
- Requires Play Store and Android APKs to run only when sandbox is enabled.
- Enables private temporary directories and restricts new privileges.

```mermaid
flowchart TD
SStart(["Sandbox Enabled?"]) --> Backend["Select backend (auto | landlock | bubblewrap | unshare)"]
Backend --> Limits["Apply memory/CPU/PID limits"]
Limits --> Env["Strip dangerous env vars"]
Env --> Run["Launch app in sandbox"]
```

**Diagram sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

**Section sources**
- [sandbox.conf:1-14](file://system/etc/prime/sandbox.conf#L1-L14)

### Network Access and Operator Approvals (prime-firewall.conf, prime-firewall.nft, net.c)
- prime-firewall.conf defines modes (strict, balanced, audit, panic), third-party DNS blocking, and operator approval requirements.
- prime-firewall.nft implements zero third-party DNS leaks, company tracking CIDR drops, and operator-approved endpoint allowlists with timeouts.
- net.c provides HTTP/HTTPS fetching and online detection used by services that need internet access.

```mermaid
sequenceDiagram
participant App as "App"
participant Net as "libprime-net"
participant Unbound as "Local Unbound"
participant NF as "nftables"
participant Op as "Operator UI"
App->>Net : "Request URL"
Net->>Unbound : "Resolve host"
Unbound->>NF : "DNS query"
NF-->>Unbound : "Allow only internal DNS"
NF-->>Net : "Block third-party DNS"
Net-->>App : "Error or proceed"
NF-->>Op : "Log request for approval"
Op-->>NF : "Approve endpoint (temporary allowlist)"
```

**Diagram sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:39-52](file://firewall/etc/nftables/prime-firewall.nft#L39-L52)
- [prime-firewall.nft:86-119](file://firewall/etc/nftables/prime-firewall.nft#L86-L119)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

**Section sources**
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [net.c:237-392](file://system/lib/net.c#L237-L392)

### App Data Storage (apps.c, apps.h)
- Apps store data under a dedicated root directory using simple text formats for contacts, messages, mail, and web history.
- Functions handle adding/removing records, counting entries, and exporting JSON views.
- Offline-first design ensures functionality without network access.

```mermaid
flowchart TD
AStart(["App Data Operation"]) --> Choose["Choose feature (contacts/messages/mail/web)"]
Choose --> C1["Contacts: add/remove/count/json"]
Choose --> C2["Messages: send/threads/read/json"]
Choose --> C3["Mail: send/mark/json/unread"]
Choose --> C4["Web: history add/json"]
C1 --> Save["Append/rewrite TSV under apps root"]
C2 --> Save
C3 --> Save
C4 --> Save
Save --> AEnd(["Done"])
```

**Diagram sources**
- [apps.c:144-354](file://system/lib/apps.c#L144-L354)
- [apps.c:371-515](file://system/lib/apps.c#L371-L515)
- [apps.c:538-733](file://system/lib/apps.c#L538-L733)
- [apps.c:788-800](file://system/lib/apps.c#L788-L800)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)

**Section sources**
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)

## Dependency Analysis
- primed depends on config.c to load and save platform and firewall configurations.
- primed invokes set_firewall_mode which writes PRIME_FW_MODE back to the firewall configuration file.
- net.c provides HTTP/HTTPS utilities used by services that require internet access.
- The firewall relies on nftables sets for third-party DNS blocks, company tracking blocks, and operator-approved allowlists.

```mermaid
graph LR
PRIMED["primed.c"] --> CFG["config.c"]
PRIMED --> NET["net.c"]
PRIMED --> FWCONF["prime-firewall.conf"]
FWCONF --> NFT["prime-firewall.nft"]
CONF["prime.conf"] --> PRIMED
PCONF["permissions.conf"] --> PRIMED
```

**Diagram sources**
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

**Section sources**
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [config.c:126-337](file://system/lib/config.c#L126-L337)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:1-119](file://firewall/etc/nftables/prime-firewall.nft#L1-L119)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

## Performance Considerations
- Config parsing is linear over lines; large configuration files increase load time but remain efficient due to simple key=value processing.
- Atomic saves avoid partial writes and reduce corruption risk during updates.
- Firewall rules use nftables sets with auto-merge and timeouts for operator-approved endpoints, minimizing lookup overhead.
- Network fetching uses non-blocking I/O and timeouts to prevent hangs.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Permissions not applied:
  - Verify permissions.conf contains correct APP entries and valid key/value pairs.
  - Ensure prime.conf points to the correct permissions manifest path.
- Firewall mode changes not persisting:
  - Confirm primed successfully calls set_firewall_mode and writes PRIME_FW_MODE back to the firewall configuration.
  - Check logs for errors from the firewall binary invocation.
- DNS leaks or blocked requests:
  - Review prime-firewall.conf for BLOCK_THIRD_PARTY_DNS and ENFORCE_UNBOUND_ONLY toggles.
  - Inspect nftables output chain rules and logs for DNS-LEAK and CORP-BLOCK prefixes.
- App cannot reach network:
  - Check net.c online detection and HTTP/HTTPS fetch paths.
  - Ensure operator-approved allowlists are updated when required.

Operational tips:
- Use primed reload to refresh platform and firewall configurations without restarting.
- Audit firewall logs to identify blocked hosts and adjust operator approvals accordingly.
- Keep permissions.conf minimal and explicit to reduce ambiguity.

**Section sources**
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [prime-firewall.nft:86-119](file://firewall/etc/nftables/prime-firewall.nft#L86-L119)
- [net.c:237-392](file://system/lib/net.c#L237-L392)
- [permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [prime.conf:36-51](file://system/etc/prime/prime.conf#L36-L51)

## Conclusion
The permission management system combines declarative app policies, sandboxing, and a strict firewall to enforce secure network access and device capabilities. Permissions are stored in a clear, maintainable manifest and enforced through layered controls:
- permissions.conf defines per-app capabilities.
- sandbox.conf constrains execution environments.
- prime-firewall.conf and nftables enforce DNS and packet policies with operator approvals.
- primed and config.c ensure reliable configuration loading, persistence, and runtime control.

For bulk operations, prefer editing permissions.conf in batches and reloading configurations via primed. For auditing, review firewall logs and operator approval histories. For troubleshooting, validate configuration paths, firewall modes, and network utilities.

[No sources needed since this section summarizes without analyzing specific files]