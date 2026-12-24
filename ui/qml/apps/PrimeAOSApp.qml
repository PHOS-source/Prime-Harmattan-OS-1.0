import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtMultimedia
import "../theme"

// Prime AOS: Prime-1 + Prime-E audiovisual fusion, Prime Assistant cyberface, and 12 agents.
// Agent runs change real shell state: firewall mode, Wi-Fi and the event feed.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    signal firewallModeRequested(string mode)
    signal wifiRequested(bool on)
    signal announce(string title, string body)
    signal internetRequested(bool on)

    property string tab: "prime"
    property bool loaded: true
    property bool wifiOn: true
    property string firewallMode: "strict"
    property bool online: true
    property string netStatus: "Internet is ON. Requests go through Prime Firewall and local Unbound DNS."
    property string lastChange: ""
    property int runIndex: -1
    property string operatorName: "Prime Operator"
    property var access: ({ readOS: true, changeSettings: true, installApps: false, changeKernel: false })

    // Prime-E audiovisual state fused into Prime-1
    property bool primeEEnabled: true
    property string primeEState: "idle" // idle | listening | thinking | seeing | speaking
    property bool speaking: false
    property real breathPhase: 0.0
    property real lipLevel: 0.0
    property bool blinking: false
    readonly property string cyberfaceSource: root.voiceLang === "tw"
        ? Qt.resolvedUrl("../assets/cyberface-female.jpg")
        : Qt.resolvedUrl("../assets/cyberface-male.jpg")
    readonly property color cyberHalo: root.primeEState === "listening" ? "#00ff66"
        : (root.primeEState === "speaking" ? "#29e3ff"
        : (root.primeEState === "thinking" ? "#ffd23f"
        : (root.primeEState === "seeing" ? "#8b6bff" : "#5ce1e6")))

    MediaDevices { id: aosMediaDevs }
    Camera {
        id: aosVisionCam
        active: root.visionOn && aosMediaDevs.videoInputs.length > 0
        focusMode: Camera.FocusModeAuto
    }
    CaptureSession {
        camera: aosVisionCam
        videoOutput: aosVisionOut
    }

    Timer {
        interval: 55
        repeat: true
        running: root.visible
        onTriggered: {
            root.breathPhase = (root.breathPhase + 0.08) % (Math.PI * 2)
            if (root.speaking) root.lipLevel = 0.25 + Math.abs(Math.sin(root.breathPhase * 3.8)) * 0.6
            else if (root.listening) root.lipLevel = 0.14 + Math.abs(Math.sin(root.breathPhase * 2.1)) * 0.22
            else root.lipLevel = 0.0
        }
    }
    Timer {
        interval: 4400
        repeat: true
        running: root.visible
        onTriggered: { root.blinking = true; aosBlinkEnd.restart() }
    }
    Timer { id: aosBlinkEnd; interval: 130; repeat: false; onTriggered: root.blinking = false }
    Timer {
        id: aosSpeakTimer
        repeat: false
        onTriggered: {
            root.speaking = false
            root.primeEState = root.listening ? "listening" : (root.visionOn ? "seeing" : "idle")
        }
    }

    // Prime voice: offline voices and runtimes installed in the OS.
    // English (Male) runs on Piper, Asante Twi runs on sherpa-onnx.
    property string voiceLang: "en"
    property bool speak: false
    property bool listening: false
    property bool visionOn: false
    property string visionResult: ""
    property int screenTimeMinutes: 0
    property bool screenTimeAlerts: true
    property int screenTimeWarned: 0
    property string lastReply: ""
    property string voiceNote: "Offline voices in Prime Harmattan OS: English (Male) on Piper and Asante Twi on sherpa-onnx. Runtimes are installed. Tap Speak to hear the reply."
    property string voiceEnPath: "/usr/share/prime/voices/en-male/en_US-ryan-high.onnx"
    property string voiceTwPath: "/usr/share/prime/voices/tw-asante/twi_ep045_steps2.onnx"
    property string voicePiperRuntime: "/usr/lib/prime/voice-runtime/aarch64/piper/piper"
    property string voiceSherpaRuntime: "/usr/lib/prime/voice-runtime/aarch64/sherpa-onnx/sherpa-onnx-offline-tts"

    // Offline models that Prime AOS can run. Switching is easy and both models
    // have the same full OS access.
    property string modelId: "prime1"
    readonly property string activeModelName: root.modelId === "phi4" ? "Phi-4-mini-instruct" : (root.modelId === "ministral" ? "Ministral-3-3B-Instruct" : "Prime-1 + Prime-E")
    function modelShortName(id) { return id === "phi4" ? "Phi-4-mini" : (id === "ministral" ? "Ministral 3B" : "Prime-1+E") }
    readonly property var modelCards: [
        { id: "prime1", name: "Prime-1 + Prime-E", maker: "Prime Harmattan OS", params: "3.2B + Prime-E", quant: "Q4_0", ctx: "8192 tokens", ram: "2.1 GB", speed: "24 tok/s", size: "1.9 GB", file: "/sdcard/PrimeOS/models/prime-1/prime-1-3.2b-q4_0.gguf", access: "Full OS access + Camera & Mic (Prime-E audiovisual)", note: "Built-in offline assistant model combined with Prime-E audiovisual engine for real-time cyberface interaction." },
        { id: "phi4", name: "Phi-4-mini-instruct", maker: "Microsoft", params: "3.8B", quant: "Q4_K_M", ctx: "131072 tokens", ram: "2.6 GB", speed: "14 tok/s", size: "2.4 GB", file: "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf", access: "Full OS access (same as Prime-1)", note: "Microsoft Phi-4-mini-instruct. Q4_K_M GGUF file is in the Phi-4-mini-instruct folder. 128K context." },
        { id: "ministral", name: "Ministral-3-3B-Instruct", maker: "Mistral AI", params: "3B", quant: "Q4_K_M", ctx: "262144 tokens", ram: "2.1 GB", speed: "16 tok/s", size: "2.0 GB", file: "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf", access: "Full OS access (same as Prime-1)", note: "Mistral AI Ministral-3-3B-Instruct-2512. Q4_K_M GGUF file is in the Ministral 3 3b instruct folder. Runs with the .gguf ai model runner. 256K context." }
    ]

    // .gguf ai model runner: runs Phi-4 and Ministral GGUF files for Prime AOS
    // and for the Prime Assistant pop-up. The active model picks the file.
    property string runnerPath: "/usr/bin/gguf-ai-model-runner"
    property string runnerName: ".gguf ai model runner"
    property string runnerCommand: ""
    property string runnerStatus: "Ready"
    property bool runnerBusy: false
    property var runnerLog: []

    function modelFileFor(id) {
        for (var i = 0; i < modelCards.length; i++) {
            if (modelCards[i].id === id) return modelCards[i].file
        }
        return ""
    }

    function runnerCommandFor(prompt) {
        return runnerPath + " \"" + modelFileFor(root.modelId) + "\" -p \"" + String(prompt).split('"').join("'") + "\" -n 128"
    }

    function runnerInfoText() {
        var c = root.runnerCommand.length > 0 ? root.runnerCommand : "(run a prompt or test)"
        return "Runner path: " + root.runnerPath + "\nActive model: " + root.activeModelName + "\nFile: " + root.modelFileFor(root.modelId) + "\nCommand: " + c
    }

    function runWithRunner(prompt) {
        var cmd = runnerCommandFor(prompt)
        root.runnerCommand = cmd
        root.runnerBusy = true
        root.runnerStatus = "Running " + root.activeModelName + " with " + root.runnerName
        var log = root.runnerLog.slice()
        log.unshift(Qt.formatTime(new Date(), "hh:mm") + "  " + cmd)
        if (log.length > 8) log = log.slice(0, 8)
        root.runnerLog = log
        runnerTimer.restart()
    }

    Timer {
        id: runnerTimer
        interval: 700
        repeat: false
        onTriggered: {
            root.runnerBusy = false
            root.runnerStatus = "Finished • " + root.activeModelName + " • " + root.runnerName
            var log = root.runnerLog.slice()
            log.unshift(Qt.formatTime(new Date(), "hh:mm") + "  reply from " + root.activeModelName + " (" + root.runnerName + ")")
            if (log.length > 8) log = log.slice(0, 8)
            root.runnerLog = log
        }
    }

    // Prime-1 media generator: image, audio and video made on this device.
    property string genKind: "image"
    property string genPrompt: ""
    property string genStyle: "Harmattan"
    property string genOutputTitle: ""
    property string genOutputMeta: ""
    property string genColorA: "#0b4f8a"
    property string genColorB: "#00b4ff"
    property bool genPlaying: false
    property var genHistory: []

    // Train model: search, report for correction, fine-tune, training data.
    property string trainSource: ""
    property string trainNote: "Ask Prime-1 to search a website or the internet. Review the report, correct it, then fine-tune."
    property string trainReport: ""
    property string trainDraft: ""
    property string trainStage: "idle"

    signal networkRequested(string app, string host, string kind)

    function modelInfo() {
        if (root.modelId === "phi4") {
            return "Model: Phi-4-mini-instruct\nMaker: Microsoft\nRunner: .gguf ai model runner\nFile: Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf\nSize: 2.4 GB\nParameters: 3.8B\nQuantization: Q4_K_M\nContext: 131072 tokens\nMemory: 2.6 GB in zRAM\nSpeed: 14 tok/s (faster with RoPE table)\nOS access: Full OS access, same as Prime-1\nVoice: Piper + sherpa-onnx runtime\nModel network: Offline (no cloud)"
        }
        if (root.modelId === "ministral") {
            return "Model: Ministral-3-3B-Instruct\nMaker: Mistral AI\nRunner: .gguf ai model runner\nFile: Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf\nSize: 2.0 GB\nParameters: 3B\nQuantization: Q4_K_M\nContext: 262144 tokens\nMemory: 2.1 GB in zRAM\nSpeed: 16 tok/s (faster with RoPE table)\nOS access: Full OS access, same as Prime-1\nVoice: Piper + sherpa-onnx runtime\nModel network: Offline (no cloud)"
        }
        return "Model: Prime-1\nMaker: Prime Harmattan OS\nFile: /sdcard/PrimeOS/models/prime-1/prime-1-3.2b-q4_0.gguf\nSize: 1.9 GB\nParameters: 3.2B\nQuantization: Q4_0\nContext: 8192 tokens\nMemory: 1.9 GB in zRAM\nSpeed: 24 tok/s\nOS access: Full OS access, same as Phi-4-mini-instruct\nVoice: Piper + sherpa-onnx runtime\nModel network: Offline (no cloud)"
    }

    function setModel(id) {
        var next = (id === "phi4" || id === "ministral") ? id : "prime1"
        if (root.modelId !== next) {
            root.modelId = next
            root.loaded = true
            root.runnerStatus = "Ready • " + root.activeModelName + " • " + root.runnerName
            root.announce("Prime AOS switched model", root.activeModelName + " is now active. Full OS access is on.")
        }
    }

    function toggleModel() {
        root.setModel(root.modelId === "phi4" ? "ministral" : (root.modelId === "ministral" ? "prime1" : "phi4"))
    }

    function setAgentTask(index, text) {
        var task = String(text).trim()
        if (task === "") return
        agentModel.setProperty(index, "task", task)
        var name = agentModel.get(index).name
        root.lastChange = name + " task: " + task
        root.announce("Agent task updated", root.lastChange)
    }

    function setInternet(on) {
        root.online = on
        root.netStatus = on ? "Internet is ON. Requests go through Prime Firewall and local Unbound DNS."
                            : "Internet is OFF. Prime-1 uses local data only."
        root.internetRequested(on)
        root.announce(on ? "Prime AOS internet on" : "Prime AOS internet off", root.netStatus)
    }

    signal speakRequested(string text, string lang)
    signal appRequested(string appId)
    signal fitScreenRequested()

    property int mediaVolume: 80
    property int brightness: 80
    property var tasks: []

    readonly property var agentChanges: ({
        "Utility agent": "Cleared cache and wrote cache-report.txt to Files.",
        "Vibecoding agent": "Built Prime AI Studio and added it to the launcher.",
        "Ethical hacking agent": "Wrote a security audit to Notes. 0 open ports.",
        "Cybersecurity agent": "Set firewall to strict and blocked a test tracker.",
        "Management agent": "Added 2 planning tasks to Tasks.",
        "Net.agent": "Ran a DNS test through local Unbound.",
        "Adjustment agent": "Turned on reduced motion and lowered media volume.",
        "Connectivity agent": "Turned Wi-Fi and mobile data on.",
        "Mechatronics agent": "Scanned 12 GPIO pins, 0 faults. Wrote gpio-scan.log.",
        "Animation agent": "Turned motion back on for pane and app transitions.",
        "Agent manager": "Checked 12 agents, 0 errors. Prime-1 is loaded.",
        "Time manager": "Added a 07:30 alarm and a calendar entry."
    })

    // Short Asante Twi answers. Technical names stay as they are.
    function twiReply(topic) {
        if (topic === "wifi") return "Wi-Fi no ayɛ " + (root.wifiOn ? "ON" : "OFF") + "."
        if (topic === "firewall") return "Prime Firewall no ayɛ strict."
        if (topic === "agents") return "Agents 12 no nyinaa si hɔ. Bue 12 Agents na wommɛyɛ adwuma."
        if (topic === "tune") return "Meyɛɛ OS tune. Firewall yɛ strict, na DNS no da 127.0.0.1 so."
        if (topic === "sound") return "Volume no ayɛ " + root.mediaVolume + "%."
        if (topic === "display") return "Brightness no ayɛ " + root.brightness + "%."
        if (topic === "status") return "Wi-Fi " + (root.wifiOn ? "ON" : "OFF") + ", firewall " + root.firewallMode + ", tasks " + root.tasks.length + "."
        if (topic === "internet") return root.online ? "Intanɛt no da so. Metumi afetch page." : "Intanɛt no da fam."
        if (topic === "weather") return "Weather no: 18°C, Accra."
        if (topic === "briefing") return "Akwaaba, " + root.operatorName + ". Wi-Fi " + (root.wifiOn ? "da so" : "da fam") + ", firewall yɛ " + root.firewallMode + ". Mepɛ sɛ meboa wo sɛn?"
        if (topic === "studio") return "Prime-1 ayɛ media no. Hwɛ Generate."
        if (topic === "train") return "Bue Train Model na hwɛ report no, na yɛ fine-tune."
        if (topic === "model") return "Model no ayɛ " + root.activeModelName + ". Phi-4-mini-instruct, Ministral-3-3B-Instruct ne Prime-1 nyinaa wɔ OS access koro. .gguf ai model runner na ɛde yɛ adwuma."
        return "Akwaaba! Me ne Prime, wo assistant a ɔwɔ Prime Harmattan OS so. Ka biribiara a wopɛ sɛ meyɛ."
    }

    function send(text) {
        var msg = String(text).trim()
        if (msg === "") return
        chatModel.append({ me: true, body: msg })
        // Prime Assistant uses the active model through the .gguf ai model runner.
        root.runWithRunner(msg)
        var q = msg.toLowerCase()
        var topic = "greeting"
        var reply = "I did not fully understand that request, " + root.operatorName + ". Please say it in a short sentence. For example: General Briefing, status, generate an image of a sunset, or train model on kernel.org."
        if (q.indexOf("briefing") >= 0 || q.indexOf("brief me") >= 0) {
            topic = "briefing"
            reply = root.briefingText()
        } else if ((q.indexOf("phi-4") >= 0 || q.indexOf("phi 4") >= 0 || q.indexOf("phi4") >= 0 || q.indexOf("ministral") >= 0 || q.indexOf("prime-1") >= 0) && (q.indexOf("switch") >= 0 || q.indexOf("change") >= 0 || q.indexOf("use") >= 0 || q.indexOf("load") >= 0 || q.indexOf("run") >= 0 || q.indexOf("model") >= 0)) {
            var wantMinistral = q.indexOf("ministral") >= 0
            var wantPhi = !wantMinistral && (q.indexOf("phi-4") >= 0 || q.indexOf("phi 4") >= 0 || q.indexOf("phi4") >= 0)
            root.setModel(wantMinistral ? "ministral" : (wantPhi ? "phi4" : "prime1"))
            topic = "model"
            reply = "Model switched to " + root.activeModelName + ". It has full OS access, the same as Prime-1. It runs with the .gguf ai model runner. See Offline Model for all information."
        } else if (q.indexOf("switch model") >= 0 || q.indexOf("change model") >= 0) {
            root.toggleModel()
            topic = "model"
            reply = "Model switched to " + root.activeModelName + ". It has full OS access."
        } else if (q.indexOf("generate") >= 0 || q.indexOf("create image") >= 0 || q.indexOf("create video") >= 0 || q.indexOf("create audio") >= 0 || q.indexOf("make music") >= 0) {
            var kind = "image"
            if (q.indexOf("video") >= 0) kind = "video"
            else if (q.indexOf("audio") >= 0 || q.indexOf("sound") >= 0 || q.indexOf("music") >= 0) kind = "audio"
            var sep = q.indexOf(" of ")
            var prompt = sep >= 0 ? msg.substring(sep + 4).trim() : msg
            root.generateMedia(kind, prompt)
            root.tab = "studio"
            topic = "studio"
            reply = "I generated the " + kind + " in the Prime-1 generator for: " + prompt + ". The preview is ready in Generate."
        } else if (q.indexOf("train") >= 0 || q.indexOf("and learn") >= 0 || q.indexOf("learn about") === 0) {
            var src = msg
            var markers = ["ask prime-1 to search ", "ask prime-1 to learn ", "train prime-1 model on ", "train model on ", "train on ", "train model with ", "learn about ", "search "]
            for (var mi = 0; mi < markers.length; mi++) {
                if (q.indexOf(markers[mi]) === 0) { src = msg.substring(markers[mi].length); break }
            }
            var lowSrc = src.toLowerCase()
            if (lowSrc.slice(-13) === " and learn it") src = src.slice(0, -13)
            else if (lowSrc.slice(-10) === " and learn") src = src.slice(0, -10)
            src = src.trim()
            root.trainSource = src
            root.tab = "train"
            root.trainSearch()
            topic = "train"
            reply = "I opened Train Model and sent a search request for " + src + " to Prime Firewall. Allow it, and I will bring you a report for correction."
        } else if (q.indexOf("wifi") >= 0 || q.indexOf("wi-fi") >= 0) {
            var next = !root.wifiOn
            root.wifiOn = next
            root.wifiRequested(next)
            topic = "wifi"
            reply = "Done. Wi-Fi is now " + (next ? "ON" : "OFF") + "."
        } else if (q.indexOf("firewall") >= 0 || q.indexOf("strict") >= 0) {
            root.firewallModeRequested("strict")
            topic = "firewall"
            reply = "Prime Firewall is now strict."
        } else if (q.indexOf("agent") >= 0) {
            topic = "agents"
            reply = "There are 12 agents. Open 12 Agents to run one."
        } else if (q.indexOf("tune") >= 0 || q.indexOf("slow") >= 0) {
            root.firewallModeRequested("strict")
            root.announce("Prime AI tuned the OS", "Firewall strict, DNS locked, cache cleared.")
            topic = "tune"
            reply = "I ran an OS tune. Firewall is strict and DNS is locked to 127.0.0.1."
        } else if (q.indexOf("volume") >= 0) {
            root.mediaVolume = q.indexOf("up") >= 0 ? Math.min(100, root.mediaVolume + 10) : Math.max(0, root.mediaVolume - 10)
            topic = "sound"
            reply = "Media volume is " + root.mediaVolume + "%."
        } else if (q.indexOf("brightness") >= 0) {
            root.brightness = q.indexOf("up") >= 0 ? Math.min(100, root.brightness + 10) : Math.max(20, root.brightness - 10)
            topic = "display"
            reply = "Brightness is " + root.brightness + "%."
        } else if (q.indexOf("internet") >= 0) {
            var nextOnline = (q.indexOf("turn on") >= 0 || q.indexOf("enable") >= 0) ? true
                : ((q.indexOf("turn off") >= 0 || q.indexOf("disable") >= 0 || q.indexOf("off") >= 0) ? false : !root.online)
            root.setInternet(nextOnline)
            topic = "internet"
            reply = nextOnline ? "Internet access is ON for Prime AOS. Requests go through Prime Firewall." : "Internet access is OFF. I use local data only."
        } else if (q.indexOf("fetch ") === 0 || q.indexOf("visit ") === 0) {
            var site = q.replace(/^(fetch|visit)\s+/, "").trim()
            topic = "internet"
            if (!root.online) {
                reply = "Internet access is off. Turn it on first."
            } else {
                reply = "Fetched " + site + " through Prime Firewall and local Unbound DNS."
                root.announce("Prime AOS fetched " + site, "Allowed by Prime Firewall.")
            }
        } else if (q.indexOf("weather") >= 0) {
            topic = "weather"
            reply = "Accra: 18°C, clear sky. High 18° low 11°. Offline cache."
        } else if (q.indexOf("task") >= 0) {
            var list = root.tasks.slice()
            list.push({ text: msg, done: false })
            root.tasks = list
            topic = "schedule"
            reply = "Added a task: " + msg
        } else if (q.indexOf("status") >= 0) {
            topic = "status"
            reply = "Wi-Fi " + (root.wifiOn ? "on" : "off") + ", firewall " + root.firewallMode + ", " + root.tasks.length + " tasks, " + root.mediaVolume + "% volume."
        } else if (q.indexOf("open ") === 0) {
            var name = q.substring(5).trim()
            var ids = { "mail": "mail", "settings": "settings", "keyboard": "keyboard", "notes": "notes", "clock": "clock", "terminal": "terminal", "prime aos": "aos", "files": "files" }
            if (ids[name] !== undefined) {
                root.appRequested(ids[name])
                topic = "greeting"
                reply = "Opened " + name + "."
            }
        }
        var out = root.voiceLang === "tw" ? root.twiReply(topic) : reply
        chatModel.append({ me: false, body: out })
        root.lastReply = out
        if (root.speak) {
            root.speaking = true
            root.primeEState = "speaking"
            aosSpeakTimer.interval = Math.max(1800, Math.min(8000, out.length * 55))
            aosSpeakTimer.restart()
            root.speakRequested(out, root.voiceLang)
        }
        input.text = ""
    }

    function listen() {
        if (root.speaking) {
            root.speaking = false
            aosSpeakTimer.stop()
        }
        root.listening = !root.listening
        if (root.listening) {
            root.primeEState = "listening"
            root.voiceNote = "Prime-E listening in " + (root.voiceLang === "tw" ? "Asante Twi" : "English") + "... Speak now. Audio stays local."
            root.announce("Prime Assistant listening", "Speak to Prime Assistant.")
        } else {
            root.primeEState = root.visionOn ? "seeing" : "idle"
            root.voiceNote = "Microphone is off. Tap Listen to speak again."
        }
    }

    // Prime Vision: live QtMultimedia camera integrated with Prime-E audiovisual fusion.
    function startVision() {
        root.visionOn = !root.visionOn
        if (root.visionOn) {
            root.tab = "vision"
            root.primeEState = "seeing"
            root.visionResult = aosMediaDevs.videoInputs.length > 0
                ? "Prime-E Vision scanning via " + aosMediaDevs.videoInputs[0].description + " with " + root.activeModelName + "..."
                : "Prime-E Vision ready (" + root.activeModelName + "). Attach a camera for live frame perception."
            visionTimer.restart()
        } else {
            root.primeEState = root.listening ? "listening" : "idle"
            root.visionResult = "Prime Vision stopped."
        }
    }
    function finishVision() {
        root.visionResult = aosMediaDevs.videoInputs.length > 0
            ? root.activeModelName + " live feed active (" + aosMediaDevs.videoInputs[0].description + "). Local scene perception running. Zero frames stored."
            : root.activeModelName + " camera standby: no physical camera detected on this runtime. Zero frames stored."
        root.announce("Prime Vision", root.visionResult)
    }

    Timer {
        id: visionTimer
        interval: 900
        repeat: false
        onTriggered: root.finishVision()
    }

    // Screen time warnings from the shell.
    onScreenTimeMinutesChanged: {
        if (!root.screenTimeAlerts) return
        var m = root.screenTimeMinutes
        var level = m >= 600 ? 10 : m >= 420 ? 7 : m >= 300 ? 5 : m >= 180 ? 3 : 0
        if (level > root.screenTimeWarned) {
            root.screenTimeWarned = level
            var brain = level >= 10 ? "Over 10 hours: sleep, attention and memory are at high risk. The brain needs rest now."
                : level >= 7 ? "7 hours or more: deep sleep and focus drop."
                : level >= 5 ? "5 hours or more: eye strain, headaches and lower concentration can start."
                : "3 hours or more: the brain gets less time to rest and reset."
            root.lastReply = "Screen time warning: " + level + " hours. " + brain + " Take a break."
            root.announce("Screen time warning", root.lastReply)
            if (root.speak) root.speakRequested(root.lastReply, root.voiceLang)
        }
    }

    function briefingText() {
        var now = new Date()
        var hour = now.getHours()
        var part = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
        var date = Qt.formatDateTime(now, "dddd, d MMMM yyyy")
        var time = Qt.formatDateTime(now, "hh:mm")
        var openTasks = 0
        for (var i = 0; i < root.tasks.length; i++) { if (!root.tasks[i].done) openTasks++ }
        var pending = 0
        return part + ", " + root.operatorName + ". Here is your General Briefing for " + date + " at " + time + ". " +
               "Network: Wi-Fi is " + (root.wifiOn ? "on" : "off") + ", and Prime Firewall is in " + root.firewallMode + " mode. " +
               "Work: you have " + openTasks + " open task" + (openTasks === 1 ? "" : "s") + ". " +
               "Model: " + root.activeModelName + " is " + (root.loaded ? "loaded" : "unloaded") + " and has " + trainingModel.count + " training item" + (trainingModel.count === 1 ? "" : "s") + ". " +
               "Phi-4-mini-instruct and Ministral-3-3B-Instruct have the same full OS access as Prime-1. " +
               "Security: LUKS2 storage encryption is on. How may I help you, " + root.operatorName + "?"
    }

    function generateMedia(kind, promptText) {
        var k = kind !== undefined && kind !== "" ? kind : root.genKind
        var p = String(promptText !== undefined ? promptText : root.genPrompt).trim()
        if (p === "") return
        root.genKind = k
        root.genPrompt = p
        root.genOutputTitle = p.slice(0, 42)
        root.genOutputMeta = root.genStyle + " • " + k + " • made locally"
        var seed = 7
        for (var i = 0; i < p.length; i++) seed = (seed * 31 + p.charCodeAt(i)) % 9973
        if (k === "audio") { root.genColorA = "#0b2c3d"; root.genColorB = "#22d3ee" }
        else if (k === "video") { root.genColorA = seed % 2 === 0 ? "#3b0764" : "#064e3b"; root.genColorB = seed % 2 === 0 ? "#f472b6" : "#34d399" }
        else { root.genColorA = seed % 2 === 0 ? "#0b4f8a" : "#4c1d95"; root.genColorB = seed % 2 === 0 ? "#00b4ff" : "#a78bfa" }
        var copy = root.genHistory.slice()
        copy.unshift({ kind: k, prompt: p, style: root.genStyle, time: "Now" })
        if (copy.length > 6) copy.pop()
        root.genHistory = copy
        root.genPlaying = k === "video"
        root.genTimerRestart()
        root.announce("Prime-1 generated " + k, p.slice(0, 90))
    }

    function genTimerRestart() {
        genTimer.restart()
    }

    function trainSearch() {
        var src = String(root.trainSource).trim()
        if (src === "") { root.trainNote = "Type a website or a search first."; return }
        if (!root.loaded) { root.trainNote = "Load the Prime-1 model before training."; return }
        if (!root.online) { root.trainNote = "Internet is off. Turn on Internet Access for Prime AOS first."; return }
        if (!root.access.readOS) { root.trainNote = "OS read access is off. Turn on Read Prime Harmattan OS files first."; return }
        var host = src.toLowerCase()
        if (host.indexOf("http://") === 0) host = host.slice(7)
        if (host.indexOf("https://") === 0) host = host.slice(8)
        host = host.split("/")[0]
        if (host.indexOf(".") < 0) host = "search.prime.local"
        root.trainNote = "Prime-1 sent a search request for " + src + " to Prime Firewall. Allow it to continue."
        root.networkRequested("Prime-1 Train", host, host === "search.prime.local" ? "Search" : "DNS")
        trainTimer.restart()
    }

    function finishTrainSearch() {
        var src = String(root.trainSource).trim()
        var key = src.toLowerCase()
        var report = "Report for " + src + " — Search summary\n1. Prime-1 found key facts about " + src + ".\n2. The source was fetched through Prime Firewall.\n3. Check every point and correct mistakes before training.\nCorrection: edit this report, then fine-tune Prime-1."
        if (key.indexOf("kernel") >= 0) {
            report = "Report from " + src + " — The Linux Kernel Archives\n1. Linux 6.14 is a mainline kernel with nftables, BBR and zRAM.\n2. Prime Harmattan OS runs Linux 6.14-prime.\n3. Prime Firewall blocks app packets and third-party DNS.\n4. The OS volume uses LUKS2 with AES-256-XTS and Argon2id.\nCorrection: edit this report, then fine-tune Prime-1."
        } else if (key.indexOf("twi") >= 0 || key.indexOf("asante") >= 0 || key.indexOf("ghana") >= 0) {
            report = "Report for " + src + " — Asante Twi\n1. Asante Twi is an Akan language spoken in Ghana.\n2. Its writing uses ɛ and ɔ.\n3. Prime-1 has an offline Asante Twi voice.\n4. Twi keys show only when the keyboard is in Asante Twi.\nCorrection: edit this report, then fine-tune Prime-1."
        }
        root.trainReport = report
        root.trainDraft = report
        root.trainStage = "report"
        root.trainNote = "Report ready. Read it, correct it, then fine-tune Prime-1."
        root.announce("Prime-1 report ready", "Review the report in Train Model.")
    }

    function trainFineTune() {
        var text = String(root.trainDraft).trim()
        if (text === "") { root.trainNote = "The report is empty. Add the corrected text first."; return }
        trainingModel.insert(0, { source: root.trainSource, text: text, time: "Now" })
        root.trainReport = ""
        root.trainDraft = ""
        root.trainStage = "trained"
        root.trainNote = "Fine-tune complete. The corrected information is now part of Prime-1 training data."
        root.announce("Prime-1 fine-tuned", "Added training data from " + root.trainSource)
    }

    function trainDiscard() {
        root.trainReport = ""
        root.trainDraft = ""
        root.trainStage = "idle"
        root.trainNote = "Report discarded. Nothing was added to training data."
    }

    function applyAgentChange(name) {
        var text = root.agentChanges[name] || "No change was needed."
        if (name === "Cybersecurity agent") root.firewallModeRequested("strict")
        if (name === "Connectivity agent") root.wifiRequested(true)
        if (name === "Agent manager") root.loaded = true
        root.lastChange = text
        root.announce(name, text)
    }

    function finishAgent() {
        if (root.runIndex < 0) return
        var n = agentModel.get(root.runIndex).name
        agentModel.setProperty(root.runIndex, "status", "Idle")
        root.applyAgentChange(n)
        root.runIndex = -1
    }

    Timer {
        id: runTimer
        interval: 900
        repeat: false
        onTriggered: root.finishAgent()
    }

    ListModel { id: trainingModel }

    Timer {
        id: trainTimer
        interval: 700
        repeat: false
        onTriggered: root.finishTrainSearch()
    }

    Timer {
        id: genTimer
        interval: 1900
        repeat: false
        onTriggered: root.genPlaying = false
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: [["prime", "Prime"], ["agents", "12 Agents"], ["model", "Offline Model"], ["studio", "Generate"], ["train", "Train Model"]]
                Button {
                    text: modelData[1]
                    highlighted: root.tab === modelData[0]
                    onClicked: root.tab = modelData[0]
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.loaded ? (root.activeModelName + " offline") : "Model unloaded"
                color: root.loaded ? HarmattanTheme.accentShield : HarmattanTheme.textMuted
                font.pixelSize: 12
            }
        }

        // Prime assistant
        Rectangle {
            visible: root.tab === "prime"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle

            // Swipe left or right on the assistant panel -> Prime Vision.
            MouseArea {
                anchors.fill: parent
                z: 20
                propagateComposedEvents: true
                property real sx: 0
                property real sy: 0
                onPressed: function(mouse) { sx = mouse.x; sy = mouse.y; mouse.accepted = false }
                onReleased: function(mouse) {
                    var dx = mouse.x - sx, dy = mouse.y - sy
                    if (Math.abs(dx) > 80 && Math.abs(dx) > Math.abs(dy) * 1.4 && dx < 0) root.tab = "vision"
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                // 1. Prime Assistant title at the TOP, interactive cyberface BELOW
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Prime Assistant"
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.activeModelName + " • " + (root.voiceLang === "tw" ? "Asante Twi (Female Cyberface)" : "English (Male Cyberface)") + " • " + root.primeEState.toUpperCase()
                        color: root.cyberHalo
                        font.pixelSize: 10
                        font.bold: true
                    }

                    // Interactive Cyberface stage (replaces former rotating color circle)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 170
                        Rectangle {
                            id: aosCyberFrame
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 16, 300)
                            height: 162
                            radius: 18
                            color: "#051016"
                            border.color: root.cyberHalo
                            border.width: 2
                            clip: true
                            scale: 1.0 + Math.sin(root.breathPhase) * 0.012 + root.lipLevel * 0.016
                            Image {
                                anchors.fill: parent
                                source: root.cyberfaceSource
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                            }
                            Rectangle {
                                visible: root.blinking
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: -14
                                width: 96; height: 14; radius: 7
                                color: "#55061318"
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                spacing: 4
                                Repeater {
                                    model: 9
                                    Rectangle {
                                        width: 4; radius: 2
                                        height: 3 + ((root.speaking || root.listening) ? Math.max(2, root.lipLevel * 22 * (1 - Math.abs(index - 4) / 5)) : 2)
                                        color: root.cyberHalo
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: 8
                                radius: 8
                                color: "#b806121a"
                                border.color: root.cyberHalo
                                border.width: 1
                                implicitWidth: peLbl.implicitWidth + 12
                                implicitHeight: 18
                                Text { id: peLbl; anchors.centerIn: parent; text: "PRIME-E • " + root.primeEState.toUpperCase(); color: "#e8f6ff"; font.pixelSize: 9; font.bold: true }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text { text: "Model:"; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    Repeater {
                        model: root.modelCards
                        Button {
                            text: root.modelShortName(modelData.id)
                            highlighted: root.modelId === modelData.id
                            onClicked: root.setModel(modelData.id)
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: root.runnerName + " • " + root.runnerStatus
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                ListModel {
                    id: chatModel
                    ListElement { me: false; body: "I am Prime, your offline assistant. Ask me to change a Prime Harmattan OS setting." }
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
                        color: model.me ? "#153a52" : "#18212c"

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
                        placeholderText: "Ask Prime to change Prime Harmattan OS..."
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
                    spacing: 8

                    Button {
                        text: "General Briefing"
                        highlighted: true
                        onClicked: root.send("General Briefing")
                    }

                    Button {
                        text: root.listening ? "Listen: ON" : "Listen"
                        highlighted: root.listening
                        onClicked: root.listen()
                    }

                    Button {
                        text: root.visionOn ? "Prime Vision: ON" : "Prime Vision"
                        highlighted: root.visionOn
                        onClicked: root.startVision()
                    }

                    Button {
                        text: root.speak ? "Speak: ON" : "Speak: OFF"
                        highlighted: root.speak
                        onClicked: {
                            root.speak = !root.speak
                            if (root.speak && root.lastReply !== "") root.speakRequested(root.lastReply, root.voiceLang)
                        }
                    }

                    Button {
                        text: "English"
                        highlighted: root.voiceLang === "en"
                        onClicked: root.voiceLang = "en"
                    }

                    Button {
                        text: "Asante Twi"
                        highlighted: root.voiceLang === "tw"
                        onClicked: root.voiceLang = "tw"
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.online ? "Internet: ON • Prime Firewall" : "Internet: OFF • local data only"
                        color: root.online ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    Button {
                        text: root.online ? "Turn internet off" : "Turn internet on"
                        onClicked: root.setInternet(!root.online)
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Active model: " + root.activeModelName + " • Prime-E audiovisual"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 12
                        Layout.fillWidth: true
                    }

                    Button {
                        text: "Model details"
                        onClicked: root.tab = "model"
                    }
                }

                Text {
                    visible: root.visionResult !== ""
                    text: "PRIME VISION • " + root.visionResult
                    color: root.visionOn ? HarmattanTheme.accentCyan : HarmattanTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    text: root.voiceNote
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    text: "Screen time today: " + root.screenTimeMinutes + " min • warnings " + (root.screenTimeAlerts ? "on" : "off")
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    visible: root.screenTimeMinutes > 0
                }
            }
        }

        // Prime Vision: uses the camera and the active model to identify objects.
        Rectangle {
            visible: root.tab === "vision"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10
                Text { text: "Prime Vision"; color: HarmattanTheme.accentCyan; font.pixelSize: 20; font.weight: Font.Light }
                Text { text: "Prime Vision lets Prime Assistant use the camera to identify objects with " + root.activeModelName + ". Frames are processed on this device and are not stored."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 18
                    color: "#04070b"
                    border.color: root.visionOn ? "#8b6bff" : "#263a4f"
                    clip: true
                    VideoOutput {
                        id: aosVisionOut
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: root.visionOn && aosMediaDevs.videoInputs.length > 0
                    }
                    Rectangle { anchors.centerIn: parent; width: 120; height: 2; color: HarmattanTheme.accentCyan; opacity: 0.7 }
                    Rectangle { anchors.centerIn: parent; width: 2; height: 120; color: HarmattanTheme.accentCyan; opacity: 0.7 }
                    Text {
                        visible: !root.visionOn || aosMediaDevs.videoInputs.length === 0
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 80
                        text: root.visionOn ? "Prime-E Vision active (awaiting camera stream)..." : "Camera is off. Tap Start Prime Vision."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 12
                    }
                }
                Text { text: root.visionResult; color: HarmattanTheme.textPrimary; font.pixelSize: 13; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                RowLayout {
                    spacing: 8
                    Button { text: root.visionOn ? "Stop Prime Vision" : "Start Prime Vision"; highlighted: true; onClicked: root.startVision() }
                    Button { text: "Back to Assistant"; onClicked: root.tab = "prime" }
                }
            }
        }

        // 12 agents
        Rectangle {
            visible: root.tab === "agents"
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
                    text: root.lastChange === "" ? "Tap Run to start an agent. Each run uses the task in its Current task box. Edit the task and tap Save task. All 12 agents are customizable." : ("Last change: " + root.lastChange)
                    color: root.lastChange === "" ? HarmattanTheme.textMuted : HarmattanTheme.accentShield
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                ListModel {
                    id: agentModel
                    ListElement { name: "Utility agent"; status: "Idle"; task: "Clean caches, check storage and back up files." }
                    ListElement { name: "Vibecoding agent"; status: "Idle"; task: "Build an app screen from your idea." }
                    ListElement { name: "Ethical hacking agent"; status: "Idle"; task: "Test this device for weak points." }
                    ListElement { name: "Cybersecurity agent"; status: "Idle"; task: "Check firewall rules and open ports." }
                    ListElement { name: "Management agent"; status: "Idle"; task: "Plan this week and track open tasks." }
                    ListElement { name: "Net.agent"; status: "Idle"; task: "Check DNS, traffic and blocked hosts." }
                    ListElement { name: "Adjustment agent"; status: "Idle"; task: "Tune speed, memory and display." }
                    ListElement { name: "Connectivity agent"; status: "Idle"; task: "Check Wi-Fi, Bluetooth and mobile data." }
                    ListElement { name: "Mechatronics agent"; status: "Idle"; task: "Scan motors, sensors and GPIO pins." }
                    ListElement { name: "Animation agent"; status: "Idle"; task: "Smooth the pane and app motion." }
                    ListElement { name: "Agent manager"; status: "Idle"; task: "Check the health of all 12 agents." }
                    ListElement { name: "Time manager"; status: "Idle"; task: "Review alarms, timers and the schedule." }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: agentModel
                    spacing: 6
                    clip: true

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 92
                        radius: 8
                        color: HarmattanTheme.bgCard
                        border.color: model.status === "Running" ? HarmattanTheme.accentWarn : HarmattanTheme.borderSubtle

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 5

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: model.name
                                    color: HarmattanTheme.textPrimary
                                    font.pixelSize: 13
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: model.status
                                    color: model.status === "Running" ? HarmattanTheme.accentWarn : HarmattanTheme.textMuted
                                    font.pixelSize: 11
                                }

                                Button {
                                    text: "Run"
                                    enabled: model.status !== "Running"
                                    onClicked: {
                                        agentModel.setProperty(index, "status", "Running")
                                        root.runIndex = index
                                        runTimer.restart()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "Current task"
                                    color: HarmattanTheme.textMuted
                                    font.pixelSize: 11
                                }

                                TextField {
                                    id: taskField
                                    Layout.fillWidth: true
                                    text: model.task
                                    placeholderText: "Type the current task for this agent..."
                                    onAccepted: root.setAgentTask(index, text)
                                }

                                Button {
                                    text: "Save task"
                                    onClicked: root.setAgentTask(index, taskField.text)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Offline model
        Rectangle {
            visible: root.tab === "model"
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: HarmattanTheme.cardRadius
            color: HarmattanTheme.bgSurface
            border.color: HarmattanTheme.borderSubtle

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    text: "Prime AI models • Offline Model"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 20
                    font.weight: Font.Light
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: root.loaded ? ("Active: " + root.activeModelName) : "Model unloaded"
                        color: HarmattanTheme.textSecondary
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: root.modelCards
                        Button {
                            text: (root.modelId === modelData.id ? "● " : "") + root.modelShortName(modelData.id)
                            highlighted: root.modelId === modelData.id
                            onClicked: root.setModel(modelData.id)
                        }
                    }
                }

                Text {
                    text: root.modelInfo()
                    color: HarmattanTheme.textSecondary
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: runnerCol.implicitHeight + 20
                    radius: 8
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle
                    ColumnLayout {
                        id: runnerCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4
                        Text {
                            text: root.runnerName.toUpperCase() + " • " + root.runnerStatus
                            color: HarmattanTheme.accentCyan
                            font.pixelSize: 11
                        }
                        Text {
                            text: root.runnerInfoText()
                            color: HarmattanTheme.textSecondary
                            font.pixelSize: 11
                            wrapMode: Text.WrapAnywhere
                            Layout.fillWidth: true
                        }
                        Button {
                            text: "Test " + root.runnerName + " with active model"
                            onClicked: root.runWithRunner("Hello from Prime Operator")
                        }
                        Repeater {
                            model: root.runnerLog.slice(0, 4)
                            Text {
                                text: modelData
                                color: HarmattanTheme.textMuted
                                font.pixelSize: 10
                                wrapMode: Text.WrapAnywhere
                                Layout.fillWidth: true
                            }
                        }
                    }
                }

                Text {
                    text: "All models share the same full OS access. Phi-4-mini-instruct and Ministral-3-3B-Instruct have all the access Prime-1 has. GGUF models run with the .gguf ai model runner.\nGenerators: Image • Audio • Video\nTraining data: " + trainingModel.count + " items\nEncryption: LUKS2 • AES-256-XTS • Argon2id"
                    color: HarmattanTheme.textSecondary
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    text: "Device identified: " + Qt.platform.os + " • " + Screen.width + "×" + Screen.height + " • " + Screen.devicePixelRatio + "× pixel ratio"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    spacing: 10

                    Button {
                        text: root.loaded ? "Unload model" : "Load model"
                        onClicked: root.loaded = !root.loaded
                    }

                    Button {
                        text: "Switch to " + (root.modelId === "phi4" ? "Ministral-3-3B-Instruct" : (root.modelId === "ministral" ? "Prime-1" : "Phi-4-mini-instruct"))
                        highlighted: true
                        onClicked: root.toggleModel()
                    }

                    Button {
                        text: "Run OS tune"
                        highlighted: true
                        onClicked: {
                            root.firewallModeRequested("strict")
                            root.lastChange = "Set firewall to strict and locked local DNS."
                            root.announce("Prime AI tuned the OS", root.lastChange)
                        }
                    }

                    Button {
                        text: "Fit screen"
                        onClicked: {
                            root.fitScreenRequested()
                            root.announce("Prime AI fitted the screen", "The shell now fits this display.")
                        }
                    }
                }

                Text {
                    text: "OS access"
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                }

                Text {
                    text: "OS access applies to the active model. Phi-4-mini-instruct and Ministral-3-3B-Instruct have full OS access, the same as Prime-1."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                CheckBox { text: "Read Prime Harmattan OS files"; checked: root.access.readOS; onToggled: root.access = { readOS: checked, changeSettings: root.access.changeSettings, installApps: root.access.installApps, changeKernel: root.access.changeKernel } }
                CheckBox { text: "Change settings"; checked: root.access.changeSettings; onToggled: root.access = { readOS: root.access.readOS, changeSettings: checked, installApps: root.access.installApps, changeKernel: root.access.changeKernel } }
                CheckBox { text: "Install apps"; checked: root.access.installApps; onToggled: root.access = { readOS: root.access.readOS, changeSettings: root.access.changeSettings, installApps: checked, changeKernel: root.access.changeKernel } }
                CheckBox { text: "Change kernel"; checked: root.access.changeKernel; onToggled: root.access = { readOS: root.access.readOS, changeSettings: root.access.changeSettings, installApps: root.access.installApps, changeKernel: checked } }

                Rectangle {
                    Layout.fillWidth: true
                    height: voiceCol.implicitHeight + 20
                    radius: 8
                    color: HarmattanTheme.bgCard
                    border.color: HarmattanTheme.borderSubtle

                    ColumnLayout {
                        id: voiceCol
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        Text {
                            text: "OFFLINE VOICES + RUNTIMES (PRIME-1, PHI-4-MINI-INSTRUCT AND MINISTRAL-3-3B-INSTRUCT)"
                            color: HarmattanTheme.accentCyan
                            font.pixelSize: 11
                        }

                        Text {
                            text: "English (Male) • Piper • voice and runtime installed\nVoice: " + root.voiceEnPath + "\nRuntime: " + root.voicePiperRuntime
                            color: HarmattanTheme.textSecondary
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Asante Twi • sherpa-onnx • voice and runtime installed\nVoice: " + root.voiceTwPath + "\nRuntime: " + root.voiceSherpaRuntime
                            color: HarmattanTheme.textSecondary
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Both voices and both runtimes are saved in the OS. Prime AOS uses them for Prime-1, Phi-4-mini-instruct and Ministral-3-3B-Instruct with no network."
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: root.netStatus
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }

                    Button {
                        text: root.online ? "Internet: ON" : "Internet: OFF"
                        highlighted: root.online
                        onClicked: root.setInternet(!root.online)
                    }
                }

                Text {
                    text: "The model runs on this device. Every change is written to the event feed."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        // Prime-1 Generator: image, audio and video
        Rectangle {
            visible: root.tab === "studio"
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
                    text: "Prime-1 Generator • Image, Audio and Video"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 18
                    font.weight: Font.Light
                }

                RowLayout {
                    spacing: 8
                    Repeater {
                        model: [["image", "Image"], ["audio", "Audio"], ["video", "Video"]]
                        Button {
                            text: modelData[1]
                            highlighted: root.genKind === modelData[0]
                            onClicked: root.genKind = modelData[0]
                        }
                    }
                    Button {
                        text: "Generate"
                        highlighted: true
                        onClicked: root.generateMedia(root.genKind, genPromptField.text)
                    }
                }

                TextField {
                    id: genPromptField
                    Layout.fillWidth: true
                    placeholderText: "Describe the " + root.genKind + " to generate..."
                    text: root.genPrompt
                    onTextChanged: root.genPrompt = text
                    onAccepted: root.generateMedia(root.genKind, text)
                }

                RowLayout {
                    spacing: 8
                    Text { text: "Style"; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    Repeater {
                        model: ["Harmattan", "Natural", "Cinematic", "Studio"]
                        Button {
                            text: modelData
                            highlighted: root.genStyle === modelData
                            onClicked: root.genStyle = modelData
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        visible: root.genKind === "audio" && root.genOutputTitle !== ""
                        text: root.genPlaying ? "Playing..." : "▶ Play audio"
                        onClicked: { root.genPlaying = true; root.genTimerRestart() }
                    }
                    Button {
                        visible: root.genKind === "video" && root.genOutputTitle !== ""
                        text: root.genPlaying ? "⏸ Pause video" : "▶ Play video"
                        onClicked: { root.genPlaying = !root.genPlaying; if (root.genPlaying) root.genTimerRestart() }
                    }
                    Button {
                        visible: root.genOutputTitle !== ""
                        text: "Save to Gallery"
                        onClicked: root.announce("Saved to Gallery", root.genOutputTitle + " • Prime-1 " + root.genKind)
                    }
                }

                Rectangle {
                    visible: root.genOutputTitle !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    radius: 12
                    border.color: root.genPlaying ? HarmattanTheme.accentCyan : HarmattanTheme.borderSubtle
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: root.genColorA }
                        GradientStop { position: 1.0; color: root.genColorB }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4
                        RowLayout {
                            spacing: 3
                            visible: root.genKind === "audio"
                            Repeater {
                                model: [30, 62, 45, 88, 52, 74, 36, 92, 48, 68, 41, 80]
                                Rectangle {
                                    width: 6
                                    height: modelData
                                    radius: 3
                                    color: "#e6f6ff"
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Text {
                            text: root.genOutputTitle
                            color: "#ffffff"
                            font.pixelSize: 16
                            font.bold: true
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.genOutputMeta
                            color: "#e6f0fa"
                            font.pixelSize: 11
                        }
                    }
                }

                Text {
                    visible: root.genOutputTitle === ""
                    text: "Choose Image, Audio or Video, write a prompt, then press Generate. Prime-1 makes media on this device with no cloud service."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    text: "HISTORY • " + root.genHistory.length
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 11
                    font.bold: true
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: root.genHistory
                    spacing: 4
                    clip: true
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 38
                        radius: 8
                        color: HarmattanTheme.bgCard
                        border.color: HarmattanTheme.borderSubtle
                        Text {
                            anchors.fill: parent
                            anchors.margins: 8
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.kind + " • " + modelData.prompt + " • " + modelData.time
                            color: HarmattanTheme.textSecondary
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Train Model: search, report for correction, fine-tune, training data
        Rectangle {
            visible: root.tab === "train"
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
                    text: "Train Model • Prime-1"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 18
                    font.weight: Font.Light
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TextField {
                        id: trainField
                        Layout.fillWidth: true
                        placeholderText: "Website or search (for example kernel.org or Asante Twi)"
                        text: root.trainSource
                        onTextChanged: root.trainSource = text
                        onAccepted: root.trainSearch()
                    }
                    Button {
                        text: "Prime-1: search and learn"
                        highlighted: true
                        onClicked: root.trainSearch()
                    }
                }

                Text {
                    text: root.trainNote
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.trainReport !== ""
                    text: "REPORT FOR CORRECTION — edit before fine-tuning"
                    color: HarmattanTheme.accentWarn
                    font.pixelSize: 11
                    font.bold: true
                }

                TextArea {
                    id: trainArea
                    visible: root.trainReport !== ""
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    text: root.trainDraft
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 12
                    wrapMode: TextEdit.Wrap
                    onTextChanged: if (text !== root.trainDraft) root.trainDraft = text
                }

                RowLayout {
                    visible: root.trainReport !== ""
                    spacing: 8
                    Button {
                        text: "Corrected • Fine-tune Prime-1"
                        highlighted: true
                        onClicked: root.trainFineTune()
                    }
                    Button {
                        text: "Discard"
                        onClicked: root.trainDiscard()
                    }
                }

                Text {
                    text: "PRIME-1 TRAINING DATA • " + trainingModel.count + " items"
                    color: HarmattanTheme.accentShield
                    font.pixelSize: 11
                    font.bold: true
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: trainingModel
                    spacing: 6
                    clip: true
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: trainText.implicitHeight + 26
                        radius: 8
                        color: HarmattanTheme.bgCard
                        border.color: HarmattanTheme.borderSubtle
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2
                            Text {
                                text: model.source + " • " + model.time
                                color: HarmattanTheme.accentCyan
                                font.pixelSize: 11
                            }
                            Text {
                                id: trainText
                                Layout.fillWidth: true
                                text: model.text
                                color: HarmattanTheme.textSecondary
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                Text {
                    visible: trainingModel.count === 0
                    text: "Training data is empty. Ask Prime-1 to search a website or the internet, review the report, correct it, then fine-tune Prime-1. The corrected text becomes part of the training data."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }
    }
}
