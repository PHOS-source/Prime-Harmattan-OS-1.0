import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Prime Dual-Boot: keeps Android and Prime Harmattan OS on one phone.
// The restart hook starts the OS you pick at the next restart.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string nextOs: "prime"
    property bool installed: false
    property int fails: 0
    property string lastBoot: "not run yet"
    property var logLines: [
        "prime-dualboot detect: Android phone, arm64-v8a",
        "Ready to install. Copy prime-os-rootfs.img to /sdcard/PrimeOS."
    ]

    signal nextBootRequested(string os)
    signal installRequested()
    signal bootHookRequested()
    signal recoverRequested()

    function addLog(t) {
        var copy = root.logLines.slice()
        copy.unshift(t)
        if (copy.length > 12) copy.length = 12
        root.logLines = copy
    }

    function runBootHook() {
        if (root.nextOs !== "prime") {
            root.lastBoot = "Android starts normally"
            root.addLog("boot hook: next=android, Android starts normally")
        } else if (!root.installed) {
            root.lastBoot = "Safe mode: image missing"
            root.nextOs = "android"
            root.addLog("boot hook: image missing, Android starts")
        } else if (root.fails >= 3) {
            root.lastBoot = "Safe mode: Android starts"
            root.fails = 0
            root.nextOs = "android"
            root.addLog("boot hook: 3 failed boots, Android starts in safe mode")
        } else {
            root.fails = root.fails + 1
            root.lastBoot = "Prime Harmattan OS started in a container"
            root.addLog("boot hook: starting Prime Harmattan OS from /sdcard/PrimeOS/prime-os-rootfs.img")
        }
        root.bootHookRequested()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 10

        Text {
            text: "Dual Boot"
            color: HarmattanTheme.accentCyan
            font.pixelSize: 22
            font.weight: Font.Light
        }

        Text {
            text: root.installed
                ? "Dual-boot is ready. The restart hook starts " + (root.nextOs === "prime" ? "Prime Harmattan OS" : "Android") + " at the next restart."
                : "Not installed yet. Keeps Android and Prime Harmattan OS on one phone. Works on rooted phones (Magisk or KernelSU) and on Termux with proot."
            color: HarmattanTheme.textSecondary
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8

            Button {
                text: root.installed ? "Reinstall" : "Install dual-boot"
                highlighted: true
                onClicked: {
                    root.installed = true
                    root.nextOs = "prime"
                    root.fails = 0
                    root.addLog("install: boot.cfg written, restart hook installed at /data/adb/service.d/prime-dualboot.sh")
                    root.installRequested()
                }
            }

            Button {
                text: "Run boot hook"
                onClicked: root.runBootHook()
            }
        }

        Text {
            text: "NEXT RESTART STARTS"
            color: HarmattanTheme.textMuted
            font.pixelSize: 10
            font.letterSpacing: 0.8
        }

        RowLayout {
            spacing: 8

            Button {
                text: "Prime Harmattan OS"
                highlighted: root.nextOs === "prime"
                onClicked: {
                    root.nextOs = "prime"
                    root.addLog("next prime: saved in /sdcard/PrimeOS/boot.cfg")
                    root.nextBootRequested("prime")
                }
            }

            Button {
                text: "Android"
                highlighted: root.nextOs === "android"
                onClicked: {
                    root.nextOs = "android"
                    root.addLog("next android: saved in /sdcard/PrimeOS/boot.cfg")
                    root.nextBootRequested("android")
                }
            }

            Button {
                text: "Recover to Android"
                onClicked: {
                    root.nextOs = "android"
                    root.fails = 0
                    root.addLog("recover: forced Android and cleared the failed count")
                    root.recoverRequested()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "Failed boots: " + root.fails + " / 3"
                color: root.fails > 0 ? HarmattanTheme.accentWarn : HarmattanTheme.textMuted
                font.pixelSize: 12
            }

            Text {
                text: "Last boot: " + root.lastBoot
                color: HarmattanTheme.textMuted
                font.pixelSize: 12
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }

        Text {
            text: "prime-dualboot detect | install | next prime | status | recover"
            color: HarmattanTheme.textMuted
            font.pixelSize: 11
            font.family: "monospace"
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: root.logLines
            spacing: 4
            clip: true

            delegate: Rectangle {
                width: ListView.view.width
                height: 34
                radius: 8
                color: HarmattanTheme.bgCard
                border.color: HarmattanTheme.borderSubtle

                Text {
                    anchors.fill: parent
                    anchors.margins: 8
                    text: modelData
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
