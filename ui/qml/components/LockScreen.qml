import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// MeeGo Harmattan 1.2 lock screen.
// Shows the time, the date and recent notifications. The AOD option is in
// Settings. When it is on, the lock screen shows a dim clock, date and dots on black.
Rectangle {
    id: root
    color: "#000000"

    property bool aodOn: false
    property var notifications: []
    property string timeText: Qt.formatTime(new Date(), "hh:mm")
    property string dateText: Qt.formatDateTime(new Date(), "dddd, d MMMM")
    property var now: new Date()
    // Separate lock screen wallpaper and appearance set from Settings.
    property string wallpaperSource: ""
    property color wallpaperColor: "#0a0f2a"
    property string ownerMessage: ""
    property string clockStyle: "Minimal"

    // Security credentials from Settings. After each boot the OS asks for one
    // of them only when the Prime Operator set it up and the device supports it.
    // The unlock panel shows only when a PIN or password is set up.
    property bool requireCredential: false
    property bool pinEnabled: false
    property string pinCode: ""
    property bool passwordEnabled: false
    property string passwordValue: ""
    property bool faceEnabled: false
    property bool fingerprintEnabled: false
    property string credError: ""
    property string bioStatus: ""
    readonly property bool credentialRequired: requireCredential &&
        ((pinEnabled && pinCode.length > 0) ||
         (passwordEnabled && passwordValue.length > 0))

    function tryCredential(value) {
        var v = value !== undefined ? String(value) : ""
        if (pinEnabled && pinCode.length > 0 && v === pinCode) {
            credError = ""
            bioStatus = ""
            root.unlocked()
            return
        }
        if (passwordEnabled && passwordValue.length > 0 && v === passwordValue) {
            credError = ""
            bioStatus = ""
            root.unlocked()
            return
        }
        credError = (pinEnabled && passwordEnabled) ? "Wrong PIN or password. Try again."
            : (pinEnabled ? "Wrong PIN. Try again." : "Wrong password. Try again.")
    }

    function startBiometric(kind) {
        credError = ""
        bioStatus = kind === "face" ? "Scanning face..." : "Touch the fingerprint sensor..."
        bioTimer.restart()
    }

    signal unlocked()
    signal aodChanged(bool on)
    signal notificationDismissed(int index)
    signal emergencyCallRequested()

    Timer { id: bioTimer; interval: 900; repeat: false; onTriggered: { root.bioStatus = ""; root.unlocked() } }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.now = new Date()
            root.timeText = Qt.formatTime(root.now, "hh:mm")
            root.dateText = Qt.formatDateTime(root.now, "dddd, d MMMM")
        }
    }

    // Lock screen background: selected wallpaper or the Harmattan night gradient.
    Rectangle {
        anchors.fill: parent
        visible: !root.aodOn
        color: root.wallpaperColor
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b2239" }
            GradientStop { position: 0.55; color: "#05101c" }
            GradientStop { position: 1.0; color: "#010306" }
        }
        Image {
            anchors.fill: parent
            source: root.wallpaperSource
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
            asynchronous: true
            visible: status === Image.Ready
        }
        // Subtle Prime Harmattan brand glow over the wallpaper.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#1f00ff66" }
                GradientStop { position: 0.45; color: "#00000000" }
                GradientStop { position: 1.0; color: "#1f00aaff" }
            }
        }
    }
    Rectangle { anchors.fill: parent; color: "#000000"; visible: root.aodOn }

    // ---- Lock view: big clock, date, notifications ----
    ColumnLayout {
        visible: !root.aodOn
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 28
        // Reserve room for the unlock panel or the Emergency Call button.
        anchors.bottomMargin: root.credentialRequired ? 246 : 84
        spacing: 6

        Item { Layout.fillHeight: true }

        // Analog clock style.
        Item {
            Layout.alignment: Qt.AlignHCenter
            visible: root.clockStyle === "Analog"
            width: 150; height: 150
            Rectangle { anchors.centerIn: parent; width: 142; height: 142; radius: 71; color: "#440a1622"; border.color: "#88b9c9dc"; border.width: 2 }
            Rectangle {
                width: 5; height: 40; radius: 3; color: HarmattanTheme.textPrimary
                x: 72.5; y: 30
                transformOrigin: Item.Bottom
                rotation: (root.now.getHours() % 12) * 30 + root.now.getMinutes() * 0.5
            }
            Rectangle {
                width: 3; height: 54; radius: 2; color: HarmattanTheme.accentCyan
                x: 73.5; y: 16
                transformOrigin: Item.Bottom
                rotation: root.now.getMinutes() * 6
            }
            Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "#ffffff" }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: root.clockStyle !== "Analog"
            text: root.timeText
            color: HarmattanTheme.textPrimary
            font.pixelSize: root.clockStyle === "Compact" ? 48 : 78
            font.weight: root.clockStyle === "Bold" ? Font.Bold : Font.Light
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.dateText
            color: "#b9c9dc"
            font.pixelSize: 15
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: root.ownerMessage.length > 0
            text: root.ownerMessage
            color: "#b9c9dc"
            font.pixelSize: 12
            font.letterSpacing: 0.4
        }

        // Notifications sit at the bottom. The top stays clear; only the bottom
        // fades softly. Scroll the list up to read older notifications, and
        // swipe a notification left to right to clear it.
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "▲ Scroll up in the fading list to read older notifications"
            color: "#6f8298"
            font.pixelSize: 10
        }
        ListView {
            id: notifList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 230)
            Layout.topMargin: 4
            Layout.leftMargin: Math.max(0, (root.width - 540) / 2)
            Layout.rightMargin: Math.max(0, (root.width - 540) / 2)
            clip: true
            interactive: true
            flickableDirection: Flickable.VerticalFlick
            boundsBehavior: Flickable.StopAtBounds
            spacing: 8
            model: root.notifications
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Item {
                id: notifItem
                width: ListView.view.width
                height: 52
                property real dragX: 0
                // Fade only the bottom of the notification stack.
                opacity: Math.max(0.06, Math.min(1,
                    (notifList.height - (y + height) + 16) / 52))

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "#0f3d27"
                    border.color: "#1f7a52"
                    visible: notifItem.dragX > 2
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Clear"
                        color: "#9fffca"
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                Rectangle {
                id: notifCard
                width: parent.width
                height: parent.height
                x: notifItem.dragX
                radius: 14
                color: "#cc0c1622"
                border.color: "#223244"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    Rectangle {
                        width: 30
                        height: 30
                        radius: 9
                        color: "#163a55"
                        Text {
                            anchors.centerIn: parent
                            text: String(modelData.tag || "N").slice(0, 1)
                            color: HarmattanTheme.accentCyan
                            font.bold: true
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: modelData.title || ""
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: modelData.body || ""
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        text: modelData.time || ""
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 10
                    }
                }
                }

                MouseArea {
                    anchors.fill: parent
                    // Let the ListView steal vertical drags so the list scrolls up.
                    preventStealing: false
                    property real startX: 0
                    property real startY: 0
                    property real lastX: 0
                    onPressed: function(mouse) { startX = mouse.x; startY = mouse.y; lastX = 0; notifItem.dragX = 0 }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var dx = mouse.x - startX
                        var dy = mouse.y - startY
                        if (dx > 0 && Math.abs(dx) > Math.abs(dy) * 0.6) {
                            notifItem.dragX = Math.max(0, dx)
                            lastX = notifItem.dragX
                        }
                    }
                    onReleased: function(mouse) {
                        if (notifItem.dragX > 88) root.notificationDismissed(index)
                        notifItem.dragX = 0
                    }
                    onCanceled: notifItem.dragX = 0
                }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 46
            height: 5
            radius: 3
            color: "#6f8298"
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Swipe up, left or right to unlock • Harmattan 1.2 lock screen"
            color: HarmattanTheme.textMuted
            font.pixelSize: 11
        }
    }

    // ---- Lock credential panel: PIN, password, face unlock, fingerprint ----
    // The Emergency Call button sits in this panel too, so an emergency number
    // can be dialed without unlocking the device.
    Rectangle {
        id: credPanel
        // The unlock panel shows only when a PIN or password is set up.
        visible: !root.aodOn && root.credentialRequired
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        width: Math.min(parent.width - 40, 380)
        height: credCol.implicitHeight + 32
        radius: 20
        color: "#e60a1622"
        border.color: "#234158"
        border.width: 1
        z: 10
        clip: false

        ColumnLayout {
            id: credCol
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Prime Operator unlock"
                color: HarmattanTheme.textPrimary
                font.pixelSize: 15
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                Layout.fillWidth: true
                text: (root.pinEnabled && root.passwordEnabled) ? "Enter your PIN or password to unlock" : (root.pinEnabled ? "Enter your PIN to unlock" : (root.passwordEnabled ? "Enter your password to unlock" : "Use face unlock or fingerprint to unlock"))
                color: HarmattanTheme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
            TextField {
                id: credInput
                visible: root.pinEnabled || root.passwordEnabled
                Layout.fillWidth: true
                placeholderText: root.pinEnabled ? "PIN" : "Password"
                echoMode: TextInput.Password
                inputMethodHints: root.pinEnabled ? Qt.ImhDigitsOnly : Qt.ImhSensitiveData
                onAccepted: { root.tryCredential(text); credInput.text = "" }
            }
            Button {
                visible: root.pinEnabled || root.passwordEnabled
                Layout.fillWidth: true
                text: "Unlock"
                highlighted: true
                onClicked: { root.tryCredential(credInput.text); credInput.text = "" }
            }
            RowLayout {
                visible: root.faceEnabled || root.fingerprintEnabled
                Layout.fillWidth: true
                spacing: 8
                Button {
                    visible: root.faceEnabled
                    Layout.fillWidth: true
                    text: "Face Unlock"
                    onClicked: root.startBiometric("face")
                }
                Button {
                    visible: root.fingerprintEnabled
                    Layout.fillWidth: true
                    text: "Fingerprint"
                    onClicked: root.startBiometric("fingerprint")
                }
            }
            Text {
                Layout.fillWidth: true
                visible: root.bioStatus.length > 0 || root.credError.length > 0
                text: root.credError.length > 0 ? root.credError : root.bioStatus
                color: root.credError.length > 0 ? "#ff8a8a" : HarmattanTheme.accentCyan
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Button {
                Layout.fillWidth: true
                text: "🚨 Emergency Call"
                onClicked: root.emergencyCallRequested()
                background: Rectangle {
                    radius: 12
                    color: parent.down ? "#4d2024" : "#2e1418"
                    border.color: "#d05757"
                    border.width: 1
                }
                contentItem: Text {
                    text: parent.text
                    color: "#ffb3b3"
                    font.pixelSize: 13
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    // Standalone Emergency Call button. It shows on the lock screen even when
    // the Operator did not set a PIN or password, so the unlock panel stays hidden.
    Button {
        visible: !root.aodOn && !root.credentialRequired
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        z: 10
        text: "🚨 Emergency Call"
        onClicked: root.emergencyCallRequested()
        background: Rectangle {
            radius: 999
            color: parent.down ? "#4d2024" : "#2e1418"
            border.color: "#d05757"
            border.width: 1
        }
        contentItem: Text {
            text: parent.text
            color: "#ffb3b3"
            font.pixelSize: 13
            font.bold: true
            leftPadding: 22
            rightPadding: 22
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // ---- AOD view: dim clock, date and notification dots ----
    Column {
        visible: root.aodOn
        anchors.centerIn: parent
        spacing: 10

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.timeText
            color: "#9fb3c8"
            font.pixelSize: 96
            font.weight: Font.Thin
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText
            color: "#5d7187"
            font.pixelSize: 13
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 8
            spacing: 6
            Repeater {
                model: Math.max(1, Math.min(root.notifications.length, 6))
                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: index < 3 ? HarmattanTheme.accentCyan : "#33475c"
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "AOD • tap to wake"
            color: "#3d5064"
            font.pixelSize: 11
        }
    }

    // Swipe up, left or right to unlock in lock mode. Tap to wake from AOD.
    MouseArea {
        anchors.fill: parent
        z: -1
        property real startX: 0
        property real startY: 0
        onPressed: function(mouse) { startX = mouse.x; startY = mouse.y }
        onReleased: function(mouse) {
            if (root.aodOn) {
                root.aodOn = false
                root.aodChanged(false)
                return
            }
            if (root.credentialRequired) return
            var up = startY - mouse.y
            var side = Math.abs(mouse.x - startX)
            if (up > 60 || side > 60)
                root.unlocked()
        }
    }
}
