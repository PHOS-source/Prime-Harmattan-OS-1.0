import QtQuick
import QtQuick.Layouts
import "../theme"

// Shared Harmattan app header, the same look as the preview (ha-head).
RowLayout {
    id: head
    property string title: ""
    property string subtitle: ""
    property string glyph: ""
    property color tint: "#1b3e5c"
    property string initials: glyph !== "" ? glyph : (title.length > 0 ? title.charAt(0).toUpperCase() : "A")
    Layout.fillWidth: true
    spacing: 12

    Rectangle {
        width: 46
        height: 46
        radius: 23
        color: head.tint
        border.color: "#22ffffff"
        border.width: 1
        Text {
            anchors.centerIn: parent
            text: head.initials
            color: "#ffffff"
            font.pixelSize: 17
            font.bold: true
        }
    }
    Column {
        Layout.fillWidth: true
        spacing: 1
        Text {
            text: head.title
            color: HarmattanTheme.textPrimary
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
        Text {
            text: head.subtitle
            color: HarmattanTheme.textMuted
            font.pixelSize: 11
        }
    }
}
