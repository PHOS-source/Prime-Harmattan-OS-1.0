import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../theme"

// Open Applications: Harmattan live cards.
// - Each card shows a live screen of the running app.
// - No close button by default. Press and hold a card to show the "x" at the top right.
// - Zoom in shows 4 cards (2x2). Zoom out shows 9 cards (3x3).
// - Extra open apps sit below the visible 4 or 9 cards; scroll down to see them.
Item {
    id: root
    property var apps: []
    property bool zoomOut: false
    property bool sandboxOn: true
    property string shownClose: ""
    property bool closeMode: false
    property string nowText: Qt.formatTime(new Date(), "hh:mm")
    property var camOutput: null
    readonly property bool cameraCardOpen: {
        for (var i = 0; i < apps.length; i++) {
            if (String(apps[i].id) === "camera") return true
        }
        return false
    }

    signal focusApp(string id)
    signal closeApp(string id)

    // One shared camera session keeps the live viewfinder stable when the
    // switcher refreshes; creating a camera per card made the card blink.
    MediaDevices { id: swCamDevs }
    Camera {
        id: swCam
        active: root.cameraCardOpen && root.visible && swCamDevs.videoInputs.length > 0
        focusMode: Camera.FocusModeAuto
    }
    CaptureSession {
        id: swCamSession
        camera: swCam
        videoOutput: root.camOutput
    }

    function setZoom(out) {
        if (root.zoomOut === out) return
        root.zoomOut = out
        root.shownClose = ""
        root.closeMode = false
        zoomPulse.restart()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.nowText = Qt.formatTime(new Date(), "hh:mm")
    }

    NumberAnimation { id: zoomPulse; target: grid; property: "opacity"; from: 0.65; to: 1; duration: 170 }

    function liveTitle(id, subtitle) {
        if (id === "clock") return root.nowText
        if (id === "music") return "Harmattan Breeze"
        if (id === "camera") return "Live viewfinder"
        if (id === "weather") return "18°C Clear"
        if (id === "messages") return "Alice"
        if (id === "mail") return "Inbox • 3 unread"
        if (id === "firewall") return "Prime Firewall • " + subtitle
        if (id === "terminal") return "root@prime-os:~#"
        if (id === "aos") return "Prime AOS • Prime-1 ready"
        if (id === "browser") return "Web • Chrome-style"
        if (id === "calendar") return "December 2026"
        if (id === "files") return "/sdcard/Downloads"
        if (id === "settings") return "Prime Harmattan OS 1.0"
        if (id === "maps") return "Maps • Accra, Ghana"
        if (id === "gallery") return "Gallery • 3 photos"
        if (id === "playstore") return "Play Store • Sandboxing " + (root.sandboxOn ? "on" : "off")
        return subtitle
    }

    function liveRows(id, subtitle) {
        if (id === "clock") return ["Alarm 07:00 Weekdays", "Stopwatch ready"]
        if (id === "music") return ["Prime Audio", "Playing in background"]
        if (id === "camera") return ["Back camera • 8MP", "Zero EXIF GPS"]
        if (id === "weather") return ["Accra • Clear sky", "H 18° L 11°"]
        if (id === "messages") return ["Hey, still meeting at 5 PM?", "2 threads"]
        if (id === "mail") return ["Weekly firewall report", "Play Services sandbox"]
        if (id === "firewall") return ["Strict • 0 DNS leaks", "38 DNS / 142 corp blocked"]
        if (id === "terminal") return ["help • ls • cd • cat", "Real command shell"]
        if (id === "aos") return ["12 agents standby", "Internet ON"]
        if (id === "browser") return ["kernel.org", "Zero-telemetry • Local DNS"]
        if (id === "calendar") return ["17:00 Evening Sync", "20:00 Dual-Boot test"]
        if (id === "files") return ["signal-android16.apk", "vlc-arm64.apk"]
        if (id === "settings") return ["Wi-Fi ON • Firewall strict", "Background apps: quit"]
        if (id === "maps") return ["Accra, Ghana", "Offline map ready"]
        if (id === "gallery") return ["3 photos", "Zero-EXIF"]
        if (id === "playstore") return ["Android 7-17 apps", "Runs only while sandboxing is on"]
        return [subtitle ? subtitle : "Background app"]
    }

    function liveProgress(id) {
        if (id === "music") return 0.34
        if (id === "tasks") return 0.25
        if (id === "firewall") return 0.8
        return -1
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        anchors.bottomMargin: 36
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Open Applications"
                color: HarmattanTheme.textPrimary
                font.pixelSize: 16
                font.weight: Font.Light
            }
            Item { Layout.fillWidth: true }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridView {
                id: grid
                anchors.fill: parent
                cellWidth: width / (root.zoomOut ? 3 : 2)
                cellHeight: root.zoomOut ? Math.min(170, height / 3) : Math.min(260, height / 2)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.apps

                delegate: Item {
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        id: wrap
                        anchors.fill: parent
                        anchors.margins: 8
                        radius: HarmattanTheme.cardRadius
                        color: HarmattanTheme.bgCard
                        border.color: (root.closeMode || modelData.id === root.shownClose) ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle

                        // Live screen of the running app
                        Rectangle {
                            id: live
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: HarmattanTheme.cardRadius
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#14283c" }
                                GradientStop { position: 1.0; color: "#07101a" }
                            }
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: root.zoomOut ? 8 : 12
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Rectangle { width: 6; height: 6; radius: 3; color: HarmattanTheme.accentShield }
                                    Text {
                                        Layout.fillWidth: true
                                        text: "LIVE • " + modelData.name
                                        color: HarmattanTheme.textMuted
                                        font.pixelSize: root.zoomOut ? 8 : 9
                                        elide: Text.ElideRight
                                    }
                                }

                                // Camera viewfinder
                                Rectangle {
                                    visible: modelData.id === "camera"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 8
                                    color: "#0a1420"
                                    border.color: "#2a3f55"
                                    VideoOutput {
                                        id: swCamOut
                                        anchors.fill: parent
                                        fillMode: VideoOutput.PreserveAspectCrop
                                        visible: root.cameraCardOpen && swCamDevs.videoInputs.length > 0
                                        Component.onCompleted: if (modelData.id === "camera") root.camOutput = swCamOut
                                        Component.onDestruction: if (root.camOutput === swCamOut) root.camOutput = null
                                    }
                                    Rectangle { x: parent.width / 3; y: 0; width: 1; height: parent.height; color: "#ffffff22" }
                                    Rectangle { x: parent.width * 2 / 3; y: 0; width: 1; height: parent.height; color: "#ffffff22" }
                                    Rectangle { y: parent.height / 3; x: 0; height: 1; width: parent.width; color: "#ffffff22" }
                                    Rectangle { y: parent.height * 2 / 3; x: 0; height: 1; width: parent.width; color: "#ffffff22" }
                                }

                                // Browser mini screen
                                ColumnLayout {
                                    visible: modelData.id === "browser"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 3
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: root.zoomOut ? 14 : 18
                                        radius: 4
                                        color: "#35363a"
                                        Text {
                                            anchors.fill: parent
                                            anchors.leftMargin: 5
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Web"
                                            color: "#e8eaed"
                                            font.pixelSize: root.zoomOut ? 8 : 10
                                            elide: Text.ElideRight
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: root.zoomOut ? 14 : 18
                                        radius: 9
                                        color: "#202124"
                                        border.color: "#4a4d52"
                                        Text {
                                            anchors.fill: parent
                                            anchors.leftMargin: 6
                                            verticalAlignment: Text.AlignVCenter
                                            text: "🔒 kernel.org"
                                            color: "#e8eaed"
                                            font.pixelSize: root.zoomOut ? 7 : 9
                                            elide: Text.ElideRight
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 4
                                        color: "#202124"
                                        Text {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            text: "The Linux Kernel Archives\nLoaded via local Unbound DNS"
                                            color: "#c4c7c5"
                                            font.pixelSize: root.zoomOut ? 7 : 9
                                            wrapMode: Text.WordWrap
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                // Terminal mini screen
                                Rectangle {
                                    visible: modelData.id === "terminal"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: "#05080c"
                                    border.color: "#263445"
                                    Text {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        text: "root@prime-os:~# ls\nnotes.txt  todo.md\nroot@prime-os:~# _"
                                        color: "#c9f5d4"
                                        font.family: "monospace"
                                        font.pixelSize: root.zoomOut ? 7 : 9
                                        wrapMode: Text.Wrap
                                    }
                                }

                                // Generic live content
                                Text {
                                    visible: modelData.id !== "camera" && modelData.id !== "browser" && modelData.id !== "terminal"
                                    Layout.fillWidth: true
                                    text: root.liveTitle(modelData.id, modelData.subtitle)
                                    color: HarmattanTheme.textPrimary
                                    font.pixelSize: modelData.id === "clock" ? (root.zoomOut ? 26 : 40) : (root.zoomOut ? 12 : 15)
                                    font.weight: modelData.id === "clock" ? Font.Light : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Repeater {
                                    model: (modelData.id === "camera" || modelData.id === "browser" || modelData.id === "terminal") ? [] : root.liveRows(modelData.id, modelData.subtitle)
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        color: HarmattanTheme.textSecondary
                                        font.pixelSize: root.zoomOut ? 9 : 11
                                        elide: Text.ElideRight
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                Rectangle {
                                    visible: root.liveProgress(modelData.id) >= 0
                                    Layout.fillWidth: true
                                    height: 4
                                    radius: 2
                                    color: "#1b2c3f"
                                    Rectangle {
                                        width: parent.width * Math.max(0, root.liveProgress(modelData.id))
                                        height: parent.height
                                        radius: 2
                                        color: HarmattanTheme.accentCyan
                                    }
                                }
                            }
                        }

                        // Tap to open, press and hold to show the close badge.
                        MouseArea {
                            anchors.fill: parent
                            pressAndHoldInterval: 550
                            onClicked: {
                                if (root.closeMode) {
                                    root.closeMode = false
                                    root.shownClose = ""
                                } else if (root.shownClose === modelData.id) {
                                    root.shownClose = ""
                                } else {
                                    root.focusApp(modelData.id)
                                }
                            }
                            onPressAndHold: { root.closeMode = true; root.shownClose = modelData.id }
                        }
                    }

                    // Close badge: only visible after a long press. Sits at the top-right corner.
                    Rectangle {
                        visible: root.shownClose === modelData.id || root.closeMode
                        z: 12
                        width: 28
                        height: 28
                        radius: 14
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 2
                        anchors.rightMargin: 2
                        color: HarmattanTheme.accentDanger
                        border.color: "#ffffff66"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: "#ffffff"
                            font.pixelSize: 15
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.closeApp(modelData.id)
                            }
                        }
                    }
                }
            }

            PinchArea {
                anchors.fill: parent
                property bool handled: false
                onPinchStarted: handled = false
                onPinchUpdated: function(pinch) {
                    if (handled) return
                    if (pinch.scale > 1.18) { root.setZoom(false); handled = true }
                    else if (pinch.scale < 0.84) { root.setZoom(true); handled = true }
                }
                onPinchFinished: handled = false
            }
        }
    }
}
