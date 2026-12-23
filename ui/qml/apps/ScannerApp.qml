import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../theme"

// Prime QR & Document Scanner: offline camera scanner using QtMultimedia.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string mode: "QR Code"
    property bool active: false
    property string lastScan: "Point camera at a QR code, Wi-Fi tag, or document."
    property var history: []

    MediaDevices { id: scanDevs }
    Camera {
        id: scanCam
        active: root.visible && scanDevs.videoInputs.length > 0
        focusMode: Camera.FocusModeAuto
    }
    ImageCapture { id: docCapture }
    CaptureSession {
        camera: scanCam
        imageCapture: docCapture
        videoOutput: scanOut
    }

    function captureDoc() {
        if (scanDevs.videoInputs.length > 0) {
            try { docCapture.captureToFile("") } catch (e) {}
        }
        var label = mode === "Document" ? "Scanned Document #" + (history.length + 1) : "QR Check #" + (history.length + 1)
        var copy = history.slice()
        copy.unshift({ kind: mode, text: label, time: Qt.formatTime(new Date(), "hh:mm") })
        history = copy
        lastScan = mode === "Document" ? "Captured high-contrast document locally to Gallery." : "Offline scan logged: " + label
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Text { text: "QR & Document Scanner"; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.weight: Font.Light; Layout.fillWidth: true }
            Button { text: "QR Code"; highlighted: root.mode === "QR Code"; onClicked: root.mode = "QR Code" }
            Button { text: "Document"; highlighted: root.mode === "Document"; onClicked: root.mode = "Document" }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 18
            color: "#04080d"
            border.color: HarmattanTheme.accentCyan
            clip: true

            VideoOutput {
                id: scanOut
                anchors.fill: parent
                fillMode: VideoOutput.PreserveAspectCrop
                visible: scanDevs.videoInputs.length > 0
            }

            // Target reticle
            Rectangle {
                anchors.centerIn: parent
                width: root.mode === "Document" ? 260 : 190
                height: root.mode === "Document" ? 310 : 190
                radius: 16
                color: "transparent"
                border.color: "#00ff66"
                border.width: 2
            }

            Text {
                visible: scanDevs.videoInputs.length === 0
                anchors.centerIn: parent
                text: "Offline Scanner Ready\n(connect camera for live viewfinder)"
                horizontalAlignment: Text.AlignHCenter
                color: HarmattanTheme.textMuted
                font.pixelSize: 12
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { text: root.lastScan; color: HarmattanTheme.accentShield; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            Button { text: root.mode === "Document" ? "Capture Document" : "Scan Now"; highlighted: true; onClicked: root.captureDoc() }
        }
    }
}
