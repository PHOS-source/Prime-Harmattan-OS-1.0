import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Prime Keyboard: native on-screen keyboard of Prime Harmattan OS.
// Rounded keys on a dark sheet, shift/backspace, a wide space bar and a blue
// enter key. English hides the Asante Twi keys; Asante Twi shows ɛ and ɔ.
// Touch 123 for symbols. There is no "123 TOP" number-row function.
// Smileys, emojis, GIFs, clipboard, voice typing and settings sit in the toolbar.
Rectangle {
    id: root
    color: "#181a1f"
    border.color: "#2a2d34"
    implicitHeight: 270
    radius: 22

    property string language: "en"      // "en" or "tw"
    property bool shift: false
    property string kbLayer: "abc"      // "abc" or "num"
    property bool t9: false             // Gboard-style T9 keypad
    property string t9Last: ""
    property int t9Index: 0
    property string operatorName: "Prime Operator"
    property string panel: "none"        // "none", "emoji", "gif", "clip", "voice", "settings"
    property string emojiCat: "Smileys"
    property string gifCat: "Trending"
    property string clipboardText: ""
    property bool capsLock: false
    property bool numberRow: false       // Gboard-style persistent top number row
    property string context: ""          // host binds this to the text field for live suggestions
    property string accentKey: ""        // key currently showing the long-press accent bar
    readonly property var accentMap: ({
        "a": ["à","á","â","ä","ã","å","æ"], "c": ["ç","ć","č"], "e": ["è","é","ê","ë","ę","ɛ"],
        "i": ["ì","í","î","ï"], "n": ["ñ","ń"], "o": ["ò","ó","ô","ö","õ","ø","œ","ɔ"],
        "s": ["ß","ś","š"], "u": ["ù","ú","û","ü","ů"], "y": ["ý","ÿ"], "z": ["ź","ż","ž"],
        "l": ["ł","ĺ"], "d": ["ð","ď"], "t": ["þ","ť"], "r": ["ŕ","ř"], "g": ["ğ","ģ"]
    })
    readonly property var wordBank: ["hello","help","thanks","please","yes","no","the","and","you","your","what","when","where","who","why","how","time","battery","wifi","firewall","music","call","message","email","weather","settings","prime","assistant","open","status","akwaaba","medaase","yɛn","bɔnea","yoo","nka","sɛn"]

    readonly property var emojiCats: ["Smileys", "Emotions", "Gestures", "People", "Animals", "Food", "Travel", "Activities", "Objects", "Symbols", "Flags"]
    readonly property var emojiSets: ({
        "Smileys": ["😀", "😃", "😄", "😁", "😆", "😅", "😂", "🤣", "😊", "😇", "🙂", "🙃", "😉", "😌", "😍", "🥰", "😘", "😗", "😙", "😚", "😋", "😛", "😝", "😜", "🤪", "🤨", "🧐", "🤓", "😎", "🥳"],
        "Emotions": ["😢", "😭", "😤", "😠", "😡", "🤬", "🤯", "😳", "🥵", "🥶", "😱", "😨", "😰", "😥", "😓", "🤗", "🤔", "🤭", "🤫", "🤥", "😶", "😐", "😑", "😬", "🙄", "😯", "😦", "😧", "🥺", "😴"],
        "Gestures": ["👋", "🤚", "🖐️", "✋", "🖖", "👌", "🤌", "🤏", "✌️", "🤞", "🤟", "🤘", "🤙", "👈", "👉", "👆", "👇", "☝️", "👍", "👎", "✊", "👊", "🤛", "🤜", "👏", "🙌", "🫶", "👐", "🤲", "🙏"],
        "People": ["👶", "🧒", "👦", "👧", "🧑", "👨", "👩", "🧓", "👴", "👵", "👮", "🕵️", "💂", "🥷", "👷", "🤴", "👸", "👳", "👲", "🧕", "🤵", "👰", "🤰", "🤱", "👼", "🎅", "🦸", "🦹", "🧙", "🧚"],
        "Animals": ["🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐮", "🐷", "🐸", "🐵", "🙈", "🙉", "🙊", "🐒", "🦍", "🐔", "🐧", "🐦", "🐤", "🦆", "🦅", "🦉", "🦇", "🐺", "🐗"],
        "Food": ["🍏", "🍎", "🍐", "🍊", "🍋", "🍌", "🍉", "🍇", "🍓", "🫐", "🍈", "🍒", "🍑", "🥭", "🍍", "🥥", "🥝", "🍅", "🥑", "🍆", "🥔", "🥕", "🌽", "🌶️", "🍔", "🍟", "🍕", "🌭", "🍿", "🍩"],
        "Travel": ["🚗", "🚕", "🚙", "🚌", "🚎", "🏎️", "🚓", "🚑", "🚒", "🚐", "🛻", "🚚", "🚛", "🚜", "🛵", "🏍️", "🚲", "✈️", "🚀", "🛸", "🚁", "⛵", "🚤", "🛳️", "🏖️", "🏝️", "🏔️", "🗺️", "🧭", "🛰️"],
        "Activities": ["⚽", "🏀", "🏈", "⚾", "🥎", "🎾", "🏐", "🏉", "🥏", "🎱", "🪀", "🏓", "🏸", "🥊", "🥋", "🎯", "🎮", "🕹️", "🎲", "🧩", "🎸", "🎺", "🥁", "🎤", "🎧", "🎬", "🏆", "🥇", "🎉", "🎊"],
        "Objects": ["⌚", "📱", "💻", "⌨️", "🖥️", "🖨️", "🖱️", "💽", "💾", "💿", "📀", "📷", "📹", "🎥", "📞", "☎️", "📟", "📠", "📺", "📻", "🔋", "🔌", "💡", "🔦", "🔒", "🔑", "🔨", "🛠️", "📡", "🧰"],
        "Symbols": ["❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❣️", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "✨", "⭐", "🌟", "💫", "🔥", "💥", "💯", "✅", "❌", "⚠️", "♻️", "🔔"],
        "Flags": ["🇬🇭", "🇳🇬", "🇰🇪", "🇿🇦", "🇪🇬", "🇺🇸", "🇬🇧", "🇫🇷", "🇩🇪", "🇯🇵", "🇨🇳", "🇮🇳", "🇧🇷", "🇨🇦", "🇦🇺", "🇪🇹", "🇹🇿", "🇺🇬", "🇸🇳", "🇨🇮", "🇲🇦", "🇩🇿", "🇹🇳", "🇿🇼", "🇿🇲", "🇧🇼", "🇳🇦", "🇲🇼", "🇷🇼", "🇧🇫"]
    })
    readonly property var gifSets: ({
        "Trending": [["🎉", "#ff6b8a", "Celebrate"], ["😂", "#f2c94c", "LOL"], ["🔥", "#ff8a5c", "Fire"], ["❤️", "#e0538a", "Love"], ["👏", "#4aa8ff", "Clap"], ["✨", "#a26bff", "Sparkle"]],
        "Reactions": [["👍", "#3fd08c", "Nice"], ["🙌", "#f2c94c", "Yes!"], ["🤯", "#ff6b8a", "Wow"], ["🥳", "#a26bff", "Party"], ["🙏", "#39c6d6", "Thanks"], ["💯", "#ff8a5c", "100"]],
        "Funny": [["🤣", "#f2c94c", "LMAO"], ["😅", "#4aa8ff", "Sweat"], ["🙈", "#e0538a", "Oops"], ["🤪", "#ff8a5c", "Crazy"], ["😎", "#39c6d6", "Cool"], ["🤡", "#a26bff", "Clown"]],
        "Love": [["💕", "#e0538a", "Love"], ["😍", "#ff6b8a", "Heart eyes"], ["💘", "#a26bff", "Cupid"], ["🥰", "#f2c94c", "Sweet"], ["😘", "#ff8a5c", "Kiss"], ["💞", "#3fd08c", "Together"]],
        "Animals": [["🐶", "#c2591a", "Doge"], ["🐱", "#4aa8ff", "Kitty"], ["🦁", "#f2c94c", "Roar"], ["🐸", "#3fd08c", "Pepe"], ["🐼", "#8a8f98", "Panda"], ["🦄", "#a26bff", "Unicorn"]],
        "Sports": [["⚽", "#3fd08c", "Goal"], ["🏀", "#ff8a5c", "Slam"], ["🏆", "#f2c94c", "Win"], ["🏃", "#4aa8ff", "Run"], ["🥊", "#ff6b8a", "Box"], ["🏋️", "#39c6d6", "Gym"]],
        "Food": [["🍕", "#ff8a5c", "Pizza"], ["🍔", "#f2c94c", "Burger"], ["🍩", "#e0538a", "Donut"], ["☕", "#c2591a", "Coffee"], ["🎂", "#a26bff", "Cake"], ["🍎", "#e04848", "Apple"]],
        "Dance": [["💃", "#e0538a", "Dance"], ["🕺", "#4aa8ff", "Groove"], ["🎶", "#a26bff", "Music"], ["🎧", "#39c6d6", "Chill"], ["🥁", "#ff8a5c", "Drum"], ["🎸", "#f2c94c", "Rock"]],
        "Work": [["💻", "#39c6d6", "Code"], ["🚀", "#ff6b8a", "Launch"], ["📈", "#3fd08c", "Growth"], ["🧠", "#a26bff", "Smart"], ["📚", "#f2c94c", "Study"], ["🏁", "#ff8a5c", "Done"]],
        "Night": [["🌙", "#a26bff", "Night"], ["😴", "#4aa8ff", "Sleep"], ["⭐", "#f2c94c", "Star"], ["🌌", "#5a4bff", "Galaxy"], ["🛸", "#39c6d6", "UFO"], ["🔮", "#e0538a", "Magic"]]
    })

    signal keyPressed(string text)
    signal copyRequested()
    signal pasteRequested()
    signal enterPressed()
    signal backspacePressed()

    readonly property var t9Letters: ({
        "2": "abc", "3": "def", "4": "ghi", "5": "jkl",
        "6": "mno", "7": "pqrs", "8": "tuv", "9": "wxyz"
    })
    readonly property var rowsAbcEn: [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l"],
        ["⇧", "z", "x", "c", "v", "b", "n", "m", "⌫"],
        ["123", ",", "space", ".", "⏎"]
    ]
    readonly property var rowsAbcTw: [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "ɛ"],
        ["⇧", "z", "x", "c", "v", "b", "n", "m", "ɔ", "⌫"],
        ["123", ",", "space", ".", "⏎"]
    ]
    readonly property var rowsNumEn: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "$", "&", "@", "'"],
        [".", ",", "?", "!", "_", "+", "%", "*", "=", "\""],
        ["ABC", "space", "⌫", "⏎"]
    ]
    readonly property var rowsNumTw: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
        ["-", "/", ":", ";", "(", ")", "$", "&", "@", "'"],
        [".", ",", "?", "!", "ɛ", "ɔ", "%", "+", "=", "\""],
        ["ABC", "space", "⌫", "⏎"]
    ]
    readonly property var rowsT9: [
        ["1", "2 abc", "3 def"],
        ["4 ghi", "5 jkl", "6 mno"],
        ["7 pqrs", "8 tuv", "9 wxyz"],
        ["*", "0 +", "#"],
        ["ABC", "space", "⌫", "⏎"]
    ]
    readonly property var rowsTopNum: [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]]
    readonly property var rows: {
        var base = root.t9 ? rowsT9 : (root.kbLayer === "num" ? (root.language === "tw" ? rowsNumTw : rowsNumEn) : (root.language === "tw" ? rowsAbcTw : rowsAbcEn))
        if (root.numberRow && !root.t9 && root.kbLayer === "abc") return root.rowsTopNum.concat(base)
        return base
    }

    onLanguageChanged: { root.t9Last = ""; root.t9Index = 0 }

    function setT9(on) {
        root.t9 = on
        root.kbLayer = "abc"
        root.t9Last = ""
        root.t9Index = 0
    }

    function isFn(key) {
        return key === "⇧" || key === "⌫" || key === "⏎" || key === "123" || key === "ABC"
    }

    function keyLabel(key) {
        if (key === "space") return "space"
        if (root.t9) return key
        if ((root.shift || root.capsLock) && key.length === 1) return key.toUpperCase()
        return key
    }

    function press(key) {
        root.accentKey = ""
        if (key === "⇧") { root.shift = !root.shift; if (root.shift && root.capsLock) root.capsLock = false; return }
        if (key === "123") { root.t9 = false; root.kbLayer = "num"; root.t9Last = ""; return }
        if (key === "ABC") { root.t9 = false; root.kbLayer = "abc"; root.t9Last = ""; return }
        if (key === "⌫") { root.backspacePressed(); root.t9Last = ""; return }
        if (key === "⏎") { root.t9Last = ""; root.enterPressed(); return }
        if (key === "space") { root.t9Last = ""; root.keyPressed(" "); return }
        if (root.t9 && root.t9Letters[key.charAt(0)] !== undefined) {
            var digit = key.charAt(0)
            var letters = root.t9Letters[digit]
            if (root.t9Last === digit) {
                root.t9Index = (root.t9Index + 1) % letters.length
                root.backspacePressed()
            } else {
                root.t9Last = digit
                root.t9Index = 0
            }
            root.keyPressed(letters.charAt(root.t9Index))
            return
        }
        root.t9Last = ""
        var ch = root.shift ? key.toUpperCase() : key
        root.keyPressed(ch)
        if (root.shift) root.shift = false
    }

    // Layout: suggestion strip, emoji/GIF/clipboard toolbar and keys.
    // Gboard-style contextual suggestions driven by the word currently being typed.
    function partialWord() {
        var t = String(root.context || "")
        return t.slice(t.lastIndexOf(" ") + 1)
    }
    function accentOptionsForKey(k) {
        return root.accentMap[String(k).toLowerCase()] || []
    }
    readonly property var suggestions: {
        var p = root.partialWord().toLowerCase()
        var out = []
        if (p.length > 0) {
            for (var i = 0; i < root.wordBank.length && out.length < 3; i++)
                if (root.wordBank[i].indexOf(p) === 0 && root.wordBank[i] !== p) out.push(root.wordBank[i])
        }
        var dflt = root.language === "tw" ? ["Medaase", "Akwaaba", "Yɛn"] : ["the", "and", "you"]
        for (var j = 0; j < dflt.length && out.length < 3; j++)
            if (out.indexOf(dflt[j]) < 0) out.push(dflt[j])
        return out
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Gboard suggestion strip.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: root.kbLayer === "abc" && !root.t9 && root.panel === "none"
            Repeater {
                model: root.suggestions
                Rectangle {
                    Layout.fillWidth: true
                    height: 28
                    radius: 14
                    color: "#23262c"
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: "#e8eaed"
                        font.pixelSize: 12
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.keyPressed(modelData + " ")
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Prime Keyboard • " + root.operatorName + " • " + (root.language === "tw" ? "Asante Twi" : "English") + (root.t9 ? " • T9" : "")
                color: HarmattanTheme.textMuted
                font.pixelSize: 10
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Repeater {
                model: [{ label: "EN", lang: "en", on: root.language === "en" && !root.t9 },
                        { label: "TWI", lang: "tw", on: root.language === "tw" && !root.t9 },
                        { label: "T9", lang: "", on: root.t9 }]

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 28
                    radius: 14
                    color: modelData.on ? "#8ab4f8" : "#2a2d34"
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: modelData.on ? "#0b1220" : "#e8eaed"
                        font.pixelSize: 10
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (modelData.label === "T9") root.setT9(!root.t9)
                            else { root.t9 = false; root.kbLayer = "abc"; root.language = modelData.lang }
                        }
                    }
                }
            }
        }

        // Keyboard toolbar: emoji, GIFs, clipboard, voice typing, settings.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: root.kbLayer === "abc" && !root.t9
            Repeater {
                model: [
                    { key: "emoji", label: "Emoji" },
                    { key: "gif", label: "GIF" },
                    { key: "clip", label: "Clipboard" },
                    { key: "voice", label: "Voice" },
                    { key: "settings", label: "⚙" }
                ]
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: 14
                    color: root.panel === modelData.key ? "#8ab4f8" : "#23262c"
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: root.panel === modelData.key ? "#0b1220" : "#c4c7c5"
                        font.pixelSize: 10
                        font.bold: root.panel === modelData.key
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.panel = (root.panel === modelData.key ? "none" : modelData.key)
                    }
                }
            }
        }

        // Emoji, GIF, clipboard, voice and settings panels.
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.panel !== "none" && root.kbLayer === "abc"
            color: "#202227"
            radius: 14
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6
                RowLayout {
                    visible: root.panel === "emoji" || root.panel === "gif"
                    spacing: 4
                    Repeater {
                        model: root.panel === "emoji" ? root.emojiCats : Object.keys(root.gifSets)
                        Rectangle {
                            Layout.preferredWidth: 64
                            Layout.preferredHeight: 24
                            radius: 12
                            color: (root.panel === "emoji" ? root.emojiCat : root.gifCat) === modelData ? "#8ab4f8" : "#2a2d34"
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: (root.panel === "emoji" ? root.emojiCat : root.gifCat) === modelData ? "#0b1220" : "#e8eaed"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (root.panel === "emoji") root.emojiCat = modelData
                                    else root.gifCat = modelData
                                }
                            }
                        }
                    }
                }
                GridView {
                    visible: root.panel === "emoji"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 40
                    cellHeight: 40
                    model: root.emojiSets[root.emojiCat] || []
                    delegate: Rectangle {
                        width: 38; height: 38; radius: 8; color: "#2a2d34"
                        Text { anchors.centerIn: parent; text: modelData; font.pixelSize: 20 }
                        MouseArea { anchors.fill: parent; onClicked: root.keyPressed(modelData) }
                    }
                }
                GridView {
                    visible: root.panel === "gif"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: 132
                    cellHeight: 92
                    model: root.gifSets[root.gifCat] || []
                    delegate: Rectangle {
                        width: 124; height: 84; radius: 12; color: modelData[1]
                        Text { anchors.centerIn: parent; text: modelData[0]; font.pixelSize: 36 }
                        Text { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.margins: 6; text: modelData[2] + " GIF"; color: "#ffffff"; font.pixelSize: 10; font.bold: true }
                        MouseArea { anchors.fill: parent; onClicked: root.keyPressed(modelData[0] + " ") }
                    }
                }
                ColumnLayout {
                    visible: root.panel === "clip"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6
                    Text { text: "CLIPBOARD"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                    Rectangle {
                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 10; color: "#2a2d34"
                        Text { anchors.fill: parent; anchors.margins: 8; text: root.clipboardText !== "" ? root.clipboardText : "Clipboard is empty. Copy text and it appears here."; color: "#e8eaed"; font.pixelSize: 12; wrapMode: Text.WordWrap; elide: Text.ElideRight }
                    }
                    RowLayout {
                        spacing: 6
                        Button { text: "Copy field"; onClicked: root.copyRequested() }
                        Button { text: "Paste"; enabled: root.clipboardText !== ""; onClicked: { root.keyPressed(root.clipboardText); root.pasteRequested() } }
                        Button { text: "Clear"; onClicked: root.clipboardText = "" }
                    }
                }
                ColumnLayout {
                    visible: root.panel === "voice"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    Text { text: "Voice typing"; color: "#8ab4f8"; font.pixelSize: 14; font.bold: true }
                    Text { text: "Speak in English or Asante Twi. The words are typed into the field."; color: "#bdc1c6"; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout {
                        spacing: 6
                        Button { text: "Type Akwaaba"; onClicked: root.keyPressed("Akwaaba ") }
                        Button { text: "Type Medaase"; onClicked: root.keyPressed("Medaase ") }
                        Button { text: "Type Hello"; onClicked: root.keyPressed("Hello ") }
                    }
                }
                ColumnLayout {
                    visible: root.panel === "settings"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6
                    Text { text: "Keyboard settings"; color: "#8ab4f8"; font.pixelSize: 14; font.bold: true }
                    RowLayout {
                        spacing: 6
                        Button { text: root.capsLock ? "Caps lock: ON" : "Caps lock: OFF"; onClicked: root.capsLock = !root.capsLock }
                        Button { text: root.numberRow ? "Number row: ON" : "Number row: OFF"; onClicked: root.numberRow = !root.numberRow }
                        Button { text: "Close panel"; onClicked: root.panel = "none" }
                    }
                    RowLayout {
                        spacing: 6
                        Button { text: root.language === "en" ? "Switch to Asante Twi" : "Switch to English"; onClicked: root.language = root.language === "en" ? "tw" : "en" }
                    }
                    Text { text: "Gboard-style: contextual suggestions, top number row, long-press accents, Emoji, GIFs, clipboard, voice typing, T9 keypad, English and Asante Twi layouts."; color: "#bdc1c6"; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                }
            }
        }

        Repeater {
            model: root.rows
            visible: root.panel === "none"

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: modelData

                    Rectangle {
                        id: keyRect
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        Layout.minimumWidth: 20
                        Layout.horizontalStretchFactor: modelData === "space" ? 9 : (root.isFn(modelData) ? 3 : 2)
                        radius: modelData === "space" ? 22 : 9
                        color: {
                            if (modelData === "⏎") return "#8ab4f8"
                            if (modelData === "space") return "#3a3e46"
                            if (root.isFn(modelData)) return (modelData === "⇧" && root.shift) ? "#8ab4f8" : "#22252a"
                            if (root.t9 && root.t9Letters[modelData.charAt(0)] !== undefined) return "#30343b"
                            return "#30343b"
                        }
                        border.color: "#00000000"

                        Text {
                            anchors.centerIn: parent
                            text: root.keyLabel(modelData)
                            color: {
                                if (modelData === "⏎") return "#0b1220"
                                if (modelData === "space") return "#bdc1c6"
                                if (root.isFn(modelData)) return (modelData === "⇧" && root.shift) ? "#0b1220" : "#c4c7c5"
                                return "#f1f3f4"
                            }
                            font.pixelSize: root.t9 ? 11 : (modelData === "space" ? 12 : 16)
                            font.weight: modelData === "⏎" ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            property bool longFired: false
                            onPressed: { longFired = false; keyRect.scale = 0.97 }
                            onReleased: keyRect.scale = 1.0
                            onPressAndHold: {
                                if (!root.isFn(modelData) && modelData !== "space" && root.accentOptionsForKey(modelData).length > 0) {
                                    longFired = true
                                    root.accentKey = modelData
                                }
                            }
                            onClicked: if (!longFired) root.press(modelData)
                        }
                    }
                }
            }
        }
    }

    // Long-press accent bar (Gboard-style alternate characters).
    Rectangle {
        id: accentBar
        z: 6
        visible: root.accentKey !== "" && accentOptions.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 6
        height: 48
        width: Math.min(parent.width - 20, 16 + 40 * accentOptions.length)
        radius: 12
        color: "#2b2f36"
        border.color: "#8ab4f8"
        border.width: 1
        readonly property var accentOptions: root.accentKey !== "" ? root.accentOptionsForKey(root.accentKey) : []
        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4
            Repeater {
                model: accentBar.accentOptions
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: "#3a3e46"
                    Text { anchors.centerIn: parent; text: modelData; color: "#f1f3f4"; font.pixelSize: 18 }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { root.keyPressed(modelData); root.accentKey = "" }
                    }
                }
            }
        }
    }
}
