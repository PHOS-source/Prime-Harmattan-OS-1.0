import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// NFC manager (placeholder UI). Full tap-to-pay needs a real libnfc driver.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property bool nfcOn: false
    property bool lockPayment: true
    property bool beamOn: false
    property var tags: []

    signal nfcChanged(bool on)
    signal lockPaymentChanged(bool on)
    signal beamChanged(bool on)
    signal scanTagRequested()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        HaHead {
            title: "NFC"
            subtitle: root.nfcOn ? "On • tap to pay and tags" : "Off • contactless is disabled"
            glyph: "NFC"
            tint: "#1b6fa8"
        }

        Rectangle {
            Layout.fillWidth: true
            height: 84
            radius: 16
            color: HarmattanTheme.bgCard
            border.color: root.nfcOn ? HarmattanTheme.accentShield : HarmattanTheme.borderSubtle
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: root.nfcOn ? "NFC is ON" : "NFC is OFF"; color: HarmattanTheme.textPrimary; font.pixelSize: 16; font.bold: true }
                    Text { text: root.nfcOn ? "Tap to pay is ready. Hold a tag near the phone." : "Turn on NFC to read tags and use tap to pay."; color: HarmattanTheme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width }
                }
                Button { text: root.nfcOn ? "ON" : "OFF"; highlighted: root.nfcOn; onClicked: root.nfcChanged(!root.nfcOn) }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button { text: "Lock screen payment: " + (root.lockPayment ? "ON" : "OFF"); highlighted: root.lockPayment; enabled: root.nfcOn; onClicked: root.lockPaymentChanged(!root.lockPayment) }
            Button { text: "Beam: " + (root.beamOn ? "ON" : "OFF"); highlighted: root.beamOn; enabled: root.nfcOn; onClicked: root.beamChanged(!root.beamOn) }
            Button { text: "Scan tag"; highlighted: true; enabled: root.nfcOn; onClicked: root.scanTagRequested() }
        }

        Text { text: "RECENT NFC TAGS"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; font.letterSpacing: 0.8 }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: root.tags
            delegate: Rectangle {
                width: ListView.view.width
                height: 54
                radius: 12
                color: HarmattanTheme.bgCard
                border.color: HarmattanTheme.borderSubtle
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Text { text: modelData.type; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.preferredWidth: 64 }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: modelData.content; color: HarmattanTheme.textPrimary; font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
                        Text { text: modelData.id; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: "NFC is a placeholder in this build. Real contactless payment needs the libnfc hardware driver."
            color: HarmattanTheme.textMuted
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
