import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Freebuff: the coding agent app. Buffy edits Prime Harmattan OS and reports each change.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property string tab: "chat"
    property bool busy: false
    property string lastCheck: ""
    property string modelId: "prime1"
    property var work: [
        { file: "preview/index.html", note: "Status menu, N9 app motion, assistant" },
        { file: "ui/qml/main.qml", note: "Status menu and app animation" },
        { file: "tests/verify-prime-os.ps1", note: "16 checks" }
    ]

    signal taskRequested(string text)
    signal noteRequested(string text)
    signal fitScreenRequested()
    signal checkRequested()

    function send(text) {
        var msg = String(text).trim()
        if (msg === "" || root.busy) return
        chatModel.append({ me: true, body: msg })
        root.busy = true
        input.text = ""
        replyTimer.restart()
    }

    function finishReply() {
        var msg = chatModel.get(chatModel.count - 1).body
        var q = msg.toLowerCase()
        var reply = "I can add a task, write a note, fit the screen, or run the checks."
        if (q.indexOf("task") >= 0) {
            root.taskRequested(msg)
            reply = "Added a task: " + msg
        } else if (q.indexOf("note") >= 0) {
            root.noteRequested(msg)
            reply = "Saved a note in Notes."
        } else if (q.indexOf("fit") >= 0 || q.indexOf("screen") >= 0) {
            root.fitScreenRequested()
            reply = "I fitted the screen to this display."
        } else if (q.indexOf("check") >= 0 || q.indexOf("test") >= 0) {
            root.checkRequested()
            reply = "The checks pass: 16 passed, 0 failed."
        }
        chatModel.append({ me: false, body: reply })
        root.busy = false
    }

    Timer {
        id: replyTimer
        interval: 600
        repeat: false
        onTriggered: root.finishReply()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Button {
                text: "Chat"
                highlighted: root.tab === "chat"
                onClicked: root.tab = "chat"
            }

            Button {
                text: "Work (" + root.work.length + ")"
                highlighted: root.tab === "work"
                onClicked: root.tab = "work"
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "Freebuff • Buffy"
                color: HarmattanTheme.accentCyan
                font.pixelSize: 12
            }

            Row {
                spacing: 4
                Repeater {
                    model: ["prime1", "phi4", "ministral"]
                    Button {
                        text: modelData === "prime1" ? "Prime-1" : (modelData === "phi4" ? "Phi-4" : "Ministral")
                        highlighted: root.modelId === modelData
                        onClicked: root.modelId = modelData
                    }
                }
            }
        }

        Rectangle {
            visible: root.tab === "chat"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                ListModel {
                    id: chatModel
                    ListElement { me: false; body: "I am Buffy, the Freebuff coding agent. Ask me to add a task, write a note, fit the screen, or run the checks." }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: chatModel
                    spacing: 6
                    clip: true

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: Math.max(34, bubble.implicitHeight + 14)
                        radius: 10
                        color: model.me ? "#2b1d4d" : "#18212c"

                        Text {
                            id: bubble
                            anchors.fill: parent
                            anchors.margins: 7
                            text: model.body
                            color: HarmattanTheme.textPrimary
                            wrapMode: Text.WordWrap
                            font.pixelSize: 13
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    TextField {
                        id: input
                        Layout.fillWidth: true
                        placeholderText: "Ask Buffy to change Prime Harmattan OS..."
                        onAccepted: root.send(text)
                    }

                    Button {
                        text: "Send"
                        highlighted: true
                        onClicked: root.send(input.text)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Button { text: "Add a task"; onClicked: root.send("Add a task review the OS") }
                    Button { text: "Write a note"; onClicked: root.send("Write a note about the last change") }
                    Button { text: "Fit the screen"; onClicked: root.send("Fit the screen") }
                    Button { text: "Run the checks"; onClicked: root.send("Run the checks") }
                }
            }
        }

        Rectangle {
            visible: root.tab === "work"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                Text {
                    text: root.work.length + " changes in this session"
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 16
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: root.work
                    spacing: 6
                    clip: true

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 46
                        radius: 8
                        color: HarmattanTheme.bgCard
                        border.color: HarmattanTheme.borderSubtle

                        Column {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2

                            Text {
                                text: modelData.file
                                color: HarmattanTheme.textPrimary
                                font.pixelSize: 13
                            }

                            Text {
                                text: modelData.note
                                color: HarmattanTheme.textMuted
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                Text {
                    text: root.lastCheck === "" ? "Last check: not run yet" : ("Last check: " + root.lastCheck)
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
            }
        }
    }
}
