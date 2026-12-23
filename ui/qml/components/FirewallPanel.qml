import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string firewallMode: "strict"
    property bool encryptionOn: true
    property var requests: []
    signal modeChangedByUser(string mode)
    signal requestAnswered(string id, bool allow)

    property var companies: [
        { key: "google", label: "Google / Alphabet", enabled: true },
        { key: "meta", label: "Meta / Facebook", enabled: true },
        { key: "microsoft", label: "Microsoft Telemetry", enabled: true },
        { key: "amazon", label: "Amazon Ads & Metrics", enabled: true },
        { key: "apple", label: "Apple Diagnostics", enabled: true },
        { key: "bytedance", label: "ByteDance / TikTok", enabled: true }
    ]

    function pendingCount() {
        var n = 0
        for (var i = 0; i < requests.length; i++) {
            if (requests[i].status === "pending") n++
        }
        return n
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 14

        Text {
            text: "Prime Firewall"
            color: HarmattanTheme.accentShield
            font.pixelSize: 28
            font.bold: true
        }

        Text {
            text: "Blocks network packets and third-party DNS requests from all apps. Every request is shown here so the Prime Operator can allow or block it."
            color: HarmattanTheme.textSecondary
            font.pixelSize: 13
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Text {
            text: root.encryptionOn ? "🔒 Encryption ON • LUKS2 (dm-crypt) • AES-256-XTS • Argon2id • local Unbound DNSSEC" : "Encryption OFF • change it in Settings → Security & Encryption"
            color: root.encryptionOn ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 10
            Repeater {
                model: ["strict", "balanced", "audit", "panic"]
                Button {
                    text: modelData.toUpperCase()
                    highlighted: root.firewallMode === modelData
                    onClicked: root.modeChangedByUser(modelData)
                }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "Waiting for Prime Operator: " + root.pendingCount()
                color: root.pendingCount() > 0 ? HarmattanTheme.accentWarn : HarmattanTheme.textMuted
                font.pixelSize: 12
            }
        }

        Text {
            text: root.firewallMode === "strict" ? "STRICT: the Prime Operator allows or blocks each DNS request and network packet." : root.firewallMode === "balanced" ? "BALANCED: open apps, Messages and Mail can send and receive. Closed apps ask the Prime Operator." : root.firewallMode === "audit" ? "AUDIT: open apps are allowed and logged. Closed apps and Messages and Mail ask the Prime Operator." : "PANIC: all DNS requests and network packets are blocked."
            color: root.firewallMode === "panic" ? HarmattanTheme.accentDanger : HarmattanTheme.accentShield
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Text {
            text: "REQUESTS • ALLOW OR BLOCK"
            color: HarmattanTheme.accentWarn
            font.pixelSize: 11
            font.bold: true
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(190, Math.max(54, requestColumn.implicitHeight + 20))
            radius: 10
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle
            clip: true

            Flickable {
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: requestColumn.implicitHeight
                clip: true

                ColumnLayout {
                    id: requestColumn
                    width: parent.width
                    spacing: 6

                    Text {
                        visible: root.requests.length === 0
                        text: "No network requests waiting. Open Web or ask Prime-1 to search the internet."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: root.requests
                        Rectangle {
                            Layout.fillWidth: true
                            height: reqCol.implicitHeight + 16
                            radius: 8
                            color: modelData.status === "pending" ? "#1c1706" : HarmattanTheme.bgCard
                            border.color: modelData.status === "pending" ? HarmattanTheme.accentWarn : HarmattanTheme.borderSubtle

                            ColumnLayout {
                                id: reqCol
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.app + " → " + modelData.host + "  •  " + modelData.kind
                                        color: HarmattanTheme.textPrimary
                                        font.pixelSize: 13
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: String(modelData.status || "pending").toUpperCase()
                                        color: modelData.status === "pending" ? HarmattanTheme.accentWarn : (modelData.status === "allowed" ? HarmattanTheme.accentShield : HarmattanTheme.accentDanger)
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    text: (modelData.policy || "App network packet") + " • " + (modelData.time || "Now")
                                    color: HarmattanTheme.textMuted
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }

                                RowLayout {
                                    visible: modelData.status === "pending"
                                    spacing: 8
                                    Button {
                                        text: "Allow"
                                        highlighted: true
                                        onClicked: root.requestAnswered(modelData.id, true)
                                    }
                                    Button {
                                        text: "Block"
                                        onClicked: root.requestAnswered(modelData.id, false)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            text: "BLOCKED COMPANIES"
            color: HarmattanTheme.textMuted
            font.pixelSize: 11
            font.bold: true
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            model: root.companies
            delegate: Rectangle {
                width: ListView.view.width
                height: 48
                radius: 10
                color: HarmattanTheme.bgSurface
                border.color: HarmattanTheme.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    Text {
                        text: modelData.label
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 14
                        Layout.fillWidth: true
                    }
                    Switch {
                        checked: modelData.enabled
                    }
                }
            }
        }
    }
}
