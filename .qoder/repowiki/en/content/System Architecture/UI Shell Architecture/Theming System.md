# Theming System

<cite>
**Referenced Files in This Document**
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [main.qml](file://ui/qml/main.qml)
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
This document explains the Harmattan theme system that provides consistent visual styling across the Prime Shell interface. It covers:
- The HarmattanTheme singleton that defines color schemes and geometry tokens
- The dynamic wallpaper system with wallpaperColor() and image fallbacks
- Theme mode switching between Light, Dark, and Auto modes with automatic time-based switching
- Personalization properties such as accentColor, fontScale, highContrast, and colorBlindMode
- Responsive design considerations for different screen sizes and orientations

## Project Structure
The theming system is implemented primarily in three QML files:
- ui/qml/theme/HarmattanTheme.qml: Centralized theme tokens (colors, typography colors, geometry)
- ui/qml/main.qml: Shell root that consumes theme tokens, manages wallpaper, theme mode, and personalization
- ui/qml/apps/SettingsApp.qml: User-facing settings to change wallpaper, accent color, theme mode, and accessibility options

```mermaid
graph TB
subgraph "Shell"
M["main.qml<br/>Root shell"]
end
subgraph "Theme"
T["HarmattanTheme.qml<br/>Singleton tokens"]
end
subgraph "Settings"
S["SettingsApp.qml<br/>Appearance & Theme"]
end
M --> T
S --> M
S --> T
```

**Diagram sources**
- [main.qml:1-30](file://ui/qml/main.qml#L1-L30)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:690-793](file://ui/qml/apps/SettingsApp.qml#L690-L793)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:1-30](file://ui/qml/main.qml#L1-L30)
- [SettingsApp.qml:690-793](file://ui/qml/apps/SettingsApp.qml#L690-L793)

## Core Components
- HarmattanTheme.qml: A QtObject singleton exposing read-only color tokens (backgrounds, borders, text), accent colors, and geometry values used throughout the UI.
- main.qml: Root ApplicationWindow that:
  - Computes shell background based on themeMode (Light/Dark/Auto)
  - Provides wallpaperColor(id) returning a solid color per wallpaper id
  - Provides wallpaperSource(id) resolving optional PNG assets
  - Exposes personalization properties (accentColor, wallpaperId, fontScale, highContrast, reduceMotion, haptics, clock24h, ownerMessage, lockClockStyle, notifPrivacy, autoLockSec, mediaVol, ringVol, alarmVol, notifVol, assistantVol, themeMode, iconSize, fontFamily, boldText, colorBlindMode)
  - Applies night-light overlay and color-blind assist overlay
- SettingsApp.qml: Appearance & Theme page where users select wallpapers, accent color, theme mode, font scale, icon size, font family, bold text, and color blind mode. Changes are propagated back to main.qml via signals.

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [main.qml:17-35](file://ui/qml/main.qml#L17-L35)
- [main.qml:56-79](file://ui/qml/main.qml#L56-L79)
- [main.qml:962-981](file://ui/qml/main.qml#L962-L981)
- [SettingsApp.qml:690-793](file://ui/qml/apps/SettingsApp.qml#L690-L793)

## Architecture Overview
The theme system follows a clear separation of concerns:
- Theme tokens live in a singleton for consistency
- Shell owns runtime state (themeMode, wallpaperId, personalization)
- Settings updates propagate changes to the shell, which re-renders UI accordingly

```mermaid
sequenceDiagram
participant U as "User"
participant S as "SettingsApp.qml"
participant R as "main.qml"
participant T as "HarmattanTheme.qml"
U->>S : Change wallpaper / accent / theme mode
S->>R : personalizationChanged(key, value)
R->>R : Update property (wallpaperId/accentColor/themeMode)
R->>T : Read tokens (bgPrimary, textPrimary, etc.)
R-->>U : UI updates (shell bg, wallpaper, overlays)
```

**Diagram sources**
- [SettingsApp.qml:740-793](file://ui/qml/apps/SettingsApp.qml#L740-L793)
- [main.qml:1151-1178](file://ui/qml/main.qml#L1151-L1178)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Detailed Component Analysis

### HarmattanTheme.qml — Color Scheme and Geometry Tokens
- Backgrounds: bgPrimary, bgSurface, bgCard, bgDrawer, borderSubtle
- Wallpaper gradients: bgWallpaperTop, bgWallpaperMid, bgWallpaperBot
- Accents: accentCyan, accentDeepBlue, accentShield, accentWarn, accentDanger
- Typography: textPrimary, textSecondary, textMuted
- Geometry: statusBarHeight, squircleRadius, cardRadius, edgeSwipeThreshold

These tokens are consumed by the shell and components to ensure consistent visuals.

```mermaid
classDiagram
class HarmattanTheme {
+color bgPrimary
+color bgSurface
+color bgCard
+color bgDrawer
+color borderSubtle
+color accentCyan
+color textPrimary
+color textMuted
+int statusBarHeight
+int squircleRadius
+int cardRadius
+int edgeSwipeThreshold
}
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

### Dynamic Wallpaper System
- wallpaperColor(id): Returns a solid color fallback per wallpaper id. Supported ids include midnight-ocean, forest-dusk, obsidian-grid, prime-globe, aurora-night, solar-dawn, plus a default.
- wallpaperSource(id): Resolves optional PNG assets for specific wallpapers (e.g., harmattan-bokeh, midnight-ocean, aurora-night, solar-dawn). If no asset exists, returns an empty string and only the solid color is shown.
- Wallpaper layer: A Rectangle uses wallpaperColor(wallpaperId) as its base color; an Image optionally overlays the resolved PNG when available.

```mermaid
flowchart TD
Start(["Select wallpaper"]) --> CheckAsset{"Has PNG asset?"}
CheckAsset --> |Yes| LoadImage["Load PNG from assets/wallpapers/<id>.png"]
CheckAsset --> |No| UseFallback["Use solid color from wallpaperColor(id)"]
LoadImage --> Composite["Composite over solid color"]
UseFallback --> Composite
Composite --> End(["Display wallpaper"])
```

**Diagram sources**
- [main.qml:21-35](file://ui/qml/main.qml#L21-L35)
- [main.qml:300-315](file://ui/qml/main.qml#L300-L315)

**Section sources**
- [main.qml:21-35](file://ui/qml/main.qml#L21-L35)
- [main.qml:300-315](file://ui/qml/main.qml#L300-L315)

### Theme Mode Switching (Light, Dark, Auto)
- themeMode property accepts "Light", "Dark", or "Auto".
- shellBg computes the shell background:
  - Light: light background
  - Dark: dark background from HarmattanTheme.bgPrimary
  - Auto: switches based on current hour (evening/night vs day)
- SettingsApp exposes buttons for Light, Dark, Auto; changes propagate to main.qml.

```mermaid
flowchart TD
A["themeMode = 'Light' | 'Dark' | 'Auto'"] --> B{"Which mode?"}
B --> |Light| C["shellBg = light color"]
B --> |Dark| D["shellBg = HarmattanTheme.bgPrimary"]
B --> |Auto| E{"Current hour >= 19 or < 7?"}
E --> |Yes| F["shellBg = HarmattanTheme.bgPrimary"]
E --> |No| G["shellBg = light color"]
```

**Diagram sources**
- [main.qml:17-20](file://ui/qml/main.qml#L17-L20)
- [SettingsApp.qml:766-773](file://ui/qml/apps/SettingsApp.qml#L766-L773)

**Section sources**
- [main.qml:17-20](file://ui/qml/main.qml#L17-L20)
- [SettingsApp.qml:766-773](file://ui/qml/apps/SettingsApp.qml#L766-L773)

### Personalization Properties
Key personalization properties exposed by main.qml and controlled from SettingsApp:
- accentColor: Applied to accents and highlights across the shell
- wallpaperId: Selected wallpaper id
- nightLight: Enables blue-light filter overlay
- fontScale: Adjusts UI scaling
- highContrast: Enhances contrast for readability
- reduceMotion: Reduces animation durations
- haptics: Touch feedback toggle
- bottomBarEnabled: Shows/hides bottom app-switch bar
- clock24h: Clock format
- ownerMessage: Lock screen message
- lockClockStyle: Lock screen clock style
- notifPrivacy: Notification privacy level
- autoLockSec: Auto-lock timeout
- mediaVol/ringVol/alarmVol/notifVol/assistantVol: Volume levels
- themeMode: Light/Dark/Auto
- iconSize: Icon sizing
- fontFamily/boldText: Typography customization
- colorBlindMode: None, Protanopia, Deuteranopia, Tritanopia (applies tinted overlay)

These are updated via personalizationChanged(key, val) in SettingsApp and applied in main.qml.

```mermaid
sequenceDiagram
participant S as "SettingsApp.qml"
participant R as "main.qml"
S->>R : personalizationChanged("accentColor", "#...")
R->>R : root.accentColor = value
S->>R : personalizationChanged("fontScale", 110)
R->>R : root.fontScale = value
S->>R : personalizationChanged("highContrast", true)
R->>R : root.highContrast = value
S->>R : personalizationChanged("colorBlindMode", "Protanopia")
R->>R : Apply color-blind overlay
```

**Diagram sources**
- [SettingsApp.qml:740-793](file://ui/qml/apps/SettingsApp.qml#L740-L793)
- [main.qml:1151-1178](file://ui/qml/main.qml#L1151-L1178)
- [main.qml:962-981](file://ui/qml/main.qml#L962-L981)

**Section sources**
- [main.qml:56-79](file://ui/qml/main.qml#L56-L79)
- [main.qml:1151-1178](file://ui/qml/main.qml#L1151-L1178)
- [SettingsApp.qml:740-793](file://ui/qml/apps/SettingsApp.qml#L740-L793)

### Responsive Design Considerations
- fitScreen(): Computes uiScale based on window width/height relative to a reference 1024x768, clamped to a minimum of 0.8.
- scaledRoot: Wraps content in a scaled Item using uiScale, ensuring the shell fits smaller screens while preserving layout proportions.
- Edge swipe threshold and gesture areas adapt to device dimensions through HarmattanTheme.edgeSwipeThreshold and MouseArea thresholds.

```mermaid
flowchart TD
W["Window width/height"] --> F["fitScreen() -> uiScale"]
F --> S["scaledRoot.scale = uiScale"]
S --> L["Layouts scale proportionally"]
L --> G["Gestures use thresholds from HarmattanTheme"]
```

**Diagram sources**
- [main.qml:235-240](file://ui/qml/main.qml#L235-L240)
- [main.qml:293-299](file://ui/qml/main.qml#L293-L299)
- [HarmattanTheme.qml:27-32](file://ui/qml/theme/HarmattanTheme.qml#L27-L32)

**Section sources**
- [main.qml:235-240](file://ui/qml/main.qml#L235-L240)
- [main.qml:293-299](file://ui/qml/main.qml#L293-L299)
- [HarmattanTheme.qml:27-32](file://ui/qml/theme/HarmattanTheme.qml#L27-L32)

## Dependency Analysis
- HarmattanTheme.qml is imported by main.qml and SettingsApp.qml to access theme tokens.
- main.qml imports theme and components modules and orchestrates wallpaper, theme mode, and personalization.
- SettingsApp.qml emits personalizationChanged signals that main.qml listens to update root properties.

```mermaid
graph LR
T["HarmattanTheme.qml"] --> M["main.qml"]
T --> S["SettingsApp.qml"]
S --> M
```

**Diagram sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [SettingsApp.qml:1-6](file://ui/qml/apps/SettingsApp.qml#L1-L6)
- [HarmattanTheme.qml:1-3](file://ui/qml/theme/HarmattanTheme.qml#L1-L3)

**Section sources**
- [main.qml:1-6](file://ui/qml/main.qml#L1-L6)
- [SettingsApp.qml:1-6](file://ui/qml/apps/SettingsApp.qml#L1-L6)
- [HarmattanTheme.qml:1-3](file://ui/qml/theme/HarmattanTheme.qml#L1-L3)

## Performance Considerations
- Wallpaper images are loaded asynchronously and only displayed when ready to avoid blocking the UI.
- Night-light and color-blind overlays use opacity and visible bindings to minimize redraw cost.
- Animations can be reduced via reduceMotion to improve responsiveness on lower-end devices.
- Scaling via uiScale avoids re-layout complexity by transforming the entire root container.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Wallpaper not showing: Ensure wallpaperSource returns a valid path; otherwise, only the solid color fallback will appear.
- Theme mode not updating: Verify themeMode is set correctly and personalizationChanged is emitted from SettingsApp.
- Color-blind overlay not visible: Confirm colorBlindMode is not "None"; the overlay applies a tinted rectangle when active.
- High contrast or font scale issues: Check highContrast and fontScale properties are being passed to components that consume them.

**Section sources**
- [main.qml:21-35](file://ui/qml/main.qml#L21-L35)
- [main.qml:962-981](file://ui/qml/main.qml#L962-L981)
- [SettingsApp.qml:740-793](file://ui/qml/apps/SettingsApp.qml#L740-L793)

## Conclusion
The Harmattan theme system centralizes visual tokens in HarmattanTheme.qml and exposes rich personalization through main.qml and SettingsApp.qml. It supports dynamic wallpapers with image fallbacks, flexible theme modes including automatic switching, and accessibility features like color-blind modes and reduced motion. Responsive scaling ensures consistent appearance across devices.

[No sources needed since this section summarizes without analyzing specific files]