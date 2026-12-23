# Gesture Handling

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [PrimeAssistantPopup.qml](file://ui/qml/components/PrimeAssistantPopup.qml)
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
This document explains the gesture handling system that powers intuitive touch interactions across the Prime Shell. It covers:
- Edge-swipe gestures to access Open Applications from within an active app
- Bottom gesture bar swipes for switching between open apps
- Top-edge pull-down to open the status menu
- Press-and-hold on the neon-green notch to summon Prime Assistant
- Threshold calculations, drag offset tracking, and directional sensitivity
- Smooth animations using NumberAnimation with easing types such as Easing.OutCubic
- Coordination between gestures and the active app layer’s opacity and scale transformations
- Performance optimization techniques for responsive gesture recognition in embedded environments

## Project Structure
The gesture system is implemented primarily in the main shell QML file, with shared theme constants and a dedicated assistant popup component. The key files are:
- ui/qml/main.qml: Shell layout, gesture layers, thresholds, animations, and state coordination
- ui/qml/theme/HarmattanTheme.qml: Shared geometry and threshold constants
- ui/qml/components/PrimeAssistantPopup.qml: Assistant UI invoked by press-and-hold

```mermaid
graph TB
A["Shell Root<br/>main.qml"] --> B["Active App Layer<br/>MouseArea + dragOffsetX"]
A --> C["Bottom Gesture Bar<br/>MouseArea"]
A --> D["Top Edge Pull-Down<br/>MouseArea"]
A --> E["Neon Notch<br/>pressAndHold"]
A --> F["Status Menu Drawer<br/>height animation"]
A --> G["Theme Constants<br/>HarmattanTheme.edgeSwipeThreshold"]
E --> H["Prime Assistant Popup<br/>PrimeAssistantPopup.qml"]
```

**Diagram sources**
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [main.qml:415-575](file://ui/qml/main.qml#L415-L575)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

**Section sources**
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [main.qml:415-575](file://ui/qml/main.qml#L415-L575)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

## Core Components
- Active App Layer MouseArea: Detects horizontal drags inside the active app, tracks dragOffsetX, and decides whether to minimize the app or snap back.
- Bottom Gesture Bar MouseArea: Detects horizontal swipes at the bottom to switch between open apps.
- Top Edge Pull-Down MouseArea: Detects vertical pull-down from the top edge to open the status menu drawer.
- Neon Notch pressAndHold: Triggers Prime Assistant when held for a short interval.
- Theme Constants: Centralized threshold values like HarmattanTheme.edgeSwipeThreshold.
- Animations: NumberAnimation with Easing.OutCubic for smooth transitions of dragOffsetX, opacity, scale, and drawer height.

Key behaviors:
- Drag offset tracking updates activeAppLayer.x via dragOffsetX.
- Threshold-based decisions trigger actions (minimize, switch app, open/close status menu).
- Opacity and scale transform the active app during drag to provide visual feedback.
- Reduce motion setting adjusts animation durations for accessibility.

**Section sources**
- [main.qml:415-575](file://ui/qml/main.qml#L415-L575)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)

## Architecture Overview
The shell composes multiple gesture layers over the active app content. Each layer uses MouseArea to capture input, compute deltas, and update shell state. State changes drive animations and UI transitions.

```mermaid
sequenceDiagram
participant User as "User"
participant AppLayer as "Active App Layer MouseArea"
participant Shell as "Shell Root (main.qml)"
participant Drawer as "Status Menu Drawer"
participant Assistant as "Prime Assistant Popup"
User->>AppLayer : Horizontal drag inside app
AppLayer->>AppLayer : Track startX, startY, dx, dy
AppLayer->>AppLayer : Determine draggingHoriz and update dragOffsetX
AppLayer->>Shell : onReleased(dx, dy)
alt Threshold exceeded
Shell->>Shell : minimizeActiveApp()
Shell->>Shell : homeSwipe.currentIndex = 2
else Snap back
Shell->>AppLayer : dragOffsetX = 0
end
User->>Drawer : Pull down from top edge
Drawer->>Shell : set drawerOpen = true
Shell->>Drawer : Animate height with Easing.OutCubic
User->>Assistant : Press and hold neon notch
Assistant->>Shell : openAndSpeak()
Shell->>Assistant : Show popup and speak
```

**Diagram sources**
- [main.qml:475-513](file://ui/qml/main.qml#L475-L513)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)

## Detailed Component Analysis

### Active App Layer Gesture Detection
The active app layer provides an interactive drag experience:
- Directional sensitivity: Horizontal drag is recognized when horizontal delta exceeds both a fixed threshold and a ratio relative to vertical delta.
- Drag offset tracking: Updates dragOffsetX proportionally to user movement, clamped by a factor for natural feel.
- Threshold calculation: On release, if horizontal delta exceeds a scaled threshold and is dominant over vertical movement, the app minimizes; otherwise it snaps back.
- Visual feedback: Opacity and scale decrease as drag grows, radius increases slightly, and a contextual cue appears beyond a small offset.

```mermaid
flowchart TD
Start(["onPressed"]) --> RecordStart["Record startX, startY"]
RecordStart --> PositionChanged{"onPositionChanged"}
PositionChanged --> ComputeDelta["dx = x - startX<br/>dy = y - startY"]
ComputeDelta --> DirectionCheck{"Horizontal dominant?<br/>|dx| > 18 AND |dx| > |dy|*1.25"}
DirectionCheck --> |Yes| SetDragging["draggingHoriz = true"]
DirectionCheck --> |No| NoDrag["Ignore"]
SetDragging --> UpdateOffset["dragOffsetX = dx * 0.85"]
UpdateOffset --> Released{"onReleased"}
Released --> ThresholdCheck{"|dx| > threshold*1.75 AND |dx| > |dy|*1.15?"}
ThresholdCheck --> |Yes| Minimize["minimizeActiveApp()<br/>homeSwipe.currentIndex = 2"]
ThresholdCheck --> |No| Reset["dragOffsetX = 0"]
Minimize --> End(["Done"])
Reset --> End
```

**Diagram sources**
- [main.qml:475-513](file://ui/qml/main.qml#L475-L513)

**Section sources**
- [main.qml:415-575](file://ui/qml/main.qml#L415-L575)

### Bottom Gesture Bar Swipe for App Switching
The bottom gesture bar captures horizontal swipes to switch between open apps:
- Records start X position on press.
- On release, computes delta and compares against a fixed threshold.
- Calls shell function to switch to next or previous app based on swipe direction.
- Provides visual feedback via a pill color change while pressed.

```mermaid
sequenceDiagram
participant User as "User"
participant Bar as "Bottom Gesture Bar MouseArea"
participant Shell as "Shell Root"
User->>Bar : Press
Bar->>Bar : startX = mouse.x
User->>Bar : Release
Bar->>Bar : dx = mouse.x - startX
alt |dx| > 36
Bar->>Shell : switchActiveApp(direction)
Shell->>Shell : Update activeAppId and lastAppId
Shell->>Shell : Reset dragOffsetX
Shell->>Shell : Show hint toast
else
Bar->>Bar : No action
end
```

**Diagram sources**
- [main.qml:515-551](file://ui/qml/main.qml#L515-L551)

**Section sources**
- [main.qml:515-551](file://ui/qml/main.qml#L515-L551)

### Top-Edge Pull-Down for Status Menu
A thin strip at the top edge detects downward pulls:
- Records startY on press.
- On position change, if vertical delta exceeds a threshold, opens the status menu by toggling drawerOpen.
- The status menu drawer animates its height with Easing.OutCubic.

```mermaid
sequenceDiagram
participant User as "User"
participant TopStrip as "Top Edge MouseArea"
participant Shell as "Shell Root"
participant Drawer as "Status Menu Drawer"
User->>TopStrip : Press
TopStrip->>TopStrip : startY = mouse.y
User->>TopStrip : Move down
TopStrip->>TopStrip : Check mouse.y - startY > 22
alt Exceeded
TopStrip->>Shell : drawerOpen = true
Shell->>Drawer : Animate height with Easing.OutCubic
else
TopStrip->>TopStrip : Ignore
end
```

**Diagram sources**
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)

**Section sources**
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)

### Press-and-Hold on Neon Notch to Summon Prime Assistant
The neon-green notch supports press-and-hold to invoke the assistant:
- Short press-and-hold interval triggers assistant popup.
- Scale animations provide tactile feedback on press/release/cancel.
- Assistant popup coordinates with shell state for firewall mode, Wi-Fi, and voice output.

```mermaid
sequenceDiagram
participant User as "User"
participant Notch as "Neon Notch MouseArea"
participant Shell as "Shell Root"
participant Assistant as "PrimeAssistantPopup"
User->>Notch : Press
Notch->>Notch : notch.scale = 0.94
User->>Notch : Hold
Notch->>Notch : pressAndHoldInterval reached
Notch->>Notch : notch.scale = 1.0
Notch->>Assistant : openAndSpeak()
Assistant->>Shell : Request firewall/Wi-Fi/app/speak
Shell->>Assistant : Provide context and respond
```

**Diagram sources**
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

**Section sources**
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

### Threshold Calculations and Directional Sensitivity
- Horizontal drag recognition requires both absolute and relative thresholds:
  - Absolute horizontal threshold: 18 pixels
  - Relative dominance: horizontal delta must exceed vertical delta multiplied by 1.25
- Release threshold for minimizing the app:
  - Horizontal delta must exceed HarmattanTheme.edgeSwipeThreshold scaled by 1.75
  - Horizontal delta must dominate vertical delta by a factor of 1.15
- Bottom bar swipe threshold:
  - Fixed threshold of 36 pixels
- Top edge pull-down threshold:
  - Vertical delta must exceed 22 pixels

These thresholds ensure gestures are intentional and reduce accidental triggers.

**Section sources**
- [main.qml:491-513](file://ui/qml/main.qml#L491-L513)
- [main.qml:543-551](file://ui/qml/main.qml#L543-L551)
- [main.qml:586-594](file://ui/qml/main.qml#L586-L594)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)

### Smooth Animations with NumberAnimation and Easing
- Active app layer properties animate smoothly:
  - dragOffsetX: OutCubic easing, duration depends on reduceMotion
  - opacity: Linear easing, duration depends on reduceMotion
  - scale: OutCubic easing, duration depends on reduceMotion
- Status menu drawer height animates with OutCubic easing.
- Reducing motion shortens durations for accessibility.

```mermaid
classDiagram
class ActiveAppLayer {
+real dragOffsetX
+Behavior on dragOffsetX
+Behavior on opacity
+Behavior on scale
}
class StatusMenuDrawer {
+real height
+Behavior on height
}
class ThemeConstants {
+int edgeSwipeThreshold
}
ActiveAppLayer --> ThemeConstants : "uses threshold"
StatusMenuDrawer --> ActiveAppLayer : "animates alongside"
```

**Diagram sources**
- [main.qml:422-428](file://ui/qml/main.qml#L422-L428)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)

**Section sources**
- [main.qml:422-428](file://ui/qml/main.qml#L422-L428)
- [main.qml:597-606](file://ui/qml/main.qml#L597-L606)

### Coordination with Active App Layer Transformations
During drag:
- x position follows dragOffsetX
- opacity decreases as drag grows, bounded by a minimum
- scale decreases as drag grows, bounded by a minimum
- radius increases slightly for visual depth
- A contextual cue becomes visible after a small drag threshold

These transformations provide immediate feedback and reinforce the gesture’s intent.

**Section sources**
- [main.qml:415-475](file://ui/qml/main.qml#L415-L475)

## Dependency Analysis
Gesture components depend on:
- Theme constants for thresholds
- Shell root functions for state changes (minimize, switch, toggle drawer)
- Assistant popup for press-and-hold invocation
- Animations driven by NumberAnimation and easing types

```mermaid
graph LR
Theme["HarmattanTheme.edgeSwipeThreshold"] --> AppLayer["Active App Layer"]
AppLayer --> Shell["Shell Root Functions"]
BottomBar["Bottom Gesture Bar"] --> Shell
TopEdge["Top Edge Pull-Down"] --> Shell
Notch["Neon Notch"] --> Assistant["PrimeAssistantPopup"]
Shell --> Drawer["Status Menu Drawer"]
```

**Diagram sources**
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)
- [main.qml:415-575](file://ui/qml/main.qml#L415-L575)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:398-575](file://ui/qml/main.qml#L398-L575)
- [main.qml:577-606](file://ui/qml/main.qml#L577-L606)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

## Performance Considerations
To ensure responsive gesture recognition in embedded environments:
- Use minimal computations in onPositionChanged:
  - Avoid heavy operations; only compute deltas and flags
  - Debounce frequent updates if necessary
- Keep thresholds tuned to device DPI and screen size:
  - Adjust HarmattanTheme.edgeSwipeThreshold per device profile
- Prefer property bindings and Behavior-driven animations:
  - Let QtQuick handle interpolation efficiently
- Respect reduceMotion:
  - Shorten animation durations to improve perceived responsiveness
- Limit z-order and clipping:
  - Only enable clip where needed to avoid extra rasterization
- Reuse components and avoid recreating MouseAreas:
  - Define once and bind properties dynamically

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
Common issues and resolutions:
- Gestures not triggering:
  - Verify thresholds in HarmattanTheme.edgeSwipeThreshold and local thresholds in MouseArea handlers
  - Ensure propagateComposedEvents is set where nested MouseAreas exist
- Drift or snapping behavior:
  - Check dragOffsetX reset paths in onReleased and onCanceled
  - Confirm threshold comparisons include both absolute and relative checks
- Status menu not opening:
  - Validate vertical delta threshold and drawerOpen binding
  - Ensure Behavior on height is present and easing is configured
- Assistant not invoking:
  - Confirm pressAndHoldInterval and onPressAndHold handler
  - Verify openAndSpeak method exists in PrimeAssistantPopup

**Section sources**
- [main.qml:491-513](file://ui/qml/main.qml#L491-L513)
- [main.qml:577-594](file://ui/qml/main.qml#L577-L594)
- [main.qml:398-410](file://ui/qml/main.qml#L398-L410)
- [HarmattanTheme.qml:31](file://ui/qml/theme/HarmattanTheme.qml#L31)
- [PrimeAssistantPopup.qml:703-733](file://ui/qml/components/PrimeAssistantPopup.qml#L703-L733)

## Conclusion
The gesture handling system in the Prime Shell combines precise threshold detection, drag offset tracking, and fluid animations to deliver intuitive interactions. By centralizing thresholds in the theme, coordinating state through the shell root, and leveraging NumberAnimation with easing, the system achieves responsive and accessible gestures suitable for embedded devices. Fine-tuning thresholds and respecting reduceMotion ensures consistent performance across devices.

[No sources needed since this section summarizes without analyzing specific files]