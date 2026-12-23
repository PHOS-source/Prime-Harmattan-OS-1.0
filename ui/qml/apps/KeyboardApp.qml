import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// Prime Keyboard app: settings for the native keyboard and a field to test it.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string language: "en"
    property bool autoShow: true
    property bool keySound: true
    property bool haptics: true
    property string operatorName: "Prime Operator"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        Text {
            text: "Prime Keyboard"
            color: HarmattanTheme.accentCyan
            font.pixelSize: 22
            font.weight: Font.Light
        }

        Text {
            text: "The native keyboard of Prime Harmattan OS. It opens in Messaging, Web, Mail, Terminal and Prime AOS when you tap a text field."
            color: HarmattanTheme.textSecondary
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8

            Text {
                text: "Operator: " + root.operatorName
                color: HarmattanTheme.textPrimary
                font.pixelSize: 13
            }

            Item { Layout.fillWidth: true }

            Button {
                text: "English"
                highlighted: root.language === "en"
                onClicked: root.language = "en"
            }

            Button {
                text: "Asante Twi"
                highlighted: root.language === "tw"
                onClicked: root.language = "tw"
            }
        }

        Text {
            text: root.language === "tw" ? "Asante Twi keys are on: ɛ and ɔ." : "English keyboard is on. Asante Twi keys ɛ and ɔ are hidden."
            color: HarmattanTheme.textMuted
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: 8

            Button {
                text: kb.t9 ? "Letters keyboard" : "T9 keypad"
                onClicked: kb.setT9(!kb.t9)
            }

            Text {
                text: "Rounded keys • emoji • GIFs • clipboard • voice typing • touch 123 for symbols"
                color: HarmattanTheme.textMuted
                font.pixelSize: 11
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            spacing: 8

            CheckBox {
                text: "Show on text fields"
                checked: root.autoShow
                onToggled: root.autoShow = checked
            }

            CheckBox {
                text: "Key sound"
                checked: root.keySound
                onToggled: root.keySound = checked
            }

            CheckBox {
                text: "Haptics"
                checked: root.haptics
                onToggled: root.haptics = checked
            }
        }

        TextField {
            id: testField
            Layout.fillWidth: true
            placeholderText: "Tap here, then type with Prime Keyboard"
            onTextChanged: kb.clipboardText = text
        }

        RowLayout {
            spacing: 6
            Repeater {
                model: ["😀 Smileys", "😂 Emojis", "🎬 GIFs", "📋 Clipboard", "🎙 Voice"]
                Button {
                    text: modelData
                    onClicked: {
                        var key = modelData.indexOf("GIF") >= 0 ? "gif" : (modelData.indexOf("Clipboard") >= 0 ? "clip" : (modelData.indexOf("Voice") >= 0 ? "voice" : "emoji"))
                        kb.panel = (kb.panel === key ? "none" : key)
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        Item { Layout.fillHeight: true }

        PrimeKeyboard {
            id: kb
            Layout.fillWidth: true
            Layout.preferredHeight: 270
            language: root.language
            operatorName: root.operatorName
            onKeyPressed: function(text) { testField.text = testField.text + text }
            onCopyRequested: kb.clipboardText = testField.text
            onBackspacePressed: testField.text = testField.text.slice(0, -1)
            onEnterPressed: testField.focus = false
        }
    }
}
