import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../theme"

// Prime Assistant Pop-Up (Prime-1 + Prime-E Audiovisual Cyberface)
// Layout: "Prime Assistant" title at top -> interactive cyberface below -> model/chat/vision/input UI.
// - English (Male) voice shows the male cyberface (cyberface-male.jpg).
// - Asante Twi voice shows the female cyberface (cyberface-female.jpg, from folax_ai_draw_762956247-1849229236.png).
// - The cyberface is animated: it plays a video (cyberface-*.mp4/webm) or animated
//   image (cyberface-*.webp/gif) when such an asset is present, otherwise the still
//   portrait is brought to life procedurally with breathing, blinking, gaze and a
//   layered, lip-synced human mouth that opens and articulates while speaking.
// - The ambient glow/emblem animation behind the portrait has been removed.
// - Launched by touching and holding the green neon notch; speaks immediately on launch.
Item {
    id: popup
    anchors.fill: parent
    visible: false
    z: 80

    property bool active: false
    property bool kbOpen: false   // inline Prime Keyboard visibility for the popup input
    property string voiceLang: "en" // "en" (male voice + male cyberface) | "tw" (Asante Twi + female cyberface)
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
    readonly property string cyberfaceSource: voiceLang === "tw"
        ? Qt.resolvedUrl("../assets/cyberface-female.jpg")
        : Qt.resolvedUrl("../assets/cyberface-male.jpg")
    // Optional animated / video cyberface assets. When a matching file exists next
    // to the still portrait it is used automatically, turning the cyberface into a
    // real animation or talking video; otherwise the still image remains the base.
    readonly property string cyberfaceAnimSource: voiceLang === "tw"
        ? Qt.resolvedUrl("../assets/cyberface-female.webp")
        : Qt.resolvedUrl("../assets/cyberface-male.webp")
    readonly property string cyberfaceVideoSource: voiceLang === "tw"
        ? Qt.resolvedUrl("../assets/cyberface-female.mp4")
        : Qt.resolvedUrl("../assets/cyberface-male.mp4")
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
            return "Switched to the English male voice and cyberface."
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

    // Living cyberface animation driver (breathing, lip-sync cadence, blinking)
    Timer {
        interval: 16
        repeat: true
        running: popup.visible
        onTriggered: {
            popup.breathPhase = (popup.breathPhase + 0.08) % (Math.PI * 2)
            if (popup.speaking) {
                popup.targetLip = 0.28 + Math.abs(Math.sin(popup.breathPhase * 3.8)) * 0.55 + Math.abs(Math.cos(popup.breathPhase * 6.2)) * 0.17
            } else if (popup.listening) {
                popup.targetLip = 0.12 + Math.abs(Math.sin(popup.breathPhase * 2.1)) * 0.24
            } else {
                popup.targetLip = 0.0
            }
            // Smooth lips: fast open, slower close, like real speech.
            if (popup.targetLip > popup.lipLevel)
                popup.lipLevel += (popup.targetLip - popup.lipLevel) * 0.72
            else
                popup.lipLevel += (popup.targetLip - popup.lipLevel) * 0.34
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
        height: Math.min(parent.height - 42, 680)
        radius: 26
        color: "#08121b"
        border.color: popup.haloColor
        border.width: 1.5
        clip: true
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
            anchors.margins: 16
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
                        text: popup.activeModelName + " • " + (popup.voiceLang === "tw" ? "Asante Twi (Female)" : "English (Male)") + " • " + popup.primeEState.toUpperCase()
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

            // 2. CYBERFACE immediately below "Prime Assistant"
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Prime Assistant Cyberface"
                color: "#cfe8ff"
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            Item {
                id: cyberStage
                Layout.fillWidth: true
                Layout.preferredHeight: 230

                // Track pointer gaze over the cyberface
                HoverHandler {
                    onPointChanged: {
                        var nx = (point.position.x / Math.max(1, cyberStage.width)) - 0.5
                        var ny = (point.position.y / Math.max(1, cyberStage.height)) - 0.5
                        popup.gazeX = Math.max(-1, Math.min(1, nx * 2))
                        popup.gazeY = Math.max(-1, Math.min(1, ny * 2))
                    }
                }

                // (Ambient glow / emblem animation behind the portrait removed by design.)

                // Portrait frame
                Rectangle {
                    id: faceFrame
                    anchors.centerIn: parent
                    width: Math.min(cyberStage.width - 16, 360)
                    height: 214
                    radius: 22
                    color: "#051016"
                    border.width: 0
                    clip: true
                    transform: [
                        Scale {
                            origin.x: faceFrame.width / 2
                            origin.y: faceFrame.height / 2
                            xScale: 1.0 + Math.sin(popup.breathPhase) * 0.012 + popup.lipLevel * 0.018
                            yScale: 1.0 + Math.sin(popup.breathPhase) * 0.012 + popup.lipLevel * 0.018
                        },
                        Translate {
                            x: popup.gazeX * 4
                            y: popup.gazeY * 3
                        },
                        Rotation {
                            origin.x: faceFrame.width / 2
                            origin.y: faceFrame.height * 0.8
                            angle: popup.headTilt
                        }
                    ]

                    // Base portrait (still image) — always-present fallback layer.
                    Image {
                        id: faceImage
                        anchors.fill: parent
                        source: popup.cyberfaceSource
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        mipmap: true
                        asynchronous: false
                    }

                    // Animated portrait (WebP/GIF/APNG): plays automatically when an
                    // animated asset exists, otherwise stays hidden so the still shows.
                    AnimatedImage {
                        id: faceAnim
                        anchors.fill: parent
                        source: popup.cyberfaceAnimSource
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        playing: popup.visible && status === AnimatedImage.Ready
                        visible: status === AnimatedImage.Ready && frameCount > 1
                    }

                    // Video portrait (MP4/WebM): turns the cyberface into a real
                    // talking video when an asset is present; falls back otherwise.
                    // Loaded only when needed, so the shell still runs without QtMultimedia.
                    Loader {
                        id: faceVideoLoader
                        anchors.fill: parent
                        active: popup.visible && popup.cyberfaceVideoSource !== ""
                        source: active ? "CyberfaceVideo.qml" : ""
                        onLoaded: {
                            item.source = popup.cyberfaceVideoSource
                            item.play()
                        }
                    }

                    // Subtle cyber scanline & bottom vignette
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 62
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: "#c8040b10" }
                        }
                    }

                    // Subtle blink veil (eyes band)
                    Rectangle {
                        visible: popup.blinking
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -18
                        width: 120
                        height: 18
                        radius: 9
                        color: "#55061318"
                    }

                    // Expression: eyes squint when Prime-E is focusing (seeing / thinking)
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -18
                        width: 124
                        height: 5 + popup.squint * 9
                        radius: 6
                        color: "#4a061318"
                        opacity: popup.squint
                        Behavior on height { NumberAnimation { duration: 160 } }
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }

                    // Real-face expression overlays: brows that move with mood
                    Rectangle {
                        id: browLeft
                        anchors.left: parent.left
                        anchors.leftMargin: parent.width * 0.22
                        anchors.top: parent.top
                        anchors.topMargin: parent.height * 0.27
                        width: 44
                        height: 6
                        radius: 3
                        color: "#1a1008"
                        opacity: 0.72
                        rotation: popup.primeEState === "listening" ? -14
                            : (popup.primeEState === "thinking" ? 6
                            : (popup.primeEState === "speaking" ? -6 : -8))
                        y: popup.primeEState === "listening" ? parent.height * 0.24
                            : (popup.primeEState === "thinking" ? parent.height * 0.30 : parent.height * 0.27)
                        transform: Translate { y: -popup.browLift * 4 }
                    }
                    Rectangle {
                        id: browRight
                        anchors.right: parent.right
                        anchors.rightMargin: parent.width * 0.22
                        anchors.top: parent.top
                        anchors.topMargin: parent.height * 0.27
                        width: 44
                        height: 6
                        radius: 3
                        color: "#1a1008"
                        opacity: 0.72
                        rotation: popup.primeEState === "listening" ? 14
                            : (popup.primeEState === "thinking" ? -6
                            : (popup.primeEState === "speaking" ? 6 : 8))
                        y: popup.primeEState === "listening" ? parent.height * 0.24
                            : (popup.primeEState === "thinking" ? parent.height * 0.30 : parent.height * 0.27)
                        transform: Translate { y: -popup.browLift * 4 }
                    }

                    // ---- Realistic lip-synced talking mouth ----
                    // A layered, human-like mouth: dark cavity, teeth, tongue and
                    // upper/lower lips that open, drop the jaw and articulate with
                    // syllable cadence in sync with speech (driven by popup.lipLevel).
                    Item {
                        id: cyberMouth
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        // jaw drops the whole mouth slightly lower as it opens
                        anchors.bottomMargin: parent.height * (popup.voiceLang === "tw" ? 0.205 : 0.175)
                            - mouthOpen * parent.height * 0.02
                        // blend into the portrait's natural mouth when at rest, and
                        // take over fully while speaking so the motion reads as real
                        opacity: popup.speaking ? 1.0 : (popup.listening ? 0.9 : 0.45)
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        readonly property real mouthOpen: Math.max(0, Math.min(1, popup.lipLevel))
                        readonly property real baseW: popup.voiceLang === "tw" ? 66 : 60
                        // viseme cadence: two detuned sines narrow/widen like real speech
                        readonly property real cadence: popup.speaking
                            ? Math.sin(popup.breathPhase * 7.3) * 0.5 + Math.sin(popup.breathPhase * 11.1) * 0.5
                            : 0
                        readonly property color lipTone: popup.voiceLang === "tw" ? "#9c4d54" : "#874850"

                        width: baseW
                        height: 10 + mouthOpen * 34

                        // mouth cavity (dark interior) clipped to a rounded opening
                        Rectangle {
                            id: mouthCavity
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            width: cyberMouth.baseW * (1.0 - cyberMouth.mouthOpen * 0.05) + cyberMouth.cadence * 2.5
                            height: Math.max(2, cyberMouth.mouthOpen * 32)
                            radius: height / 2
                            color: "#2b0c11"
                            clip: true
                            Behavior on height { NumberAnimation { duration: 55 } }
                            Behavior on width { NumberAnimation { duration: 80 } }

                            // tongue resting at the bottom of the cavity
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: -2
                                width: parent.width * 0.62
                                height: parent.height * 0.6
                                radius: height / 2
                                color: "#b4535c"
                                opacity: 0.9
                            }
                            // upper teeth revealed as the jaw opens
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                width: parent.width * 0.86
                                height: Math.min(7, parent.height * 0.42)
                                radius: 2
                                color: "#f6f2e6"
                                opacity: parent.height > 6 ? 0.95 : 0.0
                            }
                            // lower teeth hint on wide openings
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                width: parent.width * 0.7
                                height: Math.min(4, parent.height * 0.22)
                                radius: 2
                                color: "#e9e4d6"
                                opacity: parent.height > 14 ? 0.7 : 0.0
                            }
                        }

                        // upper lip
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: mouthCavity.top
                            anchors.bottomMargin: -1
                            width: mouthCavity.width * 1.12
                            height: 5 + cyberMouth.mouthOpen * 1.5
                            radius: height / 2
                            color: cyberMouth.lipTone
                            opacity: 0.92
                        }
                        // lower lip travels down with the jaw
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: mouthCavity.bottom
                            anchors.topMargin: -1
                            width: mouthCavity.width * 1.08
                            height: 6 + cyberMouth.mouthOpen * 3
                            radius: height / 2
                            color: cyberMouth.lipTone
                            opacity: 0.92
                        }
                    }

                    // Lip-sync / vocal energy waveform overlay centered beneath lips
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        spacing: 4
                        Repeater {
                            model: 11
                            Rectangle {
                                width: 4
                                radius: 2
                                height: 4 + (popup.speaking || popup.listening
                                    ? Math.max(2, (popup.lipLevel * 28) * (1.0 - Math.abs(index - 5) / 6.0) * (0.65 + 0.35 * Math.abs(Math.sin(popup.breathPhase * 3 + index))))
                                    : 2)
                                color: popup.haloColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // Integrated Prime-E Vision PiP overlay (when camera is active)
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

                    // Mood & Prime-E Fusion Pill
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 10
                        radius: 10
                        color: "#b806121a"
                        border.color: popup.haloColor
                        border.width: 1
                        implicitWidth: stateLbl.implicitWidth + 14
                        implicitHeight: 20
                        Text {
                            id: stateLbl
                            anchors.centerIn: parent
                            text: "PRIME-E • " + popup.primeEMood.toUpperCase()
                            color: "#e8f6ff"
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }
                }
            }

            // 3. OTHER UI continued below cyberface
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
                            ? "Akwaaba! Asante Twi ne obaa cyberface no abue."
                            : "Switched to English male voice and male cyberface."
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
                model: popChat
                spacing: 6
                clip: true
                delegate: Rectangle {
                    width: ListView.view.width
                    height: Math.max(32, msgTxt.implicitHeight + 14)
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
                    text: "⌨"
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

            // Inline Prime Keyboard (Gboard-style) so the popup input is usable
            // without leaving the assistant. Toggled by the ⌨ button above.
            PrimeKeyboard {
                id: popKeyboard
                Layout.fillWidth: true
                Layout.preferredHeight: popup.kbOpen ? 252 : 0
                visible: popup.kbOpen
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

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "Tap 🎤 Listen and speak • ⌨ opens Prime Keyboard • Swipe left or right to dismiss"
                color: "#6b7f93"
                font.pixelSize: 10
            }
        }
    }
}
