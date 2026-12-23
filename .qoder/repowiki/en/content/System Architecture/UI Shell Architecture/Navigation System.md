# Navigation System

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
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
This document explains the Prime Shell navigation system that implements a three-pane swipe home screen inspired by MeeGo Harmattan 1.2. The shell centers on a SwipeView-like arrangement with:
- Left pane: EventsView (notification feed and firewall status)
- Center pane: LauncherView (app grid)
- Right pane: SwitcherView (Open Applications live cards)

The navigation layer also provides:
- Edge-swipe multitasking gestures inside apps to reveal Open Applications
- Bottom gesture bar for switching between open apps
- Top-edge pull-down status menu
- Notch indicator with animated dots showing current pane position
- Screen adaptation through fitScreen() and uiScale

## Project Structure
The navigation UI is implemented in QML under ui/qml. The main window composes the shell, status bar, three panes, active app overlay, notch, bottom gesture bar, and status drawer.

```mermaid
graph TB
root["ApplicationWindow<br/>root"] --> statusBar["StatusBar"]
root --> homeSwipe["Home Swipe Container<br/>currentIndex = 0..2"]
homeSwipe --> eventsPane["EventsView<br/>Left Pane"]
homeSwipe --> launcherPane["LauncherView<br/>Center Pane"]
homeSwipe --> switcherPane["SwitcherView<br/>Right Pane"]
root --> activeLayer["Active App Layer<br/>dragOffsetX + Loader"]
activeLayer --> bottomBar["Bottom Gesture Bar"]
root --> notch["Notch Indicator<br/>animated dots"]
root --> statusDrawer["Status Drawer<br/>drawerOpen"]
```

**Diagram sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)
- [main.qml:412-575](file://ui/qml/main.qml#L412-L575)
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)

**Section sources**
- [main.qml:8-13](file://ui/qml/main.qml#L8-L13)
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)

## Core Components
- ApplicationWindow root holds global navigation state and functions:
  - Properties: activeAppId, lastAppId, uiScale, drawerOpen
  - Functions: launchApp(), fitScreen(), minimizeActiveApp(), switchActiveApp(delta), closeOpenApp(appId)
- Three panes are composed into the home container:
  - EventsView: notification feed with swipe-to-dismiss
  - LauncherView: 4-column app grid emitting openApp signals
  - SwitcherView: Open Applications with pinch zoom and long-press close badges
- Active app overlay:
  - Dragging horizontally within an app reveals Open Applications
  - Bottom gesture bar supports left/right swipe to switch apps
- Status drawer:
  - Pull down from top edge or toggle via StatusBar
- Notch indicator:
  - Visible when no app is active; shows animated dots aligned to currentIndex

**Section sources**
- [main.qml:37-40](file://ui/qml/main.qml#L37-L40)
- [main.qml:209-268](file://ui/qml/main.qml#L209-L268)
- [main.qml:235-248](file://ui/qml/main.qml#L235-L248)
- [main.qml:333-358](file://ui/qml/main.qml#L333-L358)
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)
- [main.qml:412-575](file://ui/qml/main.qml#L412-L575)
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)

## Architecture Overview
The shell uses a layered approach:
- Background wallpaper and theme
- Status bar at top
- Home Swipe container with three panes
- Active app overlay with drag behavior and bottom gesture bar
- Notch indicator above the active layer
- Status drawer pulled from top

```mermaid
sequenceDiagram
participant User as "User"
participant Root as "ApplicationWindow root"
participant Launcher as "LauncherView"
participant Active as "Active App Layer"
participant Switcher as "SwitcherView"
User->>Launcher : Tap app icon
Launcher-->>Root : openApp(id, name, sub, color)
Root->>Root : launchApp(id, name, sub, color)
Root->>Root : set activeAppId, lastAppId
Root->>Root : homeSwipe.currentIndex = 2
Note over Root : Open Applications pane becomes visible behind app
User->>Active : Horizontal drag inside app
Active->>Root : minimizeActiveApp()
Root->>Root : activeAppId = ""
Root->>Root : homeSwipe.currentIndex = 2
User->>Active : Swipe bottom gesture bar left/right
Active->>Root : switchActiveApp(+1/-1)
Root->>Root : update activeAppId, lastAppId
```

**Diagram sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:242-268](file://ui/qml/main.qml#L242-L268)
- [main.qml:474-513](file://ui/qml/main.qml#L474-L513)
- [main.qml:515-551](file://ui/qml/main.qml#L515-L551)

## Detailed Component Analysis

### SwipeView Container and Panes
The home container arranges three panes:
- EventsView at index 0
- LauncherView at index 1
- SwitcherView at index 2

When launching an app, the shell sets the active app and moves the home container to index 2 so Open Applications sits behind the app, matching Harmattan behavior.

```mermaid
flowchart TD
Start(["Launch App"]) --> UpdateState["Set activeAppId and lastAppId"]
UpdateState --> SetPane["homeSwipe.currentIndex = 2"]
SetPane --> ShowOverlay["Show Active App Layer"]
ShowOverlay --> End(["Ready"])
```

**Diagram sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:333-358](file://ui/qml/main.qml#L333-L358)

**Section sources**
- [main.qml:209-233](file://ui/qml/main.qml#L209-L233)
- [main.qml:333-358](file://ui/qml/main.qml#L333-L358)

### EventsView (Left Pane)
Responsibilities:
- Display date header and event title
- Show firewall stats (blocked DNS and packets)
- Render a ListView of notifications
- Support horizontal swipe to dismiss notifications

Key behaviors:
- Each item tracks dragX and reveals a “Clear” background when dragged right
- Release after threshold triggers eventDismissed(index)
- Parent root handles dismissal by removing the item from eventFeed

Complexity:
- List rendering is linear in number of events
- Swipe detection is O(1) per item due to local dragX state

**Section sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [main.qml:114-119](file://ui/qml/main.qml#L114-L119)

### LauncherView (Center Pane)
Responsibilities:
- Provide a 4-column grid of essential apps
- Emit openApp signal with id, name, subtitle, and accent color
- Use HarmattanIcon for consistent glyphs and colors

Interaction:
- Clicking an app delegates to root.launchApp()
- App list includes native apps and Android APK entries

**Section sources**
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [main.qml:346-350](file://ui/qml/main.qml#L346-L350)

### SwitcherView (Right Pane)
Responsibilities:
- Render Open Applications as live cards
- Support pinch zoom to change grid density (2x2 vs 3x3)
- Long press to show close badge; tap to focus or close
- Provide live titles, rows, and progress indicators per app type

Camera handling:
- A single shared Camera and CaptureSession avoid flicker across cards
- VideoOutput is bound to the camera card only

Zoom behavior:
- PinchArea detects scale thresholds to toggle zoomOut
- Grid cell dimensions adapt based on zoomOut

Close mode:
- shownClose tracks which card has the close badge
- Close button calls closeApp(id)

**Section sources**
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [main.qml:352-357](file://ui/qml/main.qml#L352-L357)

### Active App Layer and Gestures
Responsibilities:
- Host the currently running app via Loader
- Provide horizontal drag to reveal Open Applications
- Provide bottom gesture bar for switching between open apps
- Show floating hint toast when switching apps

Horizontal drag:
- MouseArea tracks startX/startY and determines horizontal dragging
- If drag distance exceeds threshold, call minimizeActiveApp()
- Visual cue appears when dragging beyond threshold

Bottom gesture bar:
- Detects left/right release delta
- Calls switchActiveApp(delta) with direction

Animations:
- Behavior on dragOffsetX, opacity, and scale provide smooth transitions
- reduceMotion property shortens animation durations

**Section sources**
- [main.qml:412-575](file://ui/qml/main.qml#L412-L575)

### Status Drawer (Top-Edge Pull-Down)
Responsibilities:
- Toggle drawerOpen via StatusBar or top-edge gesture
- Present quick tiles, brightness/volume sliders, firewall modes, power off, and close

Top-edge gesture:
- Small area at top captures startY and opens drawer when pulled down past threshold

Quick tiles:
- Repeater renders Wi-Fi, Mobile data, Silent, Airplane, Bluetooth, Hotspot, Rotate lock, Battery saver
- Toggling Wi-Fi updates root.wifiOn

Firewall modes:
- Buttons set root.firewallMode among strict, balanced, audit, panic

Power off:
- Closes drawer and calls shutdownNow()

**Section sources**
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)

### Notch Indicator
Responsibilities:
- Show three animated dots indicating current pane position
- Hide when an app is active
- Press-and-hold to summon Prime Assistant

Behavior:
- Dots width and color animate based on homeSwipe.currentIndex
- MouseArea handles press-and-hold to open assistant popup

**Section sources**
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)

### Navigation State Management
Properties:
- activeAppId: currently focused app id
- lastAppId: previously used app id
- uiScale: scaling factor for fitting the shell
- drawerOpen: visibility flag for status drawer

Functions:
- launchApp(id, name, subtitle, accentColor):
  - Validates sandbox policy for Play Store
  - Adds app to openApps if not present
  - Sets lastAppId and activeAppId
  - Moves homeSwipe to index 2
- fitScreen():
  - Computes uiScale based on window size relative to 1024x768
  - Clamps uiScale to minimum 0.8
- minimizeActiveApp():
  - Clears activeAppId
  - Resets dragOffsetX
  - Moves homeSwipe to index 2
- switchActiveApp(delta):
  - Requires at least two open apps
  - Finds current index by activeAppId
  - Wraps around using modulo arithmetic
  - Updates activeAppId, lastAppId, and shows hint toast
- closeOpenApp(appId):
  - Removes app from openApps
  - Clears activeAppId if it matches
  - Clears lastAppId if it matches
  - Adds battery saver event

**Section sources**
- [main.qml:37-40](file://ui/qml/main.qml#L37-L40)
- [main.qml:209-268](file://ui/qml/main.qml#L209-L268)
- [main.qml:277-291](file://ui/qml/main.qml#L277-L291)

## Dependency Analysis
The navigation system has clear separation of concerns:
- main.qml owns global state and orchestrates interactions
- EventsView depends on root.eventFeed and root.dismissEvent
- LauncherView emits openApp and is consumed by root.launchApp
- SwitcherView depends on root.openApps and exposes focusApp/closeApp
- Active app layer depends on root.activeAppId and root.lastAppId
- Status drawer depends on root.drawerOpen and root.firewallMode

```mermaid
graph LR
Root["main.qml"] --> Events["EventsView.qml"]
Root --> Launcher["LauncherView.qml"]
Root --> Switcher["SwitcherView.qml"]
Root --> ActiveLayer["Active App Layer"]
Root --> StatusDrawer["Status Drawer"]
Root --> Notch["Notch Indicator"]
Events --> Root
Launcher --> Root
Switcher --> Root
ActiveLayer --> Root
StatusDrawer --> Root
```

**Diagram sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)
- [main.qml:412-575](file://ui/qml/main.qml#L412-L575)
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)

**Section sources**
- [main.qml:317-358](file://ui/qml/main.qml#L317-L358)
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)
- [main.qml:412-575](file://ui/qml/main.qml#L412-L575)
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)

## Performance Considerations
- Animation durations respect reduceMotion to improve accessibility and performance on low-end devices
- Shared camera session in SwitcherView avoids per-card camera initialization, reducing flicker and resource usage
- FitScreen computes uiScale once per resize to keep layout calculations minimal
- Event feed operations use array slicing to create copies before mutation, avoiding unintended side effects
- Grid cells in LauncherView and SwitcherView compute sizes based on parent dimensions to prevent overdraw

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- App does not appear in Open Applications:
  - Ensure launchApp added the app to openApps and set activeAppId
  - Verify SwitcherView receives updated apps model
- Horizontal swipe inside app does not minimize:
  - Check drag threshold and Math.abs(dx) comparisons
  - Confirm minimizeActiveApp resets dragOffsetX and sets homeSwipe.currentIndex
- Bottom gesture bar does not switch apps:
  - Validate switchActiveApp requires openApps.length >= 2
  - Ensure delta direction is correctly passed
- Status drawer does not open:
  - Verify top-edge gesture threshold and drawerOpen binding
  - Confirm StatusBar toggles drawerOpen
- Notch dots do not reflect pane position:
  - Ensure homeSwipe.currentIndex drives dot width and color
  - Check notch visibility condition activeAppId === ""

**Section sources**
- [main.qml:209-268](file://ui/qml/main.qml#L209-L268)
- [main.qml:474-513](file://ui/qml/main.qml#L474-L513)
- [main.qml:515-551](file://ui/qml/main.qml#L515-L551)
- [main.qml:577-800](file://ui/qml/main.qml#L577-L800)
- [main.qml:360-410](file://ui/qml/main.qml#L360-L410)

## Conclusion
The Prime Shell navigation system delivers a Harmattan-inspired three-pane experience with robust multitasking gestures. The combination of activeAppId/lastAppId state, minimizeActiveApp/switchActiveApp functions, and adaptive fitScreen/uiScale ensures smooth transitions and responsive layouts across devices. EventsView, LauncherView, and SwitcherView collaborate through well-defined signals and properties, while the active app layer and status drawer provide intuitive access to Open Applications and system controls.

[No sources needed since this section summarizes without analyzing specific files]