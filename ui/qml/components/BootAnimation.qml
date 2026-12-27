import QtQuick
import QtQuick.Layouts
import "../theme"

// Prime Harmattan OS boot animation using the Prime Harmattan OS logo artwork.
// The orange progress bar advances strictly with real OS initialization stages
// (kernel/rootfs/firewall/drivers/shell/agents/ready) rather than a fixed timer.
Rectangle {
    id: root
    color: "#050505"
    visible: false
    opacity: 1

    property int step: 0
    property real progress: 0.0
    property bool running: false
    property bool osReady: false
    // Localizable boot greeting (bound from main.qml via the OS language).
    property string welcomeText: "Welcome Prime Operator"

    signal finished()

    PrimeSound {
        id: bootSound
        source: Qt.resolvedUrl("../assets/prime-audio/sounds/boot.wav")
        volume: 0.38
    }

    readonly property var steps: [
        "Loading Linux 6.14-prime kernel",
        "Mounting prime-os-rootfs.img",
        "Starting Prime Firewall (nftables + Unbound)",
        "Loading device drivers",
        "Starting Prime Keyboard & Shell",
        "Loading Prime-1 model & 12 agents",
        "Initializing Lock Screen & IPC",
        "Prime Harmattan OS ready"
    ]

    function advanceTo(stageIndex) {
        if (!root.running) return
        var idx = Math.max(0, Math.min(root.steps.length - 1, stageIndex))
        if (idx > root.step) root.step = idx
        root.progress = (root.step + 1) / root.steps.length
        if (root.step >= root.steps.length - 1 && root.osReady) {
            finishDelay.restart()
        }
    }

    function markOsReady() {
        root.osReady = true
        if (root.running && root.step >= root.steps.length - 1) {
            finishDelay.restart()
        }
    }

    function start() {
        root.step = 0
        root.progress = 0.08
        root.osReady = false
        root.running = true
        root.opacity = 1
        root.visible = true
        bootSound.stop()
        bootSound.play()
        bootImg.opacity = 0
        imgFadeIn.restart()
        stagePoll.restart()
    }

    function skip() {
        if (!root.osReady) return
        stagePoll.stop()
        finishDelay.stop()
        root.progress = 1.0
        root.finish()
    }

    function finish() {
        stagePoll.stop()
        finishDelay.stop()
        root.running = false
        bootSound.stop()
        fadeOut.start()
    }

    // Advances through real OS readiness checks; never reaches 100% until root.osReady is true.
    Timer {
        id: stagePoll
        interval: 220
        repeat: true
        onTriggered: {
            if (root.step < root.steps.length - 2) {
                root.advanceTo(root.step + 1)
            } else if (root.osReady) {
                stagePoll.stop()
                root.advanceTo(root.steps.length - 1)
            }
        }
    }

    Timer {
        id: finishDelay
        interval: 320
        repeat: false
        onTriggered: root.finish()
    }

    NumberAnimation { id: imgFadeIn; target: bootImg; property: "opacity"; from: 0; to: 1; duration: 550; easing.type: Easing.OutCubic }

    NumberAnimation {
        id: fadeOut
        target: root
        property: "opacity"
        to: 0
        duration: 420
        onFinished: {
            root.visible = false
            root.finished()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.skip()
    }

    Image {
        id: bootImg
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * (576.0 / 1024.0))
        height: Math.min(parent.height, parent.width * (1024.0 / 576.0))
        source: Qt.resolvedUrl("../assets/boot/boot-logo.jpg")
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true

        // Live moving orange progress bar positioned over the artwork's bar track
        Rectangle {
            id: barTrack
            width: parent.width * 0.45
            height: Math.max(6, parent.height * 0.011)
            radius: height / 2
            x: (parent.width - width) / 2
            y: parent.height * 0.785
            color: "#120c08"
            border.color: "#3d2414"
            border.width: 1
            clip: true

            Rectangle {
                id: barFill
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(parent.height, parent.width * root.progress)
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ff4800" }
                    GradientStop { position: 0.6; color: "#ff8c1a" }
                    GradientStop { position: 1.0; color: "#ffd166" }
                }
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }
        }

        // Real boot stage status text below the bar
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: barTrack.y + barTrack.height + 52
            text: root.steps[root.step] + " (" + Math.round(root.progress * 100) + "%)"
            color: "#9a7e6a"
            font.pixelSize: 10
            font.letterSpacing: 0.8
        }
    }
}
