# Application Development

<cite>
**Referenced Files in This Document**
- [system/README.md](file://system/README.md)
- [system/include/prime/apps.h](file://system/include/prime/apps.h)
- [system/lib/apps.c](file://system/lib/apps.c)
- [system/include/prime/ipc.h](file://system/include/prime/ipc.h)
- [system/lib/ipc.c](file://system/lib/ipc.c)
- [system/daemons/primed.c](file://system/daemons/primed.c)
- [ui/qml/main.qml](file://ui/qml/main.qml)
- [ui/qml/components/LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [ui/qml/apps/BrowserApp.qml](file://ui/qml/apps/BrowserApp.qml)
- [ui/qml/apps/SettingsApp.qml](file://ui/qml/apps/SettingsApp.qml)
- [ui/qml/apps/TerminalApp.qml](file://ui/qml/apps/TerminalApp.qml)
- [system/etc/prime/permissions.conf](file://system/etc/prime/permissions.conf)
- [system/etc/tmpfiles.d/prime.conf](file://system/etc/tmpfiles.d/prime.conf)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service)
- [tests/test-system.sh](file://tests/test-system.sh)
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
10. [Appendices](#appendices)

## Introduction
This document explains how to develop applications for Prime Harmattan OS using the plugin-like app architecture used by built-in apps such as BrowserApp, SettingsApp, and TerminalApp. It covers:
- App data management through libprime-apps with TSV storage under `/var/lib/prime/apps`.
- IPC communication with the `primed` daemon via UNIX sockets.
- Network access through libprime-net with firewall integration.
- Voice integration via libprime-tts.
- App lifecycle, permissions, resource management, debugging, registration, icons, and launcher integration.
- Guidelines for creating new apps, testing, packaging, and performance optimization.

## Project Structure
Prime Harmattan OS separates system services, libraries, UI, and build configuration:
- System layer: C libraries (`libprime-*`) and daemons (`primed`, `prime-dnsguard`).
- UI layer: QML components and apps under `ui/qml`.
- Build and runtime: systemd units, tmpfiles, and permissions.
- Tests: shell-based protocol tests.

```mermaid
graph TB
subgraph "UI Layer"
MAIN["main.qml"]
LAUNCHER["LauncherView.qml"]
BROWSER["BrowserApp.qml"]
SETTINGS["SettingsApp.qml"]
TERMINAL["TerminalApp.qml"]
end
subgraph "System Layer"
PRIMED["primed.c"]
IPC_LIB["ipc.c / ipc.h"]
APPS_LIB["apps.c / apps.h"]
PERMS["permissions.conf"]
TMPFILES["tmpfiles.d/prime.conf"]
end
MAIN --> LAUNCHER
LAUNCHER --> BROWSER
LAUNCHER --> SETTINGS
LAUNCHER --> TERMINAL
BROWSER --> PRIMED
SETTINGS --> PRIMED
TERMINAL --> PRIMED
PRIMED --> IPC_LIB
PRIMED --> APPS_LIB
PERMS --> PRIMED
TMPFILES --> PRIMED
```

**Diagram sources**
- [ui/qml/main.qml:203-435](file://ui/qml/main.qml#L203-L435)
- [ui/qml/components/LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [ui/qml/apps/BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)
- [ui/qml/apps/SettingsApp.qml:134-199](file://ui/qml/apps/SettingsApp.qml#L134-L199)
- [ui/qml/apps/TerminalApp.qml:170-397](file://ui/qml/apps/TerminalApp.qml#L170-L397)
- [system/daemons/primed.c:628-682](file://system/daemons/primed.c#L628-L682)
- [system/lib/ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [system/lib/apps.c:14-36](file://system/lib/apps.c#L14-L36)
- [system/etc/prime/permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [system/etc/tmpfiles.d/prime.conf:1-11](file://system/etc/tmpfiles.d/prime.conf#L1-L11)

**Section sources**
- [system/README.md:1-165](file://system/README.md#L1-L165)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)

## Core Components
- primed daemon: owns the platform socket, answers requests, writes status files, and serves app APIs.
- libprime-ipc: UNIX socket client/server helpers for one-line request and JSON reply.
- libprime-apps: TSV-backed APIs for Web history, Mail, Contacts, Messaging, Weather.
- QML apps: BrowserApp, SettingsApp, TerminalApp, and others follow a consistent pattern.
- Permissions and runtime directories: defined in `permissions.conf` and `tmpfiles.d/prime.conf`.

Key responsibilities:
- primed centralizes state, events, firewall mode, and app data endpoints.
- Apps communicate with primed over IPC for network, contacts, mail, messages, weather, and voices.
- Data is stored offline in small text files for portability and simplicity.

**Section sources**
- [system/README.md:34-81](file://system/README.md#L34-L81)
- [system/include/prime/ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [system/include/prime/apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [system/etc/prime/permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [system/etc/tmpfiles.d/prime.conf:1-11](file://system/etc/tmpfiles.d/prime.conf#L1-L11)

## Architecture Overview
The app architecture uses a thin QML app component that delegates system operations to `primed` via `libprime-ipc`. App data lives in TSV files managed by `libprime-apps`. The launcher registers apps declaratively and loads them into an active app layer.

```mermaid
sequenceDiagram
participant User as "User"
participant Shell as "main.qml"
participant App as "BrowserApp.qml"
participant IPC as "libprime-ipc"
participant Daemon as "primed.c"
participant Store as "libprime-apps"
User->>Shell : Tap app icon
Shell->>App : Load app component
App->>IPC : Send request line (e.g., net-get or web fetch)
IPC->>Daemon : Connect to /run/prime/primed.sock
Daemon->>Store : Read/write TSV under /var/lib/prime/apps
Store-->>Daemon : JSON result
Daemon-->>IPC : One JSON line reply
IPC-->>App : Reply parsed by app
App-->>User : Update UI (history, page content, status)
```

**Diagram sources**
- [ui/qml/main.qml:203-435](file://ui/qml/main.qml#L203-L435)
- [ui/qml/apps/BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)
- [system/lib/ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [system/daemons/primed.c:628-682](file://system/daemons/primed.c#L628-L682)
- [system/lib/apps.c:14-36](file://system/lib/apps.c#L14-L36)

## Detailed Component Analysis

### App Registration and Launcher Integration
Apps are declared in the launcher model and loaded dynamically by the shell. Each entry includes id, name, subtitle, and color. The shell maintains open apps and switches between them.

```mermaid
flowchart TD
A["LauncherView.qml appList"] --> B["main.qml launchApp()"]
B --> C{"App exists in openApps?"}
C --> |No| D["Add to openApps"]
C --> |Yes| E["Reuse existing entry"]
D --> F["Set activeAppId"]
E --> F
F --> G["Loader sourceComponent selects app QML"]
```

**Diagram sources**
- [ui/qml/components/LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [ui/qml/main.qml:203-227](file://ui/qml/main.qml#L203-L227)
- [ui/qml/main.qml:414-435](file://ui/qml/main.qml#L414-L435)

**Section sources**
- [ui/qml/components/LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [ui/qml/main.qml:203-227](file://ui/qml/main.qml#L203-L227)
- [ui/qml/main.qml:414-435](file://ui/qml/main.qml#L414-L435)

### BrowserApp: Web History and Firewall-Aware Navigation
BrowserApp demonstrates:
- Tab management and navigation state.
- Host normalization and DNS leak checks.
- Local Unbound DNS usage and firewall policy feedback.
- In-memory history and bookmarking; persistence can be wired to libprime-apps.

```mermaid
flowchart TD
Start(["navigate(url)"]) --> Normalize["normalize(url)"]
Normalize --> Host["hostOf(url)"]
Host --> CheckHost["checkHost(host)"]
CheckHost --> Allowed{"Allowed?"}
Allowed --> |No| Blocked["Set tab.ok=false<br/>Show blocked message"]
Allowed --> |Yes| Fetch["XMLHttpRequest GET"]
Fetch --> Parse["Extract title and body"]
Parse --> UpdateTab["Update tab.url/title/msg/body"]
UpdateTab --> SaveHistory["Push to in-memory history"]
SaveHistory --> SyncPage["syncPage()"]
Blocked --> SyncPage
SyncPage --> End(["Render page area"])
```

**Diagram sources**
- [ui/qml/apps/BrowserApp.qml:32-58](file://ui/qml/apps/BrowserApp.qml#L32-L58)
- [ui/qml/apps/BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)

**Section sources**
- [ui/qml/apps/BrowserApp.qml:12-181](file://ui/qml/apps/BrowserApp.qml#L12-L181)

### SettingsApp: Configuration Surface and Signals
SettingsApp exposes groups and rows, emits signals for changes (personalization, VPN, sandbox), and reflects device state. It integrates with shell properties and provides pages for network, VPN, appearance, security, and about screens.

```mermaid
classDiagram
class SettingsApp {
+string page
+bool vpnEnabled
+bool sandboxEnabled
+signal personalizationChanged(key,val)
+signal vpnChanged(on,name)
+signal powerOffRequested()
}
```

**Diagram sources**
- [ui/qml/apps/SettingsApp.qml:134-199](file://ui/qml/apps/SettingsApp.qml#L134-L199)
- [ui/qml/apps/SettingsApp.qml:59-133](file://ui/qml/apps/SettingsApp.qml#L59-L133)

**Section sources**
- [ui/qml/apps/SettingsApp.qml:134-199](file://ui/qml/apps/SettingsApp.qml#L134-L199)
- [ui/qml/apps/SettingsApp.qml:59-133](file://ui/qml/apps/SettingsApp.qml#L59-L133)

### TerminalApp: Command Interpreter and System Interaction
TerminalApp implements a command interpreter with pipes and redirection, file system simulation, and system commands like `prime-firewall`, `reboot`, and `poweroff`. It emits signals to control shell behavior.

```mermaid
flowchart TD
Input(["User input"]) --> Split["splitPipes(line)"]
Split --> ForEach["For each segment"]
ForEach --> Parse["parseSegment()"]
Parse --> Run["runCommand(args, stdin)"]
Run --> Redirect{"Has redirect?"}
Redirect --> |Yes| Write["writeFile(path, out, append)"]
Redirect --> |No| Next["Next segment"]
Write --> Next
Next --> Output(["Append to logText"])
```

**Diagram sources**
- [ui/qml/apps/TerminalApp.qml:123-155](file://ui/qml/apps/TerminalApp.qml#L123-L155)
- [ui/qml/apps/TerminalApp.qml:170-397](file://ui/qml/apps/TerminalApp.qml#L170-L397)

**Section sources**
- [ui/qml/apps/TerminalApp.qml:123-155](file://ui/qml/apps/TerminalApp.qml#L123-L155)
- [ui/qml/apps/TerminalApp.qml:170-397](file://ui/qml/apps/TerminalApp.qml#L170-L397)

### libprime-apps: TSV-Based Data Management
libprime-apps stores app data as tab-separated text files under `/var/lib/prime/apps/<app>/`:
- Contacts: `contacts/contacts.tsv`
- Mail: `mail/mail.tsv`
- Messages: `messages/<thread>.log`
- Weather: `weather/cache.json`
- Web: `web/history.tsv`

APIs provide add/remove/list/count and JSON serialization for each domain.

```mermaid
classDiagram
class AppsAPI {
+prime_contacts_add(root, name, phone) int
+prime_contacts_remove(root, name) int
+prime_contacts_count(root) int
+prime_contacts_json(root, query, out, cap) int
+prime_messages_send(root, thread, mine, text) int
+prime_threads_json(root, out, cap) int
+prime_messages_json(root, thread, out, cap) int
+prime_mail_send(root, to, subject, body, id_out, id_cap) int
+prime_mail_mark(root, id, read) int
+prime_mail_unread(root) int
+prime_mail_json(root, query, out, cap) int
+prime_weather_set(root, json) int
+prime_weather_json(root, out, cap) int
+prime_web_history_add(root, url, title, ok) int
+prime_web_history_json(root, out, cap) int
}
```

**Diagram sources**
- [system/include/prime/apps.h:1-56](file://system/include/prime/apps.h#L1-L56)

**Section sources**
- [system/include/prime/apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [system/lib/apps.c:14-36](file://system/lib/apps.c#L14-L36)
- [system/lib/apps.c:144-205](file://system/lib/apps.c#L144-L205)
- [system/lib/apps.c:371-389](file://system/lib/apps.c#L371-L389)
- [system/lib/apps.c:538-568](file://system/lib/apps.c#L538-L568)
- [system/lib/apps.c:737-784](file://system/lib/apps.c#L737-L784)
- [system/lib/apps.c:788-865](file://system/lib/apps.c#L788-L865)

### IPC Communication with primed
The IPC protocol is one request line in and one JSON line out per connection. Clients use `prime_ipc_request` to connect, send, and receive replies.

```mermaid
sequenceDiagram
participant Client as "App or prime-ctl"
participant LibIPC as "libprime-ipc"
participant Primed as "primed.c"
Client->>LibIPC : prime_ipc_request(path, request, reply, cap, timeout)
LibIPC->>Primed : Connect to /run/prime/primed.sock
Primed-->>LibIPC : Accept and handle request
LibIPC-->>Client : JSON reply line
```

**Diagram sources**
- [system/include/prime/ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [system/lib/ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [system/daemons/primed.c:628-682](file://system/daemons/primed.c#L628-L682)

**Section sources**
- [system/include/prime/ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [system/lib/ipc.c:117-249](file://system/lib/ipc.c#L117-L249)
- [system/daemons/primed.c:628-682](file://system/daemons/primed.c#L628-L682)

### Permissions and Resource Management
- Device and hardware permissions are declared per app in `permissions.conf`.
- Runtime directories for logs, app data, and voices are created by tmpfiles.
- The UI service runs the shell with EGLFS and restarts on failure.

```mermaid
flowchart TD
P["permissions.conf"] --> S["primed reads config"]
T["tmpfiles.d/prime.conf"] --> D["Create /run/prime, /var/lib/prime/apps/*"]
U["prime-ui.service"] --> R["Start prime-shell"]
R --> L["Load QML apps"]
```

**Diagram sources**
- [system/etc/prime/permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [system/etc/tmpfiles.d/prime.conf:1-11](file://system/etc/tmpfiles.d/prime.conf#L1-L11)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)

**Section sources**
- [system/etc/prime/permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)
- [system/etc/tmpfiles.d/prime.conf:1-11](file://system/etc/tmpfiles.d/prime.conf#L1-L11)
- [buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service:1-14](file://buildroot/board/prime-os/rootfs-overlay/etc/systemd/system/prime-ui.service#L1-L14)

## Dependency Analysis
- UI depends on shell lifecycle and app loader.
- Apps depend on IPC for system state and data APIs.
- primed depends on IPC server, sysinfo, net, apps, tts, fs, and config.
- Data layer depends on filesystem paths and directory creation.

```mermaid
graph LR
MAIN["main.qml"] --> LAUNCHER["LauncherView.qml"]
LAUNCHER --> BROWSER["BrowserApp.qml"]
LAUNCHER --> SETTINGS["SettingsApp.qml"]
LAUNCHER --> TERMINAL["TerminalApp.qml"]
BROWSER --> IPC["libprime-ipc"]
SETTINGS --> IPC
TERMINAL --> IPC
IPC --> PRIMED["primed.c"]
PRIMED --> APPS["libprime-apps"]
PRIMED --> SYSINFO["sysinfo"]
PRIMED --> NET["net"]
PRIMED --> TTS["tts"]
PRIMED --> FS["fs"]
PRIMED --> CFG["config"]
```

**Diagram sources**
- [ui/qml/main.qml:203-435](file://ui/qml/main.qml#L203-L435)
- [ui/qml/components/LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [ui/qml/apps/BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)
- [ui/qml/apps/SettingsApp.qml:134-199](file://ui/qml/apps/SettingsApp.qml#L134-L199)
- [ui/qml/apps/TerminalApp.qml:170-397](file://ui/qml/apps/TerminalApp.qml#L170-L397)
- [system/lib/ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [system/daemons/primed.c:628-682](file://system/daemons/primed.c#L628-L682)
- [system/lib/apps.c:14-36](file://system/lib/apps.c#L14-L36)

**Section sources**
- [system/README.md:1-165](file://system/README.md#L1-L165)

## Performance Considerations
- Keep IPC payloads small: prefer concise request lines and limit JSON output size.
- Avoid frequent full-file scans: cache counts and last entries where possible.
- Use timeouts for IPC calls to prevent blocking UI threads.
- Limit history and event lists to bounded sizes to reduce memory pressure.
- Prefer append-only writes for logs and messages; rewrite only when necessary.
- Minimize repeated directory traversal by caching directory listings in app state.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Verify primed socket existence and basic commands:
  - Ensure `/run/prime/primed.sock` exists after boot.
  - Test `status`, `sysinfo`, and `notify` via `prime-ctl`.
- Validate protocol responses:
  - Unknown commands and invalid modes should fail gracefully.
- Check app data directories:
  - Confirm `/var/lib/prime/apps/*` directories exist and have correct ownership.
- Inspect logs and events:
  - primed writes status every 5 seconds and logs events visible in the Events pane.

**Section sources**
- [tests/test-system.sh:60-92](file://tests/test-system.sh#L60-L92)
- [system/README.md:123-130](file://system/README.md#L123-L130)
- [system/etc/tmpfiles.d/prime.conf:1-11](file://system/etc/tmpfiles.d/prime.conf#L1-L11)

## Conclusion
Prime Harmattan OS apps follow a simple, robust pattern:
- Declarative app registration in the launcher.
- Thin QML apps delegating system work to `primed` via IPC.
- Offline-friendly TSV data storage managed by libprime-apps.
- Clear permission and runtime configuration for secure operation.
Use these patterns to create new apps, test them against the protocol, optimize for low overhead, and package them consistently for distribution.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Creating a New Application
- Add an entry to `LauncherView.qml` appList with id, name, subtitle, and color.
- Create a new QML component under `ui/qml/apps/`.
- Wire the Loader in `main.qml` to load your component by id.
- Implement IPC calls using `prime_ipc_request` for system operations.
- Store app data under `/var/lib/prime/apps/<your_app>/` using libprime-apps APIs.
- Declare permissions in `permissions.conf` if accessing storage, camera, mic, or location.

**Section sources**
- [ui/qml/components/LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [ui/qml/main.qml:414-435](file://ui/qml/main.qml#L414-L435)
- [system/include/prime/apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [system/etc/prime/permissions.conf:1-16](file://system/etc/prime/permissions.conf#L1-L16)

### Testing Strategies
- Use `test-system.sh` to validate primed socket creation and protocol responses.
- Exercise `status`, `sysinfo`, and `notify` endpoints.
- Confirm unknown commands and invalid firewall modes are rejected.
- Validate app data directories and permissions after installation.

**Section sources**
- [tests/test-system.sh:60-92](file://tests/test-system.sh#L60-L92)

### Packaging and Distribution
- Build system libraries and binaries with `make -C system`.
- Install into the running system with `sudo make -C system install`.
- Include systemd units, tmpfiles, and permissions in the rootfs overlay.
- Ensure voice assets and models are present under `/usr/share/prime/voices` and `/sdcard/PrimeOS/models/` as applicable.

**Section sources**
- [system/README.md:153-165](file://system/README.md#L153-L165)
- [system/README.md:113-125](file://system/README.md#L113-L125)