import QtQuick
import QtQuick.Layouts
import "../theme"

// Prime Harmattan OS cinematic boot animation.
// The three boot photo slides were replaced with a fully procedural animation:
// a twinkling starfield, a rising glowing "glass globe" wrapped by the five Prime
// colours on an orbiting ring, and a warm Harmattan horizon glow. The title
// ("PRIME HARMATTAN OS"), the "Welcome Prime Operator" line, the progress bar and
// the boot step log are all preserved.
Rectangle {
    id: root
    color: "#02050a"
    visible: false
    opacity: 1

    property int step: 0
    property bool running: false
    // Localizable boot greeting (bound from main.qml via the OS language).
    property string welcomeText: "Welcome Prime Operator"

    signal finished()

    // Calm ambient boot sound: quiet, soft pad and light wind.
    PrimeSound {
        id: bootSound
        source: Qt.resolvedUrl("../assets/prime-audio/sounds/boot.wav")
        volume: 0.38
    }

    // The five Prime colours used across the emblem, ring and progress bar.
    readonly property var primeColors: ["#00ff66", "#00aaff", "#a26bff", "#ff8a5c", "#ffd23f"]

    readonly property var steps: [
        "Loading Linux 6.14-prime kernel",
        "Mounting prime-os-rootfs.img",
        "Starting Prime Firewall (nftables + Unbound)",
        "Loading device drivers",
        "Starting Prime Keyboard",
        "Loading Prime-1 model",
        "Starting 12 agents",
        "Prime Harmattan OS ready"
    ]

    function start() {
        root.step = 0
        root.running = true
        root.opacity = 1
        root.visible = true
        bootSound.stop()
        bootSound.play()
        bootContent.opacity = 0
        contentIn.restart()
        bootTimer.restart()
        globeIntro.restart()
    }

    function skip() {
        bootTimer.stop()
        root.finish()
    }

    function finish() {
        root.running = false
        bootSound.stop()
        fadeOut.start()
    }

    Timer {
        id: bootTimer
        interval: 330
        repeat: true
        onTriggered: {
            if (root.step >= root.steps.length - 1) {
                bootTimer.stop()
                root.finish()
            } else {
                root.step++
            }
        }
    }

    NumberAnimation { id: contentIn; target: bootContent; property: "opacity"; from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }

    NumberAnimation {
        id: fadeOut
        target: root
        property: "opacity"
        to: 0
        duration: 450
        onFinished: {
            root.visible = false
            root.finished()
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.skip()
    }

    // ---- Procedural animated backdrop (replaces the boot photo slides) ----

    // Deep-space vertical gradient.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#050c17" }
            GradientStop { position: 0.5; color: "#02050a" }
            GradientStop { position: 1.0; color: "#010307" }
        }
    }

    // Twinkling starfield (deterministic placement from the delegate index).
    Repeater {
        model: 48
        Rectangle {
            readonly property real px: ((index * 37) % 100) / 100.0
            readonly property real py: ((index * 61) % 100) / 100.0
            readonly property real sz: 1 + (index % 3)
            x: parent.width * px
            y: parent.height * py * 0.72
            width: sz; height: sz; radius: sz / 2
            color: index % 7 === 0 ? "#9fe8ff" : "#ffffff"
            opacity: 0.25
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: root.running
                NumberAnimation { to: 0.9; duration: 900 + (index % 5) * 320; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.2; duration: 900 + (index % 4) * 280; easing.type: Easing.InOutSine }
            }
        }
    }

    // Warm Harmattan horizon glow that breathes near the bottom.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.42
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0002050a" }
            GradientStop { position: 1.0; color: "#2a0a2a1e" }
        }
        opacity: 0.5
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            running: root.running
            NumberAnimation { to: 0.85; duration: 2600; easing.type: Easing.InOutQuad }
            NumberAnimation { to: 0.45; duration: 2600; easing.type: Easing.InOutQuad }
        }
    }

    // Rising glowing glass globe wrapped by the five Prime colours.
    Item {
        id: globe
        anchors.centerIn: parent
        width: 280
        height: 280
        opacity: 0
        scale: 0.86

        ParallelAnimation {
            id: globeIntro
            running: false
            NumberAnimation { target: globe; property: "opacity"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
            NumberAnimation { target: globe; property: "scale"; from: 0.86; to: 1.0; duration: 1200; easing.type: Easing.OutBack }
        }

        // Soft outer halo.
        Rectangle {
            anchors.centerIn: parent
            width: 280; height: 280; radius: 140
            color: "#00aaff"
            opacity: 0.10
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                running: root.running
                NumberAnimation { to: 0.22; duration: 1800; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 0.08; duration: 1800; easing.type: Easing.InOutQuad }
            }
        }

        // Orbiting ring carrying the five Prime colours.
        Item {
            id: ring
            anchors.centerIn: parent
            width: 240; height: 240
            RotationAnimator on rotation {
                from: 0; to: 360
                duration: 6500
                loops: Animation.Infinite
                running: root.running
            }
            Repeater {
                model: root.primeColors
                Rectangle {
                    readonly property real ang: (index / 5) * Math.PI * 2
                    width: 26; height: 26; radius: 13
                    color: modelData
                    x: ring.width / 2 + Math.cos(ang) * 108 - width / 2
                    y: ring.height / 2 + Math.sin(ang) * 108 - height / 2
                    // glow behind each colour node
                    Rectangle {
                        anchors.centerIn: parent
                        width: 46; height: 46; radius: 23
                        color: parent.color
                        opacity: 0.28
                        z: -1
                    }
                }
            }
        }

        // Glass globe core.
        Rectangle {
            id: core
            anchors.centerIn: parent
            width: 132; height: 132; radius: 66
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#0b3a52" }
                GradientStop { position: 0.45; color: "#072436" }
                GradientStop { position: 1.0; color: "#04121c" }
            }
            border.color: "#00aaff"
            border.width: 1
            SequentialAnimation on scale {
                loops: Animation.Infinite
                running: root.running
                NumberAnimation { to: 1.05; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
            }
            // Inner energy swirl.
            Rectangle {
                anchors.centerIn: parent
                width: 96; height: 96; radius: 48
                color: "transparent"
                border.width: 3
                border.color: "#00ff66"
                opacity: 0.5
                RotationAnimator on rotation {
                    from: 360; to: 0
                    duration: 4200
                    loops: Animation.Infinite
                    running: root.running
                }
            }
            // Glass specular highlight.
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 22
                width: 34; height: 22; radius: 11
                color: "#ffffff"
                opacity: 0.16
                rotation: -28
            }
        }
    }

    // Cinematic vignette so the title stays readable over the animation.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#9902050a" }
            GradientStop { position: 0.28; color: "#0002050a" }
            GradientStop { position: 0.56; color: "#0002050a" }
            GradientStop { position: 1.0; color: "#e602050a" }
        }
    }

    ColumnLayout {
        id: bootContent
        anchors.centerIn: parent
        spacing: 14

        // Prime Assistant "colors in circle" emblem (live, rotating).
        Item {
            Layout.alignment: Qt.AlignHCenter
            width: 58
            height: 58
            Rectangle {
                anchors.fill: parent
                radius: 29
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#00ff66" }
                    GradientStop { position: 0.25; color: "#00aaff" }
                    GradientStop { position: 0.5; color: "#a26bff" }
                    GradientStop { position: 0.75; color: "#ff8a5c" }
                    GradientStop { position: 1.0; color: "#ffd23f" }
                }
                RotationAnimator on rotation {
                    from: 0; to: 360
                    duration: 5200
                    loops: Animation.Infinite
                    running: root.running
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 42
                height: 42
                radius: 21
                color: "#050b12"
                border.color: "#00aaff"
                border.width: 1
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "PRIME HARMATTAN OS"
            color: HarmattanTheme.textPrimary
            font.pixelSize: 30
            font.weight: Font.Light
            font.letterSpacing: 6
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "HARMATTAN 1.2 • PRIME-1 OFFLINE"
            color: "#9fb6cc"
            font.pixelSize: 10
            font.letterSpacing: 2.4
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.welcomeText
            color: "#d7e6f5"
            font.pixelSize: 15
            font.letterSpacing: 1.6
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 240
            height: 3
            radius: 2
            color: "#33ffffff"

            Rectangle {
                height: parent.height
                radius: 2
                width: parent.width * (root.step + 1) / root.steps.length
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#00ff66" }
                    GradientStop { position: 0.3; color: "#00aaff" }
                    GradientStop { position: 0.6; color: "#a26bff" }
                    GradientStop { position: 0.85; color: "#ff8a5c" }
                    GradientStop { position: 1.0; color: "#ffd23f" }
                }
                Behavior on width { NumberAnimation { duration: 260 } }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.steps[root.step]
            color: "#9fb6cc"
            font.pixelSize: 11
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        text: "Tap to skip"
        color: "#5d7085"
        font.pixelSize: 10
        font.letterSpacing: 0.8
    }
}
