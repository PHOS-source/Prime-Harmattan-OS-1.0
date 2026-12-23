pragma Singleton
import QtQuick

QtObject {
    // Authentic MeeGo 1.2 Harmattan (Nokia N9) Dark & Bokeh Palette
    readonly property color bgPrimary: "#03070c"
    readonly property color bgWallpaperTop: "#051426"
    readonly property color bgWallpaperMid: "#08223d"
    readonly property color bgWallpaperBot: "#030810"
    readonly property color bgSurface: "#10161e"
    readonly property color bgCard: "#161e29"
    readonly property color bgDrawer: "#0b0f15"
    readonly property color borderSubtle: "#24303f"

    // Harmattan PR1.2 Accents
    readonly property color accentCyan: "#00aaff"
    readonly property color accentDeepBlue: "#0066cc"
    readonly property color accentShield: "#34c759"
    readonly property color accentWarn: "#ffaa00"
    readonly property color accentDanger: "#e03e3e"

    // Typography Colors
    readonly property color textPrimary: "#f5f8fb"
    readonly property color textSecondary: "#95a5b8"
    readonly property color textMuted: "#607084"

    // Harmattan Geometry (PR1.2 Squircle / Pebble Ratios)
    readonly property int statusBarHeight: 30
    readonly property int squircleRadius: 22
    readonly property int cardRadius: 12
    readonly property int edgeSwipeThreshold: 40
}
