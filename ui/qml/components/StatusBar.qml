import QtQuick
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: bar
    height: HarmattanTheme.statusBarHeight
    color: "#000000"

    property string firewallMode: "strict"
    property int blockedCount: 0
    signal toggleDrawer()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        // Signal / Network Indicator (N9 top-left)
        Row {
            spacing: 2
            Layout.alignment: Qt.AlignVCenter
            Repeater {
                model: [4, 7, 10, 13]
                Rectangle {
                    width: 3
                    height: modelData
                    anchors.bottom: parent.bottom
                    radius: 1
                    color: HarmattanTheme.textPrimary
                }
            }
        }

        Text {
            text: "Prime Net"
            color: HarmattanTheme.textSecondary
            font.pixelSize: 12
        }

        // Prime Firewall Status Pill
        Rectangle {
            radius: 9
            color: "#0f281b"
            border.color: bar.firewallMode === "panic" ? HarmattanTheme.accentDanger : HarmattanTheme.accentShield
            border.width: 1
            implicitWidth: fwRow.implicitWidth + 12
            implicitHeight: 19

            Row {
                id: fwRow
                anchors.centerIn: parent
                spacing: 5
                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: bar.firewallMode === "panic" ? HarmattanTheme.accentDanger : HarmattanTheme.accentShield
                }
                Text {
                    text: "PFW: " + bar.firewallMode.toUpperCase()
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 11
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Battery Icon
        Rectangle {
            width: 20
            height: 11
            radius: 2
            color: "transparent"
            border.color: HarmattanTheme.textPrimary
            border.width: 1
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: 2
                width: 13
                color: HarmattanTheme.accentShield
            }
        }

        Text {
            id: clockText
            color: HarmattanTheme.textPrimary
            font.pixelSize: 13
            font.bold: true
            text: Qt.formatTime(new Date(), "hh:mm")
            Timer {
                interval: 15000
                running: true
                repeat: true
                onTriggered: clockText.text = Qt.formatTime(new Date(), "hh:mm")
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        property real pressY: 0
        property bool dragged: false
        onPressed: function(mouse) { pressY = mouse.y; dragged = false }
        onPositionChanged: function(mouse) {
            if (pressed && !dragged && mouse.y - pressY > 14) {
                dragged = true
                bar.toggleDrawer()
            }
        }
        onReleased: function(mouse) {
            if (!dragged) bar.toggleDrawer()
            dragged = false
        }
        onCanceled: dragged = false
    }
}
