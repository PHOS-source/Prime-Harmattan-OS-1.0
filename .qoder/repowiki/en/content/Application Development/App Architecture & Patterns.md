# App Architecture & Patterns

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [BrowserApp.qml](file://ui/qml/apps/BrowserApp.qml)
- [SettingsApp.qml](file://ui/qml/apps/SettingsApp.qml)
- [TerminalApp.qml](file://ui/qml/apps/TerminalApp.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [ApkRunner.qml](file://ui/qml/apps/apk/ApkRunner.qml)
- [README.md](file://ui/README.md)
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
This document explains the app architecture and patterns used by Prime OS built-in applications. It focuses on the plugin-like application model implemented with QML, including BrowserApp, SettingsApp, and TerminalApp. The documentation covers:

- QML component structure and property binding patterns
- Signal-slot communication and event handling
- App lifecycle management from initialization to cleanup
- Resource allocation and memory management best practices
- App registration with the Prime Shell launcher
- Icon handling and metadata configuration
- UI state management, data binding, and cross-component communication
- Guidelines for creating new applications
- Testing strategies for QML components
- Performance optimization techniques specific to Prime OS applications

The shell is a Qt6/QML Harmattan-style interface that launches apps through a central loader and manages open applications, gestures, status menus, and system-wide settings.

## Project Structure
Prime OS organizes its user interface under `ui/qml`. The main window is defined in `main.qml`, which imports theme, components, and apps modules. Built-in apps live under `ui/qml/apps`, shared UI widgets under `ui/qml/components`, and global theming under `ui/qml/theme`. Android APKs are launched via an APK runner component.

```mermaid
graph TB
Main["main.qml<br/>Shell root"] --> Theme["HarmattanTheme.qml<br/>Singleton theme"]
Main --> Launcher["LauncherView.qml<br/>App grid"]
Main --> Switcher["SwitcherView.qml<br/>Open apps"]
Main --> Loader["Loader<br/>Active app"]
Loader --> Browser["BrowserApp.qml"]
Loader --> Settings["SettingsApp.qml"]
Loader --> Terminal["TerminalApp.qml"]
Loader --> ApkRunner["ApkRunner.qml"]
Launcher --> Icons["HarmattanIcon.qml<br/>Icon generator"]
Switcher --> Camera["MediaDevices/Camera<br/>Live card preview"]
```

**Diagram sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [BrowserApp.qml:1-723](file://ui/qml/apps/BrowserApp.qml#L1-L723)
- [SettingsApp.qml:1-800](file://ui/qml/apps/SettingsApp.qml#L1-L800)
- [TerminalApp.qml:1-543](file://ui/qml/apps/TerminalApp.qml#L1-L543)
- [ApkRunner.qml:1-112](file://ui/qml/apps/apk/ApkRunner.qml#L1-L112)

**Section sources**
- [README.md:1-16](file://ui/README.md#L1-L16)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

## Core Components
The core runtime consists of:

- Shell root (`main.qml`): Manages active app ID, open apps list, firewall mode, personalization properties, drawer visibility, and gesture handling. It uses a `Loader` to instantiate the active app component based on `activeAppId`.
- Launcher (`LauncherView.qml`): Declares the app catalog with id, name, subtitle, color, and glyph. Emits `openApp(id, name, subtitle, color)` when an icon is clicked.
- Open Applications switcher (`SwitcherView.qml`): Displays live cards for running apps, supports zoom, press-and-hold close, and emits `focusApp(id)` and `closeApp(id)`.
- Theme (`HarmattanTheme.qml`): Singleton providing colors, typography, geometry, and thresholds used across the shell and apps.
- Apps:
  - BrowserApp: Tabbed browser with history, bookmarks, URL normalization, host checks, and network request signaling.
  - SettingsApp: Centralized settings pages with signals for personalization changes, VPN toggles, security settings, and power actions.
  - TerminalApp: Interactive command shell with file system simulation, pipes, redirection, and system-level signals.

Key patterns:
- Property binding: Shell properties like `firewallMode`, `themeMode`, `accentColor`, and `appPermissions` are bound to components.
- Signals: Apps emit signals to communicate with the shell or other components (e.g., `networkRequested`, `personalizationChanged`, `vpnChanged`).
- Lifecycle: Apps are loaded/unloaded via `Loader` keyed by `activeAppId`; the shell tracks last and active app IDs and handles minimization and switching.

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [BrowserApp.qml:1-723](file://ui/qml/apps/BrowserApp.qml#L1-L723)
- [SettingsApp.qml:1-800](file://ui/qml/apps/SettingsApp.qml#L1-L800)
- [TerminalApp.qml:1-543](file://ui/qml/apps/TerminalApp.qml#L1-L543)

## Architecture Overview
The Prime Shell orchestrates app launching, state synchronization, and resource management. The flow begins at the launcher, proceeds through the shell’s app registry, and ends with the active app rendered inside a `Loader`.

```mermaid
sequenceDiagram
participant User as "User"
participant Launcher as "LauncherView"
participant Shell as "main.qml"
participant Loader as "Loader"
participant App as "BrowserApp / SettingsApp / TerminalApp"
User->>Launcher : Click app icon
Launcher-->>Shell : openApp(id, name, subtitle, color)
Shell->>Shell : launchApp(id, name, subtitle, color)
Shell->>Shell : Update openApps, activeAppId, lastAppId
Shell->>Loader : sourceComponent = {id} mapping
Loader->>App : Instantiate app component
App-->>Shell : Emit signals (networkRequested, personalizationChanged, vpnChanged, etc.)
Shell->>Shell : Handle signals, update state, firewall, events
User->>Shell : Swipe gestures, bottom bar, status menu
Shell->>Shell : minimizeActiveApp(), switchActiveApp(delta), closeOpenApp(id)
```

**Diagram sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:203-285](file://ui/qml/main.qml#L203-L285)
- [main.qml:414-435](file://ui/qml/main.qml#L414-L435)
- [BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)
- [SettingsApp.qml:59-133](file://ui/qml/apps/SettingsApp.qml#L59-L133)
- [TerminalApp.qml:42-46](file://ui/qml/apps/TerminalApp.qml#L42-L46)

## Detailed Component Analysis

### BrowserApp Analysis
BrowserApp implements a Chrome-style tabbed browser with:
- Tab management: create, select, close, navigate, back/forward, reload, home.
- URL normalization and host extraction.
- Host allow/block lists and anti-DNS leak checks.
- HTTP fetching via XMLHttpRequest with timeout and text stripping.
- History and bookmarks.
- Network request signaling to the shell firewall.

```mermaid
flowchart TD
Start(["navigate(url)"]) --> Normalize["normalize(url)"]
Normalize --> HostOf["hostOf(url)"]
HostOf --> CheckHost["checkHost(host)"]
CheckHost --> Allowed{"Allowed?"}
Allowed --> |Yes| Fetch["XMLHttpRequest GET full"]
Fetch --> Done{"readyState DONE"}
Done --> |Yes| Parse["Strip HTML, extract title, set bodyText"]
Parse --> UpdateTab["Update tab hist/url/title/msg/bodyText"]
UpdateTab --> SyncPage["syncPage()"]
Allowed --> |No| Block["Set tab ok=false, msg=blocked reason"]
Block --> UpdateTab
SyncPage --> End(["UI updates via bindings"])
```

**Diagram sources**
- [BrowserApp.qml:32-58](file://ui/qml/apps/BrowserApp.qml#L32-L58)
- [BrowserApp.qml:128-181](file://ui/qml/apps/BrowserApp.qml#L128-L181)

**Section sources**
- [BrowserApp.qml:1-723](file://ui/qml/apps/BrowserApp.qml#L1-L723)

### SettingsApp Analysis
SettingsApp provides grouped settings pages and emits signals for:
- Personalization changes (theme, wallpaper, font scale, accent color).
- VPN toggle and configuration.
- Security settings (PIN, password, face/fingerprint, lock-on-boot).
- Power actions (power off, AOD).

It maintains extensive local state for Wi-Fi, Bluetooth, cellular, hotspot, and device info, and exposes signals to propagate changes upward to the shell.

```mermaid
classDiagram
class SettingsApp {
+string page
+bool alwaysOnDisplay
+bool encryptionOn
+bool sandboxEnabled
+bool screenTimeAlerts
+bool nightLight
+int fontScale
+bool highContrast
+bool reduceMotion
+string themeMode
+int iconSize
+string fontFamily
+bool boldText
+string colorBlindMode
+bool haptics
+string ringtone
+string notifSound
+string alarmSound
+bool dndEnabled
+bool bottomBarEnabled
+bool clock24h
+string ownerMessage
+string lockClockStyle
+string notifPrivacy
+int autoLockSec
+string wallpaperId
+string accentHex
+bool usbLockWhenLocked
+bool clipboardAutoClear
+bool sensorKillSwitch
+bool lockScreenBlur
+bool appLock
+string vibrationPattern
+string ringtoneCategory
+bool dataRoamingWarn
+int mediaVol
+int ringVol
+int alarmVol
+int notifVol
+int assistantVol
+string dnsMode
+string proxyAddr
+string ipMode
+string staticIp
+var appPermissions
+signal encryptionRequested(bool)
+signal personalizationChanged(string, var)
+signal powerOffRequested()
+signal aodRequested(bool)
+signal sandboxChanged(bool)
+signal screenTimeAlertRequested(bool)
+signal pinChanged(string)
+signal passwordChanged(string)
+signal faceChanged(bool)
+signal fingerprintChanged(bool)
+signal lockOnBootToggleRequested(bool)
+signal vpnChanged(bool, string)
}
```

**Diagram sources**
- [SettingsApp.qml:1-800](file://ui/qml/apps/SettingsApp.qml#L1-L800)

**Section sources**
- [SettingsApp.qml:1-800](file://ui/qml/apps/SettingsApp.qml#L1-L800)

### TerminalApp Analysis
TerminalApp implements a real interactive shell with:
- Command parsing, pipes, and redirection.
- File system simulation with directory tree and file content.
- Commands for navigation, file operations, system info, networking utilities, package manager, and system control.
- Signals for firewall mode change, app opening, reboot, power off, and close.

```mermaid
flowchart TD
Input(["runInput()"]) --> ClearCheck{"line === 'clear'?"}
ClearCheck --> |Yes| ClearLog["Reset logText, clear input"]
ClearCheck --> |No| AppendPrompt["Append prompt + line to logText"]
AppendPrompt --> ExitCheck{"line === 'exit'?"}
ExitCheck --> |Yes| CloseApp["Close requested"]
ExitCheck --> |No| Exec["exec(line)"]
Exec --> Pipes["splitPipes(line)"]
Pipes --> Segments["parseSegment(segment)"]
Segments --> RunCmd["runCommand(args, stdin)"]
RunCmd --> Redirect{"redirect present?"}
Redirect --> |Yes| WriteFile["writeFile(path, out, append)"]
Redirect --> |No| PipeOut["stdin = out"]
WriteFile --> PipeOut
PipeOut --> Output["Append output to logText"]
Output --> End(["Return to input loop"])
```

**Diagram sources**
- [TerminalApp.qml:399-419](file://ui/qml/apps/TerminalApp.qml#L399-L419)
- [TerminalApp.qml:170-397](file://ui/qml/apps/TerminalApp.qml#L170-L397)

**Section sources**
- [TerminalApp.qml:1-543](file://ui/qml/apps/TerminalApp.qml#L1-L543)

### Shell App Lifecycle and Loader Mapping
The shell maps app IDs to QML components using a conditional expression inside the `Loader`. When `activeAppId` changes, the loader instantiates the corresponding app component. The shell also maintains `openApps`, `lastAppId`, and `activeAppId`, and provides methods to minimize, switch, and close apps.

```mermaid
sequenceDiagram
participant Shell as "main.qml"
participant Loader as "Loader"
participant App as "App Component"
Shell->>Shell : activeAppId = appId
Shell->>Loader : sourceComponent = {conditional mapping}
Loader->>App : Instantiate component
App->>Shell : Emit signals (if any)
Shell->>Shell : Update openApps, eventFeed, firewallRequests
User->>Shell : Swipe left/right or bottom bar
Shell->>Shell : minimizeActiveApp() / switchActiveApp(delta)
Shell->>Loader : Unload previous component if activeAppId changes
```

**Diagram sources**
- [main.qml:414-435](file://ui/qml/main.qml#L414-L435)
- [main.qml:236-285](file://ui/qml/main.qml#L236-L285)

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

### App Registration and Icon Handling
App registration is centralized in `LauncherView.qml`, which defines the app catalog with id, name, subtitle, color, and glyph. Each entry corresponds to a QML component mapped in the shell’s `Loader`. Icons are generated via `HarmattanIcon.qml`, receiving `appId` and `baseColor`.

```mermaid
graph LR
Catalog["LauncherView.qml<br/>appList"] --> Entry["Entry{id,name,sub,col,glyph}"]
Entry --> Icon["HarmattanIcon.qml<br/>appId, baseColor"]
Entry --> Click["MouseArea.onClicked"]
Click --> Shell["main.qml.launchApp(id,name,sub,col)"]
Shell --> Loader["Loader.sourceComponent mapping"]
```

**Diagram sources**
- [LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [LauncherView.qml:61-88](file://ui/qml/components/LauncherView.qml#L61-L88)
- [main.qml:414-435](file://ui/qml/main.qml#L414-L435)

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)

### Android APK Runner
Android apps are launched via `ApkRunner.qml`, which inspects APK metadata and renders a Wayland/ART surface viewport. It exposes properties such as appName, packageName, apkPath, ABI info, API levels, DEX count, size label, accent color, compatibility note, permissions, and launch state.

```mermaid
classDiagram
class ApkRunner {
+string appName
+string packageName
+string apkPath
+string abiInfo
+string minApi
+string targetApi
+string dexCount
+string sizeLabel
+string accentHex
+string compatibilityNote
+bool sandboxEnabled
+bool launched
+string statusText
+var perms
}
```

**Diagram sources**
- [ApkRunner.qml:1-112](file://ui/qml/apps/apk/ApkRunner.qml#L1-L112)

**Section sources**
- [ApkRunner.qml:1-112](file://ui/qml/apps/apk/ApkRunner.qml#L1-L112)

## Dependency Analysis
The shell depends on:
- Theme singleton for consistent styling and geometry.
- Launcher view for app catalog and click handling.
- Switcher view for open apps management and live previews.
- Loader for dynamic app instantiation.

Apps depend on:
- Theme for colors and typography.
- Shell properties and signals for integration (e.g., firewall mode, personalization).
- System APIs where applicable (e.g., MediaDevices/Camera in SwitcherView).

```mermaid
graph TB
Theme["HarmattanTheme.qml"] --> Main["main.qml"]
Theme --> Launcher["LauncherView.qml"]
Theme --> Switcher["SwitcherView.qml"]
Theme --> Browser["BrowserApp.qml"]
Theme --> Settings["SettingsApp.qml"]
Theme --> Terminal["TerminalApp.qml"]
Main --> Launcher
Main --> Switcher
Main --> Loader["Loader"]
Loader --> Browser
Loader --> Settings
Loader --> Terminal
Switcher --> Camera["MediaDevices/Camera"]
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [BrowserApp.qml:1-723](file://ui/qml/apps/BrowserApp.qml#L1-L723)
- [SettingsApp.qml:1-800](file://ui/qml/apps/SettingsApp.qml#L1-L800)
- [TerminalApp.qml:1-543](file://ui/qml/apps/TerminalApp.qml#L1-L543)

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Performance Considerations
- Use `Loader` to instantiate only the active app; avoid loading all apps simultaneously.
- Bind properties declaratively to minimize manual updates.
- Limit heavy computations in UI threads; offload network requests and parsing to background logic where possible.
- Reuse resources like camera sessions in `SwitcherView` to prevent flicker and excessive allocations.
- Keep animations short and respect `reduceMotion` preferences.
- Avoid large object copies; use slices judiciously and update arrays immutably to trigger efficient re-renders.
- Prefer readonly properties for constants and theme values.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- App not launching: Verify `activeAppId` matches a key in the `Loader` mapping and that the app exists in `LauncherView.appList`.
- Firewall blocking requests: Check `addFirewallRequest` logic and `firewallMode`; ensure hosts are allowed or adjust blocklists in BrowserApp/TerminalApp.
- Settings not persisting: Ensure `personalizationChanged` signals are emitted and handled by the shell; verify property bindings.
- Terminal commands failing: Confirm path resolution and file system simulation; check `readFile`/`writeFile` behavior and permissions.
- Camera preview flickering: Ensure single shared camera session in `SwitcherView` and proper activation conditions.

**Section sources**
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)
- [BrowserApp.qml:47-58](file://ui/qml/apps/BrowserApp.qml#L47-L58)
- [TerminalApp.qml:83-99](file://ui/qml/apps/TerminalApp.qml#L83-L99)
- [SwitcherView.qml:31-43](file://ui/qml/components/SwitcherView.qml#L31-L43)

## Conclusion
Prime OS employs a clean, plugin-like app architecture centered around a shell that manages app lifecycle, state, and integration points. Apps communicate via signals and property bindings, while the shell coordinates launching, switching, and closing. Following the established patterns ensures consistency, maintainability, and performance across built-in applications.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Guidelines for Creating New Applications
- Add an entry to `LauncherView.appList` with id, name, subtitle, color, and glyph.
- Create a QML component under `ui/qml/apps/` following the structure of BrowserApp, SettingsApp, or TerminalApp.
- Map the app id to a component in `main.qml`’s `Loader` sourceComponent expression.
- Use `HarmattanTheme` for colors and typography.
- Emit signals for cross-component communication (e.g., `personalizationChanged`, `vpnChanged`, `networkRequested`).
- Implement property bindings for UI state and avoid imperative updates where possible.
- Respect shell policies (firewall mode, sandboxing) and integrate with event feed and notifications.

**Section sources**
- [LauncherView.qml:10-48](file://ui/qml/components/LauncherView.qml#L10-L48)
- [main.qml:414-435](file://ui/qml/main.qml#L414-L435)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

### Testing Strategies for QML Components
- Unit test pure functions (e.g., URL normalization, host checks, command parsing) by invoking them directly in QML tests.
- Mock external dependencies (network, camera) using Qt test doubles.
- Validate signal emissions and property bindings using `QtTest` and `QSignalSpy`.
- Simulate user interactions (clicks, swipes) via `QMouseEvent` and `QKeyEvent`.
- Assert UI state changes after actions (e.g., tabs updated, history appended, logs cleared).

[No sources needed since this section provides general guidance]

### Performance Optimization Techniques Specific to Prime OS Applications
- Defer heavy work to background threads or timers.
- Use `Behavior` and `NumberAnimation` sparingly; prefer CSS-like transitions.
- Cache computed values in readonly properties.
- Minimize reflows by avoiding frequent layout changes; use `clip` and `visible` wisely.
- Profile with Qt Creator’s QML profiler and monitor memory usage.

[No sources needed since this section provides general guidance]