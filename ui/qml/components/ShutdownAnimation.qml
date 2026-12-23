import QtQuick
import QtQuick.Layouts
import "../theme"

// Prime Harmattan OS shutdown animation.
// Shows "Goodbye, Prime Operator" on a dark screen, then waits for a tap to power on.
Rectangle {
    id: root
    color: "#000000"
    visible: false

    property bool active: false
    property bool showHint: false

    signal powerOn()

    function start() {
        root.active = true
        root.visible = true
        root.opacity = 1
        root.showHint = false
        hintTimer.restart()
    }

    function stop() {
        hintTimer.stop()
        root.active = false
        root.visible = false
        root.showHint = false
    }

    Timer {
        id: hintTimer
        interval: 2600
        repeat: false
        onTriggered: root.showHint = true
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 14

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Goodbye, Prime Operator"
            color: "#f4f7fa"
            font.pixelSize: 30
            font.weight: Font.Light
            font.letterSpacing: 2
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: root.showHint
            text: "Tap to power on"
            color: "#4a596c"
            font.pixelSize: 11
            font.letterSpacing: 0.6
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.stop()
            root.powerOn()
        }
    }
}
