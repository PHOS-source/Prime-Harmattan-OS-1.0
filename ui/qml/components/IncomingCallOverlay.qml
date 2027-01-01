import QtQuick
import QtQuick.Layouts
import "../theme"

// Full-screen incoming call screen with animated ripple rings.
// Shown by main.qml when oFono reports an incoming call.
Item {
    id: root
    property string caller: ""
    property string subtitle: "Incoming call"
    signal answered()
    signal declined()

    anchors.fill: parent
    visible: false
    z: 110
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }

    Rectangle {
        anchors.fill: parent
        color: "#f2050a12"
    }

    // Slow glow behind the avatar.
    Rectangle {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -70
        width: 250; height: 250; radius: 125
        color: "transparent"
        border.color: "#0e4a63"
        border.width: 1
        opacity: 0.55
        scale: 1
        SequentialAnimation on scale {
            loops: Animation.Infinite
            running: root.visible
            NumberAnimation { to: 1.12; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
        }
    }

    // Expanding ripple rings.
    Item {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -70
        width: 1; height: 1

        Repeater {
            model: 3
            Rectangle {
                id: ring
                anchors.centerIn: parent
                width: 128; height: 128; radius: 64
                color: "transparent"
                border.color: "#00d9ff"
                border.width: 2
                scale: 0.75
                opacity: 0.0

                SequentialAnimation {
                    loops: Animation.Infinite
                    running: root.visible
                    PauseAnimation { duration: ring.index * 600 }
                    ParallelAnimation {
                        NumberAnimation { target: ring; property: "scale"; from: 0.75; to: 2.15; duration: 1800; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ring; property: "opacity"; from: 0.8; to: 0.0; duration: 1800; easing.type: Easing.OutCubic }
                    }
                    PauseAnimation { duration: 1800 - ring.index * 600 }
                }
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(root.width - 40, 380)
        spacing: 14

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "INCOMING CALL"
            color: HarmattanTheme.accentCyan
            font.pixelSize: 12
            font.bold: true
            font.letterSpacing: 2
        }

        // Pulsing caller avatar.
        Rectangle {
            id: avatar
            Layout.alignment: Qt.AlignHCenter
            width: 112; height: 112; radius: 56
            color: "#0f3d27"
            border.color: HarmattanTheme.accentShield
            border.width: 2
            scale: 1
            Text {
                anchors.centerIn: parent
                text: "☎"
                color: HarmattanTheme.accentCyan
                font.pixelSize: 46
            }
            SequentialAnimation on scale {
                loops: Animation.Infinite
                running: root.visible
                NumberAnimation { to: 1.08; duration: 550; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 550; easing.type: Easing.InOutSine }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.caller !== "" ? root.caller : "Unknown caller"
            color: HarmattanTheme.textPrimary
            font.pixelSize: 30
            font.weight: Font.Light
            elide: Text.ElideRight
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.subtitle
            color: HarmattanTheme.textMuted
            font.pixelSize: 12
        }

        Item { Layout.preferredHeight: 10 }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 56

            // Decline.
            ColumnLayout {
                spacing: 8
                Rectangle {
                    id: declineBtn
                    width: 74; height: 74; radius: 37
                    color: "#b62323"
                    border.color: declineMa.pressed ? "#ffb3b3" : "#e04a4a"
                    border.width: 2
                    scale: declineMa.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    Text { anchors.centerIn: parent; text: "✕"; color: "#ffffff"; font.pixelSize: 26; font.bold: true }
                    MouseArea { id: declineMa; anchors.fill: parent; onClicked: root.declined() }
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "Decline"; color: HarmattanTheme.textSecondary; font.pixelSize: 12 }
            }

            // Answer.
            ColumnLayout {
                spacing: 8
                Rectangle {
                    id: answerBtn
                    width: 74; height: 74; radius: 37
                    color: HarmattanTheme.accentShield
                    border.color: answerMa.pressed ? "#b8ffd0" : "#35d07a"
                    border.width: 2
                    scale: answerMa.pressed ? 0.92 : 1.0
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    SequentialAnimation on border.width {
                        loops: Animation.Infinite
                        running: root.visible
                        NumberAnimation { to: 5; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 2; duration: 700; easing.type: Easing.InOutSine }
                    }
                    Text { anchors.centerIn: parent; text: "☎"; color: "#03120a"; font.pixelSize: 30 }
                    MouseArea { id: answerMa; anchors.fill: parent; onClicked: root.answered() }
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "Answer"; color: HarmattanTheme.textSecondary; font.pixelSize: 12 }
            }
        }
    }
}
