import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root
    signal openApp(string id, string name, string subtitle, string color)

    // Authentic Nokia N9 Harmattan 1.2 4-Column Daily Essential Apps + Prime Harmattan OS Apps
    readonly property var appList: [
        { id: "aos",        name: "Prime AOS",      sub: "12 agents • Prime AI", col: "#3a3cc8", glyph: "AOS" },
        { id: "freebuff",   name: "Freebuff",       sub: "Coding agent • Buffy", col: "#5b21b6", glyph: "FB" },
        { id: "dualboot",   name: "Dual Boot",      sub: "Prime Harmattan OS + Android", col: "#0f5f6b", glyph: "DB" },
        { id: "phone",      name: "Phone",          sub: "Dialer & Calls",      col: "#38a832", glyph: "TEL" },
        { id: "messages",   name: "Messaging",      sub: "SMS & Chats",         col: "#2d9c47", glyph: "MSG" },
        { id: "contacts",   name: "Contacts",       sub: "People",              col: "#d96518", glyph: "USR" },
        { id: "browser",    name: "Web",            sub: "Chrome-style browser", col: "#1472cc", glyph: "WEB" },

        { id: "camera",     name: "Camera",         sub: "8MP / Capture",       col: "#008fcc", glyph: "CAM" },
        { id: "gallery",    name: "Gallery",        sub: "Photos & Media",      col: "#bf3474", glyph: "IMG" },
        { id: "music",      name: "Music",          sub: "Audio Player",        col: "#e85d1a", glyph: "MUS" },
        { id: "calendar",   name: "Calendar",       sub: "Schedule",            col: "#cf3f32", glyph: "CAL" },

        { id: "clock",      name: "Clock",          sub: "Alarms & Timer",      col: "#2563a8", glyph: "CLK" },
        { id: "notes",      name: "Notes",          sub: "Offline Notes",       col: "#c99700", glyph: "TXT" },
        { id: "calculator", name: "Calculator",     sub: "Math Pad",            col: "#475769", glyph: "+-×" },
        { id: "keyboard",   name: "Prime Keyboard", sub: "English • Asante Twi", col: "#2b3540", glyph: "KBD" },
        { id: "files",      name: "Files",          sub: "Storage Browser",     col: "#ba6f14", glyph: "DIR" },

        { id: "firewall",   name: "Prime Firewall", sub: "DNS & Packet Guard",  col: "#0b7a4b", glyph: "PFW" },
        { id: "terminal",   name: "Terminal",       sub: "Shell Console",       col: "#1c242e", glyph: ">_" },
        { id: "weather",    name: "Weather",        sub: "Local Forecast",      col: "#1a7f8c", glyph: "SUN" },
        { id: "playstore",  name: "Play Store",     sub: "Android 7-17 Apps",   col: "#188038", glyph: "PLY" },
        { id: "android_com.sybogames.subway.surfers.game", name: "Subway Surfers City", sub: "Runner • Android", col: "#e8750a", glyph: "SUB" },
        { id: "android_com.mojang.minecraftpe", name: "Minecraft", sub: "Pocket Edition", col: "#3d7a33", glyph: "MC" },
        { id: "android_com.eliminateslime.youfa.aha", name: "Eliminate Slime", sub: "Puzzle game", col: "#2f9e44", glyph: "SLM" },
        { id: "android_com.whatsapp", name: "WhatsApp", sub: "Messaging", col: "#25d366", glyph: "WA" },
        { id: "android_com.xingin.xhs", name: "RedNote", sub: "Social", col: "#ff2442", glyph: "RN" },
        { id: "installer",  name: "Pkg Installer",  sub: "Install .apk / .pkg", col: "#5e35b1", glyph: "APK" },
        { id: "sysmon",     name: "Sys Monitor",    sub: "CPU • RAM • Services", col: "#0f766e", glyph: "MON" },
        { id: "recorder",   name: "Recorder",       sub: "Local Voice Notes",   col: "#b91c1c", glyph: "REC" },
        { id: "scanner",    name: "Scanner",        sub: "QR & Documents",      col: "#0369a1", glyph: "QR" },
        { id: "vault",      name: "Vault",          sub: "Password Manager",    col: "#065f46", glyph: "KEY" },
        { id: "settings",   name: "Settings",       sub: "Prime Harmattan OS Config", col: "#3b4654", glyph: "CFG" },
        { id: "mail",       name: "Mail",           sub: "Inbox • 3 unread",    col: "#14539e", glyph: "ML" },
        { id: "maps",       name: "Maps",           sub: "Offline navigation",  col: "#0b6d63", glyph: "MAP" },
        { id: "tasks",      name: "Tasks",          sub: "Daily checklist",     col: "#4d2a99", glyph: "TSK" },
        { id: "gservices",  name: "Google Services", sub: "Play Services sandbox", col: "#dbe7f5", glyph: "GMS" }
    ]

    GridView {
        anchors.fill: parent
        anchors.topMargin: 18
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.bottomMargin: 36
        cellWidth: width / 4
        cellHeight: 118
        clip: true
        model: root.appList

        delegate: Item {
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight

            Column {
                anchors.centerIn: parent
                spacing: 7

                HarmattanIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    appId: modelData.id
                    baseColor: modelData.col
                }

                Text {
                    text: modelData.name
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.openApp(modelData.id, modelData.name, modelData.sub, modelData.col)
            }
        }
    }
}
