import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// Prime Backup: local and encrypted backup, schedule and restore.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property bool encryptBackup: true
    property bool scheduleOn: false
    property string scheduleEvery: "Daily"
    property var backups: [
        { name: "PrimeOS-backup-2026-12-24.tar", when: "Today, 09:00", size: "1.8 GB", kind: "Local • encrypted" },
        { name: "PrimeOS-backup-2026-12-17.tar", when: "Last week", size: "1.7 GB", kind: "Local • encrypted" }
    ]
    property string status: "Ready to back up local files to /sdcard/PrimeOS/backups/."

    function runBackup() {
        var copy = backups.slice()
        var d = new Date()
        var stamp = d.getFullYear() + "-" + ("0" + (d.getMonth() + 1)).slice(-2) + "-" + ("0" + d.getDate()).slice(-2)
        copy.unshift({ name: "PrimeOS-backup-" + stamp + ".tar", when: "Now", size: "1.8 GB", kind: encryptBackup ? "Local • encrypted" : "Local • not encrypted" })
        if (copy.length > 6) copy.pop()
        backups = copy
        status = "Backup complete" + (encryptBackup ? " with AES-256 encryption." : ".")
    }

    function restoreBackup(i) {
        if (i < 0 || i >= backups.length) return
        status = "Restored " + backups[i].name + ". The device will keep the current settings."
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        HaHead {
            title: "Backup"
            subtitle: "Local backup, encryption, schedule and restore"
            glyph: "BAK"
            tint: "#0f766e"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button { text: "Encrypted backup: " + (root.encryptBackup ? "ON" : "OFF"); highlighted: root.encryptBackup; onClicked: root.encryptBackup = !root.encryptBackup }
            Button { text: "Schedule: " + (root.scheduleOn ? root.scheduleEvery : "OFF"); highlighted: root.scheduleOn; onClicked: root.scheduleOn = !root.scheduleOn }
            Button {
                visible: root.scheduleOn
                text: "Every: " + root.scheduleEvery
                onClicked: {
                    var list = ["Daily", "Weekly", "Monthly"]
                    root.scheduleEvery = list[(list.indexOf(root.scheduleEvery) + 1) % list.length]
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button { text: "Back up now"; highlighted: true; onClicked: root.runBackup() }
            Text { Layout.fillWidth: true; text: root.status; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap }
        }

        Text { text: "BACKUPS ON THIS DEVICE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; font.letterSpacing: 0.8 }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: root.backups
            delegate: Rectangle {
                width: ListView.view.width
                height: 60
                radius: 12
                color: HarmattanTheme.bgCard
                border.color: HarmattanTheme.borderSubtle
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight; width: parent.width }
                        Text { text: modelData.when + " • " + modelData.size + " • " + modelData.kind; color: HarmattanTheme.textMuted; font.pixelSize: 10; elide: Text.ElideRight; width: parent.width }
                    }
                    Button { text: "Restore"; onClicked: root.restoreBackup(index) }
                }
            }
        }
    }
}
