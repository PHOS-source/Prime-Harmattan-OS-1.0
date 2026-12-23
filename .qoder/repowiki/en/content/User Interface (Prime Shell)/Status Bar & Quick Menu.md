# Status Bar & Quick Menu

<cite>
**Referenced Files in This Document**
- [main.qml](file://ui/qml/main.qml)
- [StatusBar.qml](file://ui/qml/components/StatusBar.qml)
- [FirewallPanel.qml](file://ui/qml/components/FirewallPanel.qml)
- [SettingsApp.qml](file://ui/qml/apps/SettingsApp.qml)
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
This document explains the status bar and pull-down quick access menu in Prime Harmattan OS. It covers:
- The top status bar with signal, network label, firewall mode pill, battery icon, and clock.
- The pull-down status menu containing quick tiles for Wi-Fi, Mobile data, Silent mode, Airplane mode, Bluetooth, Hotspot, Rotate lock, and Battery saver.
- Brightness and volume sliders.
- Firewall mode controls: Strict, Balanced, Audit, Panic.
- Real-time firewall status display, blocked packet counters, and live system notifications.
- System controls such as Power off and Close.
- Customization options for quick tile layout, status bar appearance, and integration with system services.
- Accessibility features, keyboard navigation considerations, and touch target sizing for mobile devices.

## Project Structure
The status bar and quick menu are implemented in QML under the UI layer:
- `ui/qml/main.qml` hosts the shell, status menu state, quick tiles model, brightness/volume sliders, firewall mode buttons, latest events, and event feed integration.
- `ui/qml/components/StatusBar.qml` renders the thin top bar and exposes a toggle signal to open the drawer.
- `ui/qml/components/FirewallPanel.qml` provides the full firewall panel used by the app launcher.
- `ui/qml/apps/SettingsApp.qml` exposes accessibility and personalization settings that influence the shell and status menu behavior.

```mermaid
graph TB
A["main.qml<br/>Shell, state, quick tiles, sliders, firewall buttons, events"] --> B["StatusBar.qml<br/>Top bar, firewall pill, clock, toggleDrawer()"]
A --> C["FirewallPanel.qml<br/>Full firewall panel, request list, company blocks"]
A --> D["SettingsApp.qml<br/>Accessibility, theme, font scale, contrast, motion"]
B --> |"onToggleDrawer"| A
A --> |"firewallMode, blockedPacketsCount, blockedDnsCount, wifiOn"| B
A --> |"requests, encryptionOn"| C
A --> |"eventFeed, dismissEvent(i)"| A
```

**Diagram sources**
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [SettingsApp.qml:859-887](file://ui/qml/apps/SettingsApp.qml#L859-L887)

**Section sources**
- [main.qml:1-1214](file://ui/qml/main.qml#L1-L1214)
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)
- [SettingsApp.qml:859-887](file://ui/qml/apps/SettingsApp.qml#L859-L887)

## Core Components
- Status bar: Displays signal bars, “Prime Net” label, firewall mode pill, battery icon, and a live clock. It emits a `toggleDrawer()` signal when tapped or dragged down.
- Pull-down status menu: Contains:
  - Quick tiles grid (Wi-Fi, Mobile data, Silent, Airplane, Bluetooth, Hotspot, Rotate lock, Battery saver).
  - Brightness slider.
  - Volume slider.
  - Firewall mode buttons (Strict, Balanced, Audit, Panic).
  - Power off and Close buttons.
  - Latest notification row with swipe-to-clear.
- Firewall panel: Full-screen view showing mode selection, pending requests, allow/block actions, and blocked companies toggles.
- Shell state: Holds `drawerOpen`, `firewallMode`, `blockedPacketsCount`, `blockedDnsCount`, `wifiOn`, `eventFeed`, and helper functions for adding and answering firewall requests.

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

## Architecture Overview
The status bar is a thin component at the top of the shell. Tapping or dragging it opens the status menu overlay controlled by `drawerOpen`. The status menu contains quick tiles, sliders, firewall controls, and system actions. Firewall state and counters are centralized in the shell and propagated to the status bar and other components.

```mermaid
sequenceDiagram
participant User as "User"
participant StatusBar as "StatusBar.qml"
participant Shell as "main.qml"
participant Drawer as "Status Menu"
participant Firewall as "Firewall Panel"
User->>StatusBar : Tap or drag down
StatusBar-->>Shell : onToggleDrawer()
Shell->>Shell : drawerOpen = true
Shell->>Drawer : Render quick tiles, sliders, firewall buttons, events
User->>Drawer : Toggle Wi-Fi tile
Drawer->>Shell : Update quickTiles.active and root.wifiOn
User->>Drawer : Change firewall mode
Drawer->>Shell : Set root.firewallMode
Shell->>Shell : addFirewallRequest(...) / answerFirewallRequest(...)
Shell-->>StatusBar : Propagate firewallMode and blockedCount
Shell-->>Firewall : Pass requests and encryptionOn
```

**Diagram sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

## Detailed Component Analysis

### Status Bar
- Visual elements:
  - Signal bars using a Repeater over fixed heights.
  - Network label “Prime Net”.
  - Firewall mode pill showing current mode and accent color changes for panic mode.
  - Battery icon with a filled portion.
  - Clock updated every 15 seconds.
- Interaction:
  - MouseArea detects press, drag threshold, and release to emit `toggleDrawer()`.
- Data binding:
  - `firewallMode` and `blockedCount` are bound from the shell.

```mermaid
flowchart TD
Start(["Mouse pressed"]) --> CheckDrag{"Dragged > 14px?"}
CheckDrag --> |Yes| Emit["Emit toggleDrawer()"]
CheckDrag --> |No| Release{"Released without drag?"}
Release --> |Yes| Emit
Release --> |No| End(["No action"])
Emit --> End
```

**Diagram sources**
- [StatusBar.qml:105-121](file://ui/qml/components/StatusBar.qml#L105-L121)

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)

### Pull-Down Status Menu
- Quick tiles:
  - Defined in a ListModel with labels and glyphs.
  - Grid layout with four columns; each tile shows glyph, label, and active state.
  - Clicking a tile toggles its active state; Wi-Fi also updates `root.wifiOn`.
- Sliders:
  - Brightness slider ranges from 20 to 100 with percentage text.
  - Volume slider ranges from 0 to 100 with percentage text.
- Firewall controls:
  - Buttons for Strict, Balanced, Audit, Panic.
  - Highlighted button reflects current `root.firewallMode`.
- System controls:
  - Power off triggers shutdown animation and closes the drawer.
  - Close simply closes the drawer.
- Latest events:
  - Shows the first event title and body.
  - Swipe right to clear via `dismissEvent(0)`.

```mermaid
flowchart TD
Open(["drawerOpen = true"]) --> Tiles["Render quick tiles grid"]
Tiles --> Sliders["Render brightness and volume sliders"]
Sliders --> FWButtons["Render firewall mode buttons"]
FWButtons --> Actions["Render Power off and Close"]
Actions --> Events["Render latest event row"]
Events --> CloseGesture["Swipe up to close"]
```

**Diagram sources**
- [main.qml:591-601](file://ui/qml/main.qml#L591-L601)
- [main.qml:640-685](file://ui/qml/main.qml#L640-L685)
- [main.qml:687-735](file://ui/qml/main.qml#L687-L735)
- [main.qml:737-786](file://ui/qml/main.qml#L737-L786)
- [main.qml:788-841](file://ui/qml/main.qml#L788-L841)
- [main.qml:844-869](file://ui/qml/main.qml#L844-L869)

**Section sources**
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)

### Firewall Mode Controls and Real-Time Status
- Modes:
  - Strict: Every DNS request and network packet asks the Prime Operator.
  - Balanced: Open apps, Messages, and Mail can send/receive; closed apps ask the operator.
  - Audit: Open apps allowed and logged; closed apps and Messages/Mail ask the operator.
  - Panic: All DNS requests and network packets blocked.
- Counters:
  - `blockedPacketsCount` increments when a request is blocked.
  - `blockedDnsCount` tracks DNS blocks.
  - Status bar displays combined count via `blockedCount`.
- Request lifecycle:
  - Apps call `addFirewallRequest(app, host, kind)` to create a pending request.
  - Status menu and Firewall panel show pending requests.
  - Answering a request updates status, policy, and event feed.

```mermaid
sequenceDiagram
participant App as "App"
participant Shell as "main.qml"
participant StatusMenu as "Status Menu"
participant FirewallPanel as "FirewallPanel"
participant EventFeed as "eventFeed"
App->>Shell : addFirewallRequest(app, host, kind)
Shell->>Shell : Determine status based on firewallMode
Shell->>Shell : Add request to firewallRequests
Shell->>EventFeed : Push firewall event
Shell-->>StatusMenu : Show pending request
Shell-->>FirewallPanel : Bind requests array
User->>StatusMenu : Allow/Block request
StatusMenu->>Shell : answerFirewallRequest(id, allow)
Shell->>Shell : Update request status and blockedPacketsCount
Shell->>EventFeed : Push allow/block event
```

**Diagram sources**
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

**Section sources**
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

### Live System Notifications
- The shell maintains an `eventFeed` array with entries including title, body, tag, and time.
- The status menu’s latest row shows the first event and supports swipe-right to clear via `dismissEvent(0)`.
- Firewall actions push new events into the feed.

```mermaid
flowchart TD
Action(["Firewall action or system event"]) --> Feed["Push to eventFeed"]
Feed --> Display["Latest row shows first event"]
Display --> Clear{"Swipe right > 80px?"}
Clear --> |Yes| Dismiss["dismissEvent(0)"]
Clear --> |No| Keep["Keep event visible"]
```

**Diagram sources**
- [main.qml:196-201](file://ui/qml/main.qml#L196-L201)
- [main.qml:108-113](file://ui/qml/main.qml#L108-L113)
- [main.qml:788-841](file://ui/qml/main.qml#L788-L841)

**Section sources**
- [main.qml:108-113](file://ui/qml/main.qml#L108-L113)
- [main.qml:196-201](file://ui/qml/main.qml#L196-L201)
- [main.qml:788-841](file://ui/qml/main.qml#L788-L841)

### Customization Options
- Quick tile layout:
  - The grid uses four columns; tiles are defined in a ListModel and rendered via Repeater.
  - Tile labels and glyphs can be extended by editing the ListModel.
- Status bar appearance:
  - Colors and sizes come from `HarmattanTheme`; the status bar height is set via `HarmattanTheme.statusBarHeight`.
  - Firewall pill colors change based on mode.
- Integration with system services:
  - Shell properties like `wifiOn`, `firewallMode`, `blockedPacketsCount`, and `blockedDnsCount` are shared across components.
  - Apps request network decisions through `addFirewallRequest`, which updates the UI and event feed.

**Section sources**
- [main.qml:591-601](file://ui/qml/main.qml#L591-L601)
- [main.qml:640-685](file://ui/qml/main.qml#L640-L685)
- [StatusBar.qml:7-8](file://ui/qml/components/StatusBar.qml#L7-L8)
- [StatusBar.qml:42-68](file://ui/qml/components/StatusBar.qml#L42-L68)
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)

### Accessibility Features
- Font scaling:
  - `fontScale` property influences text size across the shell.
- High contrast:
  - `highContrast` enables high-contrast text.
- Reduce motion:
  - `reduceMotion` reduces animations where applied.
- Always-on display:
  - `alwaysOnDisplay` toggles AOD behavior.
- Screen time monitoring:
  - `screenTimeAlerts` controls warnings and event feed entries.
- Color-blind assist:
  - Overlay tint adjusts per chosen mode.

These options are exposed in Settings and propagated to the shell.

**Section sources**
- [main.qml:50-75](file://ui/qml/main.qml#L50-L75)
- [main.qml:946-965](file://ui/qml/main.qml#L946-L965)
- [SettingsApp.qml:859-887](file://ui/qml/apps/SettingsApp.qml#L859-L887)

### Keyboard Navigation and Touch Target Sizing
- Keyboard navigation:
  - QML components use standard focus and tab order; ensure interactive elements have explicit focusable states where needed.
  - Buttons and sliders in the status menu are accessible via keyboard if focus is managed by the host application.
- Touch targets:
  - Quick tiles have a minimum height of 56 pixels and include a full-size MouseArea for reliable tapping.
  - Slider rows provide adequate spacing and labeled percentage text.
  - The preview HTML enforces minimum button heights and widths for touch-first hit targets; similar principles apply to QML controls.

Recommendations:
- Keep tile content centered and avoid small clickable areas inside tiles.
- Use consistent spacing around sliders and buttons.
- Provide visible focus indicators for keyboard users.

**Section sources**
- [main.qml:640-685](file://ui/qml/main.qml#L640-L685)
- [main.qml:687-735](file://ui/qml/main.qml#L687-L735)
- [preview/index.html:208-215](file://preview/index.html#L208-L215)

## Dependency Analysis
- Status bar depends on:
  - Theme (`HarmattanTheme`) for colors and height.
  - Shell properties (`firewallMode`, `blockedCount`).
- Status menu depends on:
  - Shell state (`drawerOpen`, `firewallMode`, `blockedPacketsCount`, `blockedDnsCount`, `wifiOn`, `eventFeed`).
  - Quick tiles model for rendering.
- Firewall panel depends on:
  - Shell-provided `requests` array and `encryptionOn`.
  - Signals to update mode and answer requests.

```mermaid
graph LR
Theme["HarmattanTheme"] --> StatusBar["StatusBar.qml"]
Shell["main.qml"] --> StatusBar
Shell --> StatusMenu["Status Menu"]
Shell --> FirewallPanel["FirewallPanel.qml"]
StatusMenu --> Shell
FirewallPanel --> Shell
```

**Diagram sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

**Section sources**
- [StatusBar.qml:1-123](file://ui/qml/components/StatusBar.qml#L1-L123)
- [main.qml:305-310](file://ui/qml/main.qml#L305-L310)
- [main.qml:581-869](file://ui/qml/main.qml#L581-L869)
- [FirewallPanel.qml:1-220](file://ui/qml/components/FirewallPanel.qml#L1-L220)

## Performance Considerations
- Avoid heavy computations in the status menu; keep quick tile toggles lightweight.
- Limit the number of visible events; the latest row only shows the first entry.
- Use efficient bindings for firewall mode and counters to prevent unnecessary re-renders.
- Consider debouncing slider updates if integrating with system services that may be expensive.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Status menu does not open:
  - Verify `drawerOpen` is toggled by `onToggleDrawer()` from the status bar.
  - Ensure the top gesture area is not blocked by another component.
- Firewall counters not updating:
  - Confirm `addFirewallRequest` and `answerFirewallRequest` are called.
  - Check that `blockedPacketsCount` increments on block actions.
- Latest event not clearing:
  - Ensure swipe distance exceeds the threshold and `dismissEvent(0)` is invoked.
- Accessibility issues:
  - Validate `fontScale`, `highContrast`, and `reduceMotion` are applied.
  - Confirm focus management for keyboard navigation.

**Section sources**
- [main.qml:108-113](file://ui/qml/main.qml#L108-L113)
- [main.qml:142-189](file://ui/qml/main.qml#L142-L189)
- [main.qml:788-841](file://ui/qml/main.qml#L788-L841)
- [main.qml:50-75](file://ui/qml/main.qml#L50-L75)

## Conclusion
The status bar and quick menu provide a cohesive control surface for connectivity, audio, brightness, firewall modes, and system actions. Real-time firewall status and counters are integrated into the shell and reflected across components. Customization options and accessibility features enhance usability across devices. Proper dependency management ensures consistent state between the status bar, status menu, and firewall panel.

[No sources needed since this section summarizes without analyzing specific files]