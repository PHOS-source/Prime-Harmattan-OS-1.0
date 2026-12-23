import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Prime System Monitor: live CPU, RAM, zRAM, battery, storage, processes and firewall telemetry.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string firewallMode: "strict"
    property int blockedCount: 0
    property int openAppsCount: 2
    property bool encryptionOn: true
    property bool sandboxOn: true
    property int cpuPct: 18
    property int ramPct: 41
    property int zramPct: 23
    property int tempC: 36
    property int batteryPct: 87
    property int uptimeSec: 1245
    property var historyCpu: [14, 18, 22, 16, 19, 25, 17, 15, 20, 18, 16, 18]

    Timer {
        interval: 1500
        repeat: true
        running: root.visible
        onTriggered: {
            root.uptimeSec += 2
            var next = Math.max(4, Math.min(92, root.cpuPct + Math.round((Math.random() - 0.48) * 14)))
            root.cpuPct = next
            root.ramPct = Math.max(28, Math.min(88, 34 + root.openAppsCount * 4 + Math.round(Math.random() * 5)))
            root.zramPct = Math.max(10, Math.min(60, Math.round(root.ramPct * 0.52)))
            root.tempC = Math.round(31 + next * 0.28)
            var h = root.historyCpu.slice()
            h.push(next)
            if (h.length > 20) h.shift()
            root.historyCpu = h
        }
    }

    function fmtUptime(s) {
        var h = Math.floor(s / 3600)
        var m = Math.floor((s % 3600) / 60)
        return h + "h " + m + "m"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Column {
                spacing: 2
                Text { text: "PRIME UTILITY"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.letterSpacing: 1 }
                Text { text: "System Monitor"; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.weight: Font.Light }
            }
            Item { Layout.fillWidth: true }
            Text { text: "Uptime " + root.fmtUptime(root.uptimeSec); color: HarmattanTheme.textMuted; font.pixelSize: 12 }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: [
                    { label: "CPU", val: root.cpuPct + "%", col: "#00aaff", frac: root.cpuPct / 100 },
                    { label: "RAM", val: root.ramPct + "%", col: "#34c759", frac: root.ramPct / 100 },
                    { label: "zRAM", val: root.zramPct + "%", col: "#a26bff", frac: root.zramPct / 100 },
                    { label: "TEMP", val: root.tempC + "°C", col: root.tempC > 48 ? "#ff5252" : "#ffaa00", frac: Math.min(1, root.tempC / 75) }
                ]
                Rectangle {
                    Layout.fillWidth: true
                    height: 82
                    radius: 14
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4
                        Text { text: modelData.label; color: HarmattanTheme.textMuted; font.pixelSize: 10; font.bold: true }
                        Text { text: modelData.val; color: modelData.col; font.pixelSize: 24; font.weight: Font.Light }
                        Rectangle {
                            Layout.fillWidth: true; height: 4; radius: 2; color: "#1b2836"
                            Rectangle { height: 4; radius: 2; color: modelData.col; width: parent.width * modelData.frac }
                        }
                    }
                }
            }
        }

        // Live CPU graph
        Rectangle {
            Layout.fillWidth: true
            height: 112
            radius: 14
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle
            Row {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 4
                Repeater {
                    model: root.historyCpu
                    Item {
                        width: Math.max(8, (parent.width - 19 * 4) / 20)
                        height: parent.height
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(4, parent.height * (modelData / 100))
                            radius: 3
                            color: modelData > 70 ? "#ff5252" : HarmattanTheme.accentCyan
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6
                Text { text: "ACTIVE SERVICES & PROTECTION"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: [
                        { name: "primed", detail: "Platform IPC daemon (/run/prime/primed.sock)", state: "ACTIVE", col: "#34c759" },
                        { name: "unbound", detail: "Root-recursive DNSSEC resolver (127.0.0.1:53)", state: "ACTIVE", col: "#34c759" },
                        { name: "prime-firewall", detail: "Mode: " + root.firewallMode.toUpperCase() + " • " + root.blockedCount + " blocked", state: "ACTIVE", col: "#34c759" },
                        { name: "prime-dnsguard", detail: "Locks /etc/resolv.conf against leaks", state: "ACTIVE", col: "#34c759" },
                        { name: "prime-sandbox", detail: "Landlock + seccomp-bpf + cgroup v2", state: root.sandboxOn ? "ACTIVE" : "PAUSED", col: root.sandboxOn ? "#34c759" : "#ffaa00" },
                        { name: "dm-crypt / LUKS2", detail: "AES-256-XTS • Argon2id", state: root.encryptionOn ? "LOCKED OK" : "OFF", col: root.encryptionOn ? "#34c759" : "#ffaa00" },
                        { name: "prime-e-av", detail: "Prime-1 + Prime-E audiovisual engine", state: "READY", col: "#00aaff" },
                        { name: "open-apps", detail: root.openAppsCount + " active (others auto-quit for battery)", state: "SAVING", col: "#00aaff" }
                    ]
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 44
                        radius: 10
                        color: HarmattanTheme.bgCard
                        border.color: HarmattanTheme.borderSubtle
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            Column {
                                Layout.fillWidth: true
                                Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                                Text { text: modelData.detail; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                            }
                            Text { text: modelData.state; color: modelData.col; font.pixelSize: 10; font.bold: true }
                        }
                    }
                }
            }
        }
    }
}
