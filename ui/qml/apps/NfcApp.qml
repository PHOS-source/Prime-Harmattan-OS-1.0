import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// NFC manager: real tag reading through libnfc (nfc-list) and control through
// neard, called from primed. No placeholder text and no invented tags.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary
    property bool nfcOn: false
    property bool lockPayment: true
    property bool beamOn: false
    property var tags: []
    property bool available: false
    property bool busy: false
    property string message: "Reading the NFC adapter..."
    signal tagsUpdated(var tags)
    signal nfcChanged(bool on)
    signal lockPaymentToggled(bool on)
    signal beamChanged(bool on)

    PrimeIpc { id: ipc }

    function refresh() {
        ipc.call("nfc status", function(d) {
            if (d && d.ok) {
                available = !!d.available
                nfcOn = !!d.enabled
                lockPayment = !!d.lockPayment
                beamOn = !!d.beam
                message = available ? "NFC adapter ready" : "No NFC adapter detected on this phone (need NFC hardware and neard/libnfc)"
            } else if (d && d.error) {
                message = d.error
            } else {
                message = "NFC service needs primed (IPC bridge offline)."
            }
        })
        ipc.call("nfc tags", function(d) {
            if (d && d.ok && d.tags) { tags = d.tags; tagsUpdated(tags) }
        })
    }

    function setPower(on) {
        busy = true
        ipc.call("nfc " + (on ? "on" : "off"), function(d) {
            busy = false
            if (d && d.ok) { nfcOn = on; nfcChanged(on); message = on ? "NFC is ON" : "NFC is OFF" }
            else message = (d && d.error) ? d.error : "NFC control needs primed."
        })
    }

    function setLockPayment(on) {
        ipc.call("nfc lockpayment " + (on ? "on" : "off"), function(d) {
            if (d && d.ok) { lockPayment = on; lockPaymentToggled(on); message = "Lock screen payment " + (on ? "on" : "off") }
            else message = (d && d.error) ? d.error : "NFC control needs primed."
        })
    }

    function setBeam(on) {
        ipc.call("nfc beam " + (on ? "on" : "off"), function(d) {
            if (d && d.ok) { beamOn = on; beamChanged(on); message = "NFC beam " + (on ? "on" : "off") }
            else message = (d && d.error) ? d.error : "NFC beam needs primed."
        })
    }

    function scanTag() {
        if (busy) return
        busy = true
        message = "Hold an NFC tag near the phone..."
        ipc.call("nfc scan", function(d) {
            busy = false
            if (d && d.ok && d.tag) {
                var copy = [d.tag].concat(tags || [])
                tags = copy
                tagsUpdated(copy)
                message = "Tag read: " + d.tag.id
            } else {
                message = (d && d.error) ? d.error : "Tag read needs primed."
            }
        })
    }

    Component.onCompleted: refresh()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        HaHead {
            title: "NFC"
            subtitle: (nfcOn ? "On • tags, beam and tap to pay" : "Off • contactless is disabled")
            glyph: "NFC"
            tint: "#1b6fa8"
        }

        Rectangle {
            Layout.fillWidth: true
            height: 84
            radius: 16
            color: HarmattanTheme.bgCard
            border.color: nfcOn ? HarmattanTheme.accentShield : HarmattanTheme.borderSubtle
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: nfcOn ? "NFC is ON" : "NFC is OFF"; color: HarmattanTheme.textPrimary; font.pixelSize: 16; font.bold: true }
                    Text { text: root.message; color: HarmattanTheme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; width: parent.width }
                }
                Button { text: nfcOn ? "ON" : "OFF"; highlighted: nfcOn; enabled: !root.busy; onClicked: root.setPower(!root.nfcOn) }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button { text: "Lock screen payment: " + (lockPayment ? "ON" : "OFF"); highlighted: lockPayment; enabled: nfcOn && !root.busy; onClicked: root.setLockPayment(!root.lockPayment) }
            Button { text: "Beam: " + (beamOn ? "ON" : "OFF"); highlighted: beamOn; enabled: nfcOn && !root.busy; onClicked: root.setBeam(!root.beamOn) }
            Button { text: root.busy ? "Scanning..." : "Scan tag"; highlighted: true; enabled: nfcOn && !root.busy; onClicked: root.scanTag() }
        }

        Text { text: "NFC TAGS"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; font.letterSpacing: 0.8 }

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
                    Text { text: modelData.type; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.preferredWidth: 84 }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: modelData.content; color: HarmattanTheme.textPrimary; font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
                        Text { text: modelData.when || modelData.id; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Tags are read by nfc-list (libnfc) from the phone's NFC adapter. Power, polling and beam use neard."
            color: HarmattanTheme.textMuted
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
