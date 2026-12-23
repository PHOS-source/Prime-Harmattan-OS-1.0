# Theme System & Customization

<cite>
**Referenced Files in This Document**
- [HarmattanTheme.qml](file://ui/qml/theme/HarmattanTheme.qml)
- [SettingsApp.qml](file://ui/qml/apps/SettingsApp.qml)
- [BootAnimation.qml](file://ui/qml/components/BootAnimation.qml)
- [FreebuffApp.qml](file://ui/qml/apps/FreebuffApp.qml)
- [ScannerApp.qml](file://ui/qml/apps/ScannerApp.qml)
- [SystemMonitorApp.qml](file://ui/qml/apps/SystemMonitorApp.qml)
- [VaultApp.qml](file://ui/qml/apps/VaultApp.qml)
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
This document explains the theme system and customization capabilities for Prime Harmattan OS UI. It covers the design tokens defined in the HarmattanTheme singleton, how components consume these tokens, dynamic theme switching options exposed in Settings, wallpaper selection, font customization, icon sizing, high contrast mode, color blind support, reduced motion preferences, and guidance for extending the theme system while maintaining visual consistency.

## Project Structure
The theme system is centered around a single QML singleton that defines design tokens. Application components import this singleton to apply consistent colors, typography hints, and geometry values. The Settings app exposes user-facing controls for personalization, including wallpaper selection, accent color, theme mode, font scale, icon size, font family, bold text, color blind modes, high contrast, and reduced motion.

```mermaid
graph TB
A["HarmattanTheme.qml<br/>Design tokens"] --> B["SettingsApp.qml<br/>Personalization UI"]
A --> C["BootAnimation.qml<br/>Uses theme tokens"]
A --> D["FreebuffApp.qml<br/>Uses theme tokens"]
A --> E["ScannerApp.qml<br/>Uses theme tokens"]
A --> F["SystemMonitorApp.qml<br/>Uses theme tokens"]
A --> G["VaultApp.qml<br/>Uses theme tokens"]
B --> H["Wallpaper model<br/>midnight-ocean, aurora-night,<br/>solar-dawn, forest-dusk,<br/>obsidian-grid, prime-globe"]
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:689-793](file://ui/qml/apps/SettingsApp.qml#L689-L793)
- [BootAnimation.qml:170-177](file://ui/qml/components/BootAnimation.qml#L170-L177)
- [FreebuffApp.qml:88-218](file://ui/qml/apps/FreebuffApp.qml#L88-L218)
- [ScannerApp.qml:48-58](file://ui/qml/apps/ScannerApp.qml#L48-L58)
- [SystemMonitorApp.qml:57-82](file://ui/qml/apps/SystemMonitorApp.qml#L57-L82)
- [VaultApp.qml:45-80](file://ui/qml/apps/VaultApp.qml#L45-L80)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:689-793](file://ui/qml/apps/SettingsApp.qml#L689-L793)

## Core Components
- Design token singleton: HarmattanTheme.qml provides read-only color tokens for backgrounds, borders, accents, and text; plus geometry tokens such as status bar height, squircle radius, card radius, and edge swipe threshold.
- Personalization surface: SettingsApp.qml exposes user controls for wallpaper, accent color, theme mode (Light/Dark/Auto), font scale, icon size, font family, bold text, color blind mode, high contrast, and reduce motion. It also emits signals to propagate changes to the shell or other components.

Key tokens include:
- Backgrounds: bgPrimary, bgWallpaperTop, bgWallpaperMid, bgWallpaperBot, bgSurface, bgCard, bgDrawer
- Borders: borderSubtle
- Accents: accentCyan, accentDeepBlue, accentShield, accentWarn, accentDanger
- Typography: textPrimary, textSecondary, textMuted
- Geometry: statusBarHeight, squircleRadius, cardRadius, edgeSwipeThreshold

These tokens are consumed across multiple apps and components to ensure consistent visuals.

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:1-40](file://ui/qml/apps/SettingsApp.qml#L1-L40)

## Architecture Overview
The theme architecture uses a centralized token provider (singleton) with application components consuming those tokens. User preferences are managed in the Settings app and propagated via properties and signals. Wallpaper assets are referenced by id and resolved at runtime.

```mermaid
sequenceDiagram
participant User as "User"
participant Settings as "SettingsApp.qml"
participant Theme as "HarmattanTheme.qml"
participant App as "App Component"
User->>Settings : Change wallpaper / theme mode / font / icon size
Settings->>Settings : Update local properties
Settings-->>App : Emit personalizationChanged(key, value)
App->>Theme : Read design tokens (colors, geometry)
App->>App : Apply tokens to UI elements
Note over Settings,App : Preferences persist through property bindings and signals
```

**Diagram sources**
- [SettingsApp.qml:689-793](file://ui/qml/apps/SettingsApp.qml#L689-L793)
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)

## Detailed Component Analysis

### HarmattanTheme.qml — Design Tokens
- Purpose: Centralized, read-only design tokens for colors and geometry.
- Color palette:
  - Backgrounds: bgPrimary, bgWallpaperTop, bgWallpaperMid, bgWallpaperBot, bgSurface, bgCard, bgDrawer
  - Borders: borderSubtle
  - Accents: accentCyan, accentDeepBlue, accentShield, accentWarn, accentDanger
  - Typography: textPrimary, textSecondary, textMuted
- Geometry:
  - statusBarHeight, squircleRadius, cardRadius, edgeSwipeThreshold

Usage examples across the codebase:
- BootAnimation uses textPrimary for branding text.
- FreebuffApp uses accentCyan, borderSubtle, and textPrimary for UI elements.
- ScannerApp uses textPrimary and accentCyan for headings and highlights.
- SystemMonitorApp uses accentCyan, textPrimary, and borderSubtle for panels.
- VaultApp uses textPrimary and borderSubtle for entries.

```mermaid
classDiagram
class HarmattanTheme {
+color bgPrimary
+color bgWallpaperTop
+color bgWallpaperMid
+color bgWallpaperBot
+color bgSurface
+color bgCard
+color bgDrawer
+color borderSubtle
+color accentCyan
+color accentDeepBlue
+color accentShield
+color accentWarn
+color accentDanger
+color textPrimary
+color textSecondary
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
- [BootAnimation.qml:170-177](file://ui/qml/components/BootAnimation.qml#L170-L177)
- [FreebuffApp.qml:88-218](file://ui/qml/apps/FreebuffApp.qml#L88-L218)
- [ScannerApp.qml:48-58](file://ui/qml/apps/ScannerApp.qml#L48-L58)
- [SystemMonitorApp.qml:57-82](file://ui/qml/apps/SystemMonitorApp.qml#L57-L82)
- [VaultApp.qml:45-80](file://ui/qml/apps/VaultApp.qml#L45-L80)

### SettingsApp.qml — Personalization Controls
- Wallpaper selection:
  - Predefined themes: harmattan-bokeh, midnight-ocean, aurora-night, solar-dawn, forest-dusk, obsidian-grid, prime-globe
  - Assets resolved from ../assets/wallpapers/<id>.png when available; fallback colors used for placeholders
- Accent color:
  - Preset swatches; selected accent stored in root.accentHex and emitted via personalizationChanged("accentColor", value)
- Theme mode:
  - Options: Light, Dark, Auto
  - Stored in root.themeMode and emitted via personalizationChanged("themeMode", value)
- Font customization:
  - Font scale slider (85%–130%)
  - Font family selector (Nokia Pure Text, Segoe UI, Roboto, Monospace)
  - Bold text toggle
- Icon sizing:
  - Slider from 80% to 140%, stored in root.iconSize
- Accessibility:
  - High contrast toggle
  - Reduce motion toggle
  - Color blind mode cycling (None, Protanopia, Deuteranopia, Tritanopia)
- Night light:
  - Blue-light filter toggle

```mermaid
flowchart TD
Start(["Open Appearance Page"]) --> Wallpapers["Select Wallpaper"]
Wallpapers --> Accent["Choose Accent Color"]
Accent --> ThemeMode["Set Theme Mode (Light/Dark/Auto)"]
ThemeMode --> FontScale["Adjust Font Scale"]
FontScale --> IconSize["Adjust Icon Size"]
IconSize --> FontFamily["Pick Font Family"]
FontFamily --> BoldText["Toggle Bold Text"]
BoldText --> ColorBlind["Cycle Color Blind Mode"]
ColorBlind --> HighContrast["Toggle High Contrast"]
HighContrast --> ReduceMotion["Toggle Reduce Motion"]
ReduceMotion --> End(["Apply Changes"])
```

**Diagram sources**
- [SettingsApp.qml:689-793](file://ui/qml/apps/SettingsApp.qml#L689-L793)

**Section sources**
- [SettingsApp.qml:689-793](file://ui/qml/apps/SettingsApp.qml#L689-L793)

### Wallpaper System
- Model includes seven predefined wallpapers:
  - harmattan-bokeh
  - midnight-ocean
  - aurora-night
  - solar-dawn
  - forest-dusk
  - obsidian-grid
  - prime-globe
- Asset resolution:
  - When an image id has a corresponding PNG under ../assets/wallpapers/, it is loaded via Qt.resolvedUrl
  - For ids without images (forest-dusk, obsidian-grid, prime-globe), placeholder colors are used
- Selection behavior:
  - Clicking a tile sets root.wallpaperId and emits personalizationChanged("wallpaperId", id)

```mermaid
flowchart TD
A["User taps wallpaper tile"] --> B{"Image asset exists?"}
B --> |Yes| C["Load ../assets/wallpapers/<id>.png"]
B --> |No| D["Use placeholder color"]
C --> E["Update border highlight"]
D --> E
E --> F["Set root.wallpaperId = <id>"]
F --> G["Emit personalizationChanged('wallpaperId', <id>)"]
```

**Diagram sources**
- [SettingsApp.qml:694-743](file://ui/qml/apps/SettingsApp.qml#L694-L743)

**Section sources**
- [SettingsApp.qml:694-743](file://ui/qml/apps/SettingsApp.qml#L694-L743)

### Dynamic Theme Switching (Light, Dark, Auto)
- Exposure:
  - Settings page shows three buttons: Light, Dark, Auto
  - Selected mode stored in root.themeMode and emitted via personalizationChanged("themeMode", value)
- Behavior:
  - The current implementation exposes the mode selection and persists it via the personalizationChanged signal
  - Actual runtime switching logic (e.g., time-based Auto) is not implemented in the analyzed files; the UI state and emission are present

Guidance:
- To implement Auto based on time of day, compute sunrise/sunset or use system time thresholds and update root.themeMode accordingly before emitting the change.

**Section sources**
- [SettingsApp.qml:766-773](file://ui/qml/apps/SettingsApp.qml#L766-L773)

### Font Customization, Icon Sizing, High Contrast, Color Blind Support, Reduced Motion
- Font scale:
  - Slider from 85% to 130%; updates root.fontScale and emits personalizationChanged("fontScale", value)
- Font family:
  - Selector with Nokia Pure Text, Segoe UI, Roboto, Monospace; updates root.fontFamily and emits personalizationChanged("fontFamily", value)
- Bold text:
  - Toggle updates root.boldText and emits personalizationChanged("boldText", value)
- Icon size:
  - Slider from 80% to 140%; updates root.iconSize and emits personalizationChanged("iconSize", value)
- High contrast:
  - Toggle updates root.highContrast and emits personalizationChanged("highContrast", value)
- Reduce motion:
  - Toggle updates root.reduceMotion and emits personalizationChanged("reduceMotion", value)
- Color blind mode:
  - Cycling between None, Protanopia, Deuteranopia, Tritanopia; updates root.colorBlindMode and emits personalizationChanged("colorBlindMode", value)

**Section sources**
- [SettingsApp.qml:758-792](file://ui/qml/apps/SettingsApp.qml#L758-L792)

### Consuming Theme Tokens Across Apps
- BootAnimation:
  - Uses textPrimary for branding text
- FreebuffApp:
  - Uses accentCyan, borderSubtle, and textPrimary for UI elements
- ScannerApp:
  - Uses textPrimary and accentCyan for headings and highlights
- SystemMonitorApp:
  - Uses accentCyan, textPrimary, and borderSubtle for panels
- VaultApp:
  - Uses textPrimary and borderSubtle for entries

These usages demonstrate consistent application of design tokens across different screens.

**Section sources**
- [BootAnimation.qml:170-177](file://ui/qml/components/BootAnimation.qml#L170-L177)
- [FreebuffApp.qml:88-218](file://ui/qml/apps/FreebuffApp.qml#L88-L218)
- [ScannerApp.qml:48-58](file://ui/qml/apps/ScannerApp.qml#L48-L58)
- [SystemMonitorApp.qml:57-82](file://ui/qml/apps/SystemMonitorApp.qml#L57-L82)
- [VaultApp.qml:45-80](file://ui/qml/apps/VaultApp.qml#L45-L80)

## Dependency Analysis
- HarmattanTheme.qml is imported by multiple QML components and acts as the single source of truth for design tokens.
- SettingsApp.qml depends on HarmattanTheme.qml for visual consistency and exposes personalization controls that emit changes to be consumed elsewhere.
- Other apps depend on HarmattanTheme.qml directly for colors and geometry.

```mermaid
graph LR
Theme["HarmattanTheme.qml"] --> Settings["SettingsApp.qml"]
Theme --> Boot["BootAnimation.qml"]
Theme --> Freebuff["FreebuffApp.qml"]
Theme --> Scanner["ScannerApp.qml"]
Theme --> Monitor["SystemMonitorApp.qml"]
Theme --> Vault["VaultApp.qml"]
```

**Diagram sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:1-40](file://ui/qml/apps/SettingsApp.qml#L1-L40)
- [BootAnimation.qml:170-177](file://ui/qml/components/BootAnimation.qml#L170-L177)
- [FreebuffApp.qml:88-218](file://ui/qml/apps/FreebuffApp.qml#L88-L218)
- [ScannerApp.qml:48-58](file://ui/qml/apps/ScannerApp.qml#L48-L58)
- [SystemMonitorApp.qml:57-82](file://ui/qml/apps/SystemMonitorApp.qml#L57-L82)
- [VaultApp.qml:45-80](file://ui/qml/apps/VaultApp.qml#L45-L80)

**Section sources**
- [HarmattanTheme.qml:1-33](file://ui/qml/theme/HarmattanTheme.qml#L1-L33)
- [SettingsApp.qml:1-40](file://ui/qml/apps/SettingsApp.qml#L1-L40)

## Performance Considerations
- Use read-only tokens from HarmattanTheme.qml to avoid unnecessary recomputation.
- Prefer lazy loading of wallpaper images and asynchronous image loading where possible to avoid blocking UI.
- Keep personalization updates minimal; batch changes when possible to reduce re-renders.
- Avoid heavy animations when reduce motion is enabled.

[No sources needed since this section provides general guidance]

## Troubleshooting Guide
- Wallpaper not showing:
  - Ensure the PNG asset exists under ../assets/wallpapers/<id>.png for the selected id
  - If missing, the UI falls back to a placeholder color
- Accent color not applied:
  - Confirm personalizationChanged("accentColor", value) is emitted and consumed by the target component
- Theme mode not switching:
  - Verify personalizationChanged("themeMode", value) is emitted
  - Implement Auto mode logic if needed (time-based switching)
- Font scaling issues:
  - Check that consumers apply fontScale to their text sizes
- High contrast and reduce motion:
  - Ensure components respect highContrast and reduceMotion flags

**Section sources**
- [SettingsApp.qml:694-743](file://ui/qml/apps/SettingsApp.qml#L694-L743)
- [SettingsApp.qml:758-792](file://ui/qml/apps/SettingsApp.qml#L758-L792)

## Conclusion
The theme system centers on a single design token singleton that ensures visual consistency across the UI. The Settings app provides comprehensive personalization controls for wallpaper, accent color, theme mode, fonts, icons, accessibility, and motion preferences. While theme mode selection is exposed, Auto mode based on time of day requires additional implementation. Following the guidelines here will help maintain a cohesive look and feel while enabling robust customization.

[No sources needed since this section summarizes without analyzing specific files]

## Appendices

### Guidelines for Creating Custom Themes
- Extend HarmattanTheme.qml:
  - Add new color tokens for surfaces, accents, and typography
  - Maintain semantic naming (bg*, accent*, text*)
- Integrate with Settings:
  - Expose new options via personalizationChanged signals
  - Provide presets and validation for user inputs
- Maintain consistency:
  - Reference tokens instead of hard-coded colors
  - Test across apps to ensure uniform appearance
- Accessibility:
  - Respect highContrast, reduceMotion, and colorBlindMode
  - Provide sufficient contrast ratios for text and interactive elements

[No sources needed since this section provides general guidance]