import QtQuick
import QtQuick.Layouts
import "../theme"

Item {
    id: root
    property var events: []
    property string firewallMode: "strict"
    property int blockedDns: 0
    property int blockedPackets: 0

    signal eventDismissed(int index)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        anchors.bottomMargin: 36
        spacing: 12

        // Harmattan N9 Events Header + Date
        RowLayout {
            Layout.fillWidth: true
            Column {
                Text {
                    text: Qt.formatDate(new Date(), "dddd, d MMMM")
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 14
                }
                Text {
                    text: "Events"
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 28
                    font.weight: Font.Light
                }
            }
            Item { Layout.fillWidth: true }
            Column {
                width: 240
                spacing: 1
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: "18°C  Clear"
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 16
                    font.weight: Font.Light
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: "PFW: " + root.blockedDns + " DNS / " + root.blockedPackets + " corp blocked"
                    color: HarmattanTheme.accentShield
                    font.pixelSize: 12
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: HarmattanTheme.borderSubtle
        }

        Text {
            text: "Swipe a notification left to right to clear it"
            color: HarmattanTheme.textMuted
            font.pixelSize: 11
        }

        // Clean Harmattan Divider-Separated Notification Feed.
        // N9-style: swipe a notification left to right to clear it.
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.events

            delegate: Item {
                id: evItem
                width: ListView.view.width
                height: 68
                property real dragX: 0

                Rectangle {
                    anchors.fill: parent
                    color: "#0f3d27"
                    visible: evItem.dragX > 2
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

                Item {
                    id: evCard
                    width: parent.width
                    height: parent.height
                    x: evItem.dragX

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: "#1b2430"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 12

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 10
                            color: modelData.tag === "DNS GUARD" ? "#3b1720" : (modelData.tag === "MESSAGES" ? "#153d22" : "#11293d")
                            Text {
                                anchors.centerIn: parent
                                text: modelData.tag.slice(0, 2)
                                color: HarmattanTheme.textPrimary
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: modelData.title
                                color: HarmattanTheme.textPrimary
                                font.pixelSize: 14
                                font.bold: true
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                text: modelData.body
                                color: HarmattanTheme.textSecondary
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }

                        Text {
                            text: modelData.time
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 12
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    property real startX: 0
                    property real lastUpdate: 0
                    onPressed: function(mouse) { startX = mouse.x; evItem.dragX = 0; lastUpdate = 0 }
                    onPositionChanged: function(mouse) {
                        if (!pressed) return
                        var now = new Date().getTime()
                        if (now - lastUpdate < 16) return
                        lastUpdate = now
                        var dx = mouse.x - startX
                        evItem.dragX = dx > 0 ? dx : 0
                    }
                    onReleased: function(mouse) {
                        if (evItem.dragX > 88) root.eventDismissed(index)
                        evItem.dragX = 0
                    }
                    onCanceled: evItem.dragX = 0
                }
            }
        }
    }
}
