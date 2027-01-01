import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "theme"
import "components"
import "apps"

ApplicationWindow {
    id: root
    visible: true
    // Prime Harmattan OS runs on phones: full screen on Pixel and Motorola Signature 27.
    readonly property bool phonePlatform: Qt.platform.os === "android" || Qt.platform.os === "linux"
    width: phonePlatform && Screen.width > 0 ? Screen.width : 1024
    height: phonePlatform && Screen.height > 0 ? Screen.height : 768
    visibility: phonePlatform ? Window.FullScreen : Window.Windowed
    title: "Prime Harmattan OS — Harmattan Shell"
    color: root.shellBg
    // Use the selected font when it exists; otherwise fall back to a font on this device.
    readonly property var availableFonts: Qt.fontFamilies()
    readonly property string activeFontFamily: {
        if (availableFonts.indexOf(fontFamily) >= 0) return fontFamily
        if (availableFonts.indexOf("Roboto") >= 0) return "Roboto"
        if (availableFonts.indexOf("Segoe UI") >= 0) return "Segoe UI"
        return "sans-serif"
    }
    font.family: root.activeFontFamily
    font.bold: root.boldText
    property color shellBg: root.themeMode === "Light" ? "#f0f4f8"
        : (root.themeMode === "Auto"
            ? ((new Date().getHours() >= 19 || new Date().getHours() < 7) ? HarmattanTheme.bgPrimary : "#f0f4f8")
            : HarmattanTheme.bgPrimary)
    function wallpaperColor(id) {
        if (id === "dark-harmattan") return "#04070d"
        if (id === "midnight-ocean") return "#061a2e"
        if (id === "forest-dusk") return "#0a1f14"
        if (id === "obsidian-grid") return "#0d0d12"
        if (id === "prime-globe") return "#041018"
        if (id === "aurora-night") return "#0a0f2a"
        if (id === "solar-dawn") return "#2a1a0a"
        if (id === "spectrum") return "#0a2f78"
        return "#04070d"
    }
    // Real wallpaper images (including Dark Harmattan and Spectrum) layered over the color fallback.
    function wallpaperSource(id) {
        if (id === "dark-harmattan" || id === "harmattan-bokeh" || id === "midnight-ocean" || id === "aurora-night" || id === "solar-dawn" || id === "spectrum")
            return Qt.resolvedUrl("assets/wallpapers/" + id + ".png")
        return ""
    }

    property string activeAppId: ""
    property string lastAppId: ""
    property real uiScale: 1
    property bool drawerOpen: false
    property string firewallMode: "strict"
    property bool wifiOn: true
    property int blockedPacketsCount: 142
    property int blockedDnsCount: 38
    property bool locked: true
    // Portrait lock keeps the screen upright and stops automatic rotation.
    property bool portraitLock: false
    property bool encryptionOn: true
    property bool playSandboxEnabled: true
    property bool screenTimeAlerts: true
    property bool vpnEnabled: true
    property string vpnName: "Prime VPN • WireGuard"
    property int screenTimeMinutes: 0
    property int screenTimeWarned: 0
    property bool alwaysOnDisplay: false
    property bool aodActive: false
    property bool shuttingDown: false
    // Live incoming call from oFono, shown above the lock screen.
    property bool incomingCall: false
    property string incomingCaller: ""
    property string incomingCallPath: ""

    PrimeIpc { id: shellIpc }

    // Poll oFono call state so an incoming call shows on any screen.
    Timer {
        id: incomingCallWatch
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            shellIpc.call("call status", function(d) {
                if (!d || !d.ok) return
                var st = String(d.state || "idle")
                if (st === "incoming" || st === "waiting") {
                    var p = String(d.path || "")
                    if (!root.incomingCall || root.incomingCallPath !== p) {
                        root.incomingCall = true
                        root.incomingCallPath = p
                        root.incomingCaller = String(d.number || "")
                        var feed = root.eventFeed.slice()
                        feed.unshift({ title: "Incoming call", body: (d.number || "Unknown caller") + " is calling.", tag: "PHONE", time: "Now" })
                        root.eventFeed = feed
                    }
                } else if (root.incomingCall) {
                    root.incomingCall = false
                    root.incomingCallPath = ""
                }
            }, 6000)
        }
    }
    // Personalization settings (synced across Settings, Lock Screen, Apps, and Shell)
    property color accentColor: HarmattanTheme.accentCyan
    property string wallpaperId: "dark-harmattan"
    // Separate lock screen wallpaper. Empty means "Same as Home".
    property string lockWallpaperId: "aurora-night"
    property int screenBrightness: 80
    function effectiveLockWallpaper() {
        return lockWallpaperId !== "" ? lockWallpaperId : wallpaperId
    }
    // NFC, Kids Mode and first-boot tutorial. Tags come from real nfc-list reads.
    property bool nfcOn: false
    property bool nfcLockPayment: true
    property bool nfcBeam: false
    property var nfcTags: []
    property bool kidsModeEnabled: false
    property bool tutorialOpen: false
    property bool tutorialSeen: false
    // System language (changeable in Settings -> Gestures & System). English is default.
    property string systemLanguage: "en"
    readonly property var languages: [
        { code: "en", name: "English" }, { code: "tw", name: "Asante Twi" },
        { code: "ha", name: "Hausa" }, { code: "yo", name: "Yoruba" },
        { code: "sw", name: "Swahili" }, { code: "fr", name: "French" },
        { code: "es", name: "Spanish" }, { code: "pt", name: "Portuguese" },
        { code: "de", name: "German" }, { code: "ar", name: "Arabic" },
        { code: "zh", name: "Chinese" }, { code: "hi", name: "Hindi" }
    ]
    function languageName(code) {
        for (var i = 0; i < languages.length; i++) if (languages[i].code === code) return languages[i].name
        return "English"
    }
    // Curated core-string translations keyed by language code (English fallback).
    readonly property var i18n: ({
        "welcome": { en: "Welcome Prime Operator", tw: "Akwaaba Prime Operator", ha: "Barka da zuwa Prime Operator", yo: "Kaabo Prime Operator", sw: "Karibu Prime Operator", fr: "Bienvenue Prime Operator", es: "Bienvenido Prime Operator", pt: "Bem-vindo Prime Operator", de: "Willkommen Prime Operator", ar: "مرحبًا Prime Operator", zh: "欢迎 Prime Operator", hi: "स्वागत है Prime Operator" },
        "ready": { en: "Prime Harmattan OS ready", tw: "Prime Harmattan OS asɔ", ha: "Prime Harmattan OS ya shirya", yo: "Prime Harmattan OS ti setan", sw: "Prime Harmattan OS iko tayari", fr: "Prime Harmattan OS prêt", es: "Prime Harmattan OS listo", pt: "Prime Harmattan OS pronto", de: "Prime Harmattan OS bereit", ar: "Prime Harmattan OS جاهز", zh: "Prime Harmattan OS 就绪", hi: "Prime Harmattan OS तैयार" }
    })
    function tr(key) {
        var t = i18n[key]
        if (!t) return key
        return t[systemLanguage] || t["en"] || key
    }
    property bool nightLight: false
    property int fontScale: 100
    property bool highContrast: false
    property bool reduceMotion: false
    property bool haptics: true
    property string ringtone: "Harmattan Chime"
    property bool bottomBarEnabled: true
    property bool clock24h: true
    property string ownerMessage: ""
    property string lockClockStyle: "Minimal"
    property string notifPrivacy: "Show all"
    property string themeMode: "Dark"
    property int iconSize: 100
    property string fontFamily: "Nokia Pure Text"
    property bool boldText: false
    property string colorBlindMode: "None"
    property int autoLockSec: 120
    property int mediaVol: 80
    property int ringVol: 65
    property int alarmVol: 90
    property int notifVol: 70
    property int assistantVol: 85
    property string switchHintText: ""
    property var appPermissions: ({
        gallery: { storage: true, camera: false, mic: false, location: false },
        camera: { storage: true, camera: true, mic: true, location: false },
        music: { storage: true, camera: false, mic: false, location: false },
        files: { storage: true, camera: false, mic: false, location: false },
        mail: { storage: true, camera: false, mic: false, location: false },
        assistant: { storage: true, camera: true, mic: true, location: false },
        browser: { storage: true, camera: false, mic: false, location: false },
        scanner: { storage: true, camera: true, mic: false, location: false },
        recorder: { storage: true, camera: false, mic: true, location: false }
    })
    // Security: PIN, password, face unlock and fingerprint. They lock the OS
    // after each boot only when the Prime Operator set them up.
    property bool securityPinEnabled: false
    property string securityPin: ""
    property bool securityPasswordEnabled: false
    property string securityPassword: ""
    property bool securityFaceEnabled: false
    property bool securityFingerprintEnabled: false
    property bool securityLockOnBoot: true
    readonly property bool deviceFaceSupported: Qt.platform.os === "android" || Qt.platform.os === "ios"
    readonly property bool deviceFingerprintSupported: Qt.platform.os === "android" || Qt.platform.os === "ios"
    // The unlock panel appears any time the lockscreen is opened, only when a PIN, password, face, or fingerprint is set.
    function credentialActive() {
        return (securityPinEnabled && securityPin.length > 0) ||
               (securityPasswordEnabled && securityPassword.length > 0) ||
               (securityFaceEnabled && deviceFaceSupported) ||
               (securityFingerprintEnabled && deviceFingerprintSupported)
    }
    property var firewallRequests: [
        { id: "fr1", app: "Web", host: "kernel.org", kind: "DNS", policy: "App network packet", status: "pending", time: "Now" }
    ]

    function dismissEvent(i) {
        if (i < 0 || i >= eventFeed.length) return
        var feed = eventFeed.slice()
        feed.splice(i, 1)
        eventFeed = feed
    }

    function closeStatusMenu() {
        drawerOpen = false
    }

    function finishTutorial() {
        tutorialOpen = false
        tutorialSeen = true
    }

    function lockNow() {
        activeAppId = ""
        drawerOpen = false
        locked = true
        aodActive = alwaysOnDisplay
    }

    function shutdownNow() {
        activeAppId = ""
        drawerOpen = false
        locked = true
        aodActive = false
        shuttingDown = true
        shutdownAnim.start()
    }

    function firewallAppIsOpen(app) {
        var name = String(app || "").toLowerCase()
        if (openApps.some(function(a) { return String(a.id).toLowerCase() === name || String(a.name).toLowerCase() === name })) return true
        if (activeAppId.toLowerCase() === name) return true
        return false
    }

    function addFirewallRequest(app, host, kind) {
        var status = "pending"
        var reason = "App network packet"
        var comms = (app === "Messages" || app === "Mail" || app === "Phone")
        var phone = (app === "Phone")
        var open = firewallAppIsOpen(app)
        if (firewallMode === "panic") {
            status = "blocked"; reason = "Panic mode blocks all DNS requests and network packets"
        } else if (firewallMode === "balanced" && (open || phone)) {
            status = "allowed"; reason = "Balanced mode: " + (phone ? "Phone can send and receive packets" : app + " is open")
        } else if (firewallMode === "audit" && (phone || (open && !comms))) {
            status = "allowed"; reason = "Audit mode: " + (phone ? "Phone can send and receive packets, allowed and logged" : app + " is open, allowed and logged")
        } else if (firewallMode === "strict") {
            reason = "Strict mode: the Prime Operator decides"
        } else if (firewallMode === "balanced") {
            reason = "Balanced mode: " + app + " is closed. The Prime Operator decides"
        } else if (firewallMode === "audit") {
            reason = "Audit mode: " + (comms ? app + " asks the Prime Operator" : app + " is closed. The Prime Operator decides")
        }
        var copy = firewallRequests.slice()
        copy.unshift({ id: "fr" + Date.now(), app: app, host: host, kind: kind, policy: reason, status: status, time: "Now" })
        if (copy.length > 12) copy.pop()
        firewallRequests = copy
        var feed = eventFeed.slice()
        if (status === "pending") feed.unshift({ title: "Request: " + app + " -> " + host, body: "Choose Allow or Block in Prime Firewall.", tag: "FIREWALL", time: "Now" })
        else if (status === "allowed") feed.unshift({ title: "Allowed " + app + " -> " + host, body: reason, tag: "FIREWALL", time: "Now" })
        else feed.unshift({ title: "Blocked " + app + " -> " + host, body: reason, tag: "FIREWALL", time: "Now" })
        eventFeed = feed
        if (status === "blocked") blockedPacketsCount += 1
    }

    function answerFirewallRequest(id, allow) {
        var copy = firewallRequests.slice()
        var label = ""
        for (var i = 0; i < copy.length; i++) {
            if (copy[i].id === id) {
                copy[i].status = allow ? "allowed" : "blocked"
                copy[i].policy = (allow ? "Allowed" : "Blocked") + " by Prime Operator"
                label = copy[i].app + " -> " + copy[i].host
                break
            }
        }
        firewallRequests = copy
        if (!allow) blockedPacketsCount += 1
        var feed = eventFeed.slice()
        feed.unshift({ title: allow ? "Allowed " + label : "Blocked " + label, body: allow ? "Prime Operator allowed this request." : "Prime Operator blocked this request.", tag: "FIREWALL", time: "Now" })
        eventFeed = feed
    }

    property var openApps: [
        { id: "firewall", name: "Prime Firewall", subtitle: "Strict • 0 DNS leaks", color: "#0c6e46" },
        { id: "terminal", name: "Prime Terminal", subtitle: "root@prime-os:~", color: "#1d2733" }
    ]

    property var eventFeed: [
        { title: "Prime Firewall Active", body: "Root-recursive Unbound DNS (127.0.0.1) blocking 3rd-party DNS & big-tech telemetry.", tag: "FIREWALL", time: "Now" },
        { title: "3rd-Party DNS Leak Blocked", body: "Dropped outbound UDP:53 attempt to 8.8.8.8 via nftables skuid guard.", tag: "DNS GUARD", time: "2m ago" },
        { title: "Alice", body: "Are we still meeting at 5 PM?", tag: "MESSAGES", time: "12m ago" },
        { title: "Prime Harmattan OS Kernel Ready", body: "Linux mainline kernel booted with nftables & Wayland/DRM support.", tag: "SYSTEM", time: "15m ago" }
    ]

    function focusApp(appId) {
        // Kids Mode also guards the Open Applications switcher.
        if (kidsModeEnabled) {
            var kids = ["phone", "messages", "contacts", "camera", "gallery", "music", "calendar", "clock", "notes", "calculator", "keyboard", "weather", "maps", "recorder", "scanner"]
            if (kids.indexOf(appId) < 0) return
        }
        activeAppId = appId
    }

    function launchApp(appId, appName, subtitle, accentColor) {
        // Kids Mode keeps only child-safe apps. Settings is blocked here too.
        if (kidsModeEnabled) {
            var kids = ["phone", "messages", "contacts", "camera", "gallery", "music", "calendar", "clock", "notes", "calculator", "keyboard", "weather", "maps", "recorder", "scanner", "search"]
            if (kids.indexOf(appId) < 0) {
                var kidBlocked = eventFeed.slice()
                kidBlocked.unshift({ title: "Kids Mode blocked " + appName, body: "Turn off Kids Mode in Settings with the parent PIN.", tag: "KIDS", time: "Now" })
                eventFeed = kidBlocked
                return
            }
        }
        // Sandboxing is on by default. The OS only lets the Play Store run when it is on.
        if (appId === "playstore" && !playSandboxEnabled) {
            var blocked = eventFeed.slice()
            blocked.unshift({ title: "Play Store blocked by the OS", body: "Sandboxing is off. Turn on sandboxing in Settings to run the Play Store.", tag: "PLAY STORE", time: "Now" })
            eventFeed = blocked
            return
        }
        var exists = false
        for (var i = 0; i < openApps.length; i++) {
            if (openApps[i].id === appId) {
                exists = true
                break
            }
        }
        if (!exists) {
            var copy = openApps.slice()
            copy.push({ id: appId, name: appName, subtitle: subtitle, color: accentColor })
            openApps = copy
        }
        lastAppId = appId
        activeAppId = appId
        // N9: Open Applications sits behind the app, so a swipe shows it at once.
        homeSwipe.currentIndex = 2
    }

    // Fit the whole shell inside the window. The model calls this when the screen is small.
    function fitScreen() {
        var s = Math.min(1, root.width / 1024, root.height / 768)
        uiScale = Math.max(0.8, Math.round(s * 100) / 100)
        return uiScale
    }

    function minimizeActiveApp() {
        if (activeAppId !== "") {
            activeAppId = ""
            activeAppLayer.dragOffsetX = 0
            activeAppLayer.dragOffsetY = 0
            homeSwipe.currentIndex = 2 // Harmattan behavior: swipe left/right goes to Open Applications
        }
    }

    function switchActiveApp(delta) {
        if (openApps.length < 2) {
            switchHintText = "Open another app to switch"
            switchHintTimer.restart()
            return
        }
        var cur = -1
        for (var i = 0; i < openApps.length; i++) {
            if (openApps[i].id === activeAppId) { cur = i; break }
        }
        if (cur < 0) cur = 0
        var nextIdx = (cur + delta + openApps.length) % openApps.length
        var target = openApps[nextIdx]
        activeAppId = target.id
        lastAppId = target.id
        activeAppLayer.dragOffsetX = 0
        switchHintText = target.name
        switchHintTimer.restart()
    }

    Timer {
        id: switchHintTimer
        interval: 950
        repeat: false
        onTriggered: root.switchHintText = ""
    }

    function closeOpenApp(appId) {
        var closedName = appId
        var copy = []
        for (var i = 0; i < openApps.length; i++) {
            if (openApps[i].id !== appId) copy.push(openApps[i])
            else closedName = openApps[i].name
        }
        openApps = copy
        if (activeAppId === appId) activeAppId = ""
        // Battery saver: quit the app and unload its timers when it is not in Open Applications.
        if (lastAppId === appId) lastAppId = ""
        var feed = eventFeed.slice()
        feed.unshift({ title: "Battery saver: quit " + closedName, body: "Stopped " + closedName + " because it is not in Open Applications.", tag: "BATTERY", time: "Now" })
        eventFeed = feed
    }

            Item {
            id: scaledRoot
        width: root.width / root.uiScale
        height: root.height / root.uiScale
        scale: root.uiScale
        transformOrigin: Item.TopLeft

        Rectangle {
            id: wallpaperLayer
            anchors.fill: parent
            z: -1
            color: root.wallpaperColor(root.wallpaperId)
            Image {
                id: wallpaperImage
                anchors.fill: parent
                source: root.wallpaperSource(root.wallpaperId)
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            StatusBar {
            Layout.fillWidth: true
            firewallMode: root.firewallMode
            blockedCount: root.blockedPacketsCount + root.blockedDnsCount
            onToggleDrawer: root.drawerOpen = !root.drawerOpen
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Harmattan 3-Pane Home (Events | Launcher | Open Apps)
            // Unified gesture system: 10px axis lock, 1:1 translateX = baseOffset + dx,
            // switch pane on |dx| > 25% width OR |velocity| > 0.5 px/ms.
            Item {
                id: homeSwipe
                anchors.fill: parent
                property int currentIndex: 1 // Default to Launcher (center)
                property real dragOffsetX: 0
                property bool dragging: false
                clip: true

                Row {
                    id: homeTrack
                    width: homeSwipe.width * 3
                    height: homeSwipe.height
                    x: -homeSwipe.currentIndex * homeSwipe.width + homeSwipe.dragOffsetX

                    Behavior on x {
                        enabled: !homeSwipe.dragging
                        NumberAnimation { duration: root.reduceMotion ? 60 : 220; easing.type: Easing.OutCubic }
                    }

                    EventsView {
                        width: homeSwipe.width
                        height: homeSwipe.height
                        events: root.eventFeed
                        firewallMode: root.firewallMode
                        blockedDns: root.blockedDnsCount
                        blockedPackets: root.blockedPacketsCount
                        onEventDismissed: function(i) { root.dismissEvent(i) }
                    }

                    LauncherView {
                        width: homeSwipe.width
                        height: homeSwipe.height
                        kidsModeEnabled: root.kidsModeEnabled
                        onOpenApp: function(id, name, sub, col) {
                            root.launchApp(id, name, sub, col)
                        }
                    }

                    SwitcherView {
                        width: homeSwipe.width
                        height: homeSwipe.height
                        apps: root.openApps
                        sandboxOn: root.playSandboxEnabled
                        onFocusApp: function(id) { root.focusApp(id) }
                        onCloseApp: function(id) { root.closeOpenApp(id) }
                    }
                }

                DragHandler {
                    id: homeDrag
                    enabled: !root.drawerOpen && root.activeAppId === "" && !root.locked
                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    dragThreshold: 10
                    onActiveChanged: {
                        if (active) {
                            homeSwipe.dragging = true
                        } else {
                            homeSwipe.dragging = false
                            var dx = translation.x
                            var vx = centroid.velocity.x / 1000.0
                            var threshold = homeSwipe.width * 0.25
                            var targetIdx = homeSwipe.currentIndex
                            if (dx < -threshold || vx < -0.5) targetIdx = Math.min(2, homeSwipe.currentIndex + 1)
                            else if (dx > threshold || vx > 0.5) targetIdx = Math.max(0, homeSwipe.currentIndex - 1)
                            homeSwipe.currentIndex = targetIdx
                            homeSwipe.dragOffsetX = 0
                        }
                    }
                    onTranslationChanged: {
                        if (active) homeSwipe.dragOffsetX = translation.x
                    }
                }
            }

            // Harmattan notch: neon-green edge light and three pane dots at the
            // bottom of the three panes, with its former shape.
            Rectangle {
                id: notch
                radius: 18
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                anchors.horizontalCenter: parent.horizontalCenter
                width: 136
                height: 28
                z: 12
                color: "#000000"
                // Show the notch on all three home panes, but not on the lock screen.
                visible: root.activeAppId === "" && !root.locked
                border.color: "#00ff66"
                border.width: 1.5
                Behavior on scale { NumberAnimation { duration: 90 } }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 16
                    color: "transparent"
                    border.color: "#00ff66"
                    border.width: 1
                    opacity: 0.55
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 7
                    Repeater {
                        model: 3
                        Rectangle {
                            width: homeSwipe.currentIndex === index ? 22 : 7
                            height: 7
                            radius: 4
                            color: homeSwipe.currentIndex === index ? "#00ff66" : "#1d4a33"
                            Behavior on width { NumberAnimation { duration: 180 } }
                        }
                    }
                }
                // Touch & hold the green neon notch to summon Prime Assistant and speak aloud
                MouseArea {
                    anchors.fill: parent
                    pressAndHoldInterval: 550
                    onPressed: notch.scale = 0.94
                    onReleased: notch.scale = 1.0
                    onCanceled: notch.scale = 1.0
                    onPressAndHold: {
                        notch.scale = 1.0
                        primeAssistantPopup.openAndSpeak()
                    }
                }
            }

            // Active App Layer:
            // - Swipe left or right anywhere inside an app -> smoothly moves to Open Applications
            // - Swipe left or right on the bottom gesture bar -> switches between open apps
            Rectangle {
                id: activeAppLayer
                anchors.fill: parent
                color: HarmattanTheme.bgPrimary
                property real dragOffsetX: 0
                property real dragOffsetY: 0
                property bool dragging: false
                x: dragOffsetX
                y: dragOffsetY
                visible: opacity > 0.01
                opacity: root.activeAppId !== "" ? Math.max(0.28, 1 - Math.abs(dragOffsetX) / 480) : 0
                scale: root.activeAppId !== ""
                    ? (dragOffsetY > 0
                        ? Math.max(0.88, 1 - (dragOffsetY / Math.max(1, height)) * 0.14)
                        : Math.max(0.88, 1 - Math.abs(dragOffsetX) / 2200))
                    : 0.92
                radius: Math.min(22, Math.max(Math.abs(dragOffsetX), dragOffsetY) * 0.08)
                clip: true
                // Follow the finger 1:1 while dragging; animate only on release.
                Behavior on dragOffsetX { enabled: !activeAppLayer.dragging; NumberAnimation { duration: root.reduceMotion ? 60 : 190; easing.type: Easing.OutCubic } }
                Behavior on dragOffsetY { enabled: !activeAppLayer.dragging; NumberAnimation { duration: root.reduceMotion ? 60 : 190; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: !activeAppLayer.dragging; NumberAnimation { duration: root.reduceMotion ? 60 : 200 } }
                Behavior on scale { enabled: !activeAppLayer.dragging; NumberAnimation { duration: root.reduceMotion ? 60 : 220; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: root.bottomBarEnabled ? bottomSwitchBar.top : parent.bottom
                    sourceComponent: {
                        var id = root.activeAppId !== "" ? root.activeAppId : root.lastAppId
                        if (id === "aos") return aosComp
                        if (id === "firewall") return firewallComp
                        if (id === "browser") return browserComp
                        if (id === "terminal") return terminalComp
                        if (id === "dualboot") return dualbootComp
                        if (id === "keyboard") return keyboardComp
                        if (id === "nfc") return nfcComp
                        if (id === "backup") return backupComp
                        if (id === "chess") return chessComp
                        if (id === "settings") return settingsComp
                        if (id === "sysmon") return sysmonComp
                        if (id === "recorder") return recorderComp
                        if (id === "scanner") return scannerComp
                        if (id === "vault") return vaultComp
                        return dailyAppComp
                    }
                }

                // Intuitive edge cue while dragging left/right toward Open Applications
                Rectangle {
                    visible: Math.abs(activeAppLayer.dragOffsetX) > 26
                    anchors.centerIn: parent
                    radius: 18
                    color: "#dc07121b"
                    border.color: "#00ff66"
                    border.width: 1
                    implicitWidth: openAppsCue.implicitWidth + 24
                    implicitHeight: 34
                    z: 18
                    Text {
                        id: openAppsCue
                        anchors.centerIn: parent
                        text: "◄ Release for Open Applications ►"
                        color: "#e6fff0"
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                // App body Swipe Left/Right -> Open Applications, Swipe Down from top 24px edge -> Quit App
                MouseArea {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: bottomSwitchBar.top
                    z: 10
                    propagateComposedEvents: true
                    property real startX: 0
                    property real startY: 0
                    property real lastX: 0
                    property real lastY: 0
                    property real startTime: 0
                    property real lastTime: 0
                    property real vx: 0
                    property real vy: 0
                    property bool draggingHoriz: false
                    property bool draggingDownQuit: false
                    property bool fromTop: false
                    onPressed: function(mouse) {
                        startX = mouse.x
                        startY = mouse.y
                        lastX = mouse.x
                        lastY = mouse.y
                        startTime = Date.now()
                        lastTime = startTime
                        vx = 0
                        vy = 0
                        draggingHoriz = false
                        draggingDownQuit = false
                        fromTop = mouse.y >= 0 && mouse.y <= 24
                        mouse.accepted = false
                    }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var dx = mouse.x - startX
                        var dy = mouse.y - startY
                        var now = Date.now()
                        var dt = now - lastTime
                        if (dt > 0) {
                            vx = vx * 0.4 + ((mouse.x - lastX) / dt) * 0.6
                            vy = vy * 0.4 + ((mouse.y - lastY) / dt) * 0.6
                        }
                        lastX = mouse.x
                        lastY = mouse.y
                        lastTime = now
                        if (!draggingHoriz && !draggingDownQuit && (Math.abs(dx) > 10 || Math.abs(dy) > 10)) {
                            if (fromTop && dy > 0 && Math.abs(dy) >= Math.abs(dx)) {
                                draggingDownQuit = true
                                activeAppLayer.dragging = true
                            } else if (Math.abs(dx) > Math.abs(dy)) {
                                draggingHoriz = true
                                activeAppLayer.dragging = true
                            }
                        }
                        if (draggingHoriz) {
                            activeAppLayer.dragOffsetX = dx
                        } else if (draggingDownQuit) {
                            activeAppLayer.dragOffsetY = Math.max(0, dy)
                        }
                    }
                    onReleased: function(mouse) {
                        var dx = mouse.x - startX
                        var dy = mouse.y - startY
                        var elapsed = Math.max(1, Date.now() - startTime)
                        var avgVy = dy / elapsed
                        var avgVx = dx / elapsed
                        var effVy = Math.max(vy, avgVy)
                        var effVx = Math.abs(vx) > Math.abs(avgVx) ? vx : avgVx
                        activeAppLayer.dragging = false
                        if (draggingDownQuit && (dy > activeAppLayer.height * 0.30 || effVy > 0.5)) {
                            activeAppLayer.dragOffsetY = 0
                            root.closeOpenApp(root.activeAppId)
                        } else if (draggingHoriz && (Math.abs(dx) > activeAppLayer.width * 0.25 || Math.abs(effVx) > 0.5)) {
                            activeAppLayer.dragOffsetY = 0
                            root.minimizeActiveApp()
                        } else {
                            activeAppLayer.dragOffsetX = 0
                            activeAppLayer.dragOffsetY = 0
                        }
                        draggingHoriz = false
                        draggingDownQuit = false
                    }
                    onCanceled: { activeAppLayer.dragging = false; activeAppLayer.dragOffsetX = 0; activeAppLayer.dragOffsetY = 0; draggingHoriz = false; draggingDownQuit = false }
                }

                // Bottom Gesture Bar: swipe left or right at the bottom to switch open apps
                Rectangle {
                    id: bottomSwitchBar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: root.bottomBarEnabled ? 34 : 0
                    visible: root.bottomBarEnabled
                    color: "transparent"
                    border.color: "transparent"
                    border.width: 0
                    z: 20
                    opacity: 0.55

                    Rectangle {
                        id: bottomPill
                        anchors.centerIn: parent
                        width: 132
                        height: 5
                        radius: 3
                        color: bottomSwipeArea.pressed ? "#00ff66" : "#6c8299"
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MouseArea {
                        id: bottomSwipeArea
                        anchors.fill: parent
                        property real startX: 0
                        onPressed: function(mouse) { startX = mouse.x }
                        onReleased: function(mouse) {
                            var dx = mouse.x - startX
                            if (Math.abs(dx) > 36) {
                                root.switchActiveApp(dx < 0 ? 1 : -1)
                            }
                        }
                    }
                }

                // Floating switch pill toast
                Rectangle {
                    visible: root.switchHintText !== ""
                    anchors.bottom: bottomSwitchBar.top
                    anchors.bottomMargin: 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    radius: 14
                    color: "#eb0b1c2a"
                    border.color: root.accentColor
                    border.width: 1
                    implicitWidth: switchLbl.implicitWidth + 24
                    implicitHeight: 28
                    z: 25
                    Text {
                        id: switchLbl
                        anchors.centerIn: parent
                        text: root.switchHintText
                        color: "#f2f8ff"
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
            }

            // Harmattan status menu opens strictly from StatusBar swipe/tap so it
            // never interferes with swiping down from the top of an app to quit.

            // Harmattan status menu: quick tiles, sliders, firewall and latest events
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: root.drawerOpen ? 400 : 0
                clip: true
                color: HarmattanTheme.bgDrawer
                border.color: HarmattanTheme.borderSubtle
                Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                ListModel {
                    id: quickTiles
                    ListElement { label: "Wi-Fi"; glyph: "Wi"; active: true }
                    ListElement { label: "Mobile data"; glyph: "4G"; active: true }
                    ListElement { label: "Silent"; glyph: "MUTE"; active: false }
                    ListElement { label: "Airplane"; glyph: "AIR"; active: false }
                    ListElement { label: "Bluetooth"; glyph: "BT"; active: false }
                    ListElement { label: "Hotspot"; glyph: "HS"; active: false }
                    ListElement { label: "Portrait lock"; glyph: "PLK"; active: false }
                    ListElement { label: "Battery saver"; glyph: "BAT"; active: false }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    anchors.bottomMargin: 36
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true

                        Column {
                            spacing: 2

                            Text {
                                text: "HARMATTAN STATUS MENU"
                                color: HarmattanTheme.textMuted
                                font.pixelSize: 10
                                font.letterSpacing: 1.1
                            }

                            Text {
                                text: Qt.formatDate(new Date(), "dddd, d MMMM")
                                color: HarmattanTheme.textPrimary
                                font.pixelSize: 17
                                font.weight: Font.Light
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: Qt.formatTime(new Date(), "hh:mm")
                            color: HarmattanTheme.accentCyan
                            font.pixelSize: 22
                            font.weight: Font.Light
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 4
                        rowSpacing: 8
                        columnSpacing: 8

                        Repeater {
                            model: quickTiles

                            Rectangle {
                                Layout.fillWidth: true
                                height: 56
                                radius: 10
                                color: model.active ? "#0b2a3d" : HarmattanTheme.bgCard
                                border.color: model.active ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Text {
                                        text: model.glyph
                                        color: model.active ? HarmattanTheme.accentCyan : HarmattanTheme.textMuted
                                        font.pixelSize: 11
                                        font.bold: true
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }

                                    Text {
                                        text: model.label
                                        color: model.active ? HarmattanTheme.textPrimary : HarmattanTheme.textMuted
                                        font.pixelSize: 10
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        quickTiles.setProperty(index, "active", !model.active)
                                        if (model.label === "Wi-Fi") root.wifiOn = !root.wifiOn
                                        if (model.label === "Portrait lock") root.portraitLock = !root.portraitLock
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Brightness"
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                        }

                        Slider {
                            id: brightnessSlider
                            Layout.fillWidth: true
                            from: 20
                            to: 100
                            value: root.screenBrightness
                            onMoved: root.screenBrightness = Math.round(value)
                            onValueChanged: root.screenBrightness = Math.round(value)
                        }

                        Text {
                            text: Math.round(brightnessSlider.value) + "%"
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Volume"
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                        }

                        Slider {
                            id: volumeSlider
                            Layout.fillWidth: true
                            from: 0
                            to: 100
                            value: 80
                        }

                        Text {
                            text: Math.round(volumeSlider.value) + "%"
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "PRIME FIREWALL"
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 10
                            font.letterSpacing: 1
                        }

                        Button {
                            text: "Strict"
                            highlighted: root.firewallMode === "strict"
                            onClicked: root.firewallMode = "strict"
                        }

                        Button {
                            text: "Balanced"
                            highlighted: root.firewallMode === "balanced"
                            onClicked: root.firewallMode = "balanced"
                        }

                        Button {
                            text: "Audit"
                            highlighted: root.firewallMode === "audit"
                            onClicked: root.firewallMode = "audit"
                        }

                        Button {
                            text: "Panic"
                            highlighted: root.firewallMode === "panic"
                            onClicked: root.firewallMode = "panic"
                        }

                        Item { Layout.fillWidth: true }

                        Button {
                            text: "Power off"
                            onClicked: {
                                root.drawerOpen = false
                                root.shutdownNow()
                            }
                        }

                        Button {
                            text: "Close"
                            onClicked: root.drawerOpen = false
                        }
                    }

                    Text {
                        text: "LATEST • SWIPE RIGHT TO CLEAR"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 10
                        font.letterSpacing: 1
                        Layout.fillWidth: true
                    }

                    // Recent notifications. Swipe one left to right to clear it,
                    // the same gesture as the lock screen and the Events pane.
                    Repeater {
                        model: Math.min(root.eventFeed.length, 3)

                        Item {
                            id: drawerNoteRow
                            Layout.fillWidth: true
                            height: 34
                            property real dragX: 0

                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: "#0f3d27"
                                border.color: "#1f7a52"
                                border.width: 1
                                visible: drawerNoteRow.dragX > 2
                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Clear"
                                    color: "#9fffca"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                            Rectangle {
                                width: parent.width
                                height: parent.height
                                x: drawerNoteRow.dragX
                                radius: 8
                                color: "#0e151e"
                                border.color: HarmattanTheme.borderSubtle
                                border.width: 1
                                Text {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: root.eventFeed[index] ? (root.eventFeed[index].title + " — " + root.eventFeed[index].body) : ""
                                    color: HarmattanTheme.textMuted
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                property real startX: 0
                                property real startY: 0
                                onPressed: function(mouse) { startX = mouse.x; startY = mouse.y; drawerNoteRow.dragX = 0 }
                                onPositionChanged: function(mouse) {
                                    if (!pressed) return
                                    var dx = mouse.x - startX
                                    var dy = mouse.y - startY
                                    if (dx > 0 && Math.abs(dx) > Math.abs(dy) * 0.6)
                                        drawerNoteRow.dragX = Math.max(0, dx)
                                }
                                onReleased: function(mouse) {
                                    if (drawerNoteRow.dragX > 72) root.dismissEvent(index)
                                    drawerNoteRow.dragX = 0
                                }
                                onCanceled: drawerNoteRow.dragX = 0
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.eventFeed.length === 0
                        text: "No events yet."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                    }
                }

                // Swipe down or up to close the Harmattan Status Menu
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 32
                    color: "transparent"
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        width: 46
                        height: 4
                        radius: 2
                        color: "#3a4a5c"
                    }
                    MouseArea {
                        anchors.fill: parent
                        property real startY: 0
                        onPressed: function(mouse) { startY = mouse.y }
                        onReleased: function(mouse) {
                            if (Math.abs(startY - mouse.y) > 18) root.closeStatusMenu()
                        }
                    }
                }
            }
        }
        }
    }

    // Harmattan lock screen: time, date, notifications and always-on display.
    LockScreen {
        id: lockScreen
        anchors.fill: parent
        z: 90
        visible: root.locked
        aodOn: root.aodActive
        notifications: root.eventFeed
        requireCredential: root.locked && root.credentialActive()
        pinEnabled: root.securityPinEnabled && root.securityPin.length > 0
        pinCode: root.securityPin
        passwordEnabled: root.securityPasswordEnabled && root.securityPassword.length > 0
        passwordValue: root.securityPassword
        faceEnabled: root.securityFaceEnabled && root.deviceFaceSupported
        fingerprintEnabled: root.securityFingerprintEnabled && root.deviceFingerprintSupported
        onUnlocked: { root.locked = false; root.aodActive = false }
        onAodChanged: function(on) { root.aodActive = on }
        onNotificationDismissed: function(index) { root.dismissEvent(index) }
        wallpaperSource: root.wallpaperSource(root.effectiveLockWallpaper())
        wallpaperColor: root.wallpaperColor(root.effectiveLockWallpaper())
        ownerMessage: root.ownerMessage
        clockStyle: root.lockClockStyle
    }

    // Incoming call screen with animated ripple rings (answered through oFono).
    IncomingCallOverlay {
        id: incomingCallOverlay
        caller: root.incomingCaller !== "" ? root.incomingCaller : "Unknown caller"
        visible: root.incomingCall && !root.shuttingDown
        onAnswered: {
            shellIpc.call("call answer " + root.incomingCallPath, function(d) {})
            var feed = root.eventFeed.slice()
            feed.unshift({ title: "Call answered", body: (root.incomingCaller !== "" ? root.incomingCaller : "Unknown caller") + " connected.", tag: "PHONE", time: "Now" })
            root.eventFeed = feed
            root.incomingCall = false
            root.locked = false
            root.aodActive = false
            root.launchApp("phone", "Phone", "Dialer & Calls", "#38a832")
        }
        onDeclined: {
            shellIpc.call("call hangup " + root.incomingCallPath, function(d) {})
            var feed = root.eventFeed.slice()
            feed.unshift({ title: "Call declined", body: (root.incomingCaller !== "" ? root.incomingCaller : "Unknown caller") + " was declined.", tag: "PHONE", time: "Now" })
            root.eventFeed = feed
            root.incomingCall = false
        }
    }

    // First-boot tutorial: three-pane swipe, bottom bar, notch and lock gestures.
    Rectangle {
        id: tutorialOverlay
        anchors.fill: parent
        z: 145
        visible: root.tutorialOpen
        color: "#f2050910"
        property int step: 0
        readonly property var steps: [
            { title: "Welcome to Prime Harmattan OS", body: "Swipe left and right on the home screen to move between Events, Applications and Open Applications." },
            { title: "Bottom switch bar", body: "Swipe left or right on the bottom bar to switch open apps. Swipe up inside an app to go back to Open Applications." },
            { title: "Prime Assistant notch", body: "Touch and hold the green neon notch at the bottom to open Prime Assistant and speak aloud." },
            { title: "Lock screen", body: "Swipe up, left or right to unlock. Swipe a notification left to right to clear it." }
        ]
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 460)
            height: tutCol.implicitHeight + 40
            radius: 22
            color: "#0e1c2a"
            border.color: "#2a4a66"
            border.width: 1
            ColumnLayout {
                id: tutCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 22
                spacing: 12
                Text { text: "STEP " + (tutorialOverlay.step + 1) + " OF " + tutorialOverlay.steps.length; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; font.letterSpacing: 1 }
                Text { text: tutorialOverlay.steps[tutorialOverlay.step].title; color: HarmattanTheme.textPrimary; font.pixelSize: 20; font.bold: true; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Text { text: tutorialOverlay.steps[tutorialOverlay.step].body; color: HarmattanTheme.textSecondary; font.pixelSize: 13; lineHeight: 1.45; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Button { text: "Skip"; onClicked: root.finishTutorial() }
                    Item { Layout.fillWidth: true }
                    Button { visible: tutorialOverlay.step > 0; text: "Back"; onClicked: tutorialOverlay.step -= 1 }
                    Button {
                        text: tutorialOverlay.step < tutorialOverlay.steps.length - 1 ? "Next" : "Done"
                        highlighted: true
                        onClicked: {
                            if (tutorialOverlay.step < tutorialOverlay.steps.length - 1) tutorialOverlay.step += 1
                            else root.finishTutorial()
                        }
                    }
                }
            }
        }
    }

    BootAnimation {
        id: bootAnim
        anchors.fill: parent
        z: 100
        welcomeText: root.tr("welcome")
        // After each successful boot-up the OS stays on the lock screen. It asks
        // for PIN, password, face or fingerprint only if the Operator set one up.
        onFinished: {
            root.locked = true
            root.aodActive = false
            if (!root.tutorialSeen) {
                tutorialOverlay.step = 0
                root.tutorialOpen = true
            }
        }
    }

    // Shutdown animation: Goodbye, Prime Operator on a dark screen.
    ShutdownAnimation {
        id: shutdownAnim
        anchors.fill: parent
        z: 120
        visible: root.shuttingDown
        onPowerOn: {
            root.shuttingDown = false
            root.locked = true
            root.aodActive = false
            bootAnim.start()
            Qt.callLater(function() { bootAnim.markOsReady() })
        }
    }

    // Screen time monitoring for the Prime Operator. On by default. It warns at
    // 3, 5, 7 and 10 hours and tells the effect of high screen time on the brain.
    Timer {
        id: screenTimeTimer
        interval: 60000
        repeat: true
        running: !root.locked && !root.shuttingDown
        onTriggered: {
            root.screenTimeMinutes += 1
            if (!root.screenTimeAlerts) return
            var m = root.screenTimeMinutes
            var level = m >= 600 ? 10 : m >= 420 ? 7 : m >= 300 ? 5 : m >= 180 ? 3 : 0
            if (level > root.screenTimeWarned) {
                root.screenTimeWarned = level
                var brain = level >= 10 ? "Over 10 hours: sleep, attention and memory are at high risk. The brain needs rest now."
                    : level >= 7 ? "7 hours or more: the brain gets less deep sleep and focus drops."
                    : level >= 5 ? "5 hours or more: eye strain, headaches and lower concentration can start."
                    : "3 hours or more: the brain gets less time to rest and reset."
                var copy = root.eventFeed.slice()
                copy.unshift({ title: "Screen time warning: " + level + " hours", body: brain + " Take a break and rest your eyes.", tag: "PRIME AOS", time: "Now" })
                root.eventFeed = copy
            }
        }
    }

    // Night-light warm blue-light filter overlay (controlled from Settings)
    Rectangle {
        anchors.fill: parent
        color: "#ff9b30"
        opacity: root.nightLight ? 0.14 : 0.0
        z: 130
        visible: opacity > 0.001
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    // Color-blind assist overlay (tints the shell per the chosen mode)
    Rectangle {
        anchors.fill: parent
        z: 131
        visible: root.colorBlindMode !== "None"
        opacity: 0.18
        color: root.colorBlindMode === "Protanopia" ? "#ff0000"
            : (root.colorBlindMode === "Deuteranopia" ? "#00ff00"
            : (root.colorBlindMode === "Tritanopia" ? "#0000ff" : "transparent"))
    }

    // Prime Assistant interactive animated avatar popup (summoned by touching & holding green neon notch)
    PrimeAssistantPopup {
        id: primeAssistantPopup
        voiceLang: root.systemLanguage === "tw" ? "tw" : "en"
        firewallMode: root.firewallMode
        wifiOn: root.wifiOn
        accentColor: root.accentColor
        onFirewallModeRequested: function(m) { root.firewallMode = m }
        onWifiRequested: function(on) { root.wifiOn = on }
        onAppRequested: function(appId) { root.launchApp(appId, appId, "Opened by Prime Assistant", "#2b3540") }
        onSpeakRequested: function(text, lang) {
            var feed = root.eventFeed.slice()
            feed.unshift({ title: "Prime Assistant (" + (lang === "tw" ? "Asante Twi • Female" : "English • Male") + ")", body: text, tag: "PRIME-E", time: "Now" })
            root.eventFeed = feed
        }
        onAnnounce: function(title, body) {
            var feed = root.eventFeed.slice()
            feed.unshift({ title: title, body: body, tag: "PRIME-E", time: "Now" })
            root.eventFeed = feed
        }
    }

    Component.onCompleted: {
        bootAnim.start()
        Qt.callLater(function() { bootAnim.markOsReady() })
    }

    Component {
        id: firewallComp
        FirewallPanel {
            firewallMode: root.firewallMode
            encryptionOn: root.encryptionOn
            requests: root.firewallRequests
            onModeChangedByUser: function(m) { root.firewallMode = m }
            onRequestAnswered: function(id, allow) { root.answerFirewallRequest(id, allow) }
        }
    }
    Component {
        id: aosComp
        PrimeAOSApp {
            firewallMode: root.firewallMode
            onNetworkRequested: function(app, host, kind) { root.addFirewallRequest(app, host, kind) }
            onFirewallModeRequested: function(m) { root.firewallMode = m }
            onWifiRequested: function(on) { root.wifiOn = on }
            onInternetRequested: function(on) {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: on ? "Prime AOS internet on" : "Prime AOS internet off", body: on ? "Requests go through Prime Firewall and local Unbound DNS." : "Prime-1 uses local data only.", tag: "PRIME AOS", time: "Now" })
                root.eventFeed = feed
            }
            onAppRequested: function(appId) {
                root.launchApp(appId, appId, "Opened by Prime", "#2b3540")
            }
            onFitScreenRequested: root.fitScreen()
            onSpeakRequested: function(text, lang) {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: "Prime voice (" + (lang === "tw" ? "Asante Twi" : "English") + ")", body: text, tag: "VOICE", time: "Now" })
                root.eventFeed = feed
            }
            onAnnounce: function(title, body) {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: title, body: body, tag: "PRIME AOS", time: "Now" })
                root.eventFeed = feed
            }
        }
    }
    Component {
        id: terminalComp
        TerminalApp {
            onFirewallModeRequested: function(m) { root.firewallMode = m }
            onAppRequested: function(id) { root.launchApp(id, id, "Opened by Terminal", "#2b3540") }
            onRebootRequested: {
                root.locked = true
                bootAnim.start()
                Qt.callLater(function() { bootAnim.markOsReady() })
            }
            onPowerOffRequested: root.shutdownNow()
            onCloseRequested: root.closeOpenApp("terminal")
        }
    }
    Component {
        id: browserComp
        BrowserApp {
            onNetworkRequested: function(app, host, kind) { root.addFirewallRequest(app, host, kind) }
        }
    }
    Component { id: keyboardComp; KeyboardApp {} }
    Component {
        id: nfcComp
        NfcApp {
            nfcOn: root.nfcOn
            lockPayment: root.nfcLockPayment
            beamOn: root.nfcBeam
            tags: root.nfcTags
            onNfcChanged: function(on) { root.nfcOn = on }
            onLockPaymentToggled: function(on) { root.nfcLockPayment = on }
            onBeamChanged: function(on) { root.nfcBeam = on }
            onTagsUpdated: function(tags) { root.nfcTags = tags }
        }
    }
    Component { id: backupComp; BackupApp {} }
    Component { id: chessComp; ChessApp {} }
    Component {
        id: dualbootComp
        DualBootApp {
            onNextBootRequested: function(os) {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: "Dual-boot: next restart", body: os === "prime" ? "Prime Harmattan OS starts at the next restart." : "Android starts at the next restart.", tag: "DUALBOOT", time: "Now" })
                root.eventFeed = feed
            }
            onInstallRequested: {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: "Dual-boot installed", body: "Restart hook ready. Prime Harmattan OS starts at the next restart.", tag: "DUALBOOT", time: "Now" })
                root.eventFeed = feed
            }
            onRecoverRequested: {
                var feed = root.eventFeed.slice()
                feed.unshift({ title: "Dual-boot recover", body: "Android starts at the next restart. Failed count cleared.", tag: "DUALBOOT", time: "Now" })
                root.eventFeed = feed
            }
        }
    }
    Component {
        id: sysmonComp
        SystemMonitorApp {
            firewallMode: root.firewallMode
            blockedCount: root.blockedPacketsCount + root.blockedDnsCount
            openAppsCount: root.openApps.length
            encryptionOn: root.encryptionOn
            sandboxOn: root.playSandboxEnabled
        }
    }
    Component { id: recorderComp; VoiceRecorderApp {} }
    Component { id: scannerComp; ScannerApp {} }
    Component { id: vaultComp; VaultApp {} }
    Component {
        id: settingsComp
        SettingsApp {
            systemLanguage: root.systemLanguage
            wallpaperId: root.wallpaperId
            lockWallpaperId: root.lockWallpaperId
            nfcOn: root.nfcOn
            nfcLockPayment: root.nfcLockPayment
            nfcBeam: root.nfcBeam
            nfcTags: root.nfcTags
            kidsModeEnabled: root.kidsModeEnabled
            alwaysOnDisplay: root.alwaysOnDisplay
            encryptionOn: root.encryptionOn
            sandboxEnabled: root.playSandboxEnabled
            screenTimeAlerts: root.screenTimeAlerts
            wifiOn: root.wifiOn
            nightLight: root.nightLight
            fontScale: root.fontScale
            highContrast: root.highContrast
            reduceMotion: root.reduceMotion
            haptics: root.haptics
            ringtone: root.ringtone
            bottomBarEnabled: root.bottomBarEnabled
            clock24h: root.clock24h
            ownerMessage: root.ownerMessage
            lockClockStyle: root.lockClockStyle
            notifPrivacy: root.notifPrivacy
            autoLockSec: root.autoLockSec
            mediaVol: root.mediaVol
            ringVol: root.ringVol
            alarmVol: root.alarmVol
            notifVol: root.notifVol
            assistantVol: root.assistantVol
            themeMode: root.themeMode
            iconSize: root.iconSize
            fontFamily: root.fontFamily
            boldText: root.boldText
            colorBlindMode: root.colorBlindMode
            appPermissions: root.appPermissions
            onNfcChanged: function(on) { root.nfcOn = on }
            onNfcLockPaymentToggled: function(on) { root.nfcLockPayment = on }
            onNfcBeamToggled: function(on) { root.nfcBeam = on }
            onNfcTagScanned: {}
            onKidsModeChanged: function(on) {
                root.kidsModeEnabled = on
                if (on) {
                    var kids = ["phone", "messages", "contacts", "camera", "gallery", "music", "calendar", "clock", "notes", "calculator", "keyboard", "weather", "maps", "recorder", "scanner"]
                    root.openApps = root.openApps.filter(function(a) { return kids.indexOf(a.id) >= 0 })
                    root.activeAppId = ""
                }
            }
            onTutorialRequested: { tutorialOverlay.step = 0; root.tutorialOpen = true }
            onEncryptionRequested: function(on) { root.encryptionOn = on }
            onScreenTimeAlertRequested: function(on) { root.screenTimeAlerts = on }
            onPersonalizationChanged: function(key, val) {
                if (key === "lockWallpaperId") root.lockWallpaperId = val
                else if (key === "nightLight") root.nightLight = val
                else if (key === "fontScale") root.fontScale = val
                else if (key === "highContrast") root.highContrast = val
                else if (key === "reduceMotion") root.reduceMotion = val
                else if (key === "haptics") root.haptics = val
                else if (key === "ringtone") root.ringtone = val
                else if (key === "bottomBarEnabled") root.bottomBarEnabled = val
                else if (key === "clock24h") root.clock24h = val
                else if (key === "ownerMessage") root.ownerMessage = val
                else if (key === "lockClockStyle") root.lockClockStyle = val
                else if (key === "notifPrivacy") root.notifPrivacy = val
                else if (key === "autoLockSec") root.autoLockSec = val
                else if (key === "wallpaperId") root.wallpaperId = val
                else if (key === "systemLanguage") root.systemLanguage = val
                else if (key === "accentColor") root.accentColor = val
                else if (key === "wifiOn") root.wifiOn = val
                else if (key === "mediaVol") root.mediaVol = val
                else if (key === "ringVol") root.ringVol = val
                else if (key === "alarmVol") root.alarmVol = val
                else if (key === "notifVol") root.notifVol = val
                else if (key === "assistantVol") root.assistantVol = val
                else if (key === "appPermissions") root.appPermissions = val
                else if (key === "themeMode") root.themeMode = val
                else if (key === "iconSize") root.iconSize = val
                else if (key === "fontFamily") root.fontFamily = val
                else if (key === "boldText") root.boldText = val
                else if (key === "colorBlindMode") root.colorBlindMode = val
            }
            pinActive: root.securityPinEnabled
            pinCode: root.securityPin
            passwordActive: root.securityPasswordEnabled
            passwordValue: root.securityPassword
            faceEnabled: root.securityFaceEnabled
            fingerprintEnabled: root.securityFingerprintEnabled
            lockOnBoot: root.securityLockOnBoot
            faceSupported: root.deviceFaceSupported
            fingerprintSupported: root.deviceFingerprintSupported
            vpnEnabled: root.vpnEnabled
            vpnName: root.vpnName
            onPinChanged: function(pin) {
                root.securityPin = String(pin)
                root.securityPinEnabled = root.securityPin.length > 0
            }
            onPasswordChanged: function(pw) {
                root.securityPassword = String(pw)
                root.securityPasswordEnabled = root.securityPassword.length > 0
            }
            onFaceChanged: function(on) { root.securityFaceEnabled = on }
            onFingerprintChanged: function(on) { root.securityFingerprintEnabled = on }
            onLockOnBootToggleRequested: function(on) { root.securityLockOnBoot = on }
            onVpnChanged: function(on, name) {
                root.vpnEnabled = on
                if (name && name.length > 0) root.vpnName = name
            }
            onSandboxChanged: function(on) {
                root.playSandboxEnabled = on
                if (!on && root.activeAppId === "playstore") root.minimizeActiveApp()
            }
            onAodRequested: function(on) {
                root.alwaysOnDisplay = on
                if (root.locked) root.aodActive = on
            }
            onPowerOffRequested: root.shutdownNow()
        }
    }
    Component {
        id: dailyAppComp
        DailyApps {
            appId: root.activeAppId
            sandboxEnabled: root.playSandboxEnabled
            screenTimeMinutes: root.screenTimeMinutes
            activeModelName: "Prime-1"
            onSandboxChanged: function(on) {
                root.playSandboxEnabled = on
                if (!on && root.activeAppId === "playstore") root.minimizeActiveApp()
            }
            onNetworkRequested: function(app, host, kind) { root.addFirewallRequest(app, host, kind) }
            onAppRequested: function(appId) { root.launchApp(appId, appId, "Opened by app", "#2b3540") }
        }
    }

    // Screen brightness dimmer controlled by the Harmattan Status Menu brightness bar.
    Rectangle {
        anchors.fill: parent
        z: 200
        color: "#000000"
        opacity: Math.max(0, Math.min(0.65, (100 - root.screenBrightness) / 100 * 0.65))
        visible: opacity > 0.005
    }
}
