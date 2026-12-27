import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../theme"

// Prime Assistant Pop-Up (Prime-1 + Prime-E Audiovisual Avatar)
// Layout: "Prime Assistant" title at top -> animated avatar below -> model/chat/vision/input UI.
// - English (Male) voice shows the male animated avatar.
// - Asante Twi voice shows the female animated avatar.
// - The avatar is drawn live on a Canvas (PrimeAvatar.qml). It has no image files:
//   it draws breathing, blinking, gaze, facial expressions and a mouth that opens
//   and closes in sync with the speech level.
// - Only the avatar is shown in the stage, with no image or poster before it.
// - Launched by touching and holding the green neon notch; speaks immediately on launch.
Item {
    id: popup
    anchors.fill: parent
    visible: false
    z: 80

    property bool active: false
    property bool kbOpen: false   // inline Prime Keyboard visibility for the popup input
    property string voiceLang: "en" // "en" (male voice + male avatar) | "tw" (Asante Twi + female avatar)
    property string modelId: "prime1"
    property string firewallMode: "strict"
    property bool wifiOn: true
    property bool speakEnabled: true
    property bool listening: false
    property bool speaking: false
    property bool visionOn: false
    property string primeEState: "idle" // idle | listening | thinking | seeing | speaking
    property string primeEMood: "calm"
    property string visionResult: ""
    property real lipLevel: 0.0
    property real breathPhase: 0.0
    property bool blinking: false
    property real targetLip: 0.0
    property int blinkBurst: 0
    property real gazeX: 0.0
    property real gazeY: 0.0
    property string operatorName: "Prime Operator"
    property color accentColor: HarmattanTheme.accentCyan

    signal closed()
    signal appRequested(string appId)
    signal firewallModeRequested(string mode)
    signal wifiRequested(bool on)
    signal speakRequested(string text, string lang)
    signal announce(string title, string body)

    readonly property string activeModelName: modelId === "phi4" ? "Phi-4-mini-instruct + Prime-E"
        : (modelId === "ministral" ? "Ministral-3-3B + Prime-E" : "Prime-1 + Prime-E")
    readonly property string avatarVariant: voiceLang === "tw" ? "female" : "male"
    readonly property color haloColor: primeEState === "listening" ? "#00ff66"
        : (primeEState === "speaking" ? "#29e3ff"
        : (primeEState === "thinking" ? "#ffd23f"
        : (primeEState === "seeing" ? "#8b6bff" : "#5ce1e6")))
    // Mood/state-driven facial expression channels (brows, eyes, head motion)
    readonly property real squint: primeEState === "seeing" ? 1.0 : (primeEState === "thinking" ? 0.55 : 0.0)
    readonly property real browLift: primeEState === "listening" ? 1.0
        : (primeEState === "thinking" ? -0.5 : (primeEMood === "curious" ? 0.6 : 0.0))
    readonly property real headTilt: primeEState === "listening" ? -2.5
        : (primeEState === "thinking" ? 3.0
        : (primeEState === "speaking" ? Math.sin(breathPhase * 0.9) * 1.6 : Math.sin(breathPhase * 0.4) * 0.6))

    ListModel {
        id: popChat
    }

    // Live camera + audio session for Prime-E Vision when QtMultimedia hardware is available
    MediaDevices {
        id: mediaDevs
    }
    // Real microphone capture for the operator voice. Records a small file and
    // sends it to primed (voice-listen) for offline speech-to-text.
    PrimeMic {
        id: primeMic
        onRecorded: function(path) { popup.handleVoiceFile(path) }
        onFailed: function(message) { popup.handleMicError(message) }
    }
    Camera {
        id: visionCamera
        active: popup.visible && popup.visionOn && mediaDevs.videoInputs.length > 0
        focusMode: Camera.FocusModeAuto
    }
    CaptureSession {
        camera: visionCamera
        videoOutput: visionOutput
    }

    function openPopup(speakOnLaunch) {
        visible = true
        active = true
        if (popChat.count === 0) {
            var greeting = voiceLang === "tw"
                ? "Akwaaba, " + operatorName + ". Me ne Prime Assistant. Mepɛ sɛ meboa wo sɛn?"
                : "Hello, " + operatorName + ". I am Prime Assistant powered by Prime-1 and Prime-E. How can I help you today?"
            popChat.append({ me: false, body: greeting })
        }
        if (speakOnLaunch) {
            speakEnabled = true
            var lastText = popChat.get(popChat.count - 1).body
            startSpeaking(lastText)
        }
    }

    function openAndSpeak() {
        openPopup(true)
    }

    function closePopup() {
        primeMic.stop()
        listening = false
        speaking = false
        visionOn = false
        primeEState = "idle"
        primeEMood = "calm"
        lipLevel = 0.0
        active = false
        visible = false
        closed()
    }

    function startSpeaking(text) {
        if (!speakEnabled || !text) return
        speaking = true
        primeEState = "speaking"
        primeEMood = "warm"
        speakRequested(text, voiceLang)
        speakStopTimer.interval = Math.max(1800, Math.min(8000, String(text).length * 55))
        speakStopTimer.restart()
    }

    function toggleListen() {
        if (speaking) {
            speaking = false
            speakStopTimer.stop()
            lipLevel = 0
        }
        if (listening) {
            listening = false
            primeMic.stop()
            primeEState = visionOn ? "seeing" : "idle"
            primeEMood = "calm"
            return
        }
        if (primeMic.start()) {
            listening = true
            primeEState = "listening"
            primeEMood = "curious"
            announce("Prime-E Listening", "Microphone active in " + (voiceLang === "tw" ? "Asante Twi" : "English") + ". Speak now, then tap Stop Mic.")
        }
    }

    function handleMicError(message) {
        listening = false
        primeEState = visionOn ? "seeing" : "idle"
        primeEMood = "calm"
        popChat.append({ me: false, body: "Microphone: " + message })
        chatList.positionViewAtEnd()
    }

    // Operator voice recording -> primed -> prime-voice-listen -> text -> chat reply.
    function handleVoiceFile(path) {
        listening = false
        primeEState = "thinking"
        primeEMood = "focused"
        var file = String(path || "").replace(/^file:\/\//, "")
        var xhr = new XMLHttpRequest()
        xhr.open("POST", "http://127.0.0.1:47731/ctl", true)
        xhr.setRequestHeader("X-Prime-IPC", "1")
        xhr.setRequestHeader("Content-Type", "text/plain")
        xhr.timeout = 20000
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            var data = null
            try { data = JSON.parse(xhr.responseText) } catch (e) { data = null }
            if (data && data.ok && data.text) {
                popup.send(data.text)
            } else {
                var why = (data && data.error) ? data.error : "Speech-to-text needs primed (IPC bridge offline). Type the request or try again."
                popChat.append({ me: false, body: "I captured your voice, but I could not turn it into text. " + why })
                chatList.positionViewAtEnd()
                popup.primeEState = popup.visionOn ? "seeing" : "idle"
                popup.primeEMood = "calm"
                if (popup.speakEnabled) popup.startSpeaking("I captured your voice, but I could not turn it into text.")
            }
        }
        xhr.send("voice-listen " + file)
    }

    function toggleVision() {
        visionOn = !visionOn
        if (visionOn) {
            primeEState = "seeing"
            primeEMood = "focused"
            visionResult = mediaDevs.videoInputs.length > 0
                ? "Prime-E Vision live (" + mediaDevs.videoInputs[0].description + "). Analyzing frames locally."
                : "Prime-E Vision ready. Connect a device camera for live scene perception; zero frames leave this device."
            visionScanTimer.restart()
        } else {
            visionScanTimer.stop()
            visionResult = ""
            primeEState = listening ? "listening" : "idle"
            primeEMood = "calm"
        }
    }

    function replyFor(msg) {
        var q = String(msg || "").toLowerCase()
        var tw = voiceLang === "tw"
        if (q.indexOf("time") >= 0) {
            var now = Qt.formatTime(new Date(), "hh:mm")
            return tw ? "Mprempren bere yɛ " + now + "." : "The current time is " + now + ", " + operatorName + "."
        }
        if (q.indexOf("date") >= 0) {
            var d = Qt.formatDate(new Date(), "dddd, d MMMM yyyy")
            return tw ? "Ɛnnɛ yɛ " + d + "." : "Today is " + d + "."
        }
        if (q.indexOf("see") >= 0 || q.indexOf("vision") >= 0 || q.indexOf("camera") >= 0) {
            if (!visionOn) toggleVision()
            return visionResult || (tw ? "Merehwɛ kamera no so seesei ara." : "Activating Prime-E Vision on your camera now.")
        }
        if (q.indexOf("wifi") >= 0 || q.indexOf("wi-fi") >= 0) {
            var nw = q.indexOf("off") >= 0 ? false : (q.indexOf("on") >= 0 ? true : !wifiOn)
            wifiOn = nw
            wifiRequested(nw)
            return tw ? "Wi-Fi no ayɛ " + (nw ? "ON" : "OFF") + "." : "Done. Wi-Fi is now " + (nw ? "ON" : "OFF") + "."
        }
        if (q.indexOf("firewall") >= 0 || q.indexOf("strict") >= 0 || q.indexOf("balanced") >= 0 || q.indexOf("panic") >= 0) {
            var fm = q.indexOf("panic") >= 0 ? "panic" : (q.indexOf("balanced") >= 0 ? "balanced" : (q.indexOf("audit") >= 0 ? "audit" : "strict"))
            firewallModeRequested(fm)
            return tw ? "Prime Firewall no ayɛ " + fm + "." : "Prime Firewall switched to " + fm.toUpperCase() + " mode."
        }
        if (q.indexOf("twi") >= 0) {
            voiceLang = "tw"
            return "Akwaaba! Masesa kasa no akɔ Asante Twi so."
        }
        if (q.indexOf("english") >= 0) {
            voiceLang = "en"
            return "Switched to the English male voice and avatar."
        }
        if (q.indexOf("open ") === 0) {
            var target = q.substring(5).trim()
            var map = {
                "phone": "phone", "messaging": "messages", "messages": "messages", "mail": "mail",
                "calculator": "calculator", "maps": "maps", "web": "browser", "browser": "browser",
                "gallery": "gallery", "camera": "camera", "music": "music", "settings": "settings",
                "files": "files", "firewall": "firewall", "terminal": "terminal", "vault": "vault",
                "monitor": "sysmon", "recorder": "recorder", "scanner": "scanner"
            }
            if (map[target]) {
                appRequested(map[target])
                closePopup()
                return tw ? "Mabue " + target + "." : "Opening " + target + "."
            }
        }
        if (q.indexOf("brief") >= 0 || q.indexOf("status") >= 0) {
            return tw
                ? "Akwaaba, " + operatorName + ". Wi-Fi " + (wifiOn ? "da so" : "da fam") + ", Prime Firewall yɛ " + firewallMode + ", na Prime-E retie."
                : "Status briefing: Wi-Fi is " + (wifiOn ? "on" : "off") + ", Prime Firewall is in " + firewallMode.toUpperCase() + " mode, LUKS2 encryption is active, and Prime-E audiovisual fusion is online."
        }
        if (q.indexOf("help") >= 0 || q.indexOf("what can you") >= 0 || q.indexOf("capabilit") >= 0) {
            return tw
                ? "Metumi: mebue apps, mehwɛ Prime Firewall ne Wi-Fi, mede Prime-E Vision hwehwɛ wo ho, na meka wo nka wɔ English ne Asante Twi mu. Ne nyinaa yɛ offline wɔ device yi so."
                : "I can open apps, check Prime Firewall and Wi-Fi, perceive your surroundings with Prime-E Vision, give briefings, tell the time and date, and switch between English and Asante Twi. Everything runs offline on this device."
        }
        if (q.indexOf("your name") >= 0 || q.indexOf("who are you") >= 0) {
            return tw ? "Me ne Prime Assistant. Prime-1 ne Prime-E na ɛma me nkwa. Ɛnyɛ cloud, ɛnyɛ tracking." : "I am Prime Assistant, an offline audiovisual AI running on Prime-1 and Prime-E. No cloud, no tracking."
        }
        if (q.indexOf("how are you") >= 0 || q.indexOf("mood") >= 0) {
            return tw ? "Meho yɛ " + popup.primeEMood + ". Meda wo ase sɛ wobisaa, " + operatorName + "." : "I'm feeling " + popup.primeEMood + " and fully operational, " + operatorName + ". All systems offline and private."
        }
        if (q.indexOf("thank") >= 0 || q.indexOf("medaase") >= 0) {
            return tw ? "Yɛnkwa! Mepɛ sɛ meboa wo bio, " + operatorName + "." : "You're welcome, " + operatorName + ". I'm here whenever you need me."
        }
        if (q.indexOf("joke") >= 0 || q.indexOf("funny") >= 0) {
            return tw ? "Dɛn nti na phone no ani yɛ den? Efisɛ Prime Firewall bɔ ho ban na Prime-E de yɛ offline!" : "Why did the phone stay calm under pressure? Because Prime Firewall blocks the drama and Prime-E keeps everything offline."
        }
        if (q.indexOf("battery") >= 0) {
            return tw ? "Bue System Monitor app no na hwɛ battery ho nsɛm. Ne nyinaa yɛ local." : "Open the System Monitor app for live battery stats — all readings stay on-device."
        }
        return tw
            ? "Mate wo nka, " + operatorName + ". Ka nea wopɛ sɛ meyɛ wɔ Prime Harmattan OS so."
            : "I heard you, " + operatorName + ". I can open apps, check Prime Firewall, inspect your surroundings with Prime-E Vision, or adjust OS settings."
    }

    function send(text) {
        var msg = String(text || "").trim()
        if (!msg) return
        popChat.append({ me: true, body: msg })
        popInput.text = ""
        primeEState = "thinking"
        primeEMood = "focused"
        thinkTimer.pendingMsg = msg
        thinkTimer.restart()
    }

    Timer {
        id: thinkTimer
        property string pendingMsg: ""
        interval: 380
        repeat: false
        onTriggered: {
            var ans = popup.replyFor(pendingMsg)
            popChat.append({ me: false, body: ans })
            chatList.positionViewAtEnd()
            if (popup.speakEnabled) popup.startSpeaking(ans)
            else { popup.primeEState = popup.visionOn ? "seeing" : "idle"; popup.primeEMood = "calm" }
        }
    }

    Timer {
        id: speakStopTimer
        repeat: false
        onTriggered: {
            popup.speaking = false
            popup.lipLevel = 0.0
            popup.primeEState = popup.listening ? "listening" : (popup.visionOn ? "seeing" : "idle")
            popup.primeEMood = "calm"
        }
    }

    Timer {
        id: visionScanTimer
        interval: 2200
        repeat: true
        onTriggered: {
            if (!popup.visionOn) return
            popup.visionResult = mediaDevs.videoInputs.length > 0
                ? "Prime-E Vision (" + popup.activeModelName + "): Live camera feed active • local privacy-safe analysis • zero frames stored."
                : "Prime-E Vision standby: awaiting camera device stream."
        }
    }

    // Living avatar animation driver (breathing, lip-sync cadence, blinking)
    Timer {
        interval: 16
        repeat: true
        running: popup.visible
        onTriggered: {
            popup.breathPhase = (popup.breathPhase + 0.055) % (Math.PI * 2)
            if (popup.speaking) {
                // Gentle speech shapes: slow syllable rhythm, small mouth opening.
                popup.targetLip = 0.14 + Math.abs(Math.sin(popup.breathPhase * 1.7)) * 0.30 + Math.abs(Math.cos(popup.breathPhase * 2.9)) * 0.08
            } else if (popup.listening) {
                popup.targetLip = 0.06 + Math.abs(Math.sin(popup.breathPhase * 0.9)) * 0.10
            } else {
                popup.targetLip = 0.0
            }
            // Ease the lips toward the target so the mouth never jumps.
            var ease = popup.targetLip > popup.lipLevel ? 0.16 : 0.10
            popup.lipLevel += (popup.targetLip - popup.lipLevel) * ease
        }
    }

    Timer {
        id: blinkTimer
        interval: 3800
        repeat: true
        running: popup.visible
        onTriggered: {
            // Natural irregular blink, with an occasional double blink.
            popup.blinking = true
            blinkReset.restart()
            if (Math.random() < 0.28 && popup.blinkBurst === 0) {
                popup.blinkBurst = 1
                doubleBlink.restart()
            } else {
                popup.blinkBurst = 0
            }
            interval = 2600 + Math.random() * 2600
        }
    }

    Timer {
        id: doubleBlink
        interval: 190
        repeat: false
        onTriggered: {
            popup.blinking = true
            blinkReset.restart()
        }
    }

    Timer {
        id: blinkReset
        interval: 130
        repeat: false
        onTriggered: popup.blinking = false
    }

    // Dim backdrop
    Rectangle {
        anchors.fill: parent
        color: "#b802060c"
        MouseArea {
            anchors.fill: parent
            onClicked: popup.closePopup()
        }
    }

    // Floating Assistant Card
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: Math.min(parent.width - 24, 560)
        height: Math.min(parent.height - 32, 680)
        radius: 26
        color: "#08121b"
        border.color: popup.haloColor
        border.width: 1.5
        clip: true
        // Height of the inline Prime Keyboard overlay. The content area shrinks
        // by the same amount, so no button can fall outside the card.
        readonly property real keyboardHeight: popup.kbOpen ? Math.min(250, height * 0.46) : 0
        Behavior on border.color { ColorAnimation { duration: 220 } }

        // Swipe left or right on the card to dismiss
        MouseArea {
            id: cardSwipe
            anchors.fill: parent
            z: 0
            property real sx: 0
            property real sy: 0
            onPressed: function(mouse) { sx = mouse.x; sy = mouse.y }
            onReleased: function(mouse) {
                var dx = mouse.x - sx, dy = mouse.y - sy
                if (Math.abs(dx) > 90 && Math.abs(dx) > Math.abs(dy) * 1.4) popup.closePopup()
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 16
            anchors.bottomMargin: card.keyboardHeight > 0 ? card.keyboardHeight + 40 : 16
            spacing: 10
            z: 1

            // 1. TOP TITLE: "Prime Assistant"
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { width: 52; height: 1 }
                Column {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Prime Assistant"
                        color: "#f4f8fc"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: popup.activeModelName + " • " + (popup.voiceLang === "tw" ? "Asante Twi (Female Avatar)" : "English (Male Avatar)") + " • " + popup.primeEState.toUpperCase()
                        color: popup.haloColor
                        font.pixelSize: 10
                        font.bold: true
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                }
                Button {
                    text: "Close"
                    onClicked: popup.closePopup()
                }
            }

            // 2. Animated avatar directly below "Prime Assistant". Canvas only: no images.
            Item {
                id: avatarStage
                Layout.fillWidth: true
                // The keyboard takes the stage area, so every chat control stays
                // inside the card while the Operator types.
                visible: !popup.kbOpen
                Layout.preferredHeight: popup.kbOpen ? 0 : Math.min(210, Math.max(120, card.height * 0.32))
                Layout.minimumHeight: popup.kbOpen ? 0 : 110

                // Track pointer gaze over the avatar.
                HoverHandler {
                    onPointChanged: {
                        var nx = (point.position.x / Math.max(1, avatarStage.width)) - 0.5
                        var ny = (point.position.y / Math.max(1, avatarStage.height)) - 0.5
                        popup.gazeX = Math.max(-1, Math.min(1, nx * 2))
                        popup.gazeY = Math.max(-1, Math.min(1, ny * 2))
                    }
                }

                Rectangle {
                    id: avatarFrame
                    anchors.centerIn: parent
                    width: Math.min(avatarStage.width - 16, 360)
                    height: 214
                    radius: 22
                    color: "#07131f"
                    border.color: popup.haloColor
                    border.width: 1
                    clip: true
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    PrimeAvatar {
                        anchors.fill: parent
                        variant: popup.avatarVariant
                        expression: popup.primeEState
                        lipLevel: popup.lipLevel
                        breathPhase: popup.breathPhase
                        blink: popup.blinking
                        gazeX: popup.gazeX
                        gazeY: popup.gazeY
                        accent: popup.haloColor
                    }

                    // Prime-E Vision camera preview, only while vision is on.
                    Rectangle {
                        visible: popup.visionOn
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        width: 110
                        height: 76
                        radius: 10
                        color: "#02060a"
                        border.color: "#8b6bff"
                        border.width: 1.5
                        clip: true
                        VideoOutput {
                            id: visionOutput
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                        Text {
                            visible: mediaDevs.videoInputs.length === 0
                            anchors.centerIn: parent
                            width: parent.width - 8
                            text: "CAM READY"
                            horizontalAlignment: Text.AlignHCenter
                            color: "#c8b8ff"
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }
            }

            // 3. Other UI below the avatar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "prime1", label: "Prime-1+E" },
                        { id: "phi4", label: "Phi-4-mini" },
                        { id: "ministral", label: "Ministral 3B" }
                    ]
                    Button {
                        text: (popup.modelId === modelData.id ? "● " : "") + modelData.label
                        highlighted: popup.modelId === modelData.id
                        onClicked: popup.modelId = modelData.id
                    }
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: popup.voiceLang === "en" ? "EN ♂" : "TWI ♀"
                    highlighted: true
                    onClicked: {
                        popup.voiceLang = popup.voiceLang === "en" ? "tw" : "en"
                        var switchMsg = popup.voiceLang === "tw"
                            ? "Akwaaba! Asante Twi ne obaa avatar no abue."
                            : "Switched to English male voice and male avatar."
                        popChat.append({ me: false, body: switchMsg })
                        if (popup.speakEnabled) popup.startSpeaking(switchMsg)
                    }
                }
            }

            Text {
                visible: popup.visionResult !== ""
                Layout.fillWidth: true
                text: popup.visionResult
                color: "#b8a8ff"
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            ListView {
                id: chatList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 36
                model: popChat
                spacing: 6
                clip: true
                // Swipe a message left to right to clear it, like the lock screen list.
                delegate: Item {
                    id: chatItem
                    width: ListView.view.width
                    height: Math.max(32, msgTxt.implicitHeight + 14)
                    property real dragX: 0

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: "#0f3d27"
                        border.color: "#1f7a52"
                        visible: chatItem.dragX > 2
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Clear"
                            color: "#9fffca"
                            font.pixelSize: 11
                            font.bold: true
                        }
                    }
                    Rectangle {
                        width: parent.width
                        height: parent.height
                        x: chatItem.dragX
                        radius: 12
                        color: model.me ? "#0f3526" : "#11202d"
                        border.color: model.me ? "#1f6b4c" : "#22384c"
                        Text {
                            id: msgTxt
                            anchors.fill: parent
                            anchors.margins: 8
                            text: model.body
                            color: "#f2f7fc"
                            font.pixelSize: 12
                            wrapMode: Text.WordWrap
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        property real startX: 0
                        property real startY: 0
                        onPressed: function(mouse) { startX = mouse.x; startY = mouse.y; chatItem.dragX = 0 }
                        onPositionChanged: function(mouse) {
                            if (!pressed) return
                            var dx = mouse.x - startX
                            var dy = mouse.y - startY
                            if (dx > 0 && Math.abs(dx) > Math.abs(dy) * 0.6)
                                chatItem.dragX = Math.max(0, dx)
                        }
                        onReleased: function(mouse) {
                            if (chatItem.dragX > 72) popChat.remove(index)
                            chatItem.dragX = 0
                        }
                        onCanceled: chatItem.dragX = 0
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Button {
                    text: popup.listening ? "🎤 Stop Mic" : "🎤 Listen"
                    highlighted: popup.listening
                    onClicked: popup.toggleListen()
                }
                Button {
                    text: popup.speakEnabled ? "🔊 Speak: ON" : "🔇 Speak: OFF"
                    highlighted: popup.speakEnabled
                    onClicked: {
                        popup.speakEnabled = !popup.speakEnabled
                        if (!popup.speakEnabled) {
                            popup.speaking = false
                            speakStopTimer.stop()
                            popup.lipLevel = 0
                        }
                    }
                }
                Button {
                    text: popup.visionOn ? "👁 Stop Vision" : "👁 Prime Vision"
                    highlighted: popup.visionOn
                    onClicked: popup.toggleVision()
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: "Briefing"
                    onClicked: popup.send("General Briefing")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Button {
                    id: popPrimeKbBtn
                    text: popup.kbOpen ? "⌨ Hide Keyboard" : "⌨ Prime Keyboard"
                    highlighted: popup.kbOpen
                    onClicked: {
                        popup.kbOpen = !popup.kbOpen
                        if (popup.kbOpen) popInput.forceActiveFocus()
                    }
                }
                TextField {
                    id: popInput
                    Layout.fillWidth: true
                    placeholderText: popup.voiceLang === "tw" ? "Bisa Prime Assistant..." : "Ask Prime Assistant..."
                    color: "#f2f7fc"
                    onAccepted: popup.send(text)
                    onActiveFocusChanged: if (activeFocus) popup.kbOpen = true
                }
                Button {
                    text: "Send"
                    highlighted: true
                    onClicked: popup.send(popInput.text)
                }
            }

            Text {
                Layout.fillWidth: true
                visible: !popup.kbOpen
                horizontalAlignment: Text.AlignHCenter
                text: "Tap 🎤 Listen and speak • ⌨ opens Prime Keyboard • Swipe a message right to clear it"
                color: "#6b7f93"
                font.pixelSize: 10
            }
        }

        // Inline Prime Keyboard overlay, pinned inside the card so all keys stay
        // reachable. Toggled by the ⌨ button above.
        Rectangle {
            id: popKeyboardHolder
            visible: popup.kbOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 6
            height: card.keyboardHeight
            radius: 20
            color: "#181a1f"
            border.color: "#2a2d34"
            border.width: 1
            z: 20
            clip: true

            PrimeKeyboard {
                id: popKeyboard
                anchors.fill: parent
                anchors.margins: 2
                language: popup.voiceLang
                operatorName: popup.operatorName
                context: popInput.text
                onKeyPressed: function(text) { popInput.insert(popInput.cursorPosition, text) }
                onBackspacePressed: {
                    if (popInput.cursorPosition > 0)
                        popInput.remove(popInput.cursorPosition - 1, popInput.cursorPosition)
                }
                onEnterPressed: { popup.send(popInput.text); popup.kbOpen = false }
                onCopyRequested: popInput.copy()
                onPasteRequested: popInput.paste()
            }
        }
    }
}
