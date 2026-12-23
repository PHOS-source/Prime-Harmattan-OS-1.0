# User Interface (Prime Shell)

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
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

## Introduction
Prime Shell is the Qt6/QML user interface for Prime Harmattan OS, designed to recreate the authentic MeeGo Harmattan 1.2 experience on modern devices. It centers around a signature three-pane swipe home screen: an Events feed, an Applications Launcher grid, and an Open Applications switcher. The shell adds edge-swipe multitasking, a pull-down status bar with quick toggles and live firewall status, and a cohesive theme system. Apps are integrated through a central loader that maps application identifiers to QML components, while gestures, accessibility overlays, and cross-platform properties make the UI responsive across desktop and Android targets.

## Project Structure
The UI lives under `ui/qml`. The entry point is `main.qml`, which composes reusable components from `components/` and applies global theming from `theme/HarmattanTheme.qml`. Application screens are defined under `apps/` and loaded dynamically by the shell.

```mermaid
graph TB
Main["main.qml<br/>ApplicationWindow root"] --> Theme["HarmattanTheme.qml<br/>Singleton palette & geometry"]
Main --> StatusBar["StatusBar.qml<br/>Top bar + drawer toggle"]
Main --> HomeSwipe["SwipeView<br/>Three panes"]
HomeSwipe --> Events["EventsView.qml<br/>Notification feed"]
HomeSwipe --> Launcher["LauncherView.qml<br/>App grid"]
HomeSwipe --> Switcher["SwitcherView.qml<br/>Open apps"]
Main --> ActiveLayer["Active App Layer<br/>Loader + gestures"]
ActiveLayer --> FirewallComp["FirewallPanel (app)"]
ActiveLayer --> AOSComp["PrimeAOSApp (app)"]
ActiveLayer --> BrowserComp["BrowserApp (app)"]
ActiveLayer --> TerminalComp["TerminalApp (app)"]
ActiveLayer --> SettingsComp["SettingsApp (app)"]
Main --> LockScreen["LockScreen.qml"]
Main --> Assistant["PrimeAssistantPopup.qml"]
```

**Diagram sources**
- [main.qml:8-12](file://ui/qml/main.qml#L8-L12)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:990-1212](file://ui/qml/main.qml#L990-L1212)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

**Section sources**
- [README.md:1-16](file://ui/README.md#L1-L16)
- [main.qml:8-12](file://ui/qml/main.qml#L8-L12)

## Core Components
- main.qml: Root window, global state, app lifecycle, gesture orchestration, active app layer, lock screen, boot/shutdown animations, screen time monitoring, night-light and color-blind overlays, assistant popup, and dynamic app loading.
- HarmattanTheme.qml: Singleton providing colors, typography, geometry, and interaction thresholds consistent with Harmattan PR1.2.
- StatusBar.qml: Top bar with signal bars, network label, live firewall pill, battery icon, clock, and pull-down drawer trigger.
- LauncherView.qml: Four-column app grid using squircle icons and text labels; emits open-app events.
- EventsView.qml: Notification feed with swipe-to-dismiss, weather and firewall summary, and divider-separated cards.
- SwitcherView.qml: Live card grid for open applications with pinch zoom, press-and-hold close, and camera/browser/terminal mini previews.

Key responsibilities:
- State ownership: Global properties such as `activeAppId`, `openApps`, `eventFeed`, `firewallMode`, and personalization settings live in `main.qml`.
- Gesture handling: Edge swipes, bottom-bar switching, status menu pull-down, and notification dismissal are implemented in `main.qml` and component MouseAreas.
- Theming: All visual tokens come from `HarmattanTheme.qml`; components reference it directly.
- App integration: A Loader inside the active app layer selects the correct app component based on `activeAppId` or `lastAppId`.

**Section sources**
- [main.qml:17-103](file://ui/qml/main.qml#L17-L103)
- [main.qml:191-285](file://ui/qml/main.qml#L191-L285)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:990-1212](file://ui/qml/main.qml#L990-L1212)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

## Architecture Overview
The shell follows a layered architecture:
- Presentation layer: QML components render the Harmattan look and feel.
- Interaction layer: MouseArea-based gestures implement swipe navigation, drawer control, and app switching.
- State layer: Centralized properties in `main.qml` manage app lifecycle, firewall mode, notifications, and personalization.
- Integration layer: Dynamic Loader maps app IDs to app components and wires up inter-app communication via signals.

```mermaid
sequenceDiagram
participant User as "User"
participant Main as "main.qml"
participant Launcher as "LauncherView"
participant Active as "Active App Layer"
participant App as "App Component"
participant Status as "StatusBar"
participant Drawer as "Status Menu"
User->>Main : Launch app from grid
Main->>Launcher : openApp(id,name,sub,col)
Launcher-->>Main : emit openApp(...)
Main->>Main : launchApp(id,...)
Main->>Active : set activeAppId = id
Active->>Active : Loader picks app component
User->>Status : Pull down top bar
Status->>Main : toggleDrawer()
Main->>Drawer : open/close status menu
User->>Active : Swipe left/right inside app
Active->>Main : minimizeActiveApp()
Main->>Main : homeSwipe.currentIndex = 2
User->>Active : Bottom bar swipe
Active->>Main : switchActiveApp(delta)
Main->>Active : update activeAppId
```

**Diagram sources**
- [main.qml:203-242](file://ui/qml/main.qml#L203-L242)
- [main.qml:305-342](file://ui/qml/main.qml#L305-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [LauncherView.qml:50-89](file://ui/qml/components/LauncherView.qml#L50-L89)
- [StatusBar.qml:105-122](file://ui/qml/components/StatusBar.qml#L105-L122)

## Detailed Component Analysis

### main.qml: Shell Root and Orchestration
Responsibilities:
- Defines global state including active app, open apps, event feed, firewall requests, personalization, security credentials, and volume/brightness-related flags.
- Implements app launching, minimizing, switching, closing, and sandbox enforcement for Play Store.
- Provides fit-screen scaling for smaller windows and manages UI scale.
- Handles edge-swipe multitasking within the active app layer and bottom-bar app switching.
- Controls the pull-down status menu, brightness/volume sliders, firewall mode selection, and latest event clearing.
- Integrates lock screen, boot animation, shutdown animation, screen time warnings, night-light overlay, color-blind overlay, and assistant popup.
- Dynamically loads app components via a Loader and wires up app-specific signals back into shell state.

Key flows:
- App launch: LauncherView emits openApp; main.qml updates openApps, sets activeAppId, and moves the three-pane SwipeView to the Open Applications pane.
- Minimize: Swiping inside an app beyond threshold calls minimizeActiveApp, resetting drag offset and moving to the switcher.
- Switch: Bottom-bar swipe computes next app index and updates activeAppId with a toast hint.
- Close: Closing an app removes it from openApps, clears lastAppId if needed, and posts a battery saver event.
- Firewall: addFirewallRequest evaluates policy per mode and app context, updates requests and event feed, and increments blocked counters.
- Answer request: answerFirewallRequest updates status and posts a corresponding event.

```mermaid
flowchart TD
Start(["App Launch"]) --> CheckSandbox{"Play Store enabled?"}
CheckSandbox --> |No| Block["Post 'blocked' event"]
CheckSandbox --> |Yes| AddToOpen["Add to openApps if missing"]
AddToOpen --> SetActive["Set activeAppId and lastAppId"]
SetActive --> MovePane["Move SwipeView to Open Applications"]
MovePane --> LoadApp["Loader picks app component"]
LoadApp --> End(["App Visible"])
```

**Diagram sources**
- [main.qml:203-242](file://ui/qml/main.qml#L203-L242)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:990-1212](file://ui/qml/main.qml#L990-L1212)

**Section sources**
- [main.qml:17-103](file://ui/qml/main.qml#L17-L103)
- [main.qml:108-189](file://ui/qml/main.qml#L108-L189)
- [main.qml:191-285](file://ui/qml/main.qml#L191-L285)
- [main.qml:287-342](file://ui/qml/main.qml#L287-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [main.qml:874-988](file://ui/qml/main.qml#L874-L988)
- [main.qml:990-1212](file://ui/qml/main.qml#L990-L1212)

### HarmattanTheme.qml: Design Tokens
Provides:
- Backgrounds, surfaces, borders, and drawer colors aligned with Harmattan dark aesthetics.
- Accent colors for cyan, deep blue, shield, warning, and danger states.
- Typography colors for primary, secondary, and muted text.
- Geometry constants for status bar height, squircle radius, card radius, and edge swipe threshold.

Usage:
- Components read these tokens for consistent visuals and interaction thresholds.
- main.qml uses theme values for wallpaper background selection and UI scaling behavior.

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

### StatusBar.qml: Top Bar and Quick Access
Features:
- Signal bars, network label, live firewall pill showing current mode and border color changes for panic mode.
- Battery indicator and a clock updated periodically.
- MouseArea supports both tap and short drag to open the status menu.

Integration:
- Emits `toggleDrawer()` to open/close the pull-down status menu.
- Receives `firewallMode` and `blockedCount` from the shell to reflect live firewall status.

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)

### LauncherView.qml: Applications Grid
Features:
- Four-column GridView with squircle icons and labels.
- Model contains built-in apps plus Android APK entries.
- Delegates use HarmattanIcon and emit openApp with app metadata.

Customization:
- Modify `appList` to add, reorder, or remove apps.
- Each entry includes id, name, subtitle, base color, and glyph used by the icon component.

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)

### EventsView.qml: Notification Feed
Features:
- Header with date, title, weather, and firewall summary.
- ListView of events with swipe-to-dismiss feedback and clear action.
- Emits `eventDismissed(index)` to remove items from the feed.

Data binding:
- Receives `events`, `firewallMode`, `blockedDns`, and `blockedPackets` from the shell.
- Dismissal updates the parent event feed via the callback.

**Section sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

### SwitcherView.qml: Open Applications Switcher
Features:
- GridView of live cards with zoom modes: 2x2 (4 cards) and 3x3 (9 cards).
- PinchArea switches zoom levels.
- Press-and-hold reveals close badge; click closes the app.
- Specialized mini previews for camera (VideoOutput), browser (URL bar and content), and terminal (monospace output).
- Shared Camera and CaptureSession keep viewfinder stable across refreshes.

State management:
- Tracks `zoomOut`, `shownClose`, `closeMode`, and `camOutput`.
- Emits `focusApp(id)` and `closeApp(id)` to interact with the shell.

**Section sources**
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

### App Integration Patterns
- Dynamic loading: A Loader inside the active app layer selects the correct app component based on `activeAppId` or `lastAppId`.
- Signal wiring: Each app component defines signals (e.g., network requests, mode changes, app launches, reboot/power off). The shell handles these signals to update global state, post events, or change firewall mode.
- Examples:
  - FirewallPanel receives `firewallMode`, `encryptionOn`, and `requests`, and emits mode changes and request answers.
  - PrimeAOSApp integrates network requests, firewall mode changes, Wi-Fi toggles, internet access, voice announcements, and app launching.
  - TerminalApp supports firewall mode queries, app launching, reboot, power off, and closing.
  - BrowserApp triggers network requests handled by the shell’s firewall logic.
  - SettingsApp binds many personalization and security options back to shell properties.

```mermaid
classDiagram
class Main {
+property activeAppId
+property openApps
+property eventFeed
+function launchApp()
+function minimizeActiveApp()
+function switchActiveApp()
+function closeOpenApp()
+function addFirewallRequest()
+function answerFirewallRequest()
}
class LauncherView {
+signal openApp(id,name,subtitle,color)
+property appList
}
class StatusBar {
+signal toggleDrawer()
+property firewallMode
+property blockedCount
}
class EventsView {
+signal eventDismissed(index)
+property events
+property firewallMode
+property blockedDns
+property blockedPackets
}
class SwitcherView {
+signal focusApp(id)
+signal closeApp(id)
+property zoomOut
+property shownClose
+property camOutput
}
Main --> LauncherView : "uses"
Main --> StatusBar : "uses"
Main --> EventsView : "uses"
Main --> SwitcherView : "uses"
```

**Diagram sources**
- [main.qml:203-285](file://ui/qml/main.qml#L203-L285)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:990-1212](file://ui/qml/main.qml#L990-L1212)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

## Dependency Analysis
- main.qml depends on:
  - HarmattanTheme.qml for design tokens.
  - StatusBar.qml for top bar and drawer toggle.
  - EventsView.qml for the Events pane.
  - LauncherView.qml for the Applications pane.
  - SwitcherView.qml for the Open Applications pane.
  - App components under apps/ for active app rendering.
- Components depend on:
  - HarmattanTheme.qml for colors, typography, and geometry.
  - main.qml for shared state and callbacks.

```mermaid
graph LR
Theme["HarmattanTheme.qml"] --> Main["main.qml"]
Theme --> StatusBar["StatusBar.qml"]
Theme --> Launcher["LauncherView.qml"]
Theme --> Events["EventsView.qml"]
Theme --> Switcher["SwitcherView.qml"]
Main --> StatusBar
Main --> Launcher
Main --> Events
Main --> Switcher
Main --> Apps["apps/*.qml"]
```

**Diagram sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

**Section sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Performance Considerations
- Scaling and responsiveness:
  - `fitScreen()` computes `uiScale` based on window dimensions to keep the shell usable on small displays.
  - `reduceMotion` property shortens animation durations for users who prefer reduced motion.
- Memory management:
  - Loader dynamically instantiates app components only when needed, reducing startup cost.
  - Shared Camera and CaptureSession in SwitcherView avoid per-card camera sessions to prevent flicker and reduce resource churn.
  - Event feeds and firewall requests are bounded (e.g., limiting request list length) to prevent unbounded growth.
- Rendering efficiency:
  - GridView and ListView use clipping and model-driven delegates to optimize scrolling performance.
  - Animations use NumberAnimation with easing and duration tuned for mobile responsiveness.
- Cross-platform compatibility:
  - Properties like `deviceFaceSupported` and `deviceFingerprintSupported` guard platform-specific features.
  - The README notes running on Linux targets with Qt6 qml and platform plugins (`eglfs` or `wayland`).

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Status menu does not open:
  - Ensure the top bar MouseArea is not intercepted by child components; verify `propagateComposedEvents` usage in related areas.
  - Confirm `drawerOpen` is toggled correctly by `toggleDrawer()` and that the status menu rectangle height animates properly.
- Notifications do not dismiss:
  - Verify `eventDismissed(index)` is emitted and bound to `dismissEvent(i)` in the parent.
  - Check bounds validation in `dismissEvent` to ensure indices are valid.
- App switching fails:
  - Ensure `switchActiveApp(delta)` finds the current app index and wraps around correctly.
  - Confirm `bottomSwipeArea` detects horizontal swipes above the threshold.
- Firewall mode not updating:
  - Confirm buttons in the status menu call `root.firewallMode = ...` and that `StatusBar` reflects the new mode.
  - Validate `addFirewallRequest` policy evaluation and event feed updates.
- Camera preview flickers in switcher:
  - Ensure a single shared Camera and CaptureSession are used and that `camOutput` is assigned only when the camera card is visible.

**Section sources**
- [main.qml:108-189](file://ui/qml/main.qml#L108-L189)
- [main.qml:244-285](file://ui/qml/main.qml#L244-L285)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [EventsView.qml:160-183](file://ui/qml/components/EventsView.qml#L160-L183)
- [SwitcherView.qml:31-43](file://ui/qml/components/SwitcherView.qml#L31-L43)
- [SwitcherView.qml:318-363](file://ui/qml/components/SwitcherView.qml#L318-L363)

## Conclusion
Prime Shell delivers a faithful Harmattan 1.2 experience with modern integrations. Its three-pane home screen, edge-swipe multitasking, pull-down status bar, and cohesive theme system provide a consistent, gesture-first interface. The centralized state in `main.qml`, coupled with modular components and dynamic app loading, enables customization, accessibility enhancements, and cross-platform deployment. For further customization, extend the app list, adjust theme tokens, and wire additional app signals into the shell’s event and state model.

[No sources needed since this section summarizes without analyzing specific files]