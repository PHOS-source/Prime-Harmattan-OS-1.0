# Configuration Management

<cite>
**Referenced Files in This Document**
- [primed.c](file://system/daemons/primed.c)
- [config.c](file://system/lib/config.c)
- [config.h](file://system/include/prime/config.h)
- [common.h](file://system/include/prime/common.h)
- [prime.conf](file://system/etc/prime/prime.conf)
- [prime-firewall.conf](file://firewall/etc/prime-firewall.conf)
- [primed.service](file://system/etc/systemd/system/primed.service)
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
This document explains the configuration management system used by the primed daemon. It covers the dual configuration file architecture (platform_cfg for PRIME_CONF_PATH and firewall_cfg for firewall configuration paths), the reload_configs() function that dynamically loads both files, key-value pairs such as PRIME_SHELL_CMD, PRIME_POWER_SAVE, and PRIME_FW_MODE, command-line options (-s, -c, -f, -a, -w, -v), configuration file formats, default values, runtime behavior changes, and validation and error handling mechanisms.

## Project Structure
The configuration system spans the daemon implementation, a shared config library, header defaults, and two configuration files:
- Daemon: system/daemons/primed.c
- Config library: system/lib/config.c
- Public API: system/include/prime/config.h
- Defaults: system/include/prime/common.h
- Platform config: system/etc/prime/prime.conf
- Firewall config: firewall/etc/prime-firewall.conf
- Service unit: system/etc/systemd/system/primed.service

```mermaid
graph TB
subgraph "Daemon"
P["primed.c"]
end
subgraph "Config Library"
C["config.c"]
H["config.h"]
end
subgraph "Defaults"
D["common.h"]
end
subgraph "Configuration Files"
PC["prime.conf"]
FC["prime-firewall.conf"]
end
subgraph "Service"
S["primed.service"]
end
P --> C
P --> H
P --> D
P --> PC
P --> FC
S --> P
```

**Diagram sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

**Section sources**
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

## Core Components
- Dual configuration files:
  - platform_cfg loaded from PRIME_CONF_PATH (default /etc/prime/prime.conf)
  - firewall_cfg loaded from a configurable path (default /etc/prime-firewall/prime-firewall.conf)
- Key-value pairs:
  - PRIME_SHELL_CMD, PRIME_POWER_SAVE, PRIME_AOS_INTERNET, PRIME_VOICE_*, PRIME_ENCRYPTION_*, PRIME_FIREWALL_PROMPT, etc.
  - PRIME_FW_MODE in firewall config controls firewall mode
- reload_configs():
  - Frees previous configs, loads new ones from current paths, logs success
- Command-line options:
  - -s socket path, -c platform config path, -f firewall config path, -a apps root, -w voices dir, -v debug logging
- Runtime behavior:
  - Status JSON includes shell, power, and firewall mode
  - Changing firewall mode via IPC updates PRIME_FW_MODE and persists it
  - SIGHUP triggers dynamic reload of both config files

**Section sources**
- [primed.c:43-53](file://system/daemons/primed.c#L43-L53)
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:189-230](file://system/daemons/primed.c#L189-L230)
- [primed.c:391-410](file://system/daemons/primed.c#L391-L410)
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

## Architecture Overview
The primed daemon manages two independent configuration objects:
- platform_cfg: holds OS-level settings like shell command, power mode, voice runtimes, encryption, and model paths
- firewall_cfg: holds firewall policy including PRIME_FW_MODE and per-company block toggles

At startup, primed initializes logging, creates runtime directories, listens on a UNIX socket, loads both configurations, writes PID/status files, and enters an event loop. During the loop, it handles IPC requests, periodically updates status, and reacts to SIGHUP to reload configs.

```mermaid
sequenceDiagram
participant Sys as "Systemd"
participant Primed as "primed.c"
participant ConfLib as "config.c"
participant Plat as "prime.conf"
participant FWConf as "prime-firewall.conf"
Sys->>Primed : Start service
Primed->>Primed : Parse CLI (-s,-c,-f,-a,-w,-v)
Primed->>Primed : Create runtime dirs, listen socket
Primed->>ConfLib : prime_config_load(platform_path)
ConfLib-->>Primed : platform_cfg
Primed->>ConfLib : prime_config_load(firewall_path)
ConfLib-->>Primed : firewall_cfg
Primed->>Primed : write_pidfile(), write_status_file()
Primed->>Primed : Event loop (IPC + SIGHUP)
Note over Primed : On SIGHUP or "reload" IPC, call reload_configs()
```

**Diagram sources**
- [primed.c:596-652](file://system/daemons/primed.c#L596-L652)
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

## Detailed Component Analysis

### Dual Configuration File Architecture
- platform_cfg:
  - Path: PRIME_CONF_PATH (default /etc/prime/prime.conf)
  - Contains keys like PRIME_SHELL_CMD, PRIME_POWER_SAVE, PRIME_AOS_INTERNET, PRIME_VOICE_*, PRIME_ENCRYPTION_*, PRIME_FIREWALL_PROMPT, PRIME_MODEL_*
- firewall_cfg:
  - Path: configurable via -f; default /etc/prime-firewall/prime-firewall.conf
  - Contains PRIME_FW_MODE and related firewall toggles

Key behaviors:
- Both files are parsed into memory structures preserving comments and order
- Missing files result in empty configs rather than errors
- Values can be read with defaults via prime_config_get_def()

**Section sources**
- [common.h:11-14](file://system/include/prime/common.h#L11-L14)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)
- [config.c:126-177](file://system/lib/config.c#L126-L177)

### reload_configs() Function
- Frees existing platform_cfg and firewall_cfg
- Loads new configs from current paths
- Logs successful reload
- Triggered by:
  - SIGHUP signal during event loop
  - "reload" IPC command

```mermaid
flowchart TD
Start(["reload_configs()"]) --> FreeOld["Free platform_cfg and firewall_cfg"]
FreeOld --> LoadPlat["Load platform_cfg from platform_path"]
LoadPlat --> LoadFW["Load firewall_cfg from firewall_path"]
LoadFW --> Log["Log 'config reloaded'"]
Log --> End(["Done"])
```

**Diagram sources**
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)

**Section sources**
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:654-660](file://system/daemons/primed.c#L654-L660)

### Configuration Key-Value Pairs and Defaults
- PRIME_SHELL_CMD:
  - Default value used in status JSON if not set
  - Example default path: /usr/bin/prime-shell
- PRIME_POWER_SAVE:
  - Default value used in status JSON if not set
  - Example default value: balanced
- PRIME_FW_MODE:
  - Read from firewall_cfg
  - Validated against strict, balanced, audit, panic
  - Default value used in status JSON if not set: strict

Other notable keys:
- PRIME_AOS_INTERNET, PRIME_NET_TIMEOUT_MS
- PRIME_VOICE_EN, PRIME_VOICE_TW, PRIME_VOICE_DEFAULT_LANG, PRIME_VOICE_RUNTIME_DIR, PRIME_VOICE_PIPER_BIN, PRIME_VOICE_SHERPA_BIN
- PRIME_ENCRYPTION, PRIME_ENCRYPTION_VOLUME, PRIME_ENCRYPTION_CIPHER, PRIME_ENCRYPTION_KDF, PRIME_ENCRYPTED_DNS
- PRIME_FIREWALL_PROMPT, PRIME_FIREWALL_BLOCK_APP_PACKETS
- PRIME_MODELS, PRIME_MODEL_DEFAULT, PRIME_MODEL_MANIFEST, PRIME_MODEL_PHI4_*, PRIME_MODEL_MINISTRAL_*

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:189-193](file://system/daemons/primed.c#L189-L193)
- [prime.conf:1-76](file://system/etc/prime/prime.conf#L1-L76)
- [prime-firewall.conf:1-38](file://firewall/etc/prime-firewall.conf#L1-L38)

### Command-Line Options and Runtime Behavior
Options:
- -s PATH: Set UNIX socket path (default PRIME_SOCK_PATH)
- -c PATH: Set platform config path (default PRIME_CONF_PATH)
- -f PATH: Set firewall config path
- -a DIR: Set app data root (default PRIME_APPS_ROOT)
- -w DIR: Set offline voice directory (default PRIME_VOICE_DIR)
- -v: Enable debug logging

Runtime impact:
- Socket path determines where primed listens for IPC
- Config paths determine which files are loaded at startup and on reload
- Apps root and voices dir affect web history, contacts, messages, mail, weather, and voice listing endpoints
- Debug logging increases verbosity

**Section sources**
- [primed.c:583-626](file://system/daemons/primed.c#L583-L626)
- [common.h:11-14](file://system/include/prime/common.h#L11-L14)
- [apps.h:11-12](file://system/include/prime/apps.h#L11-L12)
- [tts.h:10](file://system/include/prime/tts.h#L10)

### Configuration File Formats
- Format: key=value lines
- Comments:
  - Lines starting with # are treated as comments
  - Inline comments after a space-hash sequence are stripped from values
- Quoted values:
  - Values wrapped in single or double quotes preserve spaces and special characters
- Preservation:
  - When saving, original line order and comments are preserved
  - Keys with spaces/tabs/# in values are saved quoted

Parsing and saving:
- prime_config_load() reads entire file, parses lines, stores raw text and parsed key/value
- prime_config_save() reconstructs file content and writes atomically

**Section sources**
- [config.c:51-70](file://system/lib/config.c#L51-L70)
- [config.c:72-124](file://system/lib/config.c#L72-L124)
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:279-317](file://system/lib/config.c#L279-L317)

### Relationship Between Runtime Configuration Changes and System Behavior
- Status JSON reflects current values:
  - Shell command from platform_cfg (with default)
  - Power save mode from platform_cfg (with default)
  - Firewall mode from firewall_cfg (with default)
- Firewall mode changes:
  - IPC "firewall-mode <mode>" validates mode, calls external prime-firewall binary, updates PRIME_FW_MODE in memory, saves to disk, and emits an event
- Dynamic reload:
  - SIGHUP or IPC "reload" triggers reload_configs(), refreshing both platform_cfg and firewall_cfg without restarting the daemon

```mermaid
sequenceDiagram
participant Client as "Client"
participant Primed as "primed.c"
participant FW as "prime-firewall"
participant FConf as "firewall_cfg"
Client->>Primed : IPC "firewall-mode balanced"
Primed->>Primed : valid_mode("balanced")
Primed->>FW : exec prime-firewall mode balanced
FW-->>Primed : exit status
Primed->>FConf : set PRIME_FW_MODE="balanced"
Primed->>FConf : save()
Primed-->>Client : {"ok" : true,"mode" : "balanced"}
```

**Diagram sources**
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)

**Section sources**
- [primed.c:103-146](file://system/daemons/primed.c#L103-L146)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)

### Configuration Validation and Error Handling
- Missing config files:
  - Treated as empty configs (no error)
- Invalid keys:
  - prime_config_get returns NULL; callers use defaults via prime_config_get_def
- Integer and boolean parsing:
  - prime_config_get_int and prime_config_get_bool return fallbacks on invalid input
- Firewall mode validation:
  - Only strict, balanced, audit, panic accepted
- External process execution:
  - set_firewall_mode forks and waits; non-zero exit or failure to wait results in error response
- Atomic writes:
  - prime_write_atomic ensures readers never see partial files
- Logging:
  - Errors and warnings logged via prime_log_msg macros

```mermaid
flowchart TD
Start(["Config Access"]) --> Get["prime_config_get(key)"]
Get --> Found{"Key found?"}
Found --> |Yes| UseVal["Use value"]
Found --> |No| Def["Use fallback via get_def/get_int/get_bool"]
UseVal --> SaveCheck{"Save requested?"}
Def --> SaveCheck
SaveCheck --> |Yes| Validate["Validate value type/format"]
Validate --> Write["prime_config_save() atomic write"]
SaveCheck --> |No| End(["Done"])
Write --> End
```

**Diagram sources**
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

**Section sources**
- [config.c:126-177](file://system/lib/config.c#L126-L177)
- [config.c:192-240](file://system/lib/config.c#L192-L240)
- [config.c:242-317](file://system/lib/config.c#L242-L317)
- [primed.c:189-221](file://system/daemons/primed.c#L189-L221)

## Dependency Analysis
- primed.c depends on:
  - common.h for defaults and logging helpers
  - config.h and config.c for config loading/saving
  - ipc.h for UNIX socket communication
  - net.h, sysinfo.h, apps.h, tts.h, fs.h for additional services exposed via IPC
- Service unit restricts privileges and defines runtime/state directories and writable paths

```mermaid
graph LR
Common["common.h"] --> Primed["primed.c"]
ConfigH["config.h"] --> Primed
ConfigC["config.c"] --> Primed
IPC["ipc.h"] --> Primed
Net["net.h"] --> Primed
SysInfo["sysinfo.h"] --> Primed
Apps["apps.h"] --> Primed
TTS["tts.h"] --> Primed
FS["fs.h"] --> Primed
Service["primed.service"] --> Primed
```

**Diagram sources**
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [common.h:1-57](file://system/include/prime/common.h#L1-L57)
- [config.h:1-33](file://system/include/prime/config.h#L1-L33)
- [config.c:1-337](file://system/lib/config.c#L1-L337)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

**Section sources**
- [primed.c:1-17](file://system/daemons/primed.c#L1-L17)
- [primed.service:1-31](file://system/etc/systemd/system/primed.service#L1-L31)

## Performance Considerations
- Config loading is O(n) over file lines; typical files are small
- Saving uses open_memstream and atomic rename to avoid partial writes
- Status JSON generation is lightweight and updated every ~5 seconds
- External process invocation for firewall mode is synchronous and blocking; ensure prime-firewall responds promptly

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If status JSON shows unexpected values:
  - Verify platform_cfg and firewall_cfg contain expected keys
  - Ensure reload_configs() was triggered (SIGHUP or IPC "reload")
- If firewall mode changes do not persist:
  - Confirm firewall_cfg path is correct and writable
  - Check set_firewall_mode() exit status and permissions
- If reload does not take effect:
  - Send SIGHUP to primed or issue IPC "reload"
  - Inspect logs for "config reloaded" message
- If socket or runtime directories fail:
  - Check systemd RuntimeDirectory and StateDirectory settings
  - Ensure primed has permissions to create and write to /run/prime

**Section sources**
- [primed.c:223-230](file://system/daemons/primed.c#L223-L230)
- [primed.c:391-407](file://system/daemons/primed.c#L391-L407)
- [primed.c:634-652](file://system/daemons/primed.c#L634-L652)
- [primed.service:11-15](file://system/etc/systemd/system/primed.service#L11-L15)

## Conclusion
The primed daemon’s configuration management relies on a robust dual-file architecture with clear separation between platform settings and firewall policies. The reload_configs() function enables dynamic updates without restarts, while command-line options provide flexible deployment control. Robust parsing, validation, and atomic persistence ensure reliable runtime behavior. Proper use of these mechanisms allows operators to adjust shell commands, power modes, and firewall policies safely and predictably.