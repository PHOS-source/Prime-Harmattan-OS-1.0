# Application Integration

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [DailyApps.qml](file://ui/qml/apps/DailyApps.qml)
- [apps.h](file://system/include/prime/apps.h)
- [apps.c](file://system/lib/apps.c)
- [primed.c](file://system/daemons/primed.c)
- [TerminalApp.qml](file://ui/qml/apps/TerminalApp.qml)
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
This document explains how applications are integrated and managed within Prime Shell. It covers the app launching system, dynamic loading through Loader components, open apps management, app lifecycle, memory optimization via battery saver, permissions and sandboxing, data management APIs, file system access, inter-app communication, performance optimization, resource management, and debugging techniques for Prime Shell applications.

## Project Structure
Prime Shell integrates native C libraries for app data services with a QML-based UI that dynamically loads application components. The shell maintains an open apps list, manages active app focus, and provides a Launcher view to start apps. Android APKs are launched through dedicated wrappers and a runtime host.

```mermaid
graph TB
subgraph "UI Layer"
MV["main.qml"]
LV["LauncherView.qml"]
DA["DailyApps.qml"]
TA["TerminalApp.qml"]
end
subgraph "Native Services"
PH["apps.h"]
PC["apps.c"]
PD["primed.c"]
end
subgraph "Runtime"
HTML["preview/index.html"]
end
LV --> MV
MV --> DA
DA --> |Loader| DA
MV --> |Loader| MV
DA --> |ApkRunner| DA
PH --> PC
PD --> PC
TA --> |CLI| HTML
```

**Diagram sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

## Core Components
- App launcher and open apps manager:
  - launchApp() registers or focuses an app, updates activeAppId, and navigates to Open Applications.
  - closeOpenApp() removes an app from openApps and triggers battery saver behavior when not visible.
- Dynamic loading:
  - main.qml uses a Loader to instantiate app components based on activeAppId.
  - DailyApps.qml maps app IDs to specific QML components and APK runners.
- Native app data services:
  - apps.h declares APIs for contacts, messages, mail, weather, and web history.
  - apps.c implements these services using TSV files under /var/lib/prime/apps.
  - primed.c exposes commands to interact with these services.
- Android APK integration:
  - DailyApps.qml includes ApkRunner wrappers for real APKs and passes sandbox flags.
- Terminal and preview integrations:
  - TerminalApp.qml lists available apps and simulates OS commands.
  - preview/index.html contains additional app lifecycle helpers like minimizeApp().

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)
- [main.qml:430-451](file://ui/qml/main.qml#L430-L451)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

## Architecture Overview
The shell coordinates UI-driven app launches, dynamic component loading, and native data services. Android APKs run through a dedicated runner with sandbox controls. Battery saver closes background apps not present in the open apps list.

```mermaid
sequenceDiagram
participant User as "User"
participant Launcher as "LauncherView.qml"
participant Shell as "main.qml"
participant Loader as "Loader (main.qml)"
participant App as "App Component (e.g., DailyApps.qml)"
participant Native as "apps.c / primed.c"
participant APK as "ApkRunner (DailyApps.qml)"
User->>Launcher : Click app icon
Launcher-->>Shell : openApp(id,name,sub,color)
Shell->>Shell : launchApp(id,...)
Shell->>Loader : sourceComponent = map[id]
Loader-->>App : Instantiate app component
App->>Native : Call prime_* APIs (contacts/messages/mail)
App->>APK : Launch real APK with sandbox flags
Note over Shell : openApps updated; activeAppId set
```

**Diagram sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:430-451](file://ui/qml/main.qml#L430-L451)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)

## Detailed Component Analysis

### App Launching System
- launchApp():
  - Registers the app if not already in openApps.
  - Sets lastAppId and activeAppId.
  - Navigates to the Open Applications pane.
  - Enforces Play Store sandbox gating when sandbox is disabled.
- Close and battery saver:
  - closeOpenApp() removes the app from openApps and logs a battery saver event when it is not in the foreground.

```mermaid
flowchart TD
Start(["launchApp(appId, appName, subtitle, color)"]) --> CheckPlayStore{"appId == playstore<br/>and sandbox off?"}
CheckPlayStore --> |Yes| Block["Add event: blocked by OS"] --> End(["Return"])
CheckPlayStore --> |No| Exists{"Already in openApps?"}
Exists --> |No| Add["Push {id,name,subtitle,color}"] --> SetActive["lastAppId=appId<br/>activeAppId=appId"]
Exists --> |Yes| SetActive
SetActive --> Navigate["homeSwipe.currentIndex = 2"] --> End
```

**Diagram sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

### Dynamic Loading Through Loader Components
- main.qml Loader selects the appropriate component based on activeAppId or lastAppId.
- DailyApps.qml maps app IDs to native app components and APK runners, passing sandboxEnabled where applicable.

```mermaid
classDiagram
class MainQML {
+property activeAppId
+property lastAppId
+Loader sourceComponent
}
class DailyAppsQML {
+property appId
+property sandboxEnabled
+Loader sourceComponent
+ApkRunner apkHost
}
MainQML --> DailyAppsQML : "instantiates via Loader"
```

**Diagram sources**
- [main.qml:430-451](file://ui/qml/main.qml#L430-L451)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)

**Section sources**
- [main.qml:430-451](file://ui/qml/main.qml#L430-L451)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)

### Open Apps Management and Lifecycle
- openApps array tracks running apps with id, name, subtitle, and color.
- switchActiveApp(delta) cycles through openApps and updates activeAppId.
- minimizeActiveApp() clears activeAppId and moves to Open Applications.
- Preview index.html also provides minimizeApp() for similar behavior.

```mermaid
sequenceDiagram
participant User as "User"
participant Shell as "main.qml"
participant Switcher as "SwitcherView"
participant Loader as "Loader"
User->>Shell : Swipe bottom bar
Shell->>Shell : switchActiveApp(delta)
Shell->>Loader : Update sourceComponent
Shell->>Switcher : Focus new app
Note over Shell : activeAppId updated
```

**Diagram sources**
- [main.qml:250-268](file://ui/qml/main.qml#L250-L268)
- [main.qml:242-248](file://ui/qml/main.qml#L242-L248)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

**Section sources**
- [main.qml:250-268](file://ui/qml/main.qml#L250-L268)
- [main.qml:242-248](file://ui/qml/main.qml#L242-L248)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

### Memory Optimization via Battery Saver
- When an app is closed or not present in openApps, closeOpenApp() logs a battery saver event indicating the app was stopped to save resources.
- This ensures background apps are terminated when they are not actively used.

```mermaid
flowchart TD
Close(["closeOpenApp(appId)"]) --> Remove["Remove from openApps"]
Remove --> ForegroundCheck{"Is appId == activeAppId?"}
ForegroundCheck --> |Yes| ClearActive["Clear activeAppId"]
ForegroundCheck --> |No| KeepActive["Keep activeAppId"]
ClearActive --> LogEvent["Log 'Battery saver: quit <name>'"]
KeepActive --> LogEvent
LogEvent --> End(["Done"])
```

**Diagram sources**
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

**Section sources**
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

### App Permission System and Sandboxing Integration
- Per-app permissions are defined in main.qml’s appPermissions object (storage, camera, mic, location).
- For Android APKs, DailyApps.qml passes sandboxEnabled to ApkRunner wrappers, enabling scoped permissions and network gating via Prime Firewall.
- The preview interface shows per-app permission toggles and notes about shared storage scope.

```mermaid
classDiagram
class Permissions {
+gallery : {storage,camera,mic,location}
+camera : {storage,camera,mic,location}
+music : {storage,camera,mic,location}
+files : {storage,camera,mic,location}
+mail : {storage,camera,mic,location}
+assistant : {storage,camera,mic,location}
+browser : {storage,camera,mic,location}
+scanner : {storage,camera,mic,location}
+recorder : {storage,camera,mic,location}
}
class ApkRunner {
+appName
+packageName
+apkPath
+sandboxEnabled
}
Permissions <.. ApkRunner : "scoped permissions applied"
```

**Diagram sources**
- [main.qml:82-92](file://ui/qml/main.qml#L82-L92)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [index.html:4287-4310](file://preview/index.html#L4287-L4310)

**Section sources**
- [main.qml:82-92](file://ui/qml/main.qml#L82-L92)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [index.html:4287-4310](file://preview/index.html#L4287-L4310)

### Security Boundaries and Network Gating
- Prime Firewall modes (strict, balanced, audit, panic) control network packet and DNS requests.
- addFirewallRequest() evaluates policy based on mode and app state, logging events and updating counts.
- Answering firewall requests updates status and feeds notifications.

```mermaid
flowchart TD
Request["addFirewallRequest(app, host, kind)"] --> Mode{"firewallMode"}
Mode --> |panic| Block["status=blocked"]
Mode --> |balanced| OpenOrDecide{"open or phone?"}
OpenOrDecide --> |Yes| Allow["status=allowed"]
OpenOrDecide --> |No| Decide["status=pending"]
Mode --> |audit| OpenOrComms{"open or comms?"}
OpenOrComms --> |Yes| AllowAudit["status=allowed"]
OpenOrComms --> |No| DecideAudit["status=pending"]
Mode --> |strict| DecideStrict["status=pending"]
Decide --> Feed["Update eventFeed"]
DecideAudit --> Feed
DecideStrict --> Feed
Allow --> Feed
AllowAudit --> Feed
Block --> Feed
```

**Diagram sources**
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)

**Section sources**
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)

### App Data Management APIs and File System Access
- apps.h defines APIs for contacts, messages, mail, weather cache, and web history.
- apps.c implements these using TSV files under /var/lib/prime/apps, with JSON output functions for UI consumption.
- primed.c exposes commands to interact with these services (list, add, remove, count, threads, messages).

```mermaid
classDiagram
class AppsAPI {
+prime_contacts_add(root,name,phone) int
+prime_contacts_remove(root,name) int
+prime_contacts_count(root) int
+prime_contacts_json(root,query,out,cap) int
+prime_messages_send(root,thread,mine,text) int
+prime_threads_json(root,out,cap) int
+prime_messages_json(root,thread,out,cap) int
+prime_mail_send(root,to,subject,body,id_out,id_cap) int
+prime_mail_mark(root,id,read) int
+prime_mail_unread(root) int
+prime_mail_json(root,query,out,cap) int
+prime_weather_set(root,json) int
+prime_weather_json(root,out,cap) int
+prime_web_history_add(root,url,title,ok) int
+prime_web_history_json(root,out,cap) int
}
class Daemon {
+commands("contacts","messages",...)
}
Daemon --> AppsAPI : "calls"
```

**Diagram sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)

**Section sources**
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)

### Inter-App Communication
- Apps communicate indirectly via shared TSV files under /var/lib/prime/apps and JSON outputs consumed by UI layers.
- The terminal can list installed apps and simulate OS commands, aiding debugging and diagnostics.

```mermaid
sequenceDiagram
participant AppA as "App A"
participant FS as "/var/lib/prime/apps/*.tsv"
participant AppB as "App B"
participant UI as "UI Consumers"
AppA->>FS : Write records (contacts/messages/mail)
AppB->>FS : Read records
UI->>FS : Query JSON outputs
Note over AppA,AppB : Indirect IPC via shared files
```

**Diagram sources**
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)

**Section sources**
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)

### Guidelines for Developing New Applications
- Register your app ID in the Launcher model and ensure a corresponding component exists in the Loader mapping.
- Implement app-specific UI patterns consistent with Harmattan design (icons, colors, subtitles).
- Use apps.* APIs for persistent data; prefer TSV storage and JSON outputs for UI consumption.
- For Android APKs, create an ApkRunner wrapper in DailyApps.qml and pass sandboxEnabled to enforce scoped permissions.
- Integrate with Prime Firewall policies by handling network requests appropriately and respecting strict/balanced/audit/panic modes.

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:430-451](file://ui/qml/main.qml#L430-L451)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)

### Integrating with System Services
- Use primed.c commands to interact with contacts, messages, and other services.
- Ensure proper error handling and input validation when calling prime_* APIs.
- Respect filesystem paths under /var/lib/prime/apps and adhere to field cleaning rules.

**Section sources**
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)

## Dependency Analysis
The following diagram shows key dependencies between UI components, native services, and runtime hosts.

```mermaid
graph LR
LV["LauncherView.qml"] --> MV["main.qml"]
MV --> DA["DailyApps.qml"]
DA --> AR["ApkRunner"]
MV --> LD["Loader"]
LD --> DA
DA --> API["apps.h / apps.c"]
PD["primed.c"] --> API
TA["TerminalApp.qml"] --> HTML["preview/index.html"]
```

**Diagram sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [DailyApps.qml:57-77](file://ui/qml/apps/DailyApps.qml#L57-L77)
- [DailyApps.qml:2734-2748](file://ui/qml/apps/DailyApps.qml#L2734-L2748)
- [apps.h:1-56](file://system/include/prime/apps.h#L1-L56)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [primed.c:430-456](file://system/daemons/primed.c#L430-L456)
- [TerminalApp.qml:376-386](file://ui/qml/apps/TerminalApp.qml#L376-L386)
- [index.html:3937-3959](file://preview/index.html#L3937-L3959)

## Performance Considerations
- Minimize heavy operations in UI threads; use Loader to defer component instantiation until needed.
- Prefer JSON outputs from apps.c for efficient UI rendering.
- Use battery saver to terminate background apps not in openApps to conserve memory and CPU.
- Avoid excessive file I/O; batch writes and validate inputs before appending to TSV files.
- Leverage Prime Firewall modes to reduce unnecessary network calls in strict or panic modes.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If an app does not launch:
  - Verify the app ID exists in the Launcher model and Loader mapping.
  - Ensure the component is correctly referenced in the Loader sourceComponent logic.
- If data is missing:
  - Confirm TSV files exist under /var/lib/prime/apps and follow expected formats.
  - Validate inputs passed to prime_* APIs and check return codes.
- If network requests are blocked:
  - Review firewall mode and app state; adjust policies or allow pending requests.
- If battery saver terminates apps unexpectedly:
  - Ensure apps remain in openApps while in use; avoid minimizing without keeping them active.

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)
- [apps.c:1-800](file://system/lib/apps.c#L1-L800)
- [main.qml:148-195](file://ui/qml/main.qml#L148-L195)

## Conclusion
Prime Shell integrates app launching, dynamic loading, open apps management, and battery saver features into a cohesive system. Native services provide robust data management via TSV and JSON, while Android APKs run through secure wrappers with scoped permissions. Following the guidelines and leveraging the provided APIs will help developers build performant, secure, and well-integrated applications.

[No sources needed since this section summarizes without analyzing specific files]