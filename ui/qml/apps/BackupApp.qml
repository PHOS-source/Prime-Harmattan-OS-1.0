import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// Prime Backup: talks to /usr/bin/prime-backup through primed.
// It lists real files in /sdcard/PrimeOS/backups, creates a tar.gz archive,
// encrypts it with AES-256 through openssl, restores it and sets the systemd timer.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property bool encryptBackup: true
    property bool scheduleOn: false
    property string scheduleEvery: "Daily"
    property var backups: []
    property string status: "Reading backups from the phone..."
    property bool busy: false

    PrimeIpc { id: ipc }

    function setStatus(text) { root.status = String(text || "") }

    function refresh() {
        ipc.call("backup list", function(data) {
            if (data && data.ok) {
                root.backups = data.backups || []
                root.setStatus(root.backups.length > 0
                    ? root.backups.length + " backup file(s) in " + (data.dir || "/sdcard/PrimeOS/backups")
                    : "No backups yet. Tap Back up now to write one to " + (data.dir || "/sdcard/PrimeOS/backups") + ".")
            } else if (data && data.error) {
                root.setStatus(data.error)
            } else {
                root.setStatus("Backup needs primed (IPC bridge offline).")
            }
        }, 15000)
    }

    function runBackup() {
        if (root.busy) return
        root.busy = true
        root.setStatus("Creating backup on the phone" + (root.encryptBackup ? " with AES-256 encryption..." : "..."))
        var cmd = "backup create" + (root.encryptBackup ? " encrypted" : "")
        ipc.call(cmd, function(data) {
            root.busy = false
            if (data && data.ok) {
                root.setStatus("Backup saved: " + data.name + " (" + data.size + ", "
                    + (data.encrypted ? "AES-256 encrypted" : "not encrypted") + ").")
                root.refresh()
            } else if (data && data.error) {
                root.setStatus("Backup failed: " + data.error)
            } else {
                root.setStatus("Backup needs primed (IPC bridge offline).")
            }
        }, 300000)
    }

    function restoreBackup(name) {
        if (root.busy) return
        root.busy = true
        root.setStatus("Restoring " + name + "...")
        ipc.call("backup restore " + name, function(data) {
            root.busy = false
            if (data && data.ok) {
                root.setStatus("Restored " + data.restored + " to " + data.target + ".")
            } else if (data && data.error) {
                root.setStatus("Restore failed: " + data.error)
            } else {
                root.setStatus("Restore needs primed (IPC bridge offline).")
            }
        }, 300000)
    }

    function applySchedule() {
        var every = root.scheduleOn ? root.scheduleEvery.toLowerCase() : "off"
        root.setStatus(every === "off" ? "Turning the backup timer off..." : "Setting the backup timer to " + every + "...")
        ipc.call("backup schedule " + every, function(data) {
            if (data && data.ok)
                root.setStatus(every === "off" ? "Scheduled backup is off." : ("Scheduled backup: " + every + " at 03:00" + (data.applied ? " (systemd timer on)." : " (saved for the next boot).")))
            else if (data && data.error)
                root.setStatus("Schedule failed: " + data.error)
            else
                root.setStatus("Schedule needs primed (IPC bridge offline).")
        }, 20000)
    }

    Component.onCompleted: refresh()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        HaHead {
            title: "Backup"
            subtitle: "Real local backup, AES-256 encryption, schedule and restore"
            glyph: "BAK"
            tint: "#0f766e"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button {
                text: "Encrypted backup: " + (root.encryptBackup ? "ON" : "OFF")
                highlighted: root.encryptBackup
                onClicked: root.encryptBackup = !root.encryptBackup
            }
            Button {
                text: "Schedule: " + (root.scheduleOn ? root.scheduleEvery : "OFF")
                highlighted: root.scheduleOn
                onClicked: { root.scheduleOn = !root.scheduleOn; root.applySchedule() }
            }
            Button {
                visible: root.scheduleOn
                text: "Every: " + root.scheduleEvery
                onClicked: {
                    var list = ["Daily", "Weekly", "Monthly"]
                    root.scheduleEvery = list[(list.indexOf(root.scheduleEvery) + 1) % list.length]
                    root.applySchedule()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button { text: "Back up now"; highlighted: true; enabled: !root.busy; onClicked: root.runBackup() }
            Button { text: "Refresh"; enabled: !root.busy; onClicked: root.refresh() }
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
                    Button { text: "Restore"; enabled: !root.busy; onClicked: root.restoreBackup(modelData.name) }
                }
            }
        }
    }
}
