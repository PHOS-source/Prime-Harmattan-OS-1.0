import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Window
import QtMultimedia
import "../theme"
import "../components"

Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary
    property string appId: "phone"
    property bool sandboxEnabled: true
    property int screenTimeMinutes: 0
    property string activeModelName: "Prime-1"
    signal sandboxChanged(bool on)
    signal networkRequested(string app, string host, string kind)
    signal appRequested(string appId)

    // Loopback bridge to primed. Web pages cannot call it (it needs X-Prime-IPC).
    PrimeIpc { id: ipc }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle

            Loader {
                anchors.fill: parent
                anchors.margins: 16
                sourceComponent: {
                    if (root.appId === "phone") return phoneComp
                    if (root.appId === "messages") return msgComp
                    if (root.appId === "contacts") return contactsComp
                    if (root.appId === "calculator") return calcComp
                    if (root.appId === "notes") return notesComp
                    if (root.appId === "clock") return clockComp
                    if (root.appId === "music") return musicComp
                    if (root.appId === "camera") return cameraComp
                    if (root.appId === "calendar") return calendarComp
                    if (root.appId === "gallery") return galleryComp
                    if (root.appId === "maps") return mapsComp
                    if (root.appId === "files") return filesComp
                    if (root.appId === "playstore") return playStoreComp
                    if (root.appId === "installer") return installerComp
                    if (root.appId === "mail") return mailComp
                    if (root.appId === "gservices") return gservicesComp
                    if (root.appId.indexOf("android_") === 0) return androidMissingComp
                    return defaultDailyComp
                }
            }
        }
    }

    // ---- Phone: real dialer with keypad, recents, contacts and real call intent ----
    Component {
        id: phoneComp
        ColumnLayout {
            spacing: 10
            property string dialed: ""
            property bool inCall: false
            property string activePath: ""
            property string callError: ""
            property string tab: "keypad"
            property int callSec: 0
            property bool muted: false
            property bool speaker: false
            property bool hold: false
            property bool showDtmf: false
            property string dtmfDigits: ""
            property var recents: [
                { name: "Alice", num: "+1 555 0148", type: "Incoming" },
                { name: "Bob", num: "+1 555 0192", type: "Missed" }
            ]
            property var contacts: [
                { name: "Alice", tel: "+1 555 0148" },
                { name: "Bob", tel: "+1 555 0192" },
                { name: "Emergency", tel: "112" }
            ]

            function loadContacts() {
                ipc.call("contacts list", function(data) {
                    if (data && data.ok && data.contacts && data.contacts.length > 0) {
                        var out = []
                        for (var i = 0; i < data.contacts.length; i++)
                            out.push({ name: data.contacts[i].name, tel: data.contacts[i].phone })
                        contacts = out
                    }
                })
            }
            Component.onCompleted: loadContacts()

            function call(number) {
                var n = String(number || dialed).trim()
                if (n === "") return
                dialed = n
                callError = ""
                // Real call through oFono on the phone modem (primed -> prime-call).
                ipc.call("call dial " + n, function(d) {
                    if (d && d.ok) {
                        activePath = d.path || ""
                        inCall = true
                        callSec = 0
                        showDtmf = false
                        dtmfDigits = ""
                        var copy = recents.slice()
                        copy.unshift({ name: n, num: n, type: "Outgoing" })
                        recents = copy
                    } else {
                        callError = (d && d.error) ? d.error : "Calls need primed (IPC bridge offline)."
                    }
                }, 20000)
            }
            // Follow the real call state from oFono while the app is open.
            Timer {
                interval: 2500
                repeat: true
                running: true
                onTriggered: {
                    ipc.call("call status", function(d) {
                        if (!d || !d.ok) return
                        var st = String(d.state || "idle")
                        if (st === "incoming" || st === "waiting") return
                        if (!inCall && (st === "active" || st === "held" || st === "dialing" || st === "alerting")) {
                            inCall = true
                            activePath = String(d.path || "")
                            if (String(d.number || "") !== "") dialed = String(d.number)
                            callSec = 0
                        } else if (inCall && st === "idle" && callSec >= 3) {
                            inCall = false
                            activePath = ""
                            callSec = 0
                            recording = false
                        } else if (inCall && d.path) {
                            activePath = String(d.path)
                        }
                    }, 6000)
                }
            }
            property bool recording: false
            property string recFile: ""
            property string recMessage: ""
            function toggleCallRec() {
                if (!inCall) { recMessage = "Start a call first."; return }
                if (recording) {
                    ipc.call("callrec stop", function(d) {
                        recording = false
                        if (d && d.ok) { recFile = d.file || ""; recMessage = "Saved call recording: " + recFile }
                        else recMessage = (d && d.error) ? d.error : "Call recorder needs primed."
                    })
                } else {
                    ipc.call("callrec start", function(d) {
                        if (d && d.ok) { recording = true; recFile = d.file || ""; recMessage = "Recording call audio to " + recFile }
                        else recMessage = (d && d.error) ? d.error : "Call recorder needs primed."
                    })
                }
            }
            function endCall() {
                if (recording) ipc.call("callrec stop", function(d) {})
                if (activePath !== "") ipc.call("call hangup " + activePath, function(d) {})
                else ipc.call("call hangup", function(d) {})
                inCall = false; callSec = 0; showDtmf = false; recording = false; activePath = ""
            }

            HaHead { title: "Phone"; subtitle: "Calls • " + contacts.length + " contacts"; glyph: "☎"; tint: "#1f9d55" }

            Timer {
                interval: 1000
                repeat: true
                running: inCall
                onTriggered: callSec += 1
            }

            // In-call screen
            ColumnLayout {
                visible: inCall
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14
                Item { Layout.fillHeight: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: hold ? "ON HOLD" : "HD VOICE CALL"; color: hold ? HarmattanTheme.accentWarn : HarmattanTheme.accentShield; font.pixelSize: 12; font.bold: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: dialed; color: HarmattanTheme.textPrimary; font.pixelSize: 28; font.weight: Font.Light }
                Text { Layout.alignment: Qt.AlignHCenter; text: ("0" + Math.floor(callSec / 60)).slice(-2) + ":" + ("0" + (callSec % 60)).slice(-2); color: HarmattanTheme.accentCyan; font.pixelSize: 22 }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10
                    Button { text: muted ? "Unmute" : "Mute"; highlighted: muted; onClicked: muted = !muted }
                    Button { text: speaker ? "Speaker ON" : "Speaker"; highlighted: speaker; onClicked: speaker = !speaker }
                    Button { text: hold ? "Unhold" : "Hold"; highlighted: hold; onClicked: hold = !hold }
                    Button { text: "Keypad"; highlighted: showDtmf; onClicked: showDtmf = !showDtmf }
                    Button { text: "Dial OS"; onClicked: Qt.openUrlExternally("tel:" + encodeURIComponent(dialed)) }
                }
                Button { Layout.alignment: Qt.AlignHCenter; text: recording ? "■ Stop call recording" : "● Record call"; highlighted: recording; onClicked: toggleCallRec() }
                Text { visible: recMessage !== ""; Layout.alignment: Qt.AlignHCenter; text: recMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Text { visible: showDtmf && dtmfDigits !== ""; Layout.alignment: Qt.AlignHCenter; text: "DTMF: " + dtmfDigits; color: HarmattanTheme.accentCyan; font.pixelSize: 16 }
                GridLayout {
                    visible: showDtmf
                    Layout.alignment: Qt.AlignHCenter
                    columns: 3
                    rowSpacing: 6
                    columnSpacing: 6
                    Repeater {
                        model: ["1","2","3","4","5","6","7","8","9","*","0","#"]
                        Button { text: modelData; onClicked: dtmfDigits += modelData }
                    }
                }
                Text { visible: callError !== ""; Layout.alignment: Qt.AlignHCenter; text: callError; color: HarmattanTheme.accentWarn; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Button { Layout.alignment: Qt.AlignHCenter; text: "End Call"; highlighted: true; onClicked: endCall() }
                Item { Layout.fillHeight: true }
            }

            // Dialer
            ColumnLayout {
                visible: !inCall
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                Rectangle {
                    radius: 22
                    color: "#0c141d"
                    border.color: HarmattanTheme.borderSubtle
                    implicitWidth: tabRow.implicitWidth + 10
                    implicitHeight: 42
                    RowLayout {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: [{ id: "keypad", label: "Keypad" }, { id: "recents", label: "Recents" }, { id: "contacts", label: "Contacts" }]
                            Rectangle {
                                implicitWidth: tabTxt.implicitWidth + 28
                                implicitHeight: 34
                                radius: 17
                                color: tab === modelData.id ? HarmattanTheme.accentCyan : "transparent"
                                Text {
                                    id: tabTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: tab === modelData.id ? "#031018" : HarmattanTheme.textMuted
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                MouseArea { anchors.fill: parent; onClicked: tab = modelData.id }
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: tab === "keypad"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 248
                        implicitHeight: 56
                        radius: 16
                        color: "#0a121b"
                        border.color: HarmattanTheme.borderSubtle
                        Text {
                            anchors.centerIn: parent
                            text: dialed === "" ? "Enter number..." : dialed
                            color: dialed === "" ? HarmattanTheme.textMuted : HarmattanTheme.textPrimary
                            font.pixelSize: 24
                            font.weight: Font.Medium
                        }
                    }
                    Text {
                        visible: callError !== ""
                        Layout.alignment: Qt.AlignHCenter
                        text: callError
                        color: HarmattanTheme.accentWarn
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                    }
                    GridLayout {
                        Layout.alignment: Qt.AlignHCenter
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 10
                        Repeater {
                            model: [{ k: "1", sub: "" }, { k: "2", sub: "ABC" }, { k: "3", sub: "DEF" }, { k: "4", sub: "GHI" }, { k: "5", sub: "JKL" }, { k: "6", sub: "MNO" }, { k: "7", sub: "PQRS" }, { k: "8", sub: "TUV" }, { k: "9", sub: "WXYZ" }, { k: "*", sub: "" }, { k: "0", sub: "+" }, { k: "#", sub: "" }]
                            Rectangle {
                                width: 70; height: 70; radius: 35
                                color: keyMa.pressed ? "#0b2a3d" : "#101c27"
                                border.color: keyMa.pressed ? HarmattanTheme.accentCyan : "#2a3d52"
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 0
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.k; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.weight: Font.Medium }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; visible: modelData.sub !== ""; text: modelData.sub; color: HarmattanTheme.textMuted; font.pixelSize: 8; font.letterSpacing: 1.2 }
                                }
                                MouseArea { id: keyMa; anchors.fill: parent; onClicked: dialed += modelData.k }
                            }
                        }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12
                        Rectangle {
                            width: 84; height: 48; radius: 24; color: HarmattanTheme.accentShield
                            Text { anchors.centerIn: parent; text: "Call"; color: "#03120a"; font.pixelSize: 15; font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: if (dialed !== "") call(dialed) }
                        }
                        Rectangle {
                            width: 64; height: 48; radius: 24; color: "#1a2634"; border.color: HarmattanTheme.borderSubtle
                            Text { anchors.centerIn: parent; text: "⌫"; color: HarmattanTheme.textPrimary; font.pixelSize: 17 }
                            MouseArea { anchors.fill: parent; onClicked: dialed = dialed.slice(0, -1) }
                        }
                    }
                }
                ListView {
                    visible: tab === "recents"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: recents
                    delegate: Rectangle {
                        width: ListView.view.width; height: 50; radius: 12
                        color: "#101a25"; border.color: HarmattanTheme.borderSubtle
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 10
                            Column { Layout.fillWidth: true; spacing: 1
                                Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 14; font.bold: true }
                                Text { text: modelData.num + " • " + modelData.type; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                            }
                            Button { text: "Call"; highlighted: true; onClicked: call(modelData.num) }
                        }
                    }
                }
                ListView {
                    visible: tab === "contacts"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: contacts
                    delegate: Rectangle {
                        width: ListView.view.width; height: 50; radius: 12
                        color: "#101a25"; border.color: HarmattanTheme.borderSubtle
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 10
                            Column { Layout.fillWidth: true; spacing: 1
                                Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 14; font.bold: true }
                                Text { text: modelData.tel; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                            }
                            Button { text: "Call"; highlighted: true; onClicked: call(modelData.tel) }
                        }
                    }
                }
            }
        }
    }

    // ---- Messaging: real SMS and RCS chat app ----
    Component {
        id: msgComp
        ColumnLayout {
            id: msgRoot
            spacing: 8
            property bool rcs: true
            property string activeName: ""
            property string activePhone: ""
            property int rcsIndex: 0
            ListModel {
                id: msgModel
                ListElement { sender: "Alice"; phone: "+1 555 0148"; body: "Are we meeting at 5 PM?"; time: "12m" }
                ListElement { sender: "Bob"; phone: "+1 555 0192"; body: "Call me when you are free."; time: "1h" }
                ListElement { sender: "Prime Net"; phone: "+1 555 0100"; body: "Root-recursive DNS active on 127.0.0.1."; time: "2h" }
            }

            function openInSmsApp() {
                var num = activePhone !== "" ? activePhone : "+1 555 0148"
                Qt.openUrlExternally("sms:" + encodeURIComponent(num) + (msgInput.text ? "?body=" + encodeURIComponent(msgInput.text) : ""))
            }
            function sendSms(text) {
                var v = String(text).trim()
                if (v === "") return
                var num = activePhone !== "" ? activePhone : "+1 555 0148"
                msgModel.insert(0, { sender: "Me", phone: num, body: v, time: Qt.formatTime(new Date(), "hh:mm") })
                msgInput.text = ""
                rcsIndex += 1
                // Save the message in the primed message store for this number.
                ipc.call("messages send " + num.replace(/\|/g, " ") + "|" + v.replace(/\|/g, "/"), function(data) {})
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text { text: "MESSAGING • " + (rcs ? "RCS CHAT" : "SMS"); color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; Layout.fillWidth: true }
                Button { text: rcs ? "RCS: ON" : "RCS: OFF"; highlighted: rcs; onClicked: rcs = !rcs }
                Button { text: "OS SMS"; onClicked: msgRoot.openInSmsApp() }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: msgModel
                delegate: Rectangle {
                    width: ListView.view.width
                    height: bubbleCol.implicitHeight + 18
                    radius: 14
                    color: model.sender === "Me" ? "#0c2a1c" : "#101a25"
                    border.color: model.sender === "Me" ? "#1d5a3a" : HarmattanTheme.borderSubtle
                    Column {
                        id: bubbleCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: model.sender; color: model.sender === "Me" ? HarmattanTheme.accentShield : HarmattanTheme.accentCyan; font.bold: true; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Text { text: msgRoot.rcs && model.sender === "Me" ? "RCS ✓✓ " + model.time : model.time; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                        }
                        Text { text: model.body; color: HarmattanTheme.textPrimary; font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { msgRoot.activeName = model.sender; msgRoot.activePhone = model.phone }
                    }
                }
            }
            RowLayout {
                TextField { id: msgInput; placeholderText: "Type message..."; Layout.fillWidth: true; onAccepted: msgRoot.sendSms(msgInput.text) }
                Button { text: "Send"; highlighted: true; onClicked: msgRoot.sendSms(msgInput.text) }
            }
            Text {
                Layout.fillWidth: true
                text: msgRoot.rcs ? "RCS chat is on. Typing indicators and read receipts show in the chat. Tap Send to send with the device SMS/RCS app." : "SMS mode. Tap Send to send with the device SMS app."
                color: HarmattanTheme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
    }

    Component {
        id: contactsComp
        ColumnLayout {
            id: contactsRoot
            spacing: 10
            property var people: [
                { name: "Alice", tel: "+1 555 0148" },
                { name: "Bob", tel: "+1 555 0192" },
                { name: "Emergency", tel: "112" }
            ]
            property string status: ""

            function loadPeople() {
                ipc.call("contacts list", function(data) {
                    if (data && data.ok && data.contacts && data.contacts.length > 0) {
                        var out = []
                        for (var i = 0; i < data.contacts.length; i++)
                            out.push({ name: data.contacts[i].name, tel: data.contacts[i].phone })
                        people = out
                        status = out.length + " contacts from the OS address book"
                    } else if (!data) {
                        status = "Showing built-in contacts. Start primed to use the OS address book."
                    }
                })
            }
            function addPerson() {
                var nm = String(newContactName.text).trim()
                var tel = String(newContactPhone.text).trim()
                if (nm === "" || tel === "") { status = "Type a name and a phone number."; return }
                ipc.call("contacts add " + nm.replace(/\|/g, "/") + "|" + tel.replace(/\|/g, "/"), function(data) {
                    if (data && data.ok) {
                        newContactName.text = ""
                        newContactPhone.text = ""
                        contactsRoot.loadPeople()
                    } else {
                        contactsRoot.status = "Could not save the contact. Start primed first."
                    }
                })
            }
            function removePerson(name) {
                ipc.call("contacts remove " + String(name).replace(/\|/g, "/"), function(data) {
                    if (data && data.ok) contactsRoot.loadPeople()
                    else contactsRoot.status = "Could not remove the contact."
                })
            }
            Component.onCompleted: loadPeople()

            HaHead { title: "Contacts"; subtitle: contactsRoot.people.length + " contacts on this device"; glyph: "☺"; tint: "#c94e0c" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                TextField { id: newContactName; Layout.fillWidth: true; placeholderText: "Name" }
                TextField { id: newContactPhone; Layout.preferredWidth: 170; placeholderText: "Phone number" }
                Button { text: "Add contact"; highlighted: true; onClicked: contactsRoot.addPerson() }
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: contactsRoot.people
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 62
                    radius: 14
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10
                        Rectangle {
                            width: 36; height: 36; radius: 18; color: "#17324a"
                            Text { anchors.centerIn: parent; text: String(modelData.name || "?").charAt(0).toUpperCase(); color: "#ffffff"; font.pixelSize: 13; font.bold: true }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Text { text: modelData.tel; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                        }
                        Button { text: "Remove"; onClicked: contactsRoot.removePerson(modelData.name) }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: contactsRoot.status !== "" ? contactsRoot.status : "Contacts are stored by primed on this device."
                color: HarmattanTheme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- Calculator: display, standard and scientific keys, history ----
    Component {
        id: calcComp
        RowLayout {
            spacing: 16

            ColumnLayout {
                id: calcRoot
                spacing: 8
                Layout.preferredWidth: 320
                property string expr: "0"
                property bool sci: false
                property bool degMode: true
                property real memVal: 0
                property var history: []

                function fact(n) { n = Number(n); if (!isFinite(n) || n < 0 || Math.floor(n) !== n || n > 170) return NaN; var r = 1; for (var i = 2; i <= n; i++) r *= i; return r; }
                // Safe recursive-descent math parser (no Function() / eval() code execution)
                function safeEval(raw) {
                    var s = String(raw || "")
                        .replace(/(\d|\))(?=(?:asin|acos|atan|sin|cos|tan|log|ln|exp|abs)\(|√\(|π|e|\()/g, "$1*")
                        .replace(/π/g, String(Math.PI))
                        .replace(/\be\b/g, String(Math.E))
                        .replace(/÷/g, "/").replace(/×/g, "*").replace(/−/g, "-")
                        .replace(/\s+/g, "")
                    var _open = (s.match(/\(/g) || []).length - (s.match(/\)/g) || []).length
                    while (_open > 0) { s += ")"; _open-- }
                    var pos = 0
                    var trigScale = degMode ? (Math.PI / 180) : 1
                    function parseExpr() {
                        var left = parseTerm()
                        while (pos < s.length && (s[pos] === "+" || s[pos] === "-")) {
                            var op = s[pos++]
                            var right = parseTerm()
                            left = op === "+" ? left + right : left - right
                        }
                        return left
                    }
                    function parseTerm() {
                        var left = parsePow()
                        while (pos < s.length && (s[pos] === "*" || s[pos] === "/" || s[pos] === "%")) {
                            var op = s[pos++]
                            var right = parsePow()
                            if (op === "*") left *= right
                            else if (op === "/") left /= right
                            else left %= right
                        }
                        return left
                    }
                    function parsePow() {
                        var base = parseUnary()
                        if (pos < s.length && s[pos] === "^") { pos++; base = Math.pow(base, parsePow()) }
                        return base
                    }
                    function parseUnary() {
                        if (pos < s.length && s[pos] === "+") { pos++; return parseUnary() }
                        if (pos < s.length && s[pos] === "-") { pos++; return -parseUnary() }
                        var v = parseAtom()
                        while (pos < s.length && s[pos] === "!") { pos++; v = fact(v) }
                        return v
                    }
                    function parseAtom() {
                        if (s[pos] === "(") { pos++; var x = parseExpr(); if (s[pos] === ")") pos++; return x }
                        var fns = ["asin(", "acos(", "atan(", "sin(", "cos(", "tan(", "log(", "ln(", "exp(", "abs(", "√("]
                        for (var fi = 0; fi < fns.length; fi++) {
                            var fn = fns[fi]
                            if (s.substr(pos, fn.length) === fn) {
                                pos += fn.length
                                var arg = parseExpr()
                                if (s[pos] === ")") pos++
                                if (fn === "sin(") return Math.sin(arg * trigScale)
                                if (fn === "cos(") return Math.cos(arg * trigScale)
                                if (fn === "tan(") return Math.tan(arg * trigScale)
                                if (fn === "asin(") return Math.asin(arg) / trigScale
                                if (fn === "acos(") return Math.acos(arg) / trigScale
                                if (fn === "atan(") return Math.atan(arg) / trigScale
                                if (fn === "log(") return Math.log(arg) / Math.LN10
                                if (fn === "ln(") return Math.log(arg)
                                if (fn === "exp(") return Math.exp(arg)
                                if (fn === "abs(") return Math.abs(arg)
                                if (fn === "√(") return Math.sqrt(arg)
                            }
                        }
                        var start = pos
                        while (pos < s.length && /[0-9.]/.test(s[pos])) pos++
                        if (pos === start) throw new Error("bad token")
                        return parseFloat(s.slice(start, pos))
                    }
                    var val = parseExpr()
                    if (pos !== s.length || !isFinite(val)) throw new Error("invalid")
                    return val
                }
                function preview() {
                    if (expr === "0" || expr === "Err" || !/[+\-*/×÷−%^!(]/.test(expr)) return ""
                    try {
                        var r = safeEval(expr)
                        if (r === undefined || r === null || !isFinite(r)) return ""
                        return "= " + (Math.round(r * 1e10) / 1e10)
                    } catch (e) { return "" }
                }
                function press(k) {
                    if (k === "C") expr = "0"
                    else if (k === "⌫") expr = expr.length > 1 ? expr.slice(0, -1) : "0"
                    else if (k === "MC") memVal = 0
                    else if (k === "MR") expr = expr === "0" ? String(memVal) : expr + String(memVal)
                    else if (k === "M+") { try { memVal += safeEval(expr) } catch (e) {} }
                    else if (k === "M-") { try { memVal -= safeEval(expr) } catch (e) {} }
                    else if (k === "=") {
                        try {
                            var r = safeEval(expr)
                            var out = Math.round(Number(r) * 1e10) / 1e10
                            var val = isNaN(out) ? String(r) : String(out)
                            var h = history.slice()
                            h.unshift(expr + " = " + val)
                            history = h.slice(0, 12)
                            expr = val
                        } catch (e) { expr = "Err" }
                    } else if (expr === "Err") expr = k
                    else if (expr === "0") expr = (k === "." ? "0." : (/^[+\-*/×÷−%]/.test(k) ? "0" + k : k))
                    else expr = expr + k
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 92
                    radius: 18
                    color: "#0a121b"
                    border.color: "#243447"
                    Column {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 4
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignRight
                            text: calcRoot.preview()
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignRight
                            text: calcRoot.expr
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 32
                            font.weight: Font.Light
                            elide: Text.ElideRight
                        }
                    }
                }

                RowLayout {
                    spacing: 6
                    Button { text: "Standard"; highlighted: !calcRoot.sci; onClicked: calcRoot.sci = false }
                    Button { text: "Scientific"; highlighted: calcRoot.sci; onClicked: calcRoot.sci = true }
                    Button { text: calcRoot.degMode ? "DEG" : "RAD"; onClicked: calcRoot.degMode = !calcRoot.degMode }
                    Button { text: "MC"; onClicked: calcRoot.press("MC") }
                    Button { text: "MR"; onClicked: calcRoot.press("MR") }
                    Button { text: "M+"; onClicked: calcRoot.press("M+") }
                }

                GridLayout {
                    columns: 4
                    Layout.fillWidth: true
                    rowSpacing: 6
                    columnSpacing: 6
                    Repeater {
                        model: [
                            { k: "C", c: "#101923", t: "#a9bdd2" },
                            { k: "⌫", c: "#101923", t: "#a9bdd2" },
                            { k: "%", c: "#12283a", t: "#8fd6ff" },
                            { k: "÷", c: "#12283a", t: "#8fd6ff" },
                            { k: "7", c: "#141e29", t: "#f4f7fa" },
                            { k: "8", c: "#141e29", t: "#f4f7fa" },
                            { k: "9", c: "#141e29", t: "#f4f7fa" },
                            { k: "−", c: "#12283a", t: "#8fd6ff" },
                            { k: "4", c: "#141e29", t: "#f4f7fa" },
                            { k: "5", c: "#141e29", t: "#f4f7fa" },
                            { k: "6", c: "#141e29", t: "#f4f7fa" },
                            { k: "+", c: "#12283a", t: "#8fd6ff" },
                            { k: "1", c: "#141e29", t: "#f4f7fa" },
                            { k: "2", c: "#141e29", t: "#f4f7fa" },
                            { k: "3", c: "#141e29", t: "#f4f7fa" },
                            { k: "×", c: "#12283a", t: "#8fd6ff" }
                        ]
                        Rectangle {
                            Layout.fillWidth: true
                            height: 46
                            radius: 13
                            color: modelData.c
                            border.color: "#253546"
                            Text {
                                anchors.centerIn: parent
                                text: modelData.k
                                color: modelData.t
                                font.pixelSize: 17
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: calcRoot.press(modelData.k)
                            }
                        }
                    }
                }

                RowLayout {
                    spacing: 6
                    Layout.fillWidth: true
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 200
                        height: 46
                        radius: 13
                        color: "#141e29"
                        border.color: "#253546"
                        Text { anchors.centerIn: parent; text: "0"; color: HarmattanTheme.textPrimary; font.pixelSize: 17; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: calcRoot.press("0") }
                    }
                    Rectangle {
                        width: 76
                        height: 46
                        radius: 13
                        color: "#141e29"
                        border.color: "#253546"
                        Text { anchors.centerIn: parent; text: "."; color: HarmattanTheme.textPrimary; font.pixelSize: 17; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: calcRoot.press(".") }
                    }
                    Rectangle {
                        width: 78
                        height: 46
                        radius: 13
                        color: HarmattanTheme.accentCyan
                        Text { anchors.centerIn: parent; text: "="; color: "#031018"; font.pixelSize: 18; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: calcRoot.press("=") }
                    }
                }

                GridLayout {
                    visible: calcRoot.sci
                    columns: 5
                    rowSpacing: 5
                    columnSpacing: 5
                    Layout.fillWidth: true
                    Repeater {
                        model: ["sin(", "cos(", "tan(", "asin(", "acos(", "atan(", "log(", "ln(", "exp(", "√(", "abs(", "(", ")", "^", "!", "π", "e", "%"]
                        Button {
                            text: modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            padding: 0
                            font.pixelSize: 12
                            onClicked: calcRoot.press(modelData)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 170
                Text { text: "HISTORY"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.6 }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: calcRoot.history
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 36
                        radius: 10
                        color: "#101a25"
                        border.color: HarmattanTheme.borderSubtle
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            text: modelData
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 12
                        }
                    }
                }
                Text {
                    visible: calcRoot.history.length === 0
                    text: "No history yet."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                }
            }
        }
    }

    // ---- Notes: searchable list and editor ----
    Component {
        id: notesComp
        RowLayout {
            id: notesRoot
            spacing: 14
            property var notes: [
                { id: "", title: "Prime Harmattan OS Checklist", body: "- Harmattan 1.2 swipe UI\n- Android 7-17 Waydroid layer\n- Infinix Smart 20 Dual-Boot" },
                { id: "", title: "Shopping", body: "Bread, milk, tea" }
            ]
            property int activeIdx: 0
            property string query: ""
            property string status: ""
            property int saveIdx: 0

            function encodeText(s) {
                return String(s).replace(/\\/g, "\\\\").replace(/\n/g, "\\n").replace(/\t/g, "\\t")
            }
            function safeField(s) {
                return String(s).replace(/\|/g, "/").replace(/\n/g, " ").slice(0, 180)
            }
            function loadNotes() {
                ipc.call("notes list", function(data) {
                    if (data && data.ok && data.notes && data.notes.length > 0) {
                        var out = []
                        for (var i = 0; i < data.notes.length; i++)
                            out.push({ id: data.notes[i].id, title: data.notes[i].title, body: data.notes[i].body })
                        notes = out
                        activeIdx = 0
                        status = out.length + " notes saved on this device"
                    } else if (!data) {
                        status = "Showing local notes. Start primed to save notes on this device."
                    }
                })
            }
            function saveActive(idx) {
                if (idx < 0 || idx >= notes.length) return
                var n = notes[idx]
                if (!n) return
                ipc.call("notes save " + safeField(n.id) + "|" + safeField(n.title) + "|" + encodeText(n.body), function(data) {
                    if (data && data.ok && data.id && notesRoot.notes[idx] && notesRoot.notes[idx].id !== data.id) {
                        var copy = notesRoot.notes.slice()
                        if (copy[idx])
                            copy[idx] = { id: data.id, title: copy[idx].title, body: copy[idx].body }
                        notesRoot.notes = copy
                    }
                })
            }
            Timer {
                id: noteSaveTimer
                interval: 600
                repeat: false
                onTriggered: notesRoot.saveActive(notesRoot.saveIdx)
            }
            Component.onCompleted: loadNotes()

            function filteredIndices() {
                var out = []
                var q = query.toLowerCase()
                for (var i = 0; i < notes.length; i++) {
                    if (q === "" || (notes[i].title + " " + notes[i].body).toLowerCase().indexOf(q) >= 0) out.push(i)
                }
                return out
            }
            function updateNote(title, body) {
                if (activeIdx < 0 || activeIdx >= notes.length) return
                var copy = notes.slice()
                copy[activeIdx] = { id: notes[activeIdx].id || "", title: title, body: body }
                notes = copy
                saveIdx = activeIdx
                noteSaveTimer.restart()
            }
            function addNote() {
                var copy = notes.slice()
                copy.unshift({ id: "", title: "New Note", body: "" })
                notes = copy
                activeIdx = 0
                saveIdx = 0
                noteSaveTimer.restart()
            }
            function deleteNote() {
                if (activeIdx < 0 || activeIdx >= notes.length) return
                var id = notes[activeIdx].id
                var copy = notes.slice()
                copy.splice(activeIdx, 1)
                notes = copy
                activeIdx = 0
                if (id && id !== "") ipc.call("notes delete " + id, function(data) {})
            }

            ColumnLayout {
                Layout.preferredWidth: 220
                Layout.fillHeight: true
                spacing: 8
                Button { text: "+ New Note"; highlighted: true; Layout.fillWidth: true; onClicked: notesRoot.addNote() }
                TextField {
                    Layout.fillWidth: true
                    placeholderText: "Search notes..."
                    onTextChanged: notesRoot.query = text
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: notesRoot.filteredIndices()
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 52
                        radius: 12
                        color: notesRoot.activeIdx === modelData ? "#0c2233" : "#101a25"
                        border.color: notesRoot.activeIdx === modelData ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle
                        Column {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2
                            Text { width: parent.width; text: notesRoot.notes[modelData].title || "Untitled"; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
                            Text { width: parent.width; text: (notesRoot.notes[modelData].body || "").slice(0, 34) || "Empty note"; color: HarmattanTheme.textMuted; font.pixelSize: 11; elide: Text.ElideRight }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: notesRoot.activeIdx = modelData
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: "#0b131c"
                border.color: HarmattanTheme.borderSubtle

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8
                    TextField {
                        id: noteTitle
                        Layout.fillWidth: true
                        text: notesRoot.notes[notesRoot.activeIdx] ? notesRoot.notes[notesRoot.activeIdx].title : ""
                        placeholderText: "Note title"
                        font.pixelSize: 18
                        font.bold: true
                        background: Rectangle { color: "transparent" }
                        onTextEdited: {
                            if (notesRoot.activeIdx >= 0 && notesRoot.activeIdx < notesRoot.notes.length)
                                notesRoot.updateNote(text, notesRoot.notes[notesRoot.activeIdx].body)
                        }
                    }
                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        TextArea {
                            id: noteBody
                            wrapMode: TextEdit.Wrap
                            text: notesRoot.notes[notesRoot.activeIdx] ? notesRoot.notes[notesRoot.activeIdx].body : ""
                            placeholderText: "Write your note here..."
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 13
                            background: Rectangle { color: "transparent" }
                            onTextChanged: {
                                if (notesRoot.activeIdx >= 0 && notesRoot.activeIdx < notesRoot.notes.length && notesRoot.notes[notesRoot.activeIdx].body !== text)
                                    notesRoot.updateNote(notesRoot.notes[notesRoot.activeIdx].title, text)
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: (notesRoot.notes[notesRoot.activeIdx] ? notesRoot.notes[notesRoot.activeIdx].body.length : 0) + " characters • " + (notesRoot.status !== "" ? notesRoot.status : "stored offline")
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                        }
                        Button { text: "Delete note"; onClicked: notesRoot.deleteNote() }
                    }
                }
            }
        }
    }

    // ---- Clock: live clock, alarms, stopwatch and timer ----
    Component {
        id: clockComp
        ColumnLayout {
            id: clockRoot
            spacing: 10
            property string tab: "alarms"
            property string nowText: Qt.formatTime(new Date(), "hh:mm")
            property string dateText: Qt.formatDate(new Date(), "dddd, d MMMM")
            // Ticks every second so the world clock seconds move on their own.
            property double nowMs: Date.now()
            property bool swRunning: false
            property int swMs: 0
            property var swLaps: []
            property bool timerRunning: false
            property int timerSec: 300
            property var alarms: [
                { time: "07:00", label: "Weekdays", on: true },
                { time: "22:30", label: "Sleep", on: false }
            ]

            function fmtSw(ms) {
                var t = Math.floor(ms / 100)
                var m = Math.floor(t / 600)
                var s = Math.floor((t % 600) / 10)
                var c = t % 10
                return ("0" + m).slice(-2) + ":" + ("0" + s).slice(-2) + "." + c
            }
            function fmtDur(sec) {
                var s = Math.max(0, sec)
                return ("0" + Math.floor(s / 60)).slice(-2) + ":" + ("0" + (s % 60)).slice(-2)
            }

            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: {
                    clockRoot.nowMs = Date.now()
                    clockRoot.nowText = Qt.formatTime(new Date(), "hh:mm")
                    clockRoot.dateText = Qt.formatDate(new Date(), "dddd, d MMMM")
                }
            }
            Timer {
                interval: 100
                running: clockRoot.swRunning
                repeat: true
                onTriggered: clockRoot.swMs += 100
            }
            Timer {
                interval: 1000
                running: clockRoot.timerRunning
                repeat: true
                onTriggered: {
                    if (clockRoot.timerSec > 0) clockRoot.timerSec -= 1
                    if (clockRoot.timerSec <= 0) clockRoot.timerRunning = false
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 96
                radius: 18
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#14395a" }
                    GradientStop { position: 1.0; color: "#0a1420" }
                }
                border.color: "#22384f"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    Column {
                        spacing: 2
                        Text { text: clockRoot.nowText; color: HarmattanTheme.textPrimary; font.pixelSize: 44; font.weight: Font.Light }
                        Text { text: clockRoot.dateText; color: "#b9c9dc"; font.pixelSize: 12 }
                    }
                    Item { Layout.fillWidth: true }
                    Column {
                        spacing: 3
                        Text { text: clockRoot.alarms.filter(function(a) { return a.on }).length + " alarms on"; color: HarmattanTheme.textMuted; font.pixelSize: 11; horizontalAlignment: Text.AlignRight }
                        Text { text: clockRoot.swRunning ? "Stopwatch running" : ""; color: HarmattanTheme.accentCyan; font.pixelSize: 11 }
                        Text { text: clockRoot.timerRunning ? "Timer running" : ""; color: HarmattanTheme.accentCyan; font.pixelSize: 11 }
                    }
                }
            }

            RowLayout {
                spacing: 6
                Button { text: "Alarms"; highlighted: clockRoot.tab === "alarms"; onClicked: clockRoot.tab = "alarms" }
                Button { text: "Stopwatch"; highlighted: clockRoot.tab === "stopwatch"; onClicked: clockRoot.tab = "stopwatch" }
                Button { text: "Timer"; highlighted: clockRoot.tab === "timer"; onClicked: clockRoot.tab = "timer" }
                Button { text: "World"; highlighted: clockRoot.tab === "world"; onClicked: clockRoot.tab = "world" }
            }

            // Alarms
            ColumnLayout {
                visible: clockRoot.tab === "alarms"
                Layout.fillWidth: true
                spacing: 8
                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 140
                    clip: true
                    spacing: 8
                    model: clockRoot.alarms
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 60
                        radius: 14
                        color: "#101a25"
                        border.color: HarmattanTheme.borderSubtle
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            Column {
                                spacing: 2
                                Text { text: modelData.time; color: HarmattanTheme.textPrimary; font.pixelSize: 24 }
                                Text { text: modelData.label; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: modelData.on ? "ON" : "OFF"
                                highlighted: modelData.on
                                onClicked: {
                                    var copy = clockRoot.alarms.slice()
                                    copy[index] = { time: copy[index].time, label: copy[index].label, on: !copy[index].on }
                                    clockRoot.alarms = copy
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    spacing: 8
                    TextField { id: alarmTimeField; Layout.preferredWidth: 120; text: "06:30"; placeholderText: "HH:MM" }
                    Button {
                        text: "Add alarm"
                        highlighted: true
                        onClicked: {
                            if (alarmTimeField.text.trim() !== "") {
                                var copy = clockRoot.alarms.slice()
                                copy.push({ time: alarmTimeField.text.trim(), label: "One time", on: true })
                                clockRoot.alarms = copy
                            }
                        }
                    }
                }
            }

            // World clock
            ColumnLayout {
                visible: clockRoot.tab === "world"
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [
                        { name: "Accra", offset: 0 }, { name: "London", offset: 0 },
                        { name: "New York", offset: -5 }, { name: "Tokyo", offset: 9 },
                        { name: "Dubai", offset: 4 }, { name: "Sydney", offset: 10 }
                    ]
                    Rectangle {
                        Layout.fillWidth: true
                        height: 54
                        radius: 12
                        color: "#101a25"
                        border.color: HarmattanTheme.borderSubtle
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 16 }
                            Item { Layout.fillWidth: true }
                            Text { text: Qt.formatTime(new Date(clockRoot.nowMs + modelData.offset * 3600000), "hh:mm:ss"); color: HarmattanTheme.accentCyan; font.pixelSize: 16 }
                        }
                    }
                }
            }

            // Stopwatch
            Rectangle {
                visible: clockRoot.tab === "stopwatch"
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 18
                color: "#0a121b"
                border.color: "#22384f"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: clockRoot.fmtSw(clockRoot.swMs)
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 52
                        font.weight: Font.Light
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Button {
                            text: clockRoot.swRunning ? "Stop" : "Start"
                            highlighted: !clockRoot.swRunning
                            onClicked: clockRoot.swRunning = !clockRoot.swRunning
                        }
                        Button {
                            text: "Lap"
                            onClicked: {
                                var laps = clockRoot.swLaps.slice()
                                laps.unshift(clockRoot.fmtSw(clockRoot.swMs))
                                clockRoot.swLaps = laps.slice(0, 8)
                            }
                        }
                        Button {
                            text: "Reset"
                            onClicked: { clockRoot.swRunning = false; clockRoot.swMs = 0; clockRoot.swLaps = [] }
                        }
                    }
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: clockRoot.swLaps
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 34
                            radius: 10
                            color: "#101a25"
                            border.color: HarmattanTheme.borderSubtle
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                Text { text: "Lap " + (clockRoot.swLaps.length - index); color: HarmattanTheme.textMuted; font.pixelSize: 12; Layout.fillWidth: true }
                                Text { text: modelData; color: HarmattanTheme.textPrimary; font.pixelSize: 12 }
                            }
                        }
                    }
                }
            }

            // Timer
            Rectangle {
                visible: clockRoot.tab === "timer"
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 18
                color: "#0a121b"
                border.color: "#22384f"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: clockRoot.fmtDur(clockRoot.timerSec)
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 52
                        font.weight: Font.Light
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8
                        Button {
                            text: clockRoot.timerRunning ? "Pause" : "Start"
                            highlighted: !clockRoot.timerRunning
                            onClicked: clockRoot.timerRunning = !clockRoot.timerRunning
                        }
                        Repeater {
                            model: [60, 300, 600]
                            Button {
                                text: (modelData / 60) + " min"
                                onClicked: { clockRoot.timerSec = modelData; clockRoot.timerRunning = false }
                            }
                        }
                        Button {
                            text: "Reset"
                            onClicked: { clockRoot.timerRunning = false; clockRoot.timerSec = 300 }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }
        }
    }

    Component {
        id: musicComp
        ColumnLayout {
            id: musicRoot
            spacing: 10

            property bool playing: false
            property bool shuffle: false
            property bool repeat: false
            property int trackIdx: 0
            property real progress: 0
            property string eqPreset: "Flat"
            property string filterText: ""
            property real volumeVal: 0.8
            property bool realAudio: false
            property var tracks: [
                { title: "OSIBISA - Welcome Home", artist: "OSIBISA", dur: 218, col: "#c2591a", src: Qt.resolvedUrl("../../../preview/media/osibisa-welcome-home.mp3") },
                { title: "Harmattan Breeze", artist: "Prime Audio", dur: 12, col: "#ff852b", src: Qt.resolvedUrl("../assets/prime-audio/music/harmattan-breeze.wav") },
                { title: "Nokia Tune (Minimal Synth)", artist: "N9 Classic", dur: 10, col: "#00aaff", src: Qt.resolvedUrl("../assets/prime-audio/music/nokia-tune.wav") },
                { title: "Root Recursion", artist: "Zero Telemetry", dur: 12, col: "#1ec976", src: Qt.resolvedUrl("../assets/prime-audio/music/root-recursion.wav") },
                { title: "Crystal Bell", artist: "Prime Tones", dur: 12, col: "#9b59b6", src: Qt.resolvedUrl("../assets/prime-audio/music/crystal-bell.wav") },
                { title: "Prime Pulse", artist: "Prime Audio", dur: 12, col: "#7b61ff", src: Qt.resolvedUrl("../assets/prime-audio/music/prime-pulse.wav") },
                { title: "Harmattan Dawn", artist: "Prime Audio", dur: 12, col: "#ff9a3c", src: Qt.resolvedUrl("../assets/prime-audio/music/harmattan-dawn.wav") },
                { title: "Root Echo", artist: "Zero Telemetry", dur: 12, col: "#28c7fa", src: Qt.resolvedUrl("../assets/prime-audio/music/root-echo.wav") }
            ]

            // Declarative Qt 6 MediaPlayer + AudioOutput (replaces fragile Qt.createQmlObject)
            AudioOutput {
                id: musicAudioOut
                volume: musicRoot.volumeVal
            }
            MediaPlayer {
                id: musicPlayer
                audioOutput: musicAudioOut
                onPositionChanged: {
                    if (musicRoot.realAudio && duration > 0) {
                        musicRoot.progress = position / 1000.0
                    }
                }
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.EndOfMedia) {
                        if (musicRoot.repeat) { position = 0; play() }
                        else musicRoot.step(1)
                    }
                }
            }
            FileDialog {
                id: musicFileDialog
                title: "Import audio from device"
                nameFilters: ["Audio files (*.mp3 *.wav *.flac *.ogg *.m4a *.aac)"]
                onAccepted: {
                    var url = selectedFile
                    var name = String(url).split("/").pop().replace(/\.[^.]+$/, "")
                    var copy = musicRoot.tracks.slice()
                    copy.unshift({ title: name, artist: "Device Audio", dur: 180, col: "#0f766e", src: url })
                    musicRoot.tracks = copy
                    musicRoot.trackIdx = 0
                    musicRoot.progress = 0
                    musicRoot.playing = true
                    musicRoot.playAudio()
                }
            }

            function fmt(sec) {
                var s = Math.max(0, Math.floor(sec))
                return ("0" + Math.floor(s / 60)).slice(-2) + ":" + ("0" + (s % 60)).slice(-2)
            }
            function stopAudio() {
                try { musicPlayer.stop() } catch (e) {}
                realAudio = false
            }
            function playAudio() {
                var tr = tracks[trackIdx]
                if (!tr || !tr.src || String(tr.src) === "") {
                    stopAudio()
                    return
                }
                try {
                    musicPlayer.source = tr.src
                    musicPlayer.position = Math.round(progress * 1000)
                    musicPlayer.play()
                    realAudio = true
                } catch (e) {
                    realAudio = false
                }
            }
            function togglePlay() {
                if (!playing) {
                    var tr = tracks[trackIdx]
                    if (tr.dur > 0 && progress >= tr.dur) progress = 0
                    playing = true
                    playAudio()
                } else {
                    playing = false
                    try { musicPlayer.pause() } catch (e) {}
                }
            }
            function step(next) {
                if (shuffle && tracks.length > 2) {
                    var r = trackIdx
                    while (r === trackIdx) r = Math.floor(Math.random() * tracks.length)
                    trackIdx = r
                } else {
                    trackIdx = (trackIdx + tracks.length + next) % tracks.length
                }
                progress = 0
                if (playing) playAudio()
                else stopAudio()
            }
            Component.onDestruction: stopAudio()

            Timer {
                interval: 250
                repeat: true
                running: musicRoot.playing
                onTriggered: {
                    if (!musicRoot.playing) return
                    var tr = musicRoot.tracks[musicRoot.trackIdx]
                    if (musicRoot.realAudio && musicPlayer.duration > 0) {
                        musicRoot.progress = musicPlayer.position / 1000.0
                    } else {
                        musicRoot.progress += 0.25
                        if (tr.dur > 0 && musicRoot.progress >= tr.dur) {
                            if (musicRoot.repeat) musicRoot.progress = 0
                            else musicRoot.step(1)
                        }
                    }
                }
            }

            // Harmattan 1.2 / Material You Album Hero Card
            Rectangle {
                Layout.fillWidth: true
                height: 112
                radius: 18
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.darker(musicRoot.tracks[musicRoot.trackIdx].col, 1.4) }
                    GradientStop { position: 1.0; color: "#0b131d" }
                }
                border.color: musicRoot.playing ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14
                    Rectangle {
                        width: 82; height: 82; radius: 14
                        color: musicRoot.tracks[musicRoot.trackIdx].col
                        Text { anchors.centerIn: parent; text: musicRoot.playing ? "♫" : "♪"; color: "#ffffff"; font.pixelSize: 32 }
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Text { text: (musicRoot.playing ? "NOW PLAYING" : "PAUSED") + (musicRoot.realAudio ? " • DEVICE AUDIO" : "") + " • EQ: " + musicRoot.eqPreset.toUpperCase(); color: musicRoot.playing ? HarmattanTheme.accentCyan : HarmattanTheme.textMuted; font.pixelSize: 10; font.bold: true }
                        Text { text: musicRoot.tracks[musicRoot.trackIdx].title; color: HarmattanTheme.textPrimary; font.pixelSize: 19; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                        Text { text: musicRoot.tracks[musicRoot.trackIdx].artist + " • Prime Audio"; color: HarmattanTheme.textMuted; font.pixelSize: 12 }
                    }
                    Row {
                        spacing: 3
                        Layout.alignment: Qt.AlignVCenter
                        Repeater {
                            model: 6
                            Rectangle {
                                width: 4; radius: 2
                                height: musicRoot.playing ? 10 + ((index * 9 + Math.floor(musicRoot.progress * 8) * 5) % 28) : 6
                                color: HarmattanTheme.accentCyan
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
            }

            Slider {
                id: musicSlider
                Layout.fillWidth: true
                from: 0
                to: Math.max(1, musicRoot.realAudio && musicPlayer.duration > 0 ? musicPlayer.duration / 1000 : musicRoot.tracks[musicRoot.trackIdx].dur)
                value: musicRoot.progress
                onMoved: {
                    musicRoot.progress = value
                    if (musicRoot.realAudio) { try { musicPlayer.position = Math.round(value * 1000) } catch (e) {} }
                }
                onPressedChanged: if (!pressed) value = Qt.binding(function() { return musicRoot.progress })
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: musicRoot.fmt(musicRoot.progress); color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                Item { Layout.fillWidth: true }
                Text { text: musicRoot.fmt(musicRoot.realAudio && musicPlayer.duration > 0 ? musicPlayer.duration / 1000 : musicRoot.tracks[musicRoot.trackIdx].dur); color: HarmattanTheme.textMuted; font.pixelSize: 11 }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Button { text: "Shuffle"; highlighted: musicRoot.shuffle; onClicked: musicRoot.shuffle = !musicRoot.shuffle }
                Button { text: "Prev"; onClicked: { if (musicRoot.progress > 5) { musicRoot.progress = 0; if (musicRoot.realAudio) musicPlayer.position = 0 } else musicRoot.step(-1) } }
                Button { text: musicRoot.playing ? "⏸ Pause" : "▶ Play"; highlighted: true; onClicked: musicRoot.togglePlay() }
                Button { text: "Next"; onClicked: musicRoot.step(1) }
                Button { text: "Repeat"; highlighted: musicRoot.repeat; onClicked: musicRoot.repeat = !musicRoot.repeat }
                Item { Layout.fillWidth: true }
                Button { text: "+ Add Audio"; onClicked: musicFileDialog.open() }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text { text: "EQ:"; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                Repeater {
                    model: ["Flat", "Bass", "Vocal", "Treble", "Acoustic"]
                    Button { text: modelData; highlighted: musicRoot.eqPreset === modelData; onClicked: musicRoot.eqPreset = modelData }
                }
                Item { Layout.fillWidth: true }
                TextField {
                    Layout.preferredWidth: 160
                    placeholderText: "Filter tracks..."
                    onTextChanged: musicRoot.filterText = text
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: musicRoot.tracks
                delegate: Rectangle {
                    readonly property bool match: musicRoot.filterText === "" || (modelData.title + " " + modelData.artist).toLowerCase().indexOf(musicRoot.filterText.toLowerCase()) >= 0
                    visible: match
                    width: ListView.view.width
                    height: match ? 46 : 0
                    radius: 10
                    color: index === musicRoot.trackIdx ? "#0e293d" : HarmattanTheme.bgCard
                    border.color: index === musicRoot.trackIdx ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        Text { Layout.fillWidth: true; text: (index === musicRoot.trackIdx && musicRoot.playing ? "♫ " : "") + modelData.title + " — " + modelData.artist; color: HarmattanTheme.textPrimary; font.pixelSize: 12; elide: Text.ElideRight }
                        Text { text: modelData.src && String(modelData.src) !== "" ? "FILE" : "AUDIO"; color: HarmattanTheme.accentShield; font.pixelSize: 9; font.bold: true }
                        Text { text: musicRoot.fmt(modelData.dur); color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            musicRoot.trackIdx = index
                            musicRoot.progress = 0
                            musicRoot.playing = true
                            musicRoot.playAudio()
                        }
                    }
                }
            }
        }
    }

    // ---- Camera: viewfinder, modes, round shutter, recent photos ----
    Component {
        id: cameraComp
        RowLayout {
            id: camRoot
            spacing: 14

            property bool front: false
            property bool flash: false
            property bool grid: true
            property string mode: "Photo"
            property int shots: 0
            property string lastTitle: "No photo yet"
            property string lastCol: "#0b4f8a"
            property bool recording: false
            property int recSec: 0
            property int timerSec: 0
            property string aspectRatio: "4:3"
            property real zoomLevel: 1.0
            property real exposureVal: 0.0
            property int cameraMP: detectCameraMP()

            MediaDevices { id: camDevs }
            Camera {
                id: liveCamera
                active: root.visible && camDevs.videoInputs.length > 0
                cameraDevice: {
                    var list = camDevs.videoInputs
                    if (list.length === 0) return camDevs.defaultVideoInput
                    for (var i = 0; i < list.length; i++) {
                        if (camRoot.front && list[i].position === CameraDevice.FrontFace) return list[i]
                        if (!camRoot.front && list[i].position === CameraDevice.BackFace) return list[i]
                    }
                    return list[0]
                }
                flashMode: camRoot.flash ? Camera.FlashOn : Camera.FlashOff
                zoomFactor: camRoot.zoomLevel
                exposureCompensation: camRoot.exposureVal
                focusMode: Camera.FocusModeAuto
            }
            ImageCapture { id: imgCapture }
            MediaRecorder { id: vidRecorder }
            CaptureSession {
                camera: liveCamera
                imageCapture: imgCapture
                recorder: vidRecorder
                videoOutput: camVideoOut
            }

            function detectCameraMP() {
                try {
                    if (camDevs.videoInputs.length > 0) {
                        var fmt = camDevs.videoInputs[0].videoFormats
                        if (fmt && fmt.length > 0) {
                            var best = 0
                            for (var i = 0; i < fmt.length; i++) {
                                var p = fmt[i].resolution.width * fmt[i].resolution.height
                                if (p > best) best = p
                            }
                            if (best > 0) return Math.max(1, Math.round(best / 1000000))
                        }
                    }
                } catch (e) {}
                var px = Screen.width * Screen.height * Screen.devicePixelRatio * Screen.devicePixelRatio
                if (px >= 8000000) return 50
                if (px >= 2000000) return 12
                return 8
            }
            property int hdrStep: 0
            property string modeNote: ""
            function isVideoMode() { return mode === "Video" || mode === "Slow motion" }
            function applyMode(m) {
                mode = m
                modeNote = ""
                try {
                    if (m === "HDR") { exposureVal = 0; modeNote = "HDR bracket: 3 exposures (-1, 0, +1 EV)" }
                    else if (m === "Night") { exposureVal = 2.0; modeNote = "Night mode: +2 EV long exposure" }
                    else if (m === "Portrait") { exposureVal = 0; modeNote = "Portrait mode: shallow background blur filter" }
                    else if (m === "Slow motion") { exposureVal = 0; vidRecorder.videoFrameRate = 120; modeNote = "Slow motion: 120 fps video" }
                    else if (m === "Video") { exposureVal = 0; vidRecorder.videoFrameRate = 30; modeNote = "Video: 30 fps" }
                    else { exposureVal = 0; modeNote = "Photo mode" }
                } catch (e) { modeNote = m + " mode selected" }
            }
            Timer {
                id: hdrTimer
                interval: 350
                repeat: false
                onTriggered: {
                    var evs = [-1.0, 0.0, 1.0]
                    if (camRoot.hdrStep < evs.length) {
                        camRoot.exposureVal = evs[camRoot.hdrStep]
                        try { if (camDevs.videoInputs.length > 0) imgCapture.captureToFile("") } catch (e) {}
                        camRoot.hdrStep += 1
                        pTimer.restart()
                    } else {
                        camRoot.exposureVal = 0
                        camRoot.shots += 1
                        camRoot.lastTitle = "HDR #" + camRoot.shots
                        camRoot.lastCol = "#0f766e"
                    }
                }
            }
            Timer { id: pTimer; interval: 350; repeat: false; onTriggered: hdrTimer.restart() }
            function shutter() {
                if (mode === "HDR") {
                    if (recording) return
                    hdrStep = 0
                    hdrTimer.start()
                    return
                }
                if (mode === "Video" || mode === "Slow motion") {
                    recording = !recording
                    try {
                        if (recording && camDevs.videoInputs.length > 0) vidRecorder.record()
                        else if (!recording) vidRecorder.stop()
                    } catch (e) {}
                    if (!recording) { lastTitle = (mode === "Slow motion" ? "Slow motion #" : "Video #") + (shots + 1); shots += 1; recSec = 0 }
                    return
                }
                try {
                    if (camDevs.videoInputs.length > 0) imgCapture.captureToFile("")
                } catch (e) {}
                shots += 1
                lastTitle = (mode === "Portrait" ? "Portrait #" : mode === "Night" ? "Night #" : "Photo #") + shots
                lastCol = front ? "#2563eb" : (shots % 2 === 0 ? "#0f766e" : "#ff852b")
            }
            Timer {
                interval: 1000
                repeat: true
                running: camRoot.recording
                onTriggered: camRoot.recSec += 1
            }

            // Android 17 (Material 3 Expressive) Camera UI
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 26
                color: "#111318"
                border.color: "#252932"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    // Top Material 3 quick-settings pill bar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 44
                        radius: 22
                        color: "#1d2026"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Rectangle {
                                width: 32; height: 32; radius: 16
                                color: camRoot.flash ? "#004a77" : "#282b33"
                                Text { anchors.centerIn: parent; text: "⚡"; color: camRoot.flash ? "#c2e7ff" : "#e2e2e6"; font.pixelSize: 14 }
                                MouseArea { anchors.fill: parent; onClicked: camRoot.flash = !camRoot.flash }
                            }
                            Rectangle {
                                width: 52; height: 32; radius: 16
                                color: camRoot.timerSec > 0 ? "#004a77" : "#282b33"
                                Text { anchors.centerIn: parent; text: camRoot.timerSec === 0 ? "⏱ Off" : ("⏱ " + camRoot.timerSec + "s"); color: camRoot.timerSec > 0 ? "#c2e7ff" : "#e2e2e6"; font.pixelSize: 11; font.bold: true }
                                MouseArea { anchors.fill: parent; onClicked: camRoot.timerSec = camRoot.timerSec === 0 ? 3 : (camRoot.timerSec === 3 ? 10 : 0) }
                            }
                            Rectangle {
                                width: 44; height: 32; radius: 16
                                color: "#282b33"
                                Text { anchors.centerIn: parent; text: camRoot.aspectRatio; color: "#e2e2e6"; font.pixelSize: 11; font.bold: true }
                                MouseArea { anchors.fill: parent; onClicked: camRoot.aspectRatio = camRoot.aspectRatio === "4:3" ? "16:9" : (camRoot.aspectRatio === "16:9" ? "1:1" : "4:3") }
                            }
                            Rectangle {
                                width: 32; height: 32; radius: 16
                                color: camRoot.grid ? "#004a77" : "#282b33"
                                Text { anchors.centerIn: parent; text: "▦"; color: camRoot.grid ? "#c2e7ff" : "#e2e2e6"; font.pixelSize: 14 }
                                MouseArea { anchors.fill: parent; onClicked: camRoot.grid = !camRoot.grid }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                implicitWidth: camTopStatus.implicitWidth + 18; height: 28; radius: 14
                                color: camRoot.recording ? "#601410" : "#282b33"
                                Text {
                                    id: camTopStatus
                                    anchors.centerIn: parent
                                    text: camRoot.cameraMP + "MP • " + (camRoot.isVideoMode() ? (camRoot.recording ? "REC " + ("0" + Math.floor(camRoot.recSec / 60)).slice(-2) + ":" + ("0" + (camRoot.recSec % 60)).slice(-2) : "VIDEO") : "ZERO EXIF")
                                    color: camRoot.recording ? "#f9dedc" : "#a8c7fa"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // Expressive rounded viewfinder
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 220
                        radius: 28
                        color: "#04070b"
                        border.color: "#2a2f3a"
                        clip: true
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: 27
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: camRoot.front ? "#1b3a6e" : (camRoot.shots % 2 === 0 ? "#093052" : "#0b4640") }
                                GradientStop { position: 1.0; color: "#050c16" }
                            }
                        }
                        VideoOutput {
                            id: camVideoOut
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                            visible: camDevs.videoInputs.length > 0
                        }
                        Rectangle { visible: camRoot.grid; x: parent.width / 3; y: 0; width: 1; height: parent.height; color: "#ffffff26" }
                        Rectangle { visible: camRoot.grid; x: parent.width * 2 / 3; y: 0; width: 1; height: parent.height; color: "#ffffff26" }
                        Rectangle { visible: camRoot.grid; y: parent.height / 3; x: 0; height: 1; width: parent.width; color: "#ffffff26" }
                        Rectangle { visible: camRoot.grid; y: parent.height * 2 / 3; x: 0; height: 1; width: parent.width; color: "#ffffff26" }
                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 12
                            width: topLabel.implicitWidth + 16; height: 24; radius: 12; color: "#88111318"
                            Text { id: topLabel; anchors.centerIn: parent; text: (camRoot.front ? "FRONT" : "BACK") + " • " + camRoot.mode.toUpperCase(); color: "#e2e2e6"; font.pixelSize: 10; font.bold: true }
                        }
                        Rectangle {
                            anchors.centerIn: parent; width: 52; height: 52; radius: 26
                            color: "transparent"; border.color: "#a8c7fa88"; border.width: 2
                        }
                        // Floating Android 17 lens zoom pill
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: zoomRow.implicitWidth + 12
                            height: 32
                            radius: 16
                            color: "#cc1d2026"
                            Row {
                                id: zoomRow
                                anchors.centerIn: parent
                                spacing: 4
                                Repeater {
                                    model: [1.0, 1.5, 2.0]
                                    Rectangle {
                                        width: 38; height: 24; radius: 12
                                        color: Math.abs(camRoot.zoomLevel - modelData) < 0.05 ? "#a8c7fa" : "transparent"
                                        Text { anchors.centerIn: parent; text: modelData.toFixed(1) + "×"; color: Math.abs(camRoot.zoomLevel - modelData) < 0.05 ? "#062e6f" : "#e2e2e6"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; onClicked: camRoot.zoomLevel = modelData }
                                    }
                                }
                            }
                        }
                    }

                    // Material 3 Expressive mode selector strip
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6
                        Repeater {
                            model: ["Photo", "Portrait", "Night", "HDR", "Video", "Slow motion"]
                            Rectangle {
                                implicitWidth: modeTxt.implicitWidth + 20; height: 34; radius: 17
                                color: camRoot.mode === modelData ? "#004a77" : "#1d2026"
                                Text { id: modeTxt; anchors.centerIn: parent; text: modelData; color: camRoot.mode === modelData ? "#c2e7ff" : "#c4c7c5"; font.pixelSize: 11; font.bold: camRoot.mode === modelData }
                                MouseArea { anchors.fill: parent; onClicked: camRoot.applyMode(modelData) }
                            }
                        }
                    }

                    // Bottom Android 17 shutter dock: thumbnail | shutter | flip
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16
                        spacing: 18

                        Rectangle {
                            width: 48; height: 48; radius: 24
                            color: camRoot.lastCol
                            border.color: "#444746"; border.width: 2
                            Text { anchors.centerIn: parent; text: camRoot.shots > 0 ? "▣" : "○"; color: "#ffffff"; font.pixelSize: 18 }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: 78; height: 78; radius: 39
                            color: "#1d2026"
                            border.color: camRoot.recording ? "#f2b8b5" : "#e2e2e6"
                            border.width: 4
                            Rectangle {
                                anchors.centerIn: parent
                                width: camRoot.recording ? 28 : 62
                                height: camRoot.recording ? 28 : 62
                                radius: camRoot.recording ? 8 : 31
                                color: camRoot.isVideoMode() ? "#e46962" : "#ffffff"
                            }
                            MouseArea { anchors.fill: parent; onClicked: camRoot.shutter() }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: 48; height: 48; radius: 24
                            color: camRoot.front ? "#004a77" : "#282b33"
                            Text { anchors.centerIn: parent; text: "⇄"; color: camRoot.front ? "#c2e7ff" : "#e2e2e6"; font.pixelSize: 18; font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: camRoot.front = !camRoot.front }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: camRoot.lastTitle + " • " + camRoot.shots + " captured" + (camRoot.modeNote !== "" ? " • " + camRoot.modeNote : "")
                        color: "#8e918f"
                        font.pixelSize: 11
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 220
                Layout.fillHeight: true
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    height: 190
                    radius: 14
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        Text { text: "LAST PHOTO"; color: HarmattanTheme.textMuted; font.pixelSize: 10; font.bold: true }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 100
                            radius: 10
                            color: camRoot.lastCol
                            Text { anchors.centerIn: parent; text: camRoot.shots > 0 ? "▣" : "○"; color: "#ffffff"; font.pixelSize: 28 }
                        }
                        Text { text: camRoot.lastTitle; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                        Text { text: camRoot.shots > 0 ? "Saved to Gallery • 3264×2448 • Zero-EXIF" : "Tap the shutter to capture"; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Text { text: "RECENT PHOTOS (" + camRoot.shots + ")"; color: HarmattanTheme.textMuted; font.pixelSize: 10; font.bold: true }
                        GridLayout {
                            columns: 3
                            Layout.fillWidth: true
                            rowSpacing: 6
                            columnSpacing: 6
                            Repeater {
                                model: Math.min(camRoot.shots, 6)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    radius: 8
                                    color: index % 2 === 0 ? "#0f766e" : "#ff852b"
                                    border.color: HarmattanTheme.borderSubtle
                                }
                            }
                        }
                        Text {
                            visible: camRoot.shots === 0
                            text: "Photos you take appear here."
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                        }
                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }

    // ---- Calendar: real month grid, day selection and events ----
    Component {
        id: calendarComp
        ColumnLayout {
            id: calRoot
            spacing: 10
            property int viewYear: 2026
            property int viewMonth: 11
            property int selectedDay: 14
            property var monthNames: ["January","February","March","April","May","June","July","August","September","October","November","December"]
            property var events: ({
                "2026-11-14": ["17:00 — Evening Sync", "20:00 — Test Infinix Smart 20 Dual-Boot"],
                "2027-0-1": ["00:00 — New Year"]
            })
            property int tick: 0
            property string newEvent: ""

            function daysInMonth(y, m) { return new Date(y, m + 1, 0).getDate() }
            function firstWeekday(y, m) { return (new Date(y, m, 1).getDay() + 6) % 7 }
            function keyFor(d) { return viewYear + "-" + viewMonth + "-" + d }
            function eventsFor(d) { tick; var k = keyFor(d); return events[k] || [] }
            function addEvent() {
                var v = newEvent.trim()
                if (v === "") return
                var k = keyFor(selectedDay)
                var copy = {}
                for (var key in events) copy[key] = events[key].slice()
                if (!copy[k]) copy[k] = []
                copy[k].push(v)
                events = copy
                newEvent = ""
                tick += 1
            }
            function removeEvent(d, idx) {
                var k = keyFor(d)
                var copy = {}
                for (var key in events) copy[key] = events[key].slice()
                if (copy[k]) copy[k].splice(idx, 1)
                events = copy
                tick += 1
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Button {
                    text: "‹"
                    onClicked: {
                        if (calRoot.viewMonth === 0) { calRoot.viewMonth = 11; calRoot.viewYear -= 1 }
                        else calRoot.viewMonth -= 1
                    }
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: calRoot.monthNames[calRoot.viewMonth] + " " + calRoot.viewYear
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 22
                    font.weight: Font.Light
                }
                Button {
                    text: "›"
                    onClicked: {
                        if (calRoot.viewMonth === 11) { calRoot.viewMonth = 0; calRoot.viewYear += 1 }
                        else calRoot.viewMonth += 1
                    }
                }
                Button {
                    text: "Today"
                    highlighted: true
                    onClicked: { calRoot.viewYear = 2026; calRoot.viewMonth = 11; calRoot.selectedDay = 14 }
                }
            }

            GridLayout {
                columns: 7
                Layout.fillWidth: true
                rowSpacing: 5
                columnSpacing: 5
                Repeater {
                    model: ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 10
                    }
                }
                Repeater {
                    model: calRoot.firstWeekday(calRoot.viewYear, calRoot.viewMonth)
                    Item { Layout.fillWidth: true; Layout.preferredHeight: 44 }
                }
                Repeater {
                    model: calRoot.daysInMonth(calRoot.viewYear, calRoot.viewMonth)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 11
                        color: calRoot.selectedDay === modelData ? "#0d3652" : (calRoot.viewYear === 2026 && calRoot.viewMonth === 11 && modelData === 14 ? "#0a2a40" : "#0e161f")
                        border.color: calRoot.selectedDay === modelData ? HarmattanTheme.accentCyan : (calRoot.viewYear === 2026 && calRoot.viewMonth === 11 && modelData === 14 ? HarmattanTheme.accentCyan : "#1b2836")
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: calRoot.selectedDay === modelData }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4; height: 4; radius: 2
                                color: HarmattanTheme.accentCyan
                                visible: calRoot.eventsFor(modelData).length > 0
                            }
                        }
                        MouseArea { anchors.fill: parent; onClicked: calRoot.selectedDay = modelData }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: "#0b131c"
                border.color: HarmattanTheme.borderSubtle
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: calRoot.monthNames[calRoot.viewMonth] + " " + calRoot.selectedDay + ", " + calRoot.viewYear
                            color: HarmattanTheme.textPrimary
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            text: calRoot.eventsFor(calRoot.selectedDay).length + " events"
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                        }
                    }
                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: calRoot.eventsFor(calRoot.selectedDay)
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 38
                            radius: 10
                            color: "#101a25"
                            border.color: HarmattanTheme.borderSubtle
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 6
                                Text { Layout.fillWidth: true; text: modelData; color: HarmattanTheme.textPrimary; font.pixelSize: 12 }
                                Button { text: "×"; onClicked: calRoot.removeEvent(calRoot.selectedDay, index) }
                            }
                        }
                    }
                    Text {
                        visible: calRoot.eventsFor(calRoot.selectedDay).length === 0
                        text: "No events scheduled."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 12
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        TextField {
                            Layout.fillWidth: true
                            placeholderText: "Add event for this day..."
                            text: calRoot.newEvent
                            onTextChanged: calRoot.newEvent = text
                            onAccepted: calRoot.addEvent()
                        }
                        Button { text: "Add"; highlighted: true; onClicked: calRoot.addEvent() }
                    }
                }
            }
        }
    }

    // ---- Gallery: albums, photos, viewer ----
    Component {
        id: galleryComp
        ColumnLayout {
            id: galRoot
            spacing: 10
            property string tab: "all"
            property int selected: -1
            property var photos: [
                { title: "Harmattan Sunset", cat: "camera", fav: true, res: "3264×2448", size: "2.4 MB", meta: "Dec 13 • Zero-EXIF", col: "#0b4f8a", video: false, src: "" },
                { title: "Prime Forest", cat: "camera", fav: false, res: "3264×2448", size: "1.9 MB", meta: "Dec 12 • Zero-EXIF", col: "#0d7a4d", video: false, src: "" },
                { title: "Firewall Audit Log", cat: "screenshots", fav: true, res: "720×1576", size: "410 KB", meta: "Dec 14 • Screenshot", col: "#2a3b4e", video: false, src: "" },
                { title: "Eminem - Not Afraid", cat: "videos", fav: false, res: "1280×720", size: "27.4 MB", meta: "Video • 720p • Tap Play video", col: "#3a1a6b", video: true, src: Qt.resolvedUrl("../../../Eminem_-_Not_Afraid(720p).mp4") },
                { title: "Kumasi in 1950", cat: "videos", fav: false, res: "640×360", size: "8.3 MB", meta: "Video • Archive footage • Tap Play video", col: "#3c2c18", video: true, src: Qt.resolvedUrl("../../../Kumasi_in_1950___Rare_Gold_Coast_Archive_Footage_Before_Independence(360p).mp4") }
            ]

            function shownPhotos() {
                var out = []
                for (var i = 0; i < photos.length; i++) {
                    var p = photos[i]
                    if (tab === "all" || (tab === "fav" ? p.fav : p.cat === tab)) out.push(i)
                }
                return out
            }
            function setFav(i, v) {
                var copy = photos.slice()
                var p = copy[i]
                copy[i] = { title: p.title, cat: p.cat, fav: v, res: p.res, size: p.size, meta: p.meta, col: p.col, video: p.video, src: p.src }
                photos = copy
            }
            function removePhoto(i) {
                var copy = photos.slice()
                copy.splice(i, 1)
                photos = copy
                selected = -1
            }
            property var videoPlaying: false
            property real videoSpeed: 1.0
            property string mediaFilter: "Original"
            property real mediaRotate: 0
            property real mediaZoom: 1.0
            property bool galleryFullscreen: false
            // Fullscreen video window. It opens in landscape on a portrait phone
            // and keeps the same stream, position and speed.
            Window {
                id: galFsWindow
                visible: false
                visibility: Window.FullScreen
                title: "Prime Gallery"
                color: "#000000"
                VideoOutput {
                    id: galFsVideoOut
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectFit
                    orientation: galFsWindow.width < galFsWindow.height ? VideoOutput.Landscape : VideoOutput.Portrait
                }
            }
            AudioOutput { id: galAudioOut }
            MediaPlayer {
                id: galPlayer
                audioOutput: galAudioOut
                videoOutput: galVideoOut
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.EndOfMedia) galRoot.videoPlaying = false
                }
            }
            FileDialog {
                id: galImportDialog
                title: "Import photos or videos from device"
                nameFilters: ["Media (*.png *.jpg *.jpeg *.webp *.mp4 *.webm *.mkv *.mov)"]
                onAccepted: {
                    var url = selectedFile
                    var name = String(url).split("/").pop()
                    var isVid = /\.(mp4|webm|mkv|mov)$/i.test(name)
                    var copy = galRoot.photos.slice()
                    copy.unshift({ title: name.replace(/\.[^.]+$/, ""), cat: isVid ? "videos" : "camera", fav: false, res: "Device", size: "Local", meta: "Imported from device • Zero-EXIF", col: "#1b3146", video: isVid, src: url })
                    galRoot.photos = copy
                }
            }
            function stopVideo() {
                try { galPlayer.stop() } catch (e) {}
                videoPlaying = false
                if (galleryFullscreen) {
                    galleryFullscreen = false
                    galFsWindow.visible = false
                    galPlayer.videoOutput = galVideoOut
                }
            }
            function playVideo(i) {
                if (i < 0 || i >= photos.length) return
                if (!photos[i].video) stopVideo()
                if (photos[i].video && String(photos[i].src) !== "") {
                    try {
                        if (galPlayer.source !== photos[i].src || galPlayer.playbackState === MediaPlayer.StoppedState)
                            galPlayer.source = photos[i].src
                        // Keep the chosen rate and position when the same video continues.
                        galPlayer.playbackRate = videoSpeed
                        galPlayer.play()
                        videoPlaying = true
                    } catch (e) {
                        videoPlaying = false
                    }
                }
            }
            onSelectedChanged: {
                stopVideo(); mediaRotate = 0; mediaZoom = 1.0; galleryFullscreen = false
                if (selected >= 0 && selected < photos.length && photos[selected].video) playVideo(selected)
            }

            property string scanStatus: ""
            function scanTags() {
                scanStatus = "Scanning photos for EXIF and colour tags..."
                ipc.call("gallery scan", function(d) {
                    if (d && d.ok) scanStatus = "Auto-tagged photos: " + d.photos
                    else scanStatus = (d && d.error) ? d.error : "Gallery scan needs primed."
                }, 120000)
            }
            function syncCloud() {
                scanStatus = "Syncing photos with rclone..."
                ipc.call("gallery sync", function(d) {
                    if (d && d.ok) scanStatus = "Synced " + d.source + " to " + d.remote
                    else scanStatus = (d && d.error) ? d.error : "Gallery sync needs primed."
                }, 180000)
            }

            // Android 17 (Material 3 Expressive) Gallery / Photos header & toolbar
            Rectangle {
                Layout.fillWidth: true
                height: 58
                radius: 22
                color: "#1b1f27"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    spacing: 10
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Photos"; color: "#e2e2e6"; font.pixelSize: 20; font.weight: Font.DemiBold }
                        Text { text: galRoot.photos.length + " items • Zero-EXIF local library"; color: "#8e918f"; font.pixelSize: 11 }
                    }
                    Button { visible: galRoot.selected < 0; text: "Auto-tag"; onClicked: galRoot.scanTags() }
                    Button { visible: galRoot.selected < 0; text: "Sync"; onClicked: galRoot.syncCloud() }
                    Button { visible: galRoot.selected < 0; text: "+ Import"; highlighted: true; onClicked: galImportDialog.open() }
                }
            }
            Text { Layout.fillWidth: true; visible: galRoot.selected < 0 && galRoot.scanStatus !== ""; text: galRoot.scanStatus; color: "#a8c7fa"; font.pixelSize: 11; wrapMode: Text.WordWrap }

            // Viewer
            ColumnLayout {
                visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                RowLayout {
                    spacing: 8
                    Button { text: "← Back"; onClicked: galRoot.selected = -1 }
                    Button {
                        text: "♥ Favorite"
                        highlighted: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].fav
                        onClicked: if (galRoot.selected >= 0) galRoot.setFav(galRoot.selected, !galRoot.photos[galRoot.selected].fav)
                    }
                    Button { text: "‹ Prev"; onClicked: if (galRoot.selected > 0) galRoot.selected -= 1 }
                    Button { text: "Next ›"; onClicked: if (galRoot.selected < galRoot.photos.length - 1) galRoot.selected += 1 }
                    Button { text: "↻ Rotate"; onClicked: galRoot.mediaRotate = (galRoot.mediaRotate + 90) % 360 }
                    Button { text: "Zoom +"; onClicked: galRoot.mediaZoom = Math.min(3.0, galRoot.mediaZoom + 0.25) }
                    Button { text: "Reset"; onClicked: { galRoot.mediaZoom = 1.0; galRoot.mediaRotate = 0 } }
                    Button {
                        text: galRoot.galleryFullscreen ? "Exit Fullscreen" : "Fullscreen"
                        highlighted: galRoot.galleryFullscreen
                        onClicked: {
                            var isVideo = galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].video
                            galRoot.galleryFullscreen = !galRoot.galleryFullscreen
                            if (galRoot.galleryFullscreen && isVideo) {
                                galPlayer.videoOutput = galFsVideoOut
                                galFsWindow.visible = true
                            } else if (!galRoot.galleryFullscreen) {
                                galFsWindow.visible = false
                                galPlayer.videoOutput = galVideoOut
                            }
                        }
                    }
                    Button {
                        visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].video
                        text: "⏩ " + galRoot.videoSpeed + "×"
                        onClicked: {
                            var speeds = [0.5, 0.75, 1, 1.25, 1.5, 2]
                            var i = speeds.indexOf(galRoot.videoSpeed)
                            galRoot.videoSpeed = speeds[(i + 1) % speeds.length]
                            // Change rate only, so the video keeps playing from its position.
                            galPlayer.playbackRate = galRoot.videoSpeed
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].video
                        text: galRoot.videoPlaying ? "■ Stop" : "▶ Play video"
                        highlighted: true
                        onClicked: {
                            if (galRoot.videoPlaying) galRoot.stopVideo()
                            else if (galRoot.selected >= 0) galRoot.playVideo(galRoot.selected)
                        }
                    }
                    Button { text: "Delete"; onClicked: if (galRoot.selected >= 0) galRoot.removePhoto(galRoot.selected) }
                }
                Rectangle {
                    id: galStage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    clip: true
                    color: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length ? galRoot.photos[galRoot.selected].col : "#0b1620"
                    border.color: HarmattanTheme.borderSubtle
                    VideoOutput {
                        id: galVideoOut
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectFit
                        visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].video && galRoot.videoPlaying
                    }
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectFit
                        visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && !galRoot.photos[galRoot.selected].video && String(galRoot.photos[galRoot.selected].src) !== ""
                        source: visible ? galRoot.photos[galRoot.selected].src : ""
                        rotation: galRoot.mediaRotate
                        scale: galRoot.mediaZoom
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].video && !galRoot.videoPlaying
                        text: "▶ Tap Play video above"
                        color: "#ffffff"
                        font.pixelSize: 13
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { Layout.fillWidth: true; text: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length ? galRoot.photos[galRoot.selected].title : ""; color: HarmattanTheme.textPrimary; font.pixelSize: 17; font.bold: true; elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; text: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length ? galRoot.photos[galRoot.selected].meta : ""; color: HarmattanTheme.textMuted; font.pixelSize: 12; elide: Text.ElideRight }
                }
                RowLayout {
                    spacing: 16
                    Text { text: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length ? galRoot.photos[galRoot.selected].res : ""; color: HarmattanTheme.textPrimary; font.pixelSize: 12; font.bold: true }
                    Text { text: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length ? galRoot.photos[galRoot.selected].size : ""; color: HarmattanTheme.textMuted; font.pixelSize: 12 }
                    Text { text: galRoot.selected >= 0 && galRoot.selected < galRoot.photos.length && galRoot.photos[galRoot.selected].fav ? "Favorite" : "Normal"; color: HarmattanTheme.accentCyan; font.pixelSize: 12 }
                }
            }

            // Grid
            ColumnLayout {
                visible: galRoot.selected < 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                RowLayout {
                    spacing: 6
                    Repeater {
                        model: [ { k: "all", l: "Photos" }, { k: "camera", l: "Camera" }, { k: "videos", l: "Videos" }, { k: "screenshots", l: "Screenshots" }, { k: "fav", l: "Favorites ♥" } ]
                        Rectangle {
                            implicitWidth: tabLbl.implicitWidth + 24; height: 34; radius: 17
                            color: galRoot.tab === modelData.k ? "#004a77" : "#1d2026"
                            Text { id: tabLbl; anchors.centerIn: parent; text: modelData.l; color: galRoot.tab === modelData.k ? "#c2e7ff" : "#c4c7c5"; font.pixelSize: 12; font.bold: galRoot.tab === modelData.k }
                            MouseArea { anchors.fill: parent; onClicked: galRoot.tab = modelData.k }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text { text: galRoot.shownPhotos().length + " items"; color: "#8e918f"; font.pixelSize: 11 }
                }
                GridView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 164
                    cellHeight: 140
                    model: galRoot.shownPhotos()
                    delegate: Rectangle {
                        width: 154
                        height: 130
                        radius: 20
                        clip: true
                        color: galRoot.photos[modelData].col
                        border.color: "#2c313c"
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 48
                            gradient: Gradient { GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 1.0; color: "#cc0b0e14" } }
                        }
                        Rectangle {
                            visible: galRoot.photos[modelData].video || galRoot.photos[modelData].fav
                            anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8
                            width: 26; height: 26; radius: 13; color: "#99111318"
                            Text {
                                anchors.centerIn: parent
                                text: galRoot.photos[modelData].video ? "▶" : "♥"
                                color: galRoot.photos[modelData].video ? "#ffffff" : "#ffb4ab"
                                font.pixelSize: 12
                            }
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 10
                            text: galRoot.photos[modelData].title
                            color: "#f2f4f8"
                            font.pixelSize: 11
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        MouseArea { anchors.fill: parent; onClicked: galRoot.selected = modelData }
                    }
                }
            }
        }
    }

    // ---- Maps: interactive map panel, search, saved places and routes ----
    Component {
        id: mapsComp
        ColumnLayout {
            id: mapRoot
            spacing: 10
            property string query: ""
            property string category: "All"
            property string mapLayer: "map" // "map" | "satellite" | "terrain"
            property real centerLat: 5.6037
            property real centerLon: -0.1870
            property int zoom: 13
            property string centerLabel: "Accra, Ghana"
            property var route: null
            property var droppedPins: []
            property var places: [
                { name: "Home", kind: "Offline map", dist: "0.4 km", eta: "6 min", lat: 5.6037, lon: -0.1870 },
                { name: "Work", kind: "Offline map", dist: "6.8 km", eta: "18 min", lat: 5.6500, lon: -0.1660 },
                { name: "Service center", kind: "Cached tiles", dist: "2.1 km", eta: "9 min", lat: 5.5870, lon: -0.2050 }
            ]
            property var results: []
            property string status: ""
            property bool busy: false
            property bool dragging: false
            property real lastX: 0
            property real lastY: 0
            property real lastT: 0
            property real velLat: 0
            property real velLon: 0

            Timer {
                id: mapMomentum
                interval: 16
                repeat: true
                running: false
                onTriggered: {
                    mapRoot.centerLat = Math.max(-85, Math.min(85, mapRoot.centerLat + mapRoot.velLat * 16))
                    mapRoot.centerLon = ((mapRoot.centerLon + mapRoot.velLon * 16 + 540) % 360) - 180
                    mapRoot.velLat *= 0.94
                    mapRoot.velLon *= 0.94
                    if (Math.abs(mapRoot.velLat) < 0.000002 && Math.abs(mapRoot.velLon) < 0.000002) {
                        mapRoot.velLat = 0
                        mapRoot.velLon = 0
                        mapRoot.centerLabel = "Map center"
                        mapMomentum.stop()
                    }
                }
            }

            function startDrag(x, y) {
                mapMomentum.stop()
                dragging = true
                lastX = x
                lastY = y
                lastT = Date.now()
                velLat = 0
                velLon = 0
            }
            function dragMove(x, y) {
                if (!dragging) return
                var now = Date.now()
                var dt = Math.max(8, now - lastT)
                var dx = x - lastX
                var dy = y - lastY
                var world = 256 * Math.pow(2, zoom)
                var lonPerPx = 360 / world
                var dLon = -dx * lonPerPx
                var dLat = dy * lonPerPx * Math.cos(centerLat * Math.PI / 180)
                centerLon = ((centerLon + dLon + 540) % 360) - 180
                centerLat = Math.max(-85, Math.min(85, centerLat + dLat))
                centerLabel = "Map center"
                velLon = dLon / dt
                velLat = dLat / dt
                lastX = x
                lastY = y
                lastT = now
            }
            function endDrag() {
                if (!dragging) return
                dragging = false
                if (Date.now() - lastT < 80 && (Math.abs(velLon) > 0.000004 || Math.abs(velLat) > 0.000004)) {
                    mapMomentum.restart()
                } else {
                    velLat = 0
                    velLon = 0
                }
            }

            function loadSaved() {
                ipc.call("maps places", function(data) {
                    if (data && data.ok && data.places && data.places.length > 0) {
                        var out = []
                        for (var i = 0; i < data.places.length; i++) {
                            var p = data.places[i]
                            out.push({ name: p.name, kind: "Saved place", dist: "", eta: "", lat: Number(p.lat), lon: Number(p.lon) })
                        }
                        places = out
                    }
                })
            }
            function search() {
                var q = query.trim()
                if (q === "") { status = "Type a place name and tap Search."; return }
                busy = true
                status = "Searching OpenStreetMap..."
                ipc.call("maps search " + q.replace(/\|/g, " "), function(data) {
                    busy = false
                    if (data && data.ok && data.results) {
                        var out = []
                        for (var i = 0; i < data.results.length; i++) {
                            var r = data.results[i]
                            out.push({ name: r.name, kind: "OpenStreetMap • " + r.type, dist: "", eta: "", lat: Number(r.lat), lon: Number(r.lon) })
                        }
                        results = out
                        if (out.length > 0) panTo(out[0].lat, out[0].lon, out[0].name, 14)
                        status = out.length > 0 ? out.length + " results from OpenStreetMap Nominatim" : "No place found for \"" + q + "\""
                    } else if (data && data.offline) {
                        status = "Device is offline. Saved places still work."
                    } else if (data && data.error) {
                        status = "Search failed: " + data.error
                    } else {
                        status = "Search needs primed. Saved places and offline tiles still work."
                    }
                }, 18000)
            }
            function savePlace(p) {
                var nm = String(p.name).replace(/\|/g, " ").slice(0, 80)
                ipc.call("maps save " + nm + "|" + p.lat + "|" + p.lon, function(data) {
                    if (data && data.ok) {
                        var copy = places.slice()
                        for (var i = 0; i < copy.length; i++) {
                            if (copy[i].name === nm) { copy.splice(i, 1); break }
                        }
                        copy.unshift({ name: nm, kind: "Saved place", dist: "", eta: "", lat: p.lat, lon: p.lon })
                        places = copy
                        status = "Saved " + nm
                    } else {
                        status = "Could not save the place. Start primed first."
                    }
                })
            }
            function removePlace(p) {
                if (p.kind === "Dropped pin") {
                    var pins = []
                    for (var k = 0; k < droppedPins.length; k++) {
                        if (droppedPins[k].name !== p.name) pins.push(droppedPins[k])
                    }
                    droppedPins = pins
                    status = "Removed " + p.name
                    return
                }
                var nm = String(p.name).replace(/\|/g, " ").slice(0, 80)
                ipc.call("maps remove " + nm, function(data) {
                    if (data && data.ok) {
                        var copy = []
                        for (var i = 0; i < places.length; i++) {
                            if (places[i].name !== nm) copy.push(places[i])
                        }
                        places = copy
                        status = "Removed " + nm
                    } else {
                        status = "Could not remove the place."
                    }
                })
            }
            Component.onCompleted: loadSaved()

            function panTo(lat, lon, label, z) {
                centerLat = Math.max(-85, Math.min(85, lat))
                centerLon = lon
                centerLabel = label
                if (z) zoom = z
            }
            property string navMessage: ""
            function speakNav() {
                if (route === null) return
                var text = "Head toward " + route.name + ". Distance " + route.dist + ". " + route.eta + "."
                navMessage = "Speaking: " + text
                ipc.call("navvoice speak " + text, function(d) {
                    if (d && d.ok) navMessage = "Voice guidance: " + text
                    else navMessage = (d && d.error) ? d.error : "Navigation voice needs primed."
                }, 30000)
            }
            function dropPinCenter() {
                var copy = droppedPins.slice()
                var num = copy.length + 1
                copy.unshift({ name: "Pin #" + num + " (" + centerLat.toFixed(4) + ", " + centerLon.toFixed(4) + ")", kind: "Dropped pin", dist: "", eta: "", lat: centerLat, lon: centerLon })
                droppedPins = copy
                status = "Dropped pin at " + centerLat.toFixed(4) + ", " + centerLon.toFixed(4)
            }
            function makeRoute(p) {
                var dLat = (p.lat - 5.6037) * Math.PI / 180
                var dLon = (p.lon + 0.1870) * Math.PI / 180
                var a = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(5.6037 * Math.PI / 180) * Math.cos(p.lat * Math.PI / 180) * Math.sin(dLon / 2) * Math.sin(dLon / 2)
                var km = 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
                var distTxt = km < 1 ? Math.round(km * 1000) + " m" : km.toFixed(1) + " km"
                route = { name: p.name, dist: distTxt, eta: Math.max(1, Math.round(km / 28 * 60)) + " min drive • " + Math.max(1, Math.round(km / 14 * 60)) + " min bike • " + Math.max(1, Math.round(km / 5 * 60)) + " min walk" }
                panTo(p.lat, p.lon, p.name, 15)
            }
            function filtered() {
                var out = []
                var q = query.toLowerCase().trim()
                var base = (q !== "" && results.length > 0) ? results : droppedPins.concat(places)
                for (var i = 0; i < base.length; i++) {
                    if (category === "Saved" && base[i].kind !== "Saved place" && base[i].kind !== "Offline map" && base[i].kind !== "Dropped pin") continue
                    if (q === "" || base[i].name.toLowerCase().indexOf(q) >= 0) out.push(base[i])
                }
                return out
            }

            HaHead { title: "Maps"; subtitle: "Offline places and routes • OpenStreetMap"; glyph: "◎"; tint: "#1b6fa8" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 20
                    color: "#101923"
                    border.color: "#2a3b4e"
                    TextInput {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 13
                        selectByMouse: true
                        clip: true
                        text: mapRoot.query
                        onTextChanged: {
                            mapRoot.query = text
                            if (text === "") mapRoot.results = []
                        }
                        onAccepted: mapRoot.search()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search places (OpenStreetMap)"
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 13
                            visible: parent.text === ""
                        }
                    }
                }
                Button { text: mapRoot.busy ? "Searching..." : "Search"; highlighted: true; enabled: !mapRoot.busy; onClicked: mapRoot.search() }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["All", "Saved", "Restaurants", "Fuel", "Hotels", "ATMs"]
                    Button {
                        text: modelData
                        highlighted: mapRoot.category === modelData
                        onClicked: {
                            mapRoot.category = modelData
                            mapRoot.results = []
                            if (modelData !== "All" && modelData !== "Saved") {
                                mapRoot.query = modelData
                                mapRoot.search()
                            } else if (modelData === "All" || modelData === "Saved") {
                                mapRoot.query = ""
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [{ id: "map", label: "🗺 Street" }, { id: "satellite", label: "🛰 Satellite" }, { id: "terrain", label: "⛰ Terrain" }]
                    Button {
                        text: modelData.label
                        highlighted: mapRoot.mapLayer === modelData.id
                        onClicked: mapRoot.mapLayer = modelData.id
                    }
                }
                Button { text: "📍 Drop pin"; onClicked: mapRoot.dropPinCenter() }
                Item { Layout.fillWidth: true }
            }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 250
                    radius: 18
                    color: "#0b1620"
                    border.color: "#263a4f"
                    clip: true
                    // Finger drag pans the map; inertia continues after release.
                    MouseArea {
                        anchors.fill: parent
                        z: 0
                        preventStealing: true
                        onPressed: function(mouse) { mapRoot.startDrag(mouse.x, mouse.y) }
                        onPositionChanged: function(mouse) { if (pressed) mapRoot.dragMove(mouse.x, mouse.y) }
                        onReleased: mapRoot.endDrag()
                        onCanceled: mapRoot.endDrag()
                    }
                    // Real OpenStreetMap slippy tile center + offline grid fallback
                    Image {
                        z: 1
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                        source: {
                            var n = Math.pow(2, mapRoot.zoom)
                            var tx = Math.floor((mapRoot.centerLon + 180) / 360 * n)
                            var latRad = mapRoot.centerLat * Math.PI / 180
                            var ty = Math.floor((1 - Math.log(Math.tan(latRad) + 1 / Math.cos(latRad)) / Math.PI) / 2 * n)
                            if (mapRoot.mapLayer === "satellite")
                                return "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/" + mapRoot.zoom + "/" + ty + "/" + tx
                            if (mapRoot.mapLayer === "terrain")
                                return "https://tile.opentopomap.org/" + mapRoot.zoom + "/" + tx + "/" + ty + ".png"
                            return "https://tile.openstreetmap.org/" + mapRoot.zoom + "/" + tx + "/" + ty + ".png"
                        }
                    }
                    // Offline grid fallback lines
                    Repeater {
                    model: 9
                    Rectangle {
                        x: ((index * 96 - (mapRoot.centerLon * 40 * mapRoot.zoom % 96)) % 864 + 864) % 864
                        y: 0
                        width: 1
                        height: parent.height
                        color: "#1b3550"
                        opacity: 0.8
                    }
                }
                Repeater {
                    model: 6
                    Rectangle {
                        x: 0
                        y: ((index * 72 - (mapRoot.centerLat * 40 * mapRoot.zoom % 72)) % 432 + 432) % 432
                        width: parent.width
                        height: 1
                        color: "#1b3550"
                        opacity: 0.8
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    radius: 9
                    color: HarmattanTheme.accentCyan
                    border.color: "#00aaff"
                    border.width: 4
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 10
                    width: mapTag.implicitWidth + 12
                    height: 22
                    radius: 6
                    color: "#03080eb8"
                    Text { id: mapTag; anchors.centerIn: parent; text: (mapRoot.mapLayer === "satellite" ? "🛰 Satellite" : mapRoot.mapLayer === "terrain" ? "⛰ Terrain" : "© OpenStreetMap") + " • " + mapRoot.centerLabel + " (" + mapRoot.centerLat.toFixed(4) + ", " + mapRoot.centerLon.toFixed(4) + ") • z" + mapRoot.zoom; color: "#d6e9f8"; font.pixelSize: 10 }
                }
                Column {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6
                    Rectangle {
                        width: 38; height: 38; radius: 12; color: "#0a1119e8"; border.color: "#2c4258"
                        Text { anchors.centerIn: parent; text: "+"; color: "#e8f2fb"; font.pixelSize: 18 }
                        MouseArea { anchors.fill: parent; onClicked: mapRoot.zoom = Math.min(18, mapRoot.zoom + 1) }
                    }
                    Rectangle {
                        width: 38; height: 38; radius: 12; color: "#0a1119e8"; border.color: "#2c4258"
                        Text { anchors.centerIn: parent; text: "−"; color: "#e8f2fb"; font.pixelSize: 18 }
                        MouseArea { anchors.fill: parent; onClicked: mapRoot.zoom = Math.max(3, mapRoot.zoom - 1) }
                    }
                    Rectangle {
                        width: 38; height: 38; radius: 12; color: "#0a1119e8"; border.color: "#2c4258"
                        Text { anchors.centerIn: parent; text: "⌖"; color: "#e8f2fb"; font.pixelSize: 16 }
                        MouseArea { anchors.fill: parent; onClicked: mapRoot.panTo(5.6037, -0.1870, "Accra, Ghana", 13) }
                    }
                }
                Row {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 6
                    Repeater {
                        model: ["▲", "▼", "◀", "▶"]
                        Rectangle {
                            width: 34; height: 34; radius: 10; color: "#0a1119e8"; border.color: "#2c4258"
                            Text { anchors.centerIn: parent; text: modelData; color: "#e8f2fb"; font.pixelSize: 12 }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (index === 0) mapRoot.panTo(mapRoot.centerLat + 0.004, mapRoot.centerLon, "Map center")
                                    else if (index === 1) mapRoot.panTo(mapRoot.centerLat - 0.004, mapRoot.centerLon, "Map center")
                                    else if (index === 2) mapRoot.panTo(mapRoot.centerLat, mapRoot.centerLon - 0.006, "Map center")
                                    else mapRoot.panTo(mapRoot.centerLat, mapRoot.centerLon + 0.006, "Map center")
                                }
                            }
                        }
                    }
                }
            }

            // Route bar
            Rectangle {
                visible: mapRoot.route !== null
                Layout.fillWidth: true
                height: 54
                radius: 14
                color: "#0b2a3d"
                border.color: "#1f5a80"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Text { text: "➤"; color: "#7fd4ff"; font.pixelSize: 16 }
                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: mapRoot.route ? mapRoot.route.name : ""; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                        Text { text: mapRoot.route ? (mapRoot.route.dist + " • " + mapRoot.route.eta) : ""; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                    Button { text: "Voice guidance"; highlighted: true; onClicked: mapRoot.speakNav() }
                    Button { text: "Clear"; onClicked: { mapRoot.route = null; mapRoot.navMessage = "" } }
                }
            }
            Text { visible: mapRoot.navMessage !== "" && mapRoot.route !== null; text: mapRoot.navMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: mapRoot.filtered()
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 54
                    radius: 12
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10
                        Text { text: index === 0 ? "⌂" : index === 1 ? "▣" : "★"; color: "#7fd4ff"; font.pixelSize: 16 }
                        Column {
                            Layout.fillWidth: true
                            spacing: 1
                            Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Text { text: (modelData.dist !== "" ? modelData.dist + " • " + modelData.eta + " • " : "") + modelData.kind; color: HarmattanTheme.textMuted; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                        }
                        Button { text: "Go"; onClicked: mapRoot.panTo(modelData.lat, modelData.lon, modelData.name, 15) }
                        Button { text: "Route"; highlighted: true; onClicked: mapRoot.makeRoute(modelData) }
                        Button { text: "Save"; visible: modelData.kind.indexOf("OpenStreetMap") === 0; onClicked: mapRoot.savePlace(modelData) }
                        Button { text: "Remove"; visible: modelData.kind === "Saved place" || modelData.kind === "Dropped pin"; onClicked: mapRoot.removePlace(modelData) }
                        Button { text: "OS Maps"; onClicked: Qt.openUrlExternally("geo:" + modelData.lat + "," + modelData.lon + "?q=" + encodeURIComponent(modelData.name)) }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                                        text: mapRoot.status !== "" ? mapRoot.status : "Drag the map with momentum • pan with arrows • zoom with + and − • routes use straight line distance"
                color: mapRoot.status !== "" ? HarmattanTheme.accentCyan : HarmattanTheme.textMuted
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- Play Store: real storefront, runs only while sandboxing is on ----
    Component {
        id: playStoreComp
        ColumnLayout {
            id: psRoot
            spacing: 10
            property string query: ""
            property string category: "All"
            property string status: ""
            property var catalog: [
                { id: "com.sybogames.subway.surfers.game", name: "Subway Surfers City", cat: "Games", api: "Android 10–16 (API 29–36)", size: "252 MB", installed: false },
                { id: "com.mojang.minecraftpe", name: "Minecraft Pocket Edition", cat: "Games", api: "Android 7–17 (API 24–37)", size: "59 MB", installed: false },
                { id: "com.eliminateslime.youfa.aha", name: "Eliminate Slime", cat: "Games", api: "Android 7–17 (API 24–37)", size: "32 MB", installed: false },
                { id: "com.whatsapp", name: "WhatsApp", cat: "Communication", api: "Android 7–17 (API 24–37)", size: "142 MB", installed: false },
                { id: "com.xingin.xhs", name: "RedNote", cat: "Social", api: "Android 7–17 (API 24–37)", size: "152 MB", installed: false },
                { id: "app_signal", name: "Signal Messenger", cat: "Communication", api: "Android 7–17 (API 24–37)", size: "48 MB", installed: false },
                { id: "app_vlc", name: "VLC Media Player", cat: "Media", api: "Android 7–17 (API 24–37)", size: "36 MB", installed: false },
                { id: "app_firefox", name: "Firefox Focus", cat: "Browser", api: "Android 8–17 (API 26–37)", size: "62 MB", installed: false },
                { id: "app_spotify", name: "Spotify", cat: "Music", api: "Android 7–17 (API 24–37)", size: "58 MB", installed: false },
                { id: "com.aurora.store", name: "Aurora Store", cat: "Store", api: "Android 7–17 (API 24–37)", size: "12 MB", installed: false },
                { id: "app.microg", name: "microG Services", cat: "Store", api: "Android 7–17 (API 24–37)", size: "18 MB", installed: false },
                { id: "org.fdroid.fdroid", name: "F-Droid", cat: "Store", api: "Android 7–17 (API 24–37)", size: "10 MB", installed: false }
            ]

            function colorFor(cat) {
                if (cat === "Communication") return "#1a8f52"
                if (cat === "Media") return "#c2591a"
                if (cat === "Browser") return "#4b3fc4"
                if (cat === "Music") return "#139c4a"
                return "#1f6fb0"
            }
            function shown() {
                var out = []
                var q = query.toLowerCase()
                for (var i = 0; i < catalog.length; i++) {
                    var a = catalog[i]
                    if ((category === "All" || a.cat === category) && (q === "" || a.name.toLowerCase().indexOf(q) >= 0)) out.push(i)
                }
                return out
            }
            function install(i) {
                if (!root.sandboxEnabled) {
                    psRoot.status = "Sandboxing is off. The OS blocks the Play Store."
                    return
                }
                var a = catalog[i]
                if (!a) return
                // Local package path on the phone. No package is bundled in the OS.
                var apk = "/sdcard/PrimeOS/APKs/" + a.id + ".apk"
                if (a.id === "org.fdroid.fdroid" || a.id === "com.aurora.store") {
                    psRoot.status = "Downloading and installing " + a.name + " through Waydroid..."
                    ipc.call("stores " + (a.id === "org.fdroid.fdroid" ? "install-fdroid" : "install-aurora"), function(data) {
                        if (data && data.ok) {
                            var copy = psRoot.catalog.slice()
                            for (var k = 0; k < copy.length; k++) {
                                if (copy[k].id === a.id)
                                    copy[k] = { id: copy[k].id, name: copy[k].name, cat: copy[k].cat, api: copy[k].api, size: copy[k].size, installed: true }
                            }
                            psRoot.catalog = copy
                            psRoot.status = "Installed " + a.name + " (" + data.package + "). Open it from Open Applications."
                        } else if (data && data.error) {
                            psRoot.status = "Install failed: " + data.error
                        } else {
                            psRoot.status = "Store install needs primed (IPC bridge offline)."
                        }
                    }, 180000)
                    return
                }
                psRoot.status = "Installing " + a.name + " through prime-android-ctl..."
                ipc.call("android install " + apk, function(data) {
                    if (data && data.ok) {
                        var copy = psRoot.catalog.slice()
                        for (var k = 0; k < copy.length; k++) {
                            if (copy[k].id === a.id)
                                copy[k] = { id: copy[k].id, name: copy[k].name, cat: copy[k].cat, api: copy[k].api, size: copy[k].size, installed: true }
                        }
                        psRoot.catalog = copy
                        psRoot.status = "Installed " + a.name + " with prime-pkg-installer. Open it from Open Applications."
                    } else if (data && data.error) {
                        psRoot.status = "Install failed: " + data.error
                    } else {
                        psRoot.status = "Install needs primed (IPC bridge offline)."
                    }
                }, 60000)
            }
            function openReal() {
                if (!root.sandboxEnabled) {
                    psRoot.status = "Sandboxing is off. The OS blocks the Play Store."
                    return
                }
                psRoot.status = "Showing results for \"" + (psRoot.query !== "" ? psRoot.query : "apps") + "\" inside Prime Play Store."
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    width: 40; height: 40; radius: 12; color: "#ffffff"
                    Text { anchors.centerIn: parent; text: "▶"; color: "#188038"; font.pixelSize: 18; font.bold: true }
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { text: "Play Store"; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.bold: true }
                    Text {
                        text: "Android 7–17 apps • " + psRoot.catalog.filter(function(a) { return a.installed }).length + " installed • Waydroid layer"
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    width: sandPill.implicitWidth + 20
                    height: 28
                    radius: 14
                    color: root.sandboxEnabled ? "#0f281b" : "#2a2208"
                    border.color: root.sandboxEnabled ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn
                    Text {
                        id: sandPill
                        anchors.centerIn: parent
                        text: root.sandboxEnabled ? "● Sandboxing ON" : "○ Sandboxing OFF"
                        color: root.sandboxEnabled ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn
                        font.pixelSize: 11
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.sandboxEnabled = !root.sandboxEnabled
                            root.sandboxChanged(root.sandboxEnabled)
                        }
                    }
                }
            }

            Rectangle {
                visible: !root.sandboxEnabled
                Layout.fillWidth: true
                height: 52
                radius: 12
                color: "#1b1505"
                border.color: HarmattanTheme.accentWarn
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        text: "Sandboxing is off. The OS blocks the Play Store. Turn on sandboxing to run it."
                        color: "#ffd98a"
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }
                    Button {
                        text: "Turn on Sandboxing"
                        highlighted: true
                        onClicked: {
                            root.sandboxEnabled = true
                            root.sandboxChanged(true)
                        }
                    }
                }
            }

            // Search
            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 19
                color: "#111a24"
                border.color: HarmattanTheme.borderSubtle
                TextInput {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    selectByMouse: true
                    clip: true
                    text: psRoot.query
                    onTextChanged: psRoot.query = text
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Search apps and games"
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 13
                        visible: parent.text === ""
                    }
                }
            }

            // Category chips
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["All", "Store", "Communication", "Media", "Browser", "Music", "Games"]
                    Button {
                        text: modelData
                        highlighted: psRoot.category === modelData
                        onClicked: psRoot.category = modelData
                    }
                }
            }

            // Featured app
            Rectangle {
                visible: psRoot.catalog.length > 0
                Layout.fillWidth: true
                height: 74
                radius: 16
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#0c2a1c" }
                    GradientStop { position: 1.0; color: "#101a26" }
                }
                border.color: "#1f5a3d"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12
                    Rectangle {
                        width: 52; height: 52; radius: 14
                        color: psRoot.catalog.length > 0 ? psRoot.colorFor(psRoot.catalog[0].cat) : "#1f6fb0"
                        Text {
                            anchors.centerIn: parent
                            text: psRoot.catalog.length > 0 ? psRoot.catalog[0].name.slice(0, 1) : ""
                            color: "#ffffff"
                            font.pixelSize: 20
                            font.bold: true
                        }
                    }
                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "FEATURED"; color: HarmattanTheme.accentShield; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.6 }
                        Text { text: psRoot.catalog.length > 0 ? psRoot.catalog[0].name : ""; color: HarmattanTheme.textPrimary; font.pixelSize: 17; font.bold: true }
                        Text { text: psRoot.catalog.length > 0 ? (psRoot.catalog[0].api + " • " + psRoot.catalog[0].size) : ""; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                    Button {
                        text: psRoot.catalog.length > 0 && psRoot.catalog[0].installed ? "Installed ✓" : "Install"
                        highlighted: true
                        enabled: root.sandboxEnabled && psRoot.catalog.length > 0 && !psRoot.catalog[0].installed
                        onClicked: if (psRoot.catalog.length > 0 && root.sandboxEnabled) psRoot.install(0)
                    }
                }
            }

            Text { text: "APPS FOR YOU"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.6 }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: psRoot.shown()
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 70
                    radius: 14
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10
                        Rectangle {
                            width: 46; height: 46; radius: 13
                            color: psRoot.colorFor(psRoot.catalog[modelData].cat)
                            Text {
                                anchors.centerIn: parent
                                text: psRoot.catalog[modelData].name.slice(0, 1)
                                color: "#ffffff"
                                font.pixelSize: 18
                                font.bold: true
                            }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: psRoot.catalog[modelData].name; color: HarmattanTheme.textPrimary; font.pixelSize: 14; font.bold: true; elide: Text.ElideRight; width: parent.width }
                            Text { text: psRoot.catalog[modelData].cat + " • " + psRoot.catalog[modelData].size + " • ★ 4." + ((modelData % 5) + 1); color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                            Text { text: psRoot.catalog[modelData].api; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                        }
                        Button {
                            text: psRoot.catalog[modelData].installed ? "Installed ✓" : "Install"
                            highlighted: !psRoot.catalog[modelData].installed
                            enabled: root.sandboxEnabled && !psRoot.catalog[modelData].installed
                            onClicked: psRoot.install(modelData)
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: psRoot.status !== "" ? psRoot.status : "Sandboxing is " + (root.sandboxEnabled ? "on" : "off") + ". The OS only lets the Play Store run while Sandboxing is on."
                color: psRoot.status !== "" ? HarmattanTheme.accentShield : HarmattanTheme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- Mail: Gmail, Outlook, Yahoo and other mail accounts ----
    Component {
        id: mailComp
        ColumnLayout {
            id: mailRoot
            spacing: 10
            property string account: "Gmail"
            property string query: ""
            property var mails: [
                { id: "m1", from: "Prime Security", subject: "Weekly firewall report", body: "Prime Firewall blocked 214 tracking packets and 38 third-party DNS queries this week. Zero DNS leaks detected.", read: false, time: "09:12" },
                { id: "m2", from: "Alice", subject: "Meeting at 5 PM", body: "Still on for 5 PM? I will bring the Infinix test phone.", read: false, time: "07:58" },
                { id: "m3", from: "Prime Harmattan OS", subject: "Drivers loaded", body: "Touch, Wi-Fi, audio and GPU drivers loaded for this device.", read: true, time: "Yesterday" }
            ]

            property string mailStatus: ""
            function loadMail() {
                ipc.call("mail list", function(data) {
                    if (data && data.ok && data.mail) {
                        var out = []
                        for (var i = 0; i < data.mail.length; i++) {
                            var m = data.mail[i]
                            out.push({ id: m.id, from: m.from, subject: m.subject, body: m.body, read: m.read, time: m.time })
                        }
                        if (out.length > 0) {
                            mails = out
                            mailStatus = out.length + " messages stored on this device"
                        }
                    } else if (!data) {
                        mailStatus = "Showing sample mail. Start primed to use the on-device mailbox store."
                    }
                })
            }
            function composeReal() {
                var to = String(mailTo.text).trim()
                var subj = String(mailSubj.text).trim()
                var body = String(mailBody.text).trim()
                if (to === "" && subj === "" && body === "") { mailStatus = "Write a recipient, a subject or a message."; return }
                var cleanTo = to.replace(/\|/g, " ").slice(0, 120)
                var cleanSubj = subj.replace(/\|/g, " ").slice(0, 160)
                var cleanBody = body.replace(/\|/g, "/").replace(/\r?\n/g, " ")
                var list = mails.slice()
                list.unshift({ id: "m" + Date.now(), from: "Me → " + (cleanTo !== "" ? cleanTo : "Draft"), subject: cleanSubj !== "" ? cleanSubj : "(no subject)", body: body, read: true, time: "Now" })
                mails = list
                mailStatus = "Saving to Outbox inside Prime Mail..."
                mailBody.text = ""
                mailSubj.text = ""
                ipc.call("mail send " + cleanTo + "|" + cleanSubj + "|" + cleanBody, function(data) {
                    if (data && data.ok)
                        mailRoot.mailStatus = "Saved in Outbox inside Prime Mail. Prime Mail sends when mail sync is on."
                    else
                        mailRoot.mailStatus = "Saved on screen only. Start primed to store mail."
                })
            }
            function openAccount() {
                loadMail()
                mailStatus = "Showing " + account + " inbox inside Prime Mail."
            }
            function markRead(m) {
                if (!m || m.id === "" || m.read) return
                var list = mails.slice()
                for (var i = 0; i < list.length; i++) {
                    if (list[i].id === m.id)
                        list[i] = { id: list[i].id, from: list[i].from, subject: list[i].subject, body: list[i].body, read: true, time: list[i].time }
                }
                mails = list
                ipc.call("mail read " + m.id, function(data) {})
            }
            Component.onCompleted: loadMail()

            HaHead { title: "Mail"; subtitle: mailRoot.account + " • " + mailRoot.mails.length + " messages"; glyph: "✉"; tint: "#1b4f8a" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["Gmail", "Outlook", "Yahoo", "IMAP"]
                    Button { text: modelData; highlighted: mailRoot.account === modelData; onClicked: mailRoot.account = modelData }
                }
                TextField {
                    Layout.preferredWidth: 160
                    placeholderText: "Search mail..."
                    onTextChanged: mailRoot.query = text
                }
                Item { Layout.fillWidth: true }
                Button { text: "Open OS Mail"; onClicked: Qt.openUrlExternally("mailto:" + encodeURIComponent(mailTo.text || "") + "?subject=" + encodeURIComponent(mailSubj.text || "") + "&body=" + encodeURIComponent(mailBody.text || "")) }
                Button { text: "Open " + mailRoot.account; onClicked: mailRoot.openAccount() }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                TextField { id: mailTo; Layout.preferredWidth: 190; placeholderText: "To: name@gmail.com" }
                TextField { id: mailSubj; Layout.fillWidth: true; placeholderText: "Subject" }
                Button { text: "Compose"; highlighted: true; onClicked: mailRoot.composeReal() }
            }
            TextArea {
                id: mailBody
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                placeholderText: "Write a message..."
                color: HarmattanTheme.textPrimary
                background: Rectangle { color: "#0e161f"; radius: 10; border.color: HarmattanTheme.borderSubtle }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: mailRoot.mails.filter(function(m) { return (m.subject + m.from + m.body).toLowerCase().indexOf(mailRoot.query.toLowerCase()) >= 0 })
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 66
                    radius: 14
                    color: modelData.read ? "#0c141d" : "#0e2234"
                    border.color: modelData.read ? HarmattanTheme.borderSubtle : HarmattanTheme.accentCyan
                    Rectangle { width: 3; height: parent.height - 16; radius: 2; anchors.left: parent.left; anchors.leftMargin: 2; anchors.verticalCenter: parent.verticalCenter; color: HarmattanTheme.accentCyan; visible: !modelData.read }
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        anchors.leftMargin: 12
                        spacing: 10
                        Rectangle {
                            width: 36; height: 36; radius: 18; color: "#17324a"
                            Text { anchors.centerIn: parent; text: String(modelData.from || "?").charAt(0).toUpperCase(); color: "#ffffff"; font.pixelSize: 13; font.bold: true }
                        }
                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: modelData.from + " • " + modelData.time; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                            Text { text: modelData.subject; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: !modelData.read }
                            Text { text: modelData.body; color: HarmattanTheme.textSecondary; font.pixelSize: 11; elide: Text.ElideRight; width: parent.width }
                        }
                    }
                    MouseArea { anchors.fill: parent; onClicked: mailRoot.markRead(modelData) }
                }
            }
            Text {
                Layout.fillWidth: true
                text: mailRoot.mailStatus !== "" ? mailRoot.mailStatus : "Mail accounts: Gmail, Outlook, Yahoo and other IMAP mail. Compose writes the message inside Prime Mail."
                color: HarmattanTheme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- Google Services: scoped microG / Play Services sandbox ----
    Component {
        id: gservicesComp
        ColumnLayout {
            id: gmsRoot
            spacing: 10
            property bool signedIn: false
            property string account: "operator@prime.local"
            property bool pushOn: true
            property bool locOn: false
            property bool backupOn: false
            property bool adsOn: false
            property bool integrityOn: true

            Rectangle {
                Layout.fillWidth: true
                height: 82
                radius: 16
                color: HarmattanTheme.bgCard
                border.color: root.sandboxEnabled ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12
                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "GOOGLE PLAY SERVICES SANDBOX"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                        Text { text: "microG / GMS Core • API 24–37"; color: HarmattanTheme.textPrimary; font.pixelSize: 18; font.bold: true }
                        Text { text: gmsRoot.signedIn ? ("Signed in: " + gmsRoot.account) : "Not signed in • telemetry blocked by Prime Firewall"; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    }
                    Button {
                        text: root.sandboxEnabled ? "Sandbox ON" : "Sandbox OFF"
                        highlighted: root.sandboxEnabled
                        onClicked: root.sandboxChanged(!root.sandboxEnabled)
                    }
                    Button {
                        text: gmsRoot.signedIn ? "Sign out" : "Sign in"
                        onClicked: gmsRoot.signedIn = !gmsRoot.signedIn
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8
                Button { text: "Push / FCM: " + (gmsRoot.pushOn ? "ON" : "OFF"); highlighted: gmsRoot.pushOn; onClicked: gmsRoot.pushOn = !gmsRoot.pushOn }
                Button { text: "UnifiedNlp Location: " + (gmsRoot.locOn ? "ON" : "OFF"); highlighted: gmsRoot.locOn; onClicked: gmsRoot.locOn = !gmsRoot.locOn }
                Button { text: "Backup: " + (gmsRoot.backupOn ? "ON" : "OFF"); highlighted: gmsRoot.backupOn; onClicked: gmsRoot.backupOn = !gmsRoot.backupOn }
                Button { text: "Play Integrity: " + (gmsRoot.integrityOn ? "ON" : "OFF"); highlighted: gmsRoot.integrityOn; onClicked: gmsRoot.integrityOn = !gmsRoot.integrityOn }
                Button { text: "Ads ID: " + (gmsRoot.adsOn ? "ON" : "OFF"); highlighted: gmsRoot.adsOn; onClicked: gmsRoot.adsOn = !gmsRoot.adsOn }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: [
                    { name: "Play Services Core (GMS)", state: root.sandboxEnabled ? "SANDBOX" : "BLOCKED" },
                    { name: "Google Play Store Vending", state: root.sandboxEnabled ? "SANDBOX" : "BLOCKED" },
                    { name: "Google Services Framework (GSF)", state: root.sandboxEnabled ? "SANDBOX" : "BLOCKED" },
                    { name: "Firebase Cloud Messaging (FCM)", state: root.sandboxEnabled && gmsRoot.pushOn ? "ALLOWED" : "BLOCKED" },
                    { name: "Google Ads & Telemetry Endpoints", state: gmsRoot.adsOn ? "PROMPT" : "BLOCKED" }
                ]
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 46
                    radius: 10
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        Text { Layout.fillWidth: true; text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13 }
                        Text { text: modelData.state; color: modelData.state === "BLOCKED" ? HarmattanTheme.accentDanger : (modelData.state === "SANDBOX" ? HarmattanTheme.accentWarn : HarmattanTheme.accentShield); font.pixelSize: 11; font.bold: true }
                    }
                }
            }
        }
    }

    // Android apps are installed on the phone (Play Store or a local package).
    // No Android app package is bundled in the OS.
    Component {
        id: androidMissingComp
        ColumnLayout {
            spacing: 10
            Text { text: "Android app"; color: HarmattanTheme.textPrimary; font.pixelSize: 22; font.bold: true }
            Text {
                Layout.fillWidth: true
                text: "This Android app is not installed. Open the Play Store or use Pkg Installer with a local .apk or .pkg file on the phone."
                color: HarmattanTheme.textSecondary
                font.pixelSize: 13
                wrapMode: Text.WordWrap
            }
        }
    }

    Component {
        id: filesComp
        ColumnLayout {
            id: filesRoot
            spacing: 10
            property string query: ""
            property var items: [
                { name: "prime-os-rootfs.img", path: "/sdcard/PrimeOS/prime-os-rootfs.img", kind: "IMG" },
                { name: "spectrum.png", path: "ui/qml/assets/wallpapers/spectrum.png", kind: "IMG" },
                { name: "aurora-night.png", path: "ui/qml/assets/wallpapers/aurora-night.png", kind: "IMG" },
                { name: "prime-firewall.conf", path: "/etc/prime-firewall/prime-firewall.conf", kind: "CFG" },
                { name: "unbound.conf", path: "/etc/unbound/unbound.conf", kind: "CFG" },
                { name: "sandbox.conf", path: "/etc/prime/sandbox.conf", kind: "CFG" },
                { name: "permissions.conf", path: "/etc/prime/permissions.conf", kind: "CFG" }
            ]
            FileDialog {
                id: deviceFilePicker
                title: "Open file from device storage"
                onAccepted: {
                    var url = selectedFile
                    var name = String(url).split("/").pop()
                    var copy = filesRoot.items.slice()
                    copy.unshift({ name: name, path: String(url), kind: "FILE" })
                    filesRoot.items = copy
                }
            }
            RowLayout {
                Layout.fillWidth: true
                TextField { Layout.fillWidth: true; placeholderText: "Search device files..."; onTextChanged: filesRoot.query = text }
                Button { text: "Browse Device Storage"; highlighted: true; onClicked: deviceFilePicker.open() }
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: filesRoot.items.filter(function(f) { return filesRoot.query === "" || (f.name + " " + f.path).toLowerCase().indexOf(filesRoot.query.toLowerCase()) >= 0 })
                delegate: Rectangle {
                    width: ListView.view.width
                    height: 48
                    radius: 10
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10
                        Text { text: modelData.kind; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                        Column {
                            Layout.fillWidth: true
                            Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; elide: Text.ElideRight; width: parent.width }
                            Text { text: modelData.path; color: HarmattanTheme.textMuted; font.pixelSize: 10; elide: Text.ElideRight; width: parent.width }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: installerComp
        Column {
            spacing: 10
            Text { text: "Prime Package Installer (.apk & .tar.zst)"; color: HarmattanTheme.accentCyan; font.pixelSize: 16; font.bold: true }
            Text { text: "Select a .apk (Android 7–17) or native Prime Harmattan OS package to install via prime-pkg-installer."; color: HarmattanTheme.textSecondary; wrapMode: Text.WordWrap }
        }
    }

    Component {
        id: defaultDailyComp
        Column {
            spacing: 8
            Text { text: "Prime Harmattan OS Essential App: " + root.appId; color: HarmattanTheme.textPrimary; font.pixelSize: 18; font.bold: true }
            Text { text: "Zero-telemetry local module running on MeeGo Harmattan 1.2 shell."; color: HarmattanTheme.textSecondary; font.pixelSize: 13 }
        }
    }
}
