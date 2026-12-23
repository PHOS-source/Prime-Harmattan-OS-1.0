# UI Shell Architecture

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [HarmattanIcon.qml](file://ui/qml/components/HarmattanIcon.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [ipc.h](file://system/include/prime/ipc.h)
- [ipc.c](file://system/lib/ipc.c)
- [primed.c](file://system/daemons/primed.c)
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
This document describes the Prime Shell UI architecture built on Qt6/QML, inspired by MeeGo Harmattan 1.2. The shell provides a three-pane swipe home screen (Events | Launcher | Open Applications), edge-swipe multitasking gestures, and a pull-down status menu with quick toggles. It integrates a theming system for consistent visual styling and communicates with the primed daemon via IPC to obtain real-time system state updates.

## Project Structure
The UI is organized around a single entry point that composes top-level components:
- main.qml defines the ApplicationWindow, global properties, gesture handling, app launching, and the three-pane SwipeView.
- components provide reusable views: StatusBar, LauncherView, SwitcherView, EventsView.
- theme provides a singleton color and geometry palette used across QML.
- system contains the C IPC library and primed daemon that expose JSON over UNIX sockets.

```mermaid
graph TB
A["main.qml"] --> B["StatusBar.qml"]
A --> C["SwipeView (three panes)"]
C --> D["EventsView.qml"]
C --> E["LauncherView.qml"]
C --> F["SwitcherView.qml"]
A --> G["HarmattanTheme.qml"]
H["IPC Library (C)"] --> I["primed daemon (C)"]
A -. "IPC requests" .-> H
H -. "UNIX socket" .-> I
```

**Diagram sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Core Components
- main.qml: Root ApplicationWindow; manages global state (activeAppId, openApps, firewallMode, drawerOpen), app launch/close, window scaling, and gesture-driven navigation.
- LauncherView.qml: Displays a 4-column grid of apps using HarmattanIcon and emits openApp signals.
- StatusBar.qml: Shows network indicator, firewall mode pill, battery icon, clock, and exposes toggleDrawer signal for pull-down status menu.
- SwitcherView.qml: Implements Open Applications cards with live previews, pinch-to-zoom, and close badges.
- EventsView.qml: Renders event feed with swipe-to-dismiss notifications.
- HarmattanTheme.qml: Singleton providing colors, typography, and geometry constants.
- HarmattanIcon.qml: Vector squircle icons drawn on Canvas per appId.

**Section sources**
- [main.qml:1-800](file://ui/qml/main.qml#L1-L800)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [HarmattanIcon.qml:1-225](file://ui/qml/components/HarmattanIcon.qml#L1-L225)

## Architecture Overview
The shell uses an event-driven architecture where QML components react to user input and update shared root properties. System state is obtained from primed via IPC. The three-pane SwipeView switches between Events, Launcher, and Open Applications. Edge swipes and bottom bar gestures control app switching and minimization. Pull-down status menu reveals quick tiles and controls.

```mermaid
sequenceDiagram
participant User as "User"
participant Main as "main.qml"
participant LV as "LauncherView.qml"
participant SV as "SwitcherView.qml"
participant EV as "EventsView.qml"
participant ST as "StatusBar.qml"
participant IPC as "IPC Library (C)"
participant PD as "primed daemon (C)"
User->>LV : Tap app icon
LV-->>Main : openApp(id,name,sub,color)
Main->>Main : launchApp() -> activeAppId, openApps
Main->>SV : apps updated
Main->>EV : eventFeed updated
User->>ST : Pull down / click
ST-->>Main : toggleDrawer()
Main->>Main : drawerOpen = !drawerOpen
User->>Main : Edge swipe in active app
Main->>Main : minimizeActiveApp() -> homeSwipe.currentIndex=2
Main->>IPC : request("status|sysinfo|events")
IPC->>PD : UNIX socket send line
PD-->>IPC : JSON reply line
IPC-->>Main : parsed data
```

**Diagram sources**
- [main.qml:209-268](file://ui/qml/main.qml#L209-L268)
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:415-551](file://ui/qml/main.qml#L415-L551)
- [StatusBar.qml:105-122](file://ui/qml/components/StatusBar.qml#L105-L122)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

## Detailed Component Analysis

### Three-Pane Home Screen and Gestures
- Three panes: EventsView (left), LauncherView (center), SwitcherView (right).
- Default index set to LauncherView; swipe left/right navigates panes.
- Active app layer supports horizontal drag to reveal Open Applications; threshold-based dismissal triggers minimizeActiveApp.
- Bottom gesture bar enables switching between open apps with horizontal swipe.
- Status menu opens via pull-down from top edge or clicking StatusBar.

```mermaid
flowchart TD
Start(["Home Screen"]) --> Pane{"Which pane?"}
Pane --> |Left| Events["EventsView<br/>Swipe to dismiss"]
Pane --> |Center| Launcher["LauncherView<br/>Tap to launch"]
Pane --> |Right| Switcher["SwitcherView<br/>Pinch zoom, long press close"]
Launcher --> Launch["launchApp()<br/>Set activeAppId, add openApps"]
Launch --> ActiveLayer["Active App Layer"]
ActiveLayer --> Drag{"Horizontal drag > threshold?"}
Drag --> |Yes| Minimize["minimizeActiveApp()<br/>homeSwipe.currentIndex=2"]
Drag --> |No| Stay["Keep app visible"]
BottomBar["Bottom Gesture Bar"] --> Switch["switchActiveApp(delta)<br/>Cycle openApps"]
TopEdge["Top Edge Pull-Down"] --> Drawer["drawerOpen = true"]
```

**Diagram sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:415-551](file://ui/qml/main.qml#L415-L551)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)

**Section sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:415-551](file://ui/qml/main.qml#L415-L551)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)

### LauncherView: App Grid Display
- Uses GridView with 4 columns; each delegate renders HarmattanIcon and label.
- MouseArea emits openApp signal with id, name, subtitle, and accent color.
- App list includes native apps and Android integrations.

```mermaid
classDiagram
class LauncherView {
+signal openApp(id, name, sub, color)
+property var appList
+GridView view
+delegate Item
}
class HarmattanIcon {
+property string appId
+property color baseColor
+Canvas draw()
}
LauncherView --> HarmattanIcon : "renders per app"
```

**Diagram sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [HarmattanIcon.qml:1-225](file://ui/qml/components/HarmattanIcon.qml#L1-L225)

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)

### StatusBar: System Information and Quick Toggles
- Displays network bars, carrier text, firewall mode pill, battery icon, and clock.
- MouseArea handles pull-down gesture to toggle status menu.
- Exposes toggleDrawer signal consumed by main.qml.

```mermaid
sequenceDiagram
participant User as "User"
participant ST as "StatusBar.qml"
participant Main as "main.qml"
User->>ST : Press/Pull down
ST-->>Main : toggleDrawer()
Main->>Main : drawerOpen = !drawerOpen
```

**Diagram sources**
- [StatusBar.qml:105-122](file://ui/qml/components/StatusBar.qml#L105-L122)
- [main.qml:321-326](file://ui/qml/main.qml#L321-L326)

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)

### SwitcherView: Open Applications Cards
- GridView shows 2x2 or 3x3 cards based on zoomOut property.
- PinchArea toggles zoom; long press reveals close badge.
- Provides live previews for specific apps (camera, browser, terminal) and generic titles/rows.

```mermaid
flowchart TD
Init(["SwitcherView init"]) --> Grid["GridView model=apps"]
Grid --> Delegate["Card delegate"]
Delegate --> Preview{"App type?"}
Preview --> |Camera| Cam["VideoOutput camera preview"]
Preview --> |Browser| Web["Mini browser card"]
Preview --> |Terminal| Term["Mini terminal card"]
Preview --> |Other| Generic["Title + rows"]
Delegate --> Actions["Click focusApp / Long press show close"]
Actions --> CloseBadge["Close badge onClick closeApp"]
Grid --> Zoom["PinchArea scale -> zoomOut"]
```

**Diagram sources**
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

**Section sources**
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

### EventsView: Notification Feed
- ListView renders events with tag icons, title/body/time.
- MouseArea implements swipe-left-to-right to clear; threshold triggers eventDismissed(index).

```mermaid
flowchart TD
Start(["Event item"]) --> Drag["MouseArea pressed/moved"]
Drag --> Threshold{"dragX > 88?"}
Threshold --> |Yes| Dismiss["eventDismissed(index)"]
Threshold --> |No| Reset["dragX = 0"]
```

**Diagram sources**
- [EventsView.qml:160-178](file://ui/qml/components/EventsView.qml#L160-L178)

**Section sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)

### Theme System: HarmattanTheme and HarmattanIcon
- HarmattanTheme is a QtObject singleton providing colors, typography, and geometry constants (statusBarHeight, squircleRadius, cardRadius, edgeSwipeThreshold).
- HarmattanIcon draws vector artwork per appId on Canvas with glossy highlight and squircle background.

```mermaid
classDiagram
class HarmattanTheme {
+color bgPrimary
+color accentCyan
+color textPrimary
+int statusBarHeight
+int squircleRadius
+int cardRadius
+int edgeSwipeThreshold
}
class HarmattanIcon {
+string appId
+color baseColor
+Canvas paint()
}
HarmattanIcon --> HarmattanTheme : "uses geometry/colors"
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [HarmattanIcon.qml:1-225](file://ui/qml/components/HarmattanIcon.qml#L1-L225)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [HarmattanIcon.qml:1-225](file://ui/qml/components/HarmattanIcon.qml#L1-L225)

### IPC Integration with primed Daemon
- IPC library provides functions to connect, send, receive lines, and one-shot requests over UNIX sockets.
- primed daemon listens on a UNIX socket, parses commands, and returns JSON responses including status, sysinfo, events, firewall-mode changes, and more.

```mermaid
sequenceDiagram
participant QML as "QML App"
participant IPC as "IPC Library (C)"
participant PD as "primed daemon (C)"
QML->>IPC : prime_ipc_request(path, "status\n", ...)
IPC->>PD : Connect + send line
PD-->>IPC : JSON reply line
IPC-->>QML : Reply buffer
```

**Diagram sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:353-556](file://system/daemons/primed.c#L353-L556)

**Section sources**
- [ipc.h:1-30](file://system/include/prime/ipc.h#L1-L30)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Dependency Analysis
- main.qml depends on StatusBar, LauncherView, SwitcherView, EventsView, and HarmattanTheme.
- LauncherView depends on HarmattanIcon and HarmattanTheme.
- StatusBar depends on HarmattanTheme.
- SwitcherView depends on HarmattanTheme and QtMultimedia for camera preview.
- EventsView depends on HarmattanTheme.
- IPC layer depends on POSIX sockets and poll; primed depends on config, sysinfo, net, apps, fs, tts modules.

```mermaid
graph LR
Main["main.qml"] --> ST["StatusBar.qml"]
Main --> LV["LauncherView.qml"]
Main --> SV["SwitcherView.qml"]
Main --> EV["EventsView.qml"]
LV --> HI["HarmattanIcon.qml"]
ST --> TH["HarmattanTheme.qml"]
LV --> TH
SV --> TH
EV --> TH
IPC["IPC Library (C)"] --> PD["primed daemon (C)"]
```

**Diagram sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

**Section sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [ipc.c:1-250](file://system/lib/ipc.c#L1-L250)
- [primed.c:1-692](file://system/daemons/primed.c#L1-L692)

## Performance Considerations
- Animations use NumberAnimation and Behavior with durations tuned for smoothness; reduceMotion property shortens durations for accessibility.
- Wallpaper image loading uses asynchronous Image with mipmap and smooth rendering to avoid blocking.
- Live previews in SwitcherView reuse a single Camera session to prevent flicker and reduce resource churn.
- IPC requests are one-shot and bounded by timeouts to avoid blocking the UI thread.
- Event feed and openApps arrays are copied before mutation to minimize re-renders.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- If the status menu does not open, verify StatusBar’s MouseArea logic and ensure toggleDrawer is connected in main.qml.
- If edge-swipe minimization fails, check the threshold comparison against HarmattanTheme.edgeSwipeThreshold and dragOffsetX behavior.
- For IPC issues, confirm primed is listening on the expected socket path and that requests include a newline; inspect error codes returned by IPC functions.

**Section sources**
- [StatusBar.qml:105-122](file://ui/qml/components/StatusBar.qml#L105-L122)
- [main.qml:415-551](file://ui/qml/main.qml#L415-L551)
- [ipc.c:208-243](file://system/lib/ipc.c#L208-L243)
- [primed.c:640-676](file://system/daemons/primed.c#L640-L676)

## Conclusion
The Prime Shell UI delivers a Harmattan-inspired experience with a three-pane home screen, intuitive gestures, and a cohesive theming system. Its event-driven design keeps the UI responsive while IPC integration with primed ensures accurate system state. The modular component structure promotes maintainability and scalability across embedded environments.

[No sources needed since this section summarizes without analyzing specific files]