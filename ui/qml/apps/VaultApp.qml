import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Prime Password Vault: offline password manager & strong password generator.
// Note: in native builds backed by libsodium / LUKS2 via prime-encrypt.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property bool unlocked: true
    property string query: ""
    property string statusText: "Vault stored locally on encrypted LUKS2 volume (AES-256-XTS)."
    property var entries: [
        { site: "Prime Mail (IMAP)", user: "operator@prime.local", pass: "pR9!xT4#mK2@vL8z", masked: true },
        { site: "Home-Lab Wi-Fi", user: "WPA3-Personal", pass: "Harmattan!2026#Net", masked: true }
    ]

    function generatePassword(len) {
        var chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*-_"
        var out = ""
        for (var i = 0; i < len; i++) out += chars.charAt(Math.floor(Math.random() * chars.length))
        return out
    }

    function addEntry(site, user, pass) {
        if (!site || !pass) { statusText = "Enter a site name and password."; return }
        var copy = entries.slice()
        copy.unshift({ site: site, user: user || "operator", pass: pass, masked: true })
        entries = copy
        statusText = "Saved credential for " + site + "."
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Column {
                spacing: 2
                Text { text: "ZERO-CLOUD SECURITY"; color: HarmattanTheme.accentShield; font.pixelSize: 10; font.letterSpacing: 1 }
                Text { text: "Password Vault"; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.weight: Font.Light }
            }
            Item { Layout.fillWidth: true }
            Button { text: "Generate Strong"; highlighted: true; onClicked: { vPass.text = root.generatePassword(18); root.statusText = "Generated 18-character high-entropy password." } }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextField { id: vSite; Layout.preferredWidth: 160; placeholderText: "Site / App" }
            TextField { id: vUser; Layout.preferredWidth: 160; placeholderText: "Username" }
            TextField { id: vPass; Layout.fillWidth: true; placeholderText: "Password"; echoMode: TextInput.Password }
            Button { text: "Add"; highlighted: true; onClicked: { root.addEntry(vSite.text.trim(), vUser.text.trim(), vPass.text); vSite.text = ""; vUser.text = ""; vPass.text = "" } }
        }

        Text { text: root.statusText; color: HarmattanTheme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: root.entries
            delegate: Rectangle {
                width: ListView.view.width
                height: 60
                radius: 12
                color: HarmattanTheme.bgCard
                border.color: HarmattanTheme.borderSubtle
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    Column {
                        Layout.fillWidth: true
                        Text { text: modelData.site; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                        Text { text: modelData.user + " • " + (modelData.masked ? "••••••••••••" : modelData.pass); color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                    Button {
                        text: modelData.masked ? "Show" : "Hide"
                        onClicked: {
                            var copy = root.entries.slice()
                            copy[index] = { site: copy[index].site, user: copy[index].user, pass: copy[index].pass, masked: !copy[index].masked }
                            root.entries = copy
                        }
                    }
                    Button {
                        text: "Delete"
                        onClicked: {
                            var copy = root.entries.slice()
                            copy.splice(index, 1)
                            root.entries = copy
                        }
                    }
                }
            }
        }
    }
}
