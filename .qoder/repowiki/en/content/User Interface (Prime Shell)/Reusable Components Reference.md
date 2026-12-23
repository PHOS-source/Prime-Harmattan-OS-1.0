# Reusable Components Reference

<cite>
**Referenced Files in This Document**
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [LockScreen.qml](file://ui/qml/components/LockScreen.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [main.qml](file://ui/qml/main.qml)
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
This document provides comprehensive reference documentation for the reusable UI components that compose the Prime Harmattan OS shell: LauncherView, StatusBar, SwitcherView, EventsView, and LockScreen. It explains each component’s purpose, configuration options, styling customization, event handling, state management, and integration patterns with the main application shell. The goal is to help developers understand how these components work together and how to extend or customize them safely.

## Project Structure
The UI layer is implemented in QML under ui/qml. The theme singleton defines colors, typography, and geometry used by all components. The main shell composes the status bar, three-pane home (Events, Launcher, Open Applications), active app layer, and status drawer.

```mermaid
graph TB
subgraph "Shell"
Main["main.qml"]
Theme["HarmattanTheme.qml"]
end
subgraph "Components"
SB["StatusBar.qml"]
EV["EventsView.qml"]
LV["LauncherView.qml"]
SV["SwitcherView.qml"]
LS["LockScreen.qml"]
end
Main --> SB
Main --> EV
Main --> LV
Main --> SV
Main --> LS
SB --> Theme
EV --> Theme
LV --> Theme
SV --> Theme
LS --> Theme
```

**Diagram sources**
- [main.qml:321-358](file://ui/qml/main.qml#L321-L358)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

**Section sources**
- [main.qml:1-120](file://ui/qml/main.qml#L1-L120)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Core Components
- LauncherView: Displays a 4-column grid of apps with icons and labels. Emits an openApp signal when an icon is clicked.
- StatusBar: Shows system indicators (signal bars, network name, firewall mode pill, battery, clock). Supports swipe-down gesture to toggle the status drawer.
- SwitcherView: Manages open applications as live cards with pinch-to-zoom, long-press close badges, and optional camera viewfinder preview.
- EventsView: Renders a scrollable notification feed with swipe-to-dismiss behavior and firewall summary.
- LockScreen: Provides time/date display, AOD mode, notifications, and authentication via PIN, password, face unlock, and fingerprint.

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [LockScreen.qml:1-396](file://ui/qml/components/LockScreen.qml#L1-L396)

## Architecture Overview
The shell uses a three-pane home layout: Events on the left, Launcher in the center, and Switcher on the right. The status bar sits above the home pane. The active app layer overlays the home when an app is running. The lock screen covers everything until unlocked.

```mermaid
sequenceDiagram
participant User as "User"
participant Shell as "main.qml"
participant SB as "StatusBar"
participant EV as "EventsView"
participant LV as "LauncherView"
participant SV as "SwitcherView"
participant LS as "LockScreen"
User->>SB : Swipe down
SB-->>Shell : toggleDrawer()
Shell->>Shell : drawerOpen = !drawerOpen
User->>LV : Click app icon
LV-->>Shell : openApp(id,name,sub,color)
Shell->>Shell : launchApp(...)
Shell->>SV : Update openApps list
User->>SV : Pinch / Long press
SV-->>Shell : focusApp(id) / closeApp(id)
Shell->>Shell : activeAppId / closeOpenApp(...)
User->>EV : Swipe notification
EV-->>Shell : eventDismissed(index)
Shell->>Shell : dismissEvent(index)
User->>LS : Swipe up or enter credential
LS-->>Shell : unlocked()
Shell->>Shell : locked = false
```

**Diagram sources**
- [main.qml:321-358](file://ui/qml/main.qml#L321-L358)
- [main.qml:114-177](file://ui/qml/main.qml#L114-L177)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [LauncherView.qml:83-86](file://ui/qml/components/LauncherView.qml#L83-L86)
- [SwitcherView.qml:319-363](file://ui/qml/components/SwitcherView.qml#L319-L363)
- [EventsView.qml:160-178](file://ui/qml/components/EventsView.qml#L160-L178)
- [LockScreen.qml:375-394](file://ui/qml/components/LockScreen.qml#L375-L394)

## Detailed Component Analysis

### LauncherView
Purpose:
- Renders a 4-column grid of apps with icons and labels.
- Emits openApp with id, name, subtitle, and accent color when an icon is clicked.

Key properties and signals:
- Properties: none required; reads internal appList.
- Signals: openApp(string id, string name, string subtitle, string color).

Usage example:
- In main.qml, bind onOpenApp to root.launchApp to add the app to openApps and set activeAppId.

Configuration options:
- Grid columns: fixed at 4 via cellWidth calculation.
- Cell height: fixed at 118.
- Margins: top 18, left/right 16, bottom 36.

Styling customization:
- Icon baseColor comes from modelData.col.
- Text color uses HarmattanTheme.textPrimary.
- Font size for label is 12.

Integration pattern:
- Connect onOpenApp to shell logic that updates openApps and switches to SwitcherView.

Error handling:
- No explicit error handling; relies on valid model data.

Performance considerations:
- Uses GridView with clip enabled.
- Delegates are lightweight; no heavy animations.

```mermaid
flowchart TD
Start(["LauncherView"]) --> Grid["GridView with 4 columns"]
Grid --> Delegate["Icon + Label per app"]
Delegate --> Click{"MouseArea clicked?"}
Click --> |Yes| Emit["Emit openApp(id,name,sub,color)"]
Click --> |No| Idle["Idle"]
Emit --> End(["Handled by shell"])
Idle --> End
```

**Diagram sources**
- [LauncherView.qml:50-88](file://ui/qml/components/LauncherView.qml#L50-L88)

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:346-350](file://ui/qml/main.qml#L346-L350)

### StatusBar
Purpose:
- Displays system information: signal bars, network name, firewall mode pill, battery indicator, and clock.
- Supports swipe-down gesture to toggle the status drawer.

Key properties and signals:
- Properties: firewallMode (string), blockedCount (int).
- Signals: toggleDrawer().

Usage example:
- In main.qml, pass firewallMode and blockedCount into StatusBar and handle onToggleDrawer to flip drawerOpen.

Configuration options:
- Height: HarmattanTheme.statusBarHeight.
- Firewall pill border and dot color change based on firewallMode.
- Clock updates every 15 seconds.

Styling customization:
- Colors use HarmattanTheme textPrimary, textSecondary, accentShield, accentDanger.
- Battery icon uses transparent background with border and inner fill.

Integration pattern:
- On toggleDrawer, main.qml toggles drawerOpen to show/hide the status menu.

Error handling:
- None; visual feedback reflects current firewallMode.

Performance considerations:
- Simple layout with minimal redraws; Timer updates clock periodically.

```mermaid
sequenceDiagram
participant User as "User"
participant SB as "StatusBar"
participant Shell as "main.qml"
User->>SB : Press & drag down > threshold
SB-->>Shell : toggleDrawer()
Shell->>Shell : drawerOpen = !drawerOpen
```

**Diagram sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [main.qml:321-326](file://ui/qml/main.qml#L321-L326)

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [main.qml:321-326](file://ui/qml/main.qml#L321-L326)

### SwitcherView
Purpose:
- Manages open applications as live cards.
- Supports pinch-to-zoom (2x2 or 3x3), long-press to reveal close badge, and tap to focus/close.
- Optional live camera viewfinder for the Camera card.

Key properties and signals:
- Properties: apps (var), zoomOut (bool), sandboxOn (bool), shownClose (string), closeMode (bool), nowText (string), camOutput (var).
- Signals: focusApp(string id), closeApp(string id).

Usage example:
- In main.qml, bind onFocusApp to set activeAppId and onCloseApp to remove the app from openApps.

Configuration options:
- Zoom levels: 2 columns (default) vs 3 columns (zoom out).
- Card sizes adapt to zoom level.
- Live titles and rows vary per app id.

Styling customization:
- Card background and border use HarmattanTheme.bgCard and accentCyan.
- Progress bar uses HarmattanTheme.accentCyan.

Integration pattern:
- Shell maintains openApps array; SwitcherView displays it and emits focus/close events.

Error handling:
- Camera availability checked before showing viewfinder.

Performance considerations:
- Single shared Camera session avoids flicker across cards.
- PinchArea handles zoom transitions efficiently.

```mermaid
classDiagram
class SwitcherView {
+var apps
+bool zoomOut
+bool sandboxOn
+string shownClose
+bool closeMode
+string nowText
+var camOutput
+focusApp(id)
+closeApp(id)
-setZoom(out)
-liveTitle(id,subtitle)
-liveRows(id,subtitle)
-liveProgress(id)
}
```

**Diagram sources**
- [SwitcherView.qml:12-30](file://ui/qml/components/SwitcherView.qml#L12-L30)
- [SwitcherView.qml:45-51](file://ui/qml/components/SwitcherView.qml#L45-L51)
- [SwitcherView.qml:62-107](file://ui/qml/components/SwitcherView.qml#L62-L107)
- [SwitcherView.qml:319-363](file://ui/qml/components/SwitcherView.qml#L319-L363)

**Section sources**
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [main.qml:352-357](file://ui/qml/main.qml#L352-L357)

### EventsView
Purpose:
- Displays a scrollable list of system notifications and firewall alerts.
- Supports swipe-left-to-right to dismiss a notification.

Key properties and signals:
- Properties: events (var), firewallMode (string), blockedDns (int), blockedPackets (int).
- Signals: eventDismissed(int index).

Usage example:
- In main.qml, pass eventFeed and firewall stats; handle onEventDismissed to remove the item from eventFeed.

Configuration options:
- Header shows date, title, weather-like info, and firewall summary.
- Each event has tag, title, body, and time.

Styling customization:
- Background and divider use HarmattanTheme.borderSubtle.
- Tag icon colors vary by tag type.

Integration pattern:
- Shell manages eventFeed; EventsView renders it and emits dismissal events.

Error handling:
- Dismissal only triggers if drag distance exceeds threshold.

Performance considerations:
- ListView with clip enabled; simple delegates.

```mermaid
flowchart TD
Start(["EventsView"]) --> List["ListView of events"]
List --> Delegate["Row with tag, title, body, time"]
Delegate --> Drag{"Swipe right > threshold?"}
Drag --> |Yes| Dismiss["Emit eventDismissed(index)"]
Drag --> |No| Keep["Keep event"]
Dismiss --> End(["Handled by shell"])
Keep --> End
```

**Diagram sources**
- [EventsView.qml:72-180](file://ui/qml/components/EventsView.qml#L72-L180)

**Section sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [main.qml:338-344](file://ui/qml/main.qml#L338-L344)

### LockScreen
Purpose:
- Provides time/date display, AOD mode, notifications, and authentication via PIN, password, face unlock, and fingerprint.
- Supports swipe-up/left/right to unlock when credentials are not required.

Key properties and signals:
- Properties: aodOn (bool), notifications (var), timeText (string), dateText (string), requireCredential (bool), pinEnabled (bool), pinCode (string), passwordEnabled (bool), passwordValue (string), faceEnabled (bool), fingerprintEnabled (bool), credError (string), bioStatus (string).
- Signals: unlocked(), aodChanged(bool), notificationDismissed(int index).

Usage example:
- In main.qml, bind security settings to LockScreen properties and handle unlocked to set locked = false.

Configuration options:
- Credential panel visibility depends on credentialRequired.
- AOD mode shows dim clock, date, and notification dots.

Styling customization:
- Background gradient or black for AOD.
- Notification cards use rounded rectangles with borders.

Integration pattern:
- Shell sets requireCredential based on security settings; LockScreen emits unlocked when successful.

Error handling:
- Wrong PIN/password shows error message; biometric scanning shows status then unlocks after timeout.

Performance considerations:
- Timers update time/date; minimal animations.

```mermaid
stateDiagram-v2
[*] --> Locked
Locked --> Unlocking : "swipe up/left/right OR enter credential"
Unlocking --> Locked : "wrong credential"
Unlocking --> Unlocked : "correct credential OR biometric success"
Unlocked --> Locked : "lockNow()"
```

**Diagram sources**
- [LockScreen.qml:34-59](file://ui/qml/components/LockScreen.qml#L34-L59)
- [LockScreen.qml:375-394](file://ui/qml/components/LockScreen.qml#L375-L394)

**Section sources**
- [LockScreen.qml:1-396](file://ui/qml/components/LockScreen.qml#L1-L396)
- [main.qml:93-109](file://ui/qml/main.qml#L93-L109)

## Dependency Analysis
Components depend on the theme singleton for consistent colors, typography, and geometry. The shell coordinates state across components through properties and signals.

```mermaid
graph LR
Theme["HarmattanTheme.qml"] --> SB["StatusBar.qml"]
Theme --> EV["EventsView.qml"]
Theme --> LV["LauncherView.qml"]
Theme --> SV["SwitcherView.qml"]
Theme --> LS["LockScreen.qml"]
Shell["main.qml"] --> SB
Shell --> EV
Shell --> LV
Shell --> SV
Shell --> LS
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:321-358](file://ui/qml/main.qml#L321-L358)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:1-120](file://ui/qml/main.qml#L1-L120)

## Performance Considerations
- Use GridView and ListView with clip enabled to limit rendering to visible items.
- Avoid creating multiple camera instances; share a single Camera session across cards as done in SwitcherView.
- Prefer property bindings and timers sparingly; update clocks and times at reasonable intervals.
- Keep delegate layouts simple to reduce reflows during scrolling.
- Respect reduceMotion setting in shell animations for accessibility.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Status bar drawer does not open: Ensure onToggleDrawer is bound in main.qml and drawerOpen toggles correctly.
- Launcher icon click does nothing: Verify onOpenApp is connected to root.launchApp and that launchApp updates openApps and activeAppId.
- SwitcherView close badge not appearing: Long press must be held; ensure shownClose is set and closeMode toggles properly.
- EventsView swipe dismiss not working: Check dragX threshold and eventDismissed binding to dismissEvent in main.qml.
- LockScreen credential panel not visible: Ensure credentialRequired evaluates true based on security settings; verify pinEnabled/passwordEnabled flags and values.

**Section sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [LauncherView.qml:83-86](file://ui/qml/components/LauncherView.qml#L83-L86)
- [SwitcherView.qml:319-363](file://ui/qml/components/SwitcherView.qml#L319-L363)
- [EventsView.qml:160-178](file://ui/qml/components/EventsView.qml#L160-L178)
- [LockScreen.qml:34-59](file://ui/qml/components/LockScreen.qml#L34-L59)
- [main.qml:114-177](file://ui/qml/main.qml#L114-L177)
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

## Conclusion
These components form a cohesive, theme-driven UI for Prime Harmattan OS. LauncherView provides app discovery, StatusBar offers system context and quick controls, SwitcherView manages multitasking with live previews, EventsView surfaces system notifications and firewall activity, and LockScreen secures the device with multiple authentication methods. By following the integration patterns and configuration options outlined here, you can extend, style, and compose these components effectively while maintaining performance and usability.

[No sources needed since this section summarizes without analyzing specific files]