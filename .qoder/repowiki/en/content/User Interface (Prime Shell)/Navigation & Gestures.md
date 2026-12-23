# Navigation & Gestures

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [EventsView.qml](file://ui/qml/components/EventsView.qml)
- [LauncherView.qml](file://ui/qml/components/LauncherView.qml)
- [SwitcherView.qml](file://ui/qml/components/SwitcherView.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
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
This document explains Prime Shell’s navigation system and gesture handling with a focus on:
- Edge-swipe multitasking (horizontal swipe detection, thresholds, smooth animations)
- The three-pane home pattern: Events feed, Applications Launcher grid, Open Applications switcher
- Bottom gesture bar for app switching and touch event propagation
- Pull-down status menu, drawer animations, and responsive behavior across orientations
- Practical guidance for adding custom gestures, modifying swipe thresholds, and integrating new navigation patterns

The implementation is built in QML using Qt Quick components such as SwipeView, MouseArea, GridView, and NumberAnimation.

## Project Structure
Prime Shell’s UI is organized around a main application window that composes the shell layers and delegates to reusable components:
- main.qml orchestrates the shell, state, and gesture routing
- HarmattanTheme.qml provides global geometry and colors including the edge swipe threshold
- EventsView.qml renders the left pane (events feed)
- LauncherView.qml renders the center pane (app grid)
- SwitcherView.qml renders the right pane (open apps)
- StatusBar.qml provides the top bar and pull-down trigger

```mermaid
graph TB
A["main.qml<br/>Shell root"] --> B["HarmattanTheme.qml<br/>Global theme + edgeSwipeThreshold"]
A --> C["StatusBar.qml<br/>Top bar + pull-down"]
A --> D["SwipeView<br/>Home panes"]
D --> E["EventsView.qml<br/>Left pane"]
D --> F["LauncherView.qml<br/>Center pane"]
D --> G["SwitcherView.qml<br/>Right pane"]
A --> H["Active App Layer<br/>Edge swipe + bottom bar"]
A --> I["Status Menu Drawer<br/>Pull-down overlay"]
```

**Diagram sources**
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [HarmattanTheme.qml:27-32](file://ui/qml/theme/HarmattanTheme.qml#L27-L32)
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)

**Section sources**
- [main.qml:1-1214](file://ui/qml/main.qml#L1-L1214)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Core Components
- Three-pane home via SwipeView:
  - Left: Events feed (swipe-to-dismiss notifications)
  - Center: Application launcher grid
  - Right: Open applications switcher (live cards, pinch zoom)
- Active app layer with edge-swipe to minimize and return to Open Applications
- Bottom gesture bar for switching between open apps
- Status menu drawer pulled down from the top edge or status bar

Key behaviors:
- Horizontal swipe inside an active app triggers a smooth transition to Open Applications
- Thresholds are defined centrally in the theme and used by the active app layer
- Animations use NumberAnimation with easing and respect reduceMotion settings

**Section sources**
- [main.qml:317-342](file://ui/qml/main.qml#L317-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [HarmattanTheme.qml:27-32](file://ui/qml/theme/HarmattanTheme.qml#L27-L32)

## Architecture Overview
The shell uses a layered approach:
- Top: StatusBar with pull-down gesture
- Middle: SwipeView hosting three panes
- Overlay: ActiveAppLayer with drag-based edge swipe and bottom gesture bar
- Overlay: Status menu drawer with quick tiles, sliders, firewall controls, and latest events

```mermaid
sequenceDiagram
participant User as "User"
participant Bar as "StatusBar"
participant Root as "main.qml"
participant Drawer as "Status Menu"
participant Home as "SwipeView"
participant Apps as "ActiveAppLayer"
User->>Bar : Drag down from top edge
Bar->>Root : toggleDrawer()
Root->>Drawer : set height > 0 (animated)
Note over Drawer : Quick tiles, brightness/volume, firewall modes
User->>Apps : Horizontal swipe inside app
Apps->>Root : minimizeActiveApp()
Root->>Home : currentIndex = 2 (Open Applications)
Note over Apps : Smooth dragOffsetX animation + opacity/scale transitions
```

**Diagram sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [main.qml:115-133](file://ui/qml/main.qml#L115-L133)
- [main.qml:236-242](file://ui/qml/main.qml#L236-L242)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)

## Detailed Component Analysis

### Edge-Swipe Multitasking (Horizontal Swipe Detection, Thresholds, Animations)
- Detection:
  - MouseArea tracks start position and computes horizontal delta
  - Horizontal movement is recognized when dx exceeds a small threshold and dominates dy
- Thresholds:
  - Centralized in HarmattanTheme.edgeSwipeThreshold
  - Release condition multiplies the threshold to avoid accidental dismissals
- Animations:
  - Behavior on dragOffsetX, opacity, and scale provide smooth transitions
  - Reduce motion mode shortens durations

```mermaid
flowchart TD
Start(["onPressed"]) --> Track["Track startX/startY"]
Track --> Move{"onPositionChanged"}
Move --> |dx > threshold and dominant| Drag["Set dragOffsetX proportional to dx"]
Move --> |not horizontal| NoDrag["Ignore"]
Drag --> Release{"onReleased"}
Release --> |abs(dx) > threshold*1.75| Minimize["minimizeActiveApp()"]
Release --> |else| Reset["Reset dragOffsetX to 0"]
NoDrag --> End(["Idle"])
Minimize --> End
Reset --> End
```

**Diagram sources**
- [main.qml:458-497](file://ui/qml/main.qml#L458-L497)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)

**Section sources**
- [main.qml:458-497](file://ui/qml/main.qml#L458-L497)
- [HarmattanTheme.qml:27-32](file://ui/qml/theme/HarmattanTheme.qml#L27-L32)

### Three-Pane Navigation Pattern
- Events feed (left):
  - ListView of events with swipe-to-dismiss
  - Shows weather-like header and firewall stats
- Applications Launcher (center):
  - GridView with 4-column layout
  - Clicking an icon launches the app and adds it to openApps
- Open Applications (right):
  - Live cards with optional camera viewfinder, browser mini-screen, terminal preview
  - Pinch to zoom between 2x2 and 3x3 layouts
  - Long press reveals close badge; tap to focus/close

```mermaid
classDiagram
class EventsView {
+property var events
+signal eventDismissed(index)
}
class LauncherView {
+signal openApp(id,name,sub,color)
+property var appList
}
class SwitcherView {
+property var apps
+signal focusApp(id)
+signal closeApp(id)
+function setZoom(out)
}
class main_qml {
+property var openApps
+function launchApp(...)
+function closeOpenApp(id)
}
main_qml --> EventsView : "provides events"
main_qml --> LauncherView : "receives openApp"
main_qml --> SwitcherView : "provides apps, receives focus/close"
```

**Diagram sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [main.qml:191-285](file://ui/qml/main.qml#L191-L285)

**Section sources**
- [EventsView.qml:1-183](file://ui/qml/components/EventsView.qml#L1-L183)
- [LauncherView.qml:1-90](file://ui/qml/components/LauncherView.qml#L1-L90)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)
- [main.qml:317-342](file://ui/qml/main.qml#L317-L342)

### Bottom Gesture Bar for App Switching
- Visual pill at the bottom of the active app layer
- Horizontal swipe within this area switches between open apps
- Uses a simple threshold to decide direction and calls switchActiveApp(delta)

```mermaid
sequenceDiagram
participant User as "User"
participant Bar as "bottomSwitchBar"
participant Root as "main.qml"
participant Apps as "openApps"
User->>Bar : Press and release horizontally
Bar->>Root : switchActiveApp(+/-1)
Root->>Apps : compute next index
Root->>Root : update activeAppId, lastAppId
Root->>Root : show toast hint with target name
```

**Diagram sources**
- [main.qml:499-535](file://ui/qml/main.qml#L499-L535)
- [main.qml:244-262](file://ui/qml/main.qml#L244-L262)

**Section sources**
- [main.qml:499-535](file://ui/qml/main.qml#L499-L535)
- [main.qml:244-262](file://ui/qml/main.qml#L244-L262)

### Touch Event Propagation and Conflict Resolution
- propagateComposedEvents is used in key areas to allow nested interactions without blocking parent handlers
- Horizontal vs vertical discrimination prevents conflicts between scrolling lists and edge swipes
- Thresholds ensure only intentional gestures trigger navigation actions

Key locations:
- Active app layer MouseArea sets propagateComposedEvents and distinguishes horizontal drags
- Status menu swipe area uses propagateComposedEvents to allow underlying content to receive initial events
- Latest event row in status menu uses its own MouseArea for swipe-to-clear

**Section sources**
- [main.qml:458-497](file://ui/qml/main.qml#L458-L497)
- [main.qml:561-578](file://ui/qml/main.qml#L561-L578)
- [main.qml:826-840](file://ui/qml/main.qml#L826-L840)

### Pull-Down Status Menu and Drawer Animations
- Triggered by dragging down from the top edge or from the status bar
- Drawer height animates with easing; contains quick tiles, brightness/volume sliders, firewall mode buttons, and latest event
- Swipe up at the bottom of the drawer closes it

```mermaid
flowchart TD
Start(["Touch at top edge"]) --> Detect["Detect vertical drag > threshold"]
Detect --> |Yes| Open["Set drawerOpen = true"]
Detect --> |No| Ignore["Ignore"]
Open --> Content["Render quick tiles, sliders, firewall"]
Content --> Close{"Swipe up at bottom?"}
Close --> |Yes| CloseDrawer["drawerOpen = false"]
Close --> |No| Stay["Keep open"]
```

**Diagram sources**
- [main.qml:561-578](file://ui/qml/main.qml#L561-L578)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)

**Section sources**
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)

### Responsive Behavior Across Screen Orientations
- fitScreen scales the entire shell based on window width/height to keep content readable
- Grid cells adapt to available width; cellWidth is computed from container width
- Reducing motion affects animation durations globally

Practical notes:
- Use uiScale to maintain consistent proportions on smaller screens
- Ensure gesture thresholds remain usable after scaling

**Section sources**
- [main.qml:229-234](file://ui/qml/main.qml#L229-L234)
- [LauncherView.qml:50-59](file://ui/qml/components/LauncherView.qml#L50-L59)
- [main.qml:406-412](file://ui/qml/main.qml#L406-L412)

## Dependency Analysis
- main.qml depends on:
  - HarmattanTheme for geometry and thresholds
  - StatusBar for pull-down trigger
  - EventsView, LauncherView, SwitcherView for panes
  - ActiveAppLayer for edge swipe and bottom bar
  - Status menu drawer for quick controls
- SwitcherView depends on MediaDevices/Camera for live camera card
- EventsView emits eventDismissed to update the central eventFeed

```mermaid
graph LR
Theme["HarmattanTheme.qml"] --> Main["main.qml"]
StatusBar["StatusBar.qml"] --> Main
Events["EventsView.qml"] --> Main
Launcher["LauncherView.qml"] --> Main
Switcher["SwitcherView.qml"] --> Main
Main --> Drawer["Status Menu Drawer"]
Main --> Active["ActiveAppLayer"]
Switcher --> Camera["MediaDevices/Camera"]
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:301-342](file://ui/qml/main.qml#L301-L342)
- [main.qml:396-559](file://ui/qml/main.qml#L396-L559)
- [main.qml:561-869](file://ui/qml/main.qml#L561-L869)
- [SwitcherView.qml:31-43](file://ui/qml/components/SwitcherView.qml#L31-L43)

**Section sources**
- [main.qml:1-1214](file://ui/qml/main.qml#L1-L1214)
- [SwitcherView.qml:1-381](file://ui/qml/components/SwitcherView.qml#L1-L381)

## Performance Considerations
- Animations:
  - NumberAnimation durations are reduced when reduceMotion is enabled
  - Avoid heavy per-frame computations inside MouseArea handlers
- Rendering:
  - GridView clipping reduces offscreen work
  - Reuse shared camera session in SwitcherView to prevent flicker
- State updates:
  - Keep eventFeed and openApps arrays minimal; slice before mutating to avoid unnecessary reflows

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Edge swipe does not trigger:
  - Verify threshold in HarmattanTheme.edgeSwipeThreshold
  - Ensure horizontal dominance check passes
- Status menu does not open:
  - Confirm status bar MouseArea drag threshold and propagateComposedEvents
- Bottom bar swipe does nothing:
  - Check threshold constant and that bottomBarEnabled is true
- Notifications do not dismiss:
  - Ensure swipe distance exceeds the dismissal threshold in EventsView

**Section sources**
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)
- [main.qml:458-497](file://ui/qml/main.qml#L458-L497)
- [main.qml:561-578](file://ui/qml/main.qml#L561-L578)
- [main.qml:499-535](file://ui/qml/main.qml#L499-L535)
- [EventsView.qml:160-178](file://ui/qml/components/EventsView.qml#L160-L178)

## Conclusion
Prime Shell’s navigation combines a classic three-pane home with modern edge-swipe multitasking. Thresholds are centralized, animations are smooth and accessible, and gesture conflict resolution ensures reliable interactions. The status menu and bottom gesture bar complete the interaction model, while responsive scaling keeps everything usable across devices.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### How-To: Add Custom Gestures
- Define a dedicated MouseArea with clear thresholds and directional checks
- Use propagateComposedEvents where necessary to avoid conflicts
- Update root properties or emit signals to coordinate with other components

Example references:
- Horizontal swipe detection and threshold usage
- Status menu pull-down gesture
- Bottom bar horizontal swipe

**Section sources**
- [main.qml:458-497](file://ui/qml/main.qml#L458-L497)
- [main.qml:561-578](file://ui/qml/main.qml#L561-L578)
- [main.qml:499-535](file://ui/qml/main.qml#L499-L535)

### How-To: Modify Swipe Thresholds
- Change HarmattanTheme.edgeSwipeThreshold to adjust the base threshold
- Adjust multiplier constants in release conditions if needed

**Section sources**
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)
- [main.qml:486-493](file://ui/qml/main.qml#L486-L493)

### How-To: Integrate New Navigation Patterns
- Extend SwipeView with additional panes and wire signals to main.qml
- Add new components under components/ and reference them in main.qml
- Ensure responsive behavior by adapting cell sizes and thresholds

**Section sources**
- [main.qml:317-342](file://ui/qml/main.qml#L317-L342)
- [LauncherView.qml:50-59](file://ui/qml/components/LauncherView.qml#L50-L59)