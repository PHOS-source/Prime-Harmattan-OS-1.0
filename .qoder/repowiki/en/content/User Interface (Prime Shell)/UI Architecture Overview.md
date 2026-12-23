# UI Architecture Overview

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
- [BrowserApp.qml](file://ui/qml/apps/BrowserApp.qml)
- [ApkRunner.qml](file://ui/qml/apps/apk/ApkRunner.qml)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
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
This document explains the Qt6/QML architecture of Prime Shell, focusing on the main entry point, component hierarchy, and the three-pane home screen (Events | Launcher | Open Applications). It also covers application lifecycle, property binding and state management, scaling for different screens, window management, cross-platform compatibility between desktop and Android targets, IPC integration with system services, and performance considerations for mobile devices.

## Project Structure
The UI is implemented as a single-window QML application with a central shell that hosts:
- A top status bar
- A three-pane SwipeView containing Events, Launcher, and Open Applications
- An active app layer that dynamically loads apps via Loader
- A lock screen, boot/shutdown animations, and overlays (night light, color-blind assist)
- A status drawer with quick tiles, sliders, firewall controls, and latest events

```mermaid
graph TB
A["ApplicationWindow<br/>main.qml"] --> B["Scaled Root Item<br/>scale + transformOrigin"]
B --> C["ColumnLayout"]
C --> D["StatusBar"]
C --> E["SwipeView (Home)<br/>currentIndex"]
E --> F["EventsView"]
E --> G["LauncherView"]
E --> H["SwitcherView"]
C --> I["Active App Layer<br/>Loader + MouseArea"]
I --> J["Components:<br/>Browser/Terminal/Settings/..."]
A --> K["LockScreen"]
A --> L["BootAnimation"]
A --> M["ShutdownAnimation"]
A --> N["PrimeAssistantPopup"]
```

**Diagram sources**
- [main.qml:8-12](file://ui/qml/main.qml#L8-L12)
- [main.qml:287-342](file://ui/qml/main.qml#L287-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:874-919](file://ui/qml/main.qml#L874-L919)

**Section sources**
- [main.qml:8-12](file://ui/qml/main.qml#L8-L12)
- [main.qml:287-342](file://ui/qml/main.qml#L287-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:874-919](file://ui/qml/main.qml#L874-L919)

## Core Components
- ApplicationWindow root manages global properties (theme, security, firewall, open apps, event feed), scaling, and lifecycle.
- Scaled root item applies uiScale to fit content across resolutions.
- StatusBar provides network indicator, firewall pill, battery icon, clock, and drawer toggle.
- SwipeView implements the three-pane home: EventsView, LauncherView, SwitcherView.
- Active app layer uses Loader to instantiate app components and handles drag-to-minimize and bottom-bar switching.
- LockScreen, BootAnimation, ShutdownAnimation manage secure boot flow and power transitions.
- Theme singleton provides colors, typography, and geometry constants.

Key responsibilities:
- State ownership: root owns app lists, event feed, firewall mode, and personalization settings.
- Property binding: components bind to root properties; changes propagate automatically.
- Signals: components emit signals (e.g., openApp, focusApp, closeApp, networkRequested) handled by root or parent.

**Section sources**
- [main.qml:17-103](file://ui/qml/main.qml#L17-L103)
- [main.qml:229-234](file://ui/qml/main.qml#L229-L234)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Architecture Overview
The shell follows a layered approach:
- Presentation layer: QML components (Status Bar, Views, Overlays)
- Interaction layer: MouseArea gestures, SwipeView navigation, Loader-based app hosting
- State layer: root properties and bindings
- System integration: signals to/from apps and system services (IPC)

```mermaid
sequenceDiagram
participant User as "User"
participant Shell as "ApplicationWindow (root)"
participant Home as "SwipeView"
participant Launcher as "LauncherView"
participant Active as "Active App Layer"
participant App as "Loaded App Component"
User->>Shell : Launch app from Launcher
Launcher-->>Shell : signal openApp(id,name,sub,color)
Shell->>Shell : launchApp() updates openApps, activeAppId
Shell->>Home : set currentIndex = 2 (Open Applications)
Shell->>Active : Loader.sourceComponent selects app
Active-->>App : instantiate component
App-->>Shell : signals (networkRequested, modeChanged, etc.)
Shell->>Shell : update eventFeed/firewallRequests
```

**Diagram sources**
- [main.qml:203-227](file://ui/qml/main.qml#L203-L227)
- [main.qml:330-341](file://ui/qml/main.qml#L330-L341)
- [main.qml:414-435](file://ui/qml/main.qml#L414-L435)
- [BrowserApp.qml:30-31](file://ui/qml/apps/BrowserApp.qml#L30-L31)

## Detailed Component Analysis

### Three-Pane Home Screen (Events | Launcher | Open Applications)
- SwipeView holds three pages:
  - EventsView: notification feed with swipe-to-dismiss
  - LauncherView: grid of apps emitting openApp signals
  - SwitcherView: live cards for open apps with zoom and close actions

```mermaid
flowchart TD
Start(["Home Page"]) --> Pane1["Events View"]
Pane1 --> Pane2["Launcher View"]
Pane2 --> Pane3["Open Applications"]
Pane3 --> Minimize{"Drag left/right?"}
Minimize --> |Yes| CloseApp["Minimize active app"]
Minimize --> |No| Stay["Stay in app"]
CloseApp --> Switcher["Show Open Applications"]
Stay --> End(["Continue using app"])
Switcher --> End
```

**Diagram sources**
- [main.qml:317-342](file://ui/qml/main.qml#L317-L342)
- [EventsView.qml:72-180](file://ui/qml/components/EventsView.qml#L72-L180)
- [LauncherView.qml:50-88](file://ui/qml/components/LauncherView.qml#L50-L88)
- [SwitcherView.qml:132-377](file://ui/qml/components/SwitcherView.qml#L132-L377)

**Section sources**
- [main.qml:317-342](file://ui/qml/main.qml#L317-L342)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

### Scaling Mechanism and Window Management
- The root sets fixed logical size and computes uiScale based on current width/height to fit content.
- A scaled root item applies scale and TopLeft origin to keep layout anchored.
- Apps can request fitScreen to recalculate uiScale when needed.

```mermaid
flowchart TD
Init(["ApplicationWindow created"]) --> Compute["Compute uiScale = min(1, w/1024, h/768)"]
Compute --> Clamp["Clamp uiScale >= 0.8"]
Clamp --> Apply["Apply scale to scaledRoot"]
Apply --> Layout["Layout recalculates inside scaledRoot"]
Layout --> Ready(["UI ready at target scale"])
```

**Diagram sources**
- [main.qml:229-234](file://ui/qml/main.qml#L229-L234)
- [main.qml:287-299](file://ui/qml/main.qml#L287-L299)

**Section sources**
- [main.qml:229-234](file://ui/qml/main.qml#L229-L234)
- [main.qml:287-299](file://ui/qml/main.qml#L287-L299)

### Application Lifecycle and State Management
- Boot animation starts on Component.onCompleted and transitions to lock screen.
- Lock screen enforces credential checks if configured; unlocking clears lock and AOD flags.
- Shutdown animation triggers power-off sequence and restarts boot flow.
- Global state includes theme, security credentials, firewall mode, open apps, event feed, and personalization.

```mermaid
stateDiagram-v2
[*] --> Boot
Boot --> Lock : "onFinished"
Lock --> Home : "unlocked"
Home --> App : "launchApp()"
App --> Home : "minimizeActiveApp()"
Home --> Shutdown : "shutdownNow()"
Shutdown --> Boot : "onPowerOn"
```

**Diagram sources**
- [main.qml:874-919](file://ui/qml/main.qml#L874-L919)
- [main.qml:988-989](file://ui/qml/main.qml#L988-L989)

**Section sources**
- [main.qml:874-919](file://ui/qml/main.qml#L874-L919)
- [main.qml:988-989](file://ui/qml/main.qml#L988-L989)

### Cross-Platform Compatibility (Desktop and Android)
- Platform detection used for biometric support flags and runtime behavior.
- Android APK launching integrates via ApkRunner, which constructs commands and attempts Waydroid/intent URLs.
- Settings display platform info (OS name, resolution, pixel ratio) for diagnostics.

```mermaid
classDiagram
class ApkRunner {
+string appName
+string packageName
+string apkPath
+bool sandboxEnabled
+launchRealApk()
+installRealApk()
}
class BrowserApp {
+signal networkRequested(app, host, kind)
+navigate(url)
}
class Shell {
+property activeAppId
+function launchApp()
+function addFirewallRequest()
}
ApkRunner --> Shell : "invoked by launcher"
BrowserApp --> Shell : "signals network requests"
```

**Diagram sources**
- [ApkRunner.qml:37-55](file://ui/qml/apps/apk/ApkRunner.qml#L37-L55)
- [BrowserApp.qml:30-31](file://ui/qml/apps/BrowserApp.qml#L30-L31)
- [main.qml:203-227](file://ui/qml/main.qml#L203-L227)

**Section sources**
- [ApkRunner.qml:1-60](file://ui/qml/apps/apk/ApkRunner.qml#L1-L60)
- [BrowserApp.qml:1-200](file://ui/qml/apps/BrowserApp.qml#L1-L200)
- [main.qml:203-227](file://ui/qml/main.qml#L203-L227)

### IPC Communication with System Services
- The system exposes a UNIX socket protocol for one-shot request/reply with JSON lines.
- UI apps trigger firewall decisions and network checks; these integrate with system-level guards.
- IPC functions include listen, accept, connect, send, receive line, and request helpers.

```mermaid
sequenceDiagram
participant App as "App (QML)"
participant Shell as "Shell (root)"
participant Sys as "System Service (primed)"
participant IPC as "libprime-ipc"
App->>Shell : signal networkRequested(app, host, kind)
Shell->>Shell : addFirewallRequest()
Shell->>Sys : prime_ipc_request(path, request)
Sys-->>Shell : reply (allowed/blocked)
Shell->>Shell : update eventFeed/firewallRequests
```

**Diagram sources**
- [BrowserApp.qml:30-31](file://ui/qml/apps/BrowserApp.qml#L30-L31)
- [main.qml:142-171](file://ui/qml/main.qml#L142-L171)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:47-81](file://system/lib/ipc.c#L47-L81)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)
- [ipc.c:146-206](file://system/lib/ipc.c#L146-L206)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)

## Dependency Analysis
- main.qml depends on theme singleton and all components under components/ and apps/.
- Components communicate upward via signals; root aggregates state and dispatches actions.
- IPC library is used by system daemons; UI integrates through signals and shell logic.

```mermaid
graph LR
Main["main.qml"] --> Theme["HarmattanTheme.qml"]
Main --> Status["StatusBar.qml"]
Main --> Events["EventsView.qml"]
Main --> Launcher["LauncherView.qml"]
Main --> Switcher["SwitcherView.qml"]
Main --> Browser["BrowserApp.qml"]
Main --> Apk["ApkRunner.qml"]
Browser --> IPC["libprime-ipc (via system)"]
```

**Diagram sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [BrowserApp.qml:30-31](file://ui/qml/apps/BrowserApp.qml#L30-L31)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

**Section sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [BrowserApp.qml:30-31](file://ui/qml/apps/BrowserApp.qml#L30-L31)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)

## Performance Considerations
- Use reduceMotion setting to shorten animation durations across behaviors.
- Avoid heavy per-frame computations; prefer ListModel and Repeater with minimal delegate work.
- Keep visible timers bounded and stop them when not visible (e.g., SystemMonitorApp timer runs only when visible).
- Limit event feed length and avoid frequent array copies; use slice() judiciously.
- For camera cards, share a single Camera session to prevent flicker and resource churn.
- On mobile, ensure uiScale clamping prevents overly small UI elements and excessive reflows.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If the status drawer does not open, verify MouseArea drag thresholds and onTouch propagation in StatusBar and status menu swipe areas.
- If notifications do not dismiss, check ListView delegate dragX threshold and eventDismissed signal handling.
- If app switching fails, confirm openApps list contains the target id and activeAppId is updated accordingly.
- If IPC requests fail, validate path, timeout_ms, and ensure service is listening; inspect errno values from libprime-ipc.

**Section sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [EventsView.qml:160-178](file://ui/qml/components/EventsView.qml#L160-L178)
- [main.qml:244-262](file://ui/qml/main.qml#L244-L262)
- [ipc.c:97-144](file://system/lib/ipc.c#L97-L144)

## Conclusion
Prime Shell’s Qt6/QML architecture centers on a scalable ApplicationWindow root that orchestrates a three-pane home screen, dynamic app loading, and robust state management. Property binding and signals provide clean separation between UI components and shell logic. IPC integration enables tight coupling with system services for firewall and networking controls. With careful attention to scaling, motion reduction, and resource sharing, the UI remains responsive across desktop and Android targets.

[No sources needed since this section summarizes without analyzing specific files]