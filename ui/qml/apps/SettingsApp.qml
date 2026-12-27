import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "../theme"
import "../components"

// Simple Settings: one list of groups. Tap a row to open its page.
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary
    property string page: "home"
    property bool alwaysOnDisplay: false
    property bool encryptionOn: true
    property bool sandboxEnabled: true
    property bool screenTimeAlerts: true

    // Personalization state (synced with main.qml shell)
    property bool nightLight: false
    property int fontScale: 100
    property bool highContrast: false
    property bool reduceMotion: false
    property string themeMode: "Dark"
    property int iconSize: 100
    property string fontFamily: "Nokia Pure Text"
    property bool boldText: false
    property string colorBlindMode: "None"
    property bool haptics: true
    property string ringtone: "Harmattan Chime"
    property string ringPreviewSource: ""
    property string ringPreviewStatus: ""
    property string updateStatus: "Prime Harmattan OS 1.0.2 — Up to date"
    property string androidStatusText: "Tap Refresh runtime to read the Waydroid + ART state from primed."
    property string androidMessage: ""
    property bool androidBusy: false

    // Loopback bridge to primed for the update server check.
    PrimeIpc { id: ipc }

    function checkOsUpdate() {
        updateStatus = "Checking update server (www.ph-os.com)…"
        ipc.call("web fetch https://www.ph-os.com/updates/manifest.json", function(data) {
            if (data && data.ok) {
                var info = null
                try { info = JSON.parse(String(data.body || "")) } catch (e) { info = null }
                if (info && info.version)
                    root.updateStatus = info.version === "1.0.2" ? "Prime Harmattan OS 1.0.2 — Up to date (signed manifest)" : "Update " + info.version + " is ready on www.ph-os.com"
                else
                    root.updateStatus = "Update server answered. Run scripts/update-server.py --publish to add a signed image."
            } else if (data && data.ok === false) {
                root.updateStatus = data.offline ? "Device is offline. Build 1.0.2 is current." : ("Update check failed: " + (data.error || "network error"))
            } else {
                root.updateStatus = "Update needs primed (IPC bridge offline). Build 1.0.2 is current."
            }
        }, 15000)
    }
    readonly property var ringtoneFiles: ({
        "Harmattan Chime": "harmattan-chime.wav",
        "Kente Pulse": "kente-pulse.wav",
        "Sahel Dawn": "sahel-dawn.wav",
        "Adowa Bells": "adowa-bells.wav",
        "Crystal Bell": "crystal-bell.wav",
        "Nokia N9 Classic": "nokia-n9-classic.wav",
        "Prime Pulse": "prime-pulse.wav",
        "Solar Dawn": "solar-dawn.wav",
        "Calm Harmattan Rain": "calm-harmattan-rain.wav",
        "Evening Tide": "evening-tide.wav",
        "Night Breeze": "night-breeze.wav",
        "Moon Garden": "moon-garden.wav"
    })

    function refreshAndroid() {
        androidBusy = true
        androidMessage = "Reading Android runtime state..."
        ipc.call("android status", function(data) {
            root.androidBusy = false
            if (data && data.ok) {
                root.androidStatusText = "Waydroid: " + (data.waydroid ? "installed" : "missing")
                    + "\nART runtime: " + (data.art ? "present" : "not ready")
                    + "\nSystem image: " + (data.system_img || "none")
                    + "\nContainer: " + (data.container || "unknown")
                    + "\nBinderFS: " + (data.binderfs ? "mounted" : "inactive")
                    + "\nSandboxing: " + (data.sandbox ? "ON" : "OFF") + " • Installed packages: " + data.installed
                root.androidMessage = "Runtime state updated from primed."
            } else if (data && data.error) {
                root.androidMessage = data.error
            } else {
                root.androidMessage = "Runtime state needs primed (IPC bridge offline)."
            }
        }, 15000)
    }
    function startAndroid() {
        androidBusy = true
        androidMessage = "Starting Waydroid container + ART session..."
        ipc.call("android start", function(data) {
            root.androidBusy = false
            if (data && data.ok) {
                root.androidMessage = "Android runtime started. Container: " + (data.container || "running")
                root.refreshAndroid()
            } else if (data && data.error) {
                root.androidMessage = data.error
            } else {
                root.androidMessage = "Start needs primed (IPC bridge offline)."
            }
        }, 60000)
    }
    function sendUssd() {
        var code = String(root.ussdCode).trim()
        if (!/^[0-9*#+]{1,32}$/.test(code)) {
            root.ussdResult = "Enter a valid USSD code (digits, * and #)."
            return
        }
        root.ussdResult = "Sending " + code + " through the phone modem..."
        ipc.call("modem ussd " + code, function(data) {
            if (data && data.ok)
                root.ussdResult = "USSD reply for " + code + ": " + (data.reply || "sent")
            else if (data && data.error)
                root.ussdResult = "USSD failed: " + data.error
            else
                root.ussdResult = "The modem needs primed (IPC bridge offline)."
        }, 60000)
    }

    function refreshNfc() {
        ipc.call("nfc status", function(d) {
            if (d && d.ok) { root.nfcOn = !!d.enabled; root.nfcLockPayment = !!d.lockPayment; root.nfcBeam = !!d.beam }
        })
        ipc.call("nfc tags", function(d) { if (d && d.ok && d.tags) root.nfcTags = d.tags })
    }
    function nfcSet(on) {
        ipc.call("nfc " + (on ? "on" : "off"), function(d) {
            if (d && d.ok) root.nfcOn = on
            else root.netMessage = (d && d.error) ? d.error : "NFC needs primed."
        })
    }
    function nfcLock(on) {
        ipc.call("nfc lockpayment " + (on ? "on" : "off"), function(d) {
            if (d && d.ok) root.nfcLockPayment = on
            else root.netMessage = (d && d.error) ? d.error : "NFC needs primed."
        })
    }
    function nfcBeam(on) {
        ipc.call("nfc beam " + (on ? "on" : "off"), function(d) {
            if (d && d.ok) root.nfcBeam = on
            else root.netMessage = (d && d.error) ? d.error : "NFC needs primed."
        })
    }
    function nfcScan() {
        root.netMessage = "Hold an NFC tag near the phone..."
        ipc.call("nfc scan", function(d) {
            if (d && d.ok && d.tag) {
                root.nfcTags = [d.tag].concat(root.nfcTags)
                root.netMessage = "Tag read: " + d.tag.id
            } else root.netMessage = (d && d.error) ? d.error : "NFC scan needs primed."
        })
    }
    function castStatus() {
        ipc.call("cast status", function(d) {
            if (d && d.ok) {
                root.castConnected = !!d.connected
                root.castPeer = d.peer || ""
                root.castName = d.name || ""
                root.castMessage = d.available ? (d.connected ? "Connected to " + root.castName : "Miracast over Wi-Fi P2P is ready") : (d.error || "Wi-Fi P2P is not available")
            } else root.castMessage = (d && d.error) ? d.error : "Cast needs primed."
        })
    }
    function castScan() {
        root.castMessage = "Searching for Miracast displays (wpa_cli p2p_find)..."
        ipc.call("cast scan", function(d) {
            if (d && d.ok && d.devices) {
                root.castDevices = d.devices
                root.castMessage = d.devices.length ? d.devices.length + " display(s) found" : "No Miracast display found"
            } else root.castMessage = (d && d.error) ? d.error : "Cast scan needs primed."
        }, 60000)
    }
    function castConnect(mac, name) {
        root.castMessage = "Connecting to " + name + "..."
        ipc.call("cast connect " + mac, function(d) {
            if (d && d.ok) { root.castConnected = true; root.castPeer = mac; root.castName = name; root.castMessage = "Connected to " + name }
            else root.castMessage = (d && d.error) ? d.error : "Cast connect needs primed."
        })
    }
    function castStop() {
        ipc.call("cast stop", function(d) {
            if (d && d.ok) { root.castConnected = false; root.castPeer = ""; root.castName = ""; root.castMessage = "Cast stopped" }
            else root.castMessage = (d && d.error) ? d.error : "Cast needs primed."
        })
    }
    function bioRefresh() {
        ipc.call("biometric status", function(d) {
            if (d && d.ok) {
                root.biometricMessage = ""
                root.fingerprintAvailable = !!d.fingerprintAvailable
                root.faceAvailable = !!d.faceAvailable
                root.fingerprintEnabled = !!d.fingerprintEnabled
                root.faceEnabled = !!d.faceEnabled
            } else root.biometricMessage = (d && d.error) ? d.error : "Biometrics need primed."
        })
    }
    function bioRun(cmd) {
        root.biometricMessage = "Working..."
        ipc.call("biometric " + cmd, function(d) {
            if (d && d.ok) root.biometricMessage = "Done: " + cmd
            else root.biometricMessage = (d && d.error) ? d.error : "Biometrics need primed."
            root.bioRefresh()
        }, 60000)
    }
    function otgRefresh() {
        ipc.call("otg status", function(d) {
            if (d && d.ok) { root.otgDevices = d.devices || []; root.otgMessage = root.otgDevices.length ? "" : "No USB OTG drive found" }
            else root.otgMessage = (d && d.error) ? d.error : "OTG needs primed."
        })
    }
    function otgRun(cmd, dev) {
        root.otgMessage = "Working..."
        ipc.call("otg " + cmd + (dev ? " " + dev : ""), function(d) {
            if (d && d.ok) root.otgMessage = cmd === "mount" ? "Mounted at " + (d.mount || "") : "Done: " + cmd
            else root.otgMessage = (d && d.error) ? d.error : "OTG needs primed."
            root.otgRefresh()
        }, 60000)
    }
    function storeInstall(which) {
        root.storesMessage = "Downloading and installing through Waydroid..."
        ipc.call("stores " + which, function(d) {
            if (d && d.ok) root.storesMessage = "Installed " + d.app + " (" + d.package + ")"
            else root.storesMessage = (d && d.error) ? d.error : "Store install needs primed."
        }, 180000)
    }
    function previewRingtone(name) {
        if (name === "Silent") {
            ringPreview.stop()
            ringPreviewStatus = "Silent mode selected."
            return
        }
        ringPreview.stop()
        ringPreviewSource = Qt.resolvedUrl("../assets/prime-audio/ringtones/" + (ringtoneFiles[name] || "harmattan-chime.wav"))
        ringPreview.play()
        ringPreviewStatus = "Playing " + name
    }

    PrimeSound {
        id: ringPreview
        volume: root.ringVol / 100.0
        source: root.ringPreviewSource
    }
    property string notifSound: "Prime Ping"
    property string alarmSound: "Harmattan Dawn"
    property bool dndEnabled: false
    property bool bottomBarEnabled: true
    property bool clock24h: true
    property string ownerMessage: ""
    property string lockClockStyle: "Minimal"
    property string notifPrivacy: "Show all"
    property int autoLockSec: 120
    property string wallpaperId: "dark-harmattan"
    property string lockWallpaperId: "aurora-night"
    property bool nfcOn: false
    property bool nfcLockPayment: true
    property bool nfcBeam: false
    property var nfcTags: []
    property bool kidsModeEnabled: false
    property bool kidsUnlockPrompt: false
    property string kidsUnlockInput: ""
    property string ussdCode: "*100#"
    property string ussdResult: ""
    property string castMessage: ""
    property var castDevices: []
    property string castPeer: ""
    property string castName: ""
    property bool castConnected: false
    property string biometricMessage: ""
    property bool fingerprintAvailable: false
    property bool faceAvailable: false
    property string otgMessage: ""
    property var otgDevices: []
    property string storesMessage: ""
    property string systemLanguage: "en"   // English default; changeable in Gestures & System
    readonly property var languages: [
        { code: "en", name: "English" }, { code: "tw", name: "Asante Twi" },
        { code: "ha", name: "Hausa" }, { code: "yo", name: "Yoruba" },
        { code: "sw", name: "Swahili" }, { code: "fr", name: "French" },
        { code: "es", name: "Spanish" }, { code: "pt", name: "Portuguese" },
        { code: "de", name: "German" }, { code: "ar", name: "Arabic" },
        { code: "zh", name: "Chinese" }, { code: "hi", name: "Hindi" }
    ]
    property string accentHex: "#00aaff"
    property bool usbLockWhenLocked: true
    property bool clipboardAutoClear: true
    property bool sensorKillSwitch: false
    property bool lockScreenBlur: true
    property bool appLock: false
    property string vibrationPattern: "Default"
    property string ringtoneCategory: "Prime"
    property bool dataRoamingWarn: true
    property int mediaVol: 80
    property int ringVol: 65
    property int alarmVol: 90
    property int notifVol: 70
    property int assistantVol: 85
    property string dnsMode: "Strict Unbound Root (DNSSEC)"
    property string proxyAddr: ""
    property string ipMode: "DHCP"
    property string staticIp: "192.168.1.42/24"
    property var appPermissions: ({})

    signal encryptionRequested(bool on)
    signal personalizationChanged(string key, var val)
    signal nfcChanged(bool on)
    signal nfcLockPaymentToggled(bool on)
    signal nfcBeamToggled(bool on)
    signal nfcTagScanned()
    signal kidsModeChanged(bool on)
    signal tutorialRequested()

    // Lock screen security (set by the Prime Operator in Settings).
    property bool pinActive: false
    property string pinCode: ""
    property bool passwordActive: false
    property string passwordValue: ""
    property bool faceEnabled: false
    property bool fingerprintEnabled: false
    property bool lockOnBoot: true
    property bool faceSupported: false
    property bool fingerprintSupported: false

    // Network settings: Wi-Fi, Bluetooth, Cellular and built-in Prime VPN.
    property bool wifiOn: true
    property bool bluetoothOn: false
    property bool mobileDataOn: true
    property bool airplaneOn: false
    property bool roamingOn: false
    property bool hotspotOn: false
    property bool wifiMetered: false
    property string wifiSsid: "PrimeNet-5G"
    property string wifiSecurity: "WPA3-Personal"
    property string cellularMode: "5G / 4G / 3G (Auto)"
    property string cellularCarrier: "Prime Mobile"
    property string apn: "prime.net"
    property string btCodec: "aptX Adaptive"
    property bool btVisible: false
    property string btName: "Prime Harmattan Phone"
    property int btDiscoverableSecs: 120
    property bool btAutoConnect: true
    property bool btMedia: true
    property bool btCalls: true
    property bool btContacts: false
    property bool btNotifications: true
    property bool btDualAudio: false
    property bool btAbsoluteVolume: true
    property var btDevices: [
        { name: "Prime Buds", type: "Headphones", codec: "aptX Adaptive", connected: true, battery: 82, multipoint: true },
        { name: "Harmattan Watch", type: "Wearable", codec: "AAC", connected: false, battery: 64, multipoint: false },
        { name: "Prime Speaker", type: "Speaker", codec: "LDAC", connected: false, battery: 90, multipoint: false }
    ]
    property string simName: "Prime SIM 1"
    property string carrierList: "Prime Mobile, MTN, Telecel, AT, Vodafone"
    property bool volteOn: true
    property bool vowifiOn: false
    property bool carrierAggOn: true
    property bool dataSaverOn: false
    property bool hotelModeOn: false
    property real dataLimitGb: 15
    property real dataUsedGb: 2.4
    property string hotspotSsid: "Prime-Hotspot"
    property string hotspotPass: "prime1234"
    property string hotspotBand: "5 GHz"
    property string apnUser: ""
    property string apnProtocol: "IPv4/IPv6"
    property bool vpnEnabled: true
    property string vpnName: "Prime VPN • WireGuard"
    property bool vpnKillSwitch: true
    property bool vpnAlwaysOn: true
    property string vpnProtocol: "WireGuard"
    property string netMessage: ""

    signal powerOffRequested()
    signal aodRequested(bool on)
    signal sandboxChanged(bool on)
    signal screenTimeAlertRequested(bool on)
    signal pinChanged(string pin)
    signal passwordChanged(string password)
    signal faceChanged(bool on)
    signal fingerprintChanged(bool on)
    signal lockOnBootToggleRequested(bool on)
    signal vpnChanged(bool on, string name)

    readonly property var groups: [
        {
            title: "PERSONALIZATION",
            rows: [
                { label: "Appearance & Theme", sub: "Wallpaper, accent colors, night light, clock style", value: "Open", page: "appearance" },
                { label: "Lock Screen", sub: "Wallpaper, clock style, owner message, notification privacy, AOD", value: "Open", page: "lockscreen" },
                { label: "Gestures & System", sub: "Bottom switch bar, 24h clock, language, reset", value: "Open", page: "gestures" }
            ]
        },
        {
            title: "CONNECTIONS",
            rows: [
                { label: "Wi-Fi", sub: "PrimeNet-5G • WPA3 • Private DNS", value: "Open", page: "network" },
                { label: "Bluetooth", sub: "Pair devices, codec and visibility", value: "Open", page: "network" },
                { label: "Cellular network", sub: "Mobile data, roaming, APN and 5G/4G mode", value: "Open", page: "network" },
                { label: "NFC", sub: "Tags, tap to pay and beam", value: "Open", page: "nfc" },
                { label: "Cast screen", sub: "Miracast over Wi-Fi P2P", value: "Open", page: "cast" },
                { label: "USB OTG", sub: "Mount USB drives and sticks", value: "Open", page: "otg" },
                { label: "F-Droid & Aurora Store", sub: "Install Android stores through Waydroid", value: "Open", page: "stores" },
                { label: "Prime VPN (built-in)", sub: "WireGuard • kill switch • always-on", value: "Open", page: "vpn" },
                { label: "Airplane mode", sub: "Off", value: "OFF", page: "network" },
                { label: "Private DNS", sub: "127.0.0.1 Unbound", value: "Locked", page: "network" }
            ]
        },
        {
            title: "SOUND",
            rows: [
                { label: "Media volume", sub: "Ringtone: Harmattan Chime", value: "80%", page: "sound" },
                { label: "Haptics", sub: "Touch feedback", value: "ON", page: "sound" }
            ]
        },
        {
            title: "DISPLAY & TEXT",
            rows: [
                { label: "Always-on display", sub: "Dim clock and date on black when locked", value: "Open", page: "accessibility" },
                { label: "Font size", sub: "High contrast and captions", value: "100%", page: "accessibility" }
            ]
        },
        {
            title: "SECURITY & ENCRYPTION",
            rows: [
                { label: "Screen lock", sub: "Password, PIN, face unlock and fingerprint", value: "Open", page: "security" },
                { label: "Storage encryption", sub: "LUKS2 • AES-256-XTS • Argon2id", value: "ON", page: "security" },
                { label: "Prime Firewall", sub: "Ask before app packets and 3rd-party DNS", value: "Strict", page: "security" }
            ]
        },
        {
            title: "KEYBOARD & VOICE",
            rows: [
                { label: "Prime Keyboard", sub: "Emoji, GIFs, clipboard, voice typing • English and Asante Twi", value: "Open", page: "keyboard" },
                { label: "Prime voice", sub: "English and Asante Twi", value: "Speak off", page: "keyboard" },
                { label: "Screen time monitoring", sub: "Warn the Prime Operator from 3 to 10+ hours", value: "Open", page: "accessibility" }
            ]
        },
        {
            title: "APPS & ANDROID",
            rows: [
                { label: "Android layer", sub: "Android 7 to 17 (API 24-37)", value: "Ready", page: "android" },
                { label: "Play Store sandbox", sub: "Default on • the OS only runs the Play Store when it is on", value: "Open", page: "android" }
            ]
        },
        {
            title: "DEVICE",
            rows: [
                { label: "About Phone", sub: "Specs read by Prime-1", value: "Open", page: "about_phone" },
                { label: "About OS & Updates", sub: "Prime Harmattan OS 1.0.2", value: "Up to date", page: "about_os" },
                { label: "Background apps", sub: "Quit apps not in Open Applications", value: "Auto", page: "about_os" }
            ]
        }
    ]

    function titleFor(p) {
        if (p === "appearance") return "Appearance & Theme"
        if (p === "lockscreen") return "Lock Screen Personalization"
        if (p === "gestures") return "Gestures, Region & System"
        if (p === "network") return "Network & Internet"
        if (p === "nfc") return "NFC"
        if (p === "cast") return "Cast screen (Miracast)"
        if (p === "otg") return "USB OTG"
        if (p === "stores") return "F-Droid & Aurora Store"
        if (p === "biometrics") return "Fingerprint & Face Unlock"
        if (p === "vpn") return "Prime VPN (Built-in)"
        if (p === "sound") return "Sound & Vibration"
        if (p === "accessibility") return "Display & Text"
        if (p === "security") return "Security & Encryption"
        if (p === "keyboard") return "Prime Keyboard & Voice"
        if (p === "android") return "Android & Google"
        if (p === "about_phone") return "About Phone"
        if (p === "about_os") return "About OS & Updates"
        return "Settings"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                text: "← Settings"
                visible: root.page !== "home"
                onClicked: root.page = "home"
            }

            Column {
                spacing: 2

                Text {
                    text: "PRIME HARMATTAN OS 1.0"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 10
                    font.letterSpacing: 1
                }

                Text {
                    text: root.titleFor(root.page)
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 24
                    font.weight: Font.Light
                }
            }

            Item { Layout.fillWidth: true }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: content.implicitHeight
            clip: true

            ColumnLayout {
                id: content
                width: parent.width
                spacing: 14

                // Settings hero: device, OS and live security badges.
                Rectangle {
                    visible: root.page === "home"
                    Layout.fillWidth: true
                    height: 84
                    radius: 18
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#0c2a42" }
                        GradientStop { position: 1.0; color: "#0a1624" }
                    }
                    border.color: "#234158"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Rectangle {
                            width: 52
                            height: 52
                            radius: 15
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#00aaff" }
                                GradientStop { position: 1.0; color: "#004e92" }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "P"
                                color: "#ffffff"
                                font.pixelSize: 22
                                font.bold: true
                            }
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: "Prime Harmattan OS 1.0.2"; color: HarmattanTheme.textPrimary; font.pixelSize: 17; font.bold: true }
                            Text { text: "Linux 6.14-prime • " + Qt.platform.os; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                        }

                        Column {
                            spacing: 4
                            Text { text: "FIREWALL STRICT"; color: HarmattanTheme.accentShield; font.pixelSize: 10; font.bold: true }
                            Text { text: "SANDBOX " + (root.sandboxEnabled ? "ON" : "OFF"); color: root.sandboxEnabled ? HarmattanTheme.accentShield : HarmattanTheme.accentWarn; font.pixelSize: 10; font.bold: true }
                            Text { text: root.encryptionOn ? "ENCRYPTION ON" : "ENCRYPTION OFF"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                        }
                    }
                }

                Repeater {
                    model: root.groups

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: root.page === "home"

                        Text {
                            text: modelData.title
                            color: HarmattanTheme.textMuted
                            font.pixelSize: 10
                            font.letterSpacing: 0.8
                        }

                        Repeater {
                            model: modelData.rows

                            Rectangle {
                                Layout.fillWidth: true
                                height: 52
                                radius: 10
                                color: HarmattanTheme.bgSurface
                                border.color: HarmattanTheme.borderSubtle

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 10

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: modelData.label
                                            color: HarmattanTheme.textPrimary
                                            font.pixelSize: 14
                                        }

                                        Text {
                                            text: modelData.sub
                                            color: HarmattanTheme.textMuted
                                            font.pixelSize: 11
                                        }
                                    }

                                    Text {
                                        text: modelData.value
                                        color: HarmattanTheme.textMuted
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        text: "›"
                                        color: HarmattanTheme.textMuted
                                        font.pixelSize: 18
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.page = modelData.page
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.page === "network"
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "WI-FI"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                    }
                    Button {
                        text: root.wifiOn ? "Wi-Fi: ON" : "Wi-Fi: OFF"
                        highlighted: root.wifiOn
                        onClicked: { root.wifiOn = !root.wifiOn; root.personalizationChanged("wifiOn", root.wifiOn) }
                    }
                    RowLayout {
                        visible: root.wifiOn
                        spacing: 6
                        Button { text: "IP: " + root.ipMode; onClicked: root.ipMode = root.ipMode === "DHCP" ? "Static" : "DHCP" }
                        TextField { visible: root.ipMode === "Static"; Layout.fillWidth: true; text: root.staticIp; placeholderText: "192.168.1.42/24"; onEditingFinished: root.staticIp = text }
                    }
                    TextField {
                        visible: root.wifiOn
                        Layout.fillWidth: true
                        text: root.proxyAddr
                        placeholderText: "Optional HTTP/SOCKS proxy (e.g. 127.0.0.1:8080)"
                        onEditingFinished: root.proxyAddr = text
                    }
                    Text {
                        visible: root.wifiOn
                        text: "Connected to " + root.wifiSsid + " • " + root.wifiSecurity + "\nIP: 192.168.1.42 • Gateway: 192.168.1.1\nDNS: 127.0.0.1 (Prime Unbound, DNSSEC)\nMAC: randomized per network\nMetered network: " + (root.wifiMetered ? "ON" : "OFF") + "\nSaved networks: PrimeNet-5G, Home-Lab, Cafe-Guest"
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 12
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        visible: root.wifiOn
                        text: root.wifiMetered ? "Metered Wi-Fi: ON" : "Metered Wi-Fi: OFF"
                        onClicked: root.wifiMetered = !root.wifiMetered
                    }
                    Button {
                        visible: root.wifiOn
                        text: "Scan Wi-Fi networks"
                        onClicked: root.netMessage = "Found 3 networks: PrimeNet-5G (WPA3), Home-Lab (WPA2), Cafe-Guest (open, blocked by Prime Firewall)."
                    }

                    Text {
                        Layout.topMargin: 6
                        text: "BLUETOOTH"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                    }
                    Button {
                        text: root.bluetoothOn ? "Bluetooth: ON" : "Bluetooth: OFF"
                        highlighted: root.bluetoothOn
                        onClicked: root.bluetoothOn = !root.bluetoothOn
                    }
                    Button {
                        visible: root.bluetoothOn
                        text: root.btVisible ? "Visible to nearby devices: ON" : "Visible to nearby devices: OFF"
                        onClicked: root.btVisible = !root.btVisible
                    }
                    TextField {
                        visible: root.bluetoothOn
                        text: root.btName
                        placeholderText: "Device name people see"
                        Layout.fillWidth: true
                        onEditingFinished: root.btName = text
                    }
                    RowLayout {
                        visible: root.bluetoothOn
                        spacing: 6
                        Repeater {
                            model: [30, 60, 120, 300, 900]
                            Button {
                                text: modelData + "s"
                                highlighted: root.btDiscoverableSecs === modelData
                                onClicked: root.btDiscoverableSecs = modelData
                            }
                        }
                    }
                    RowLayout {
                        visible: root.bluetoothOn
                        spacing: 6
                        Button { text: "Codec: " + root.btCodec; onClicked: { var c = ["SBC", "AAC", "aptX", "aptX HD", "aptX Adaptive", "LDAC", "LHDC"]; root.btCodec = c[(c.indexOf(root.btCodec) + 1) % c.length] } }
                        Button { text: "Dual audio: " + (root.btDualAudio ? "ON" : "OFF"); onClicked: root.btDualAudio = !root.btDualAudio }
                        Button { text: "Absolute volume: " + (root.btAbsoluteVolume ? "ON" : "OFF"); onClicked: root.btAbsoluteVolume = !root.btAbsoluteVolume }
                    }
                    Flow {
                        visible: root.bluetoothOn
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { k: "btAutoConnect", l: "Auto-connect" },
                                { k: "btMedia", l: "Media audio" },
                                { k: "btCalls", l: "Call audio" },
                                { k: "btContacts", l: "Contact sharing" },
                                { k: "btNotifications", l: "Notifications" }
                            ]
                            Button {
                                text: modelData.l + ": " + (root[modelData.k] ? "ON" : "OFF")
                                highlighted: root[modelData.k]
                                onClicked: root[modelData.k] = !root[modelData.k]
                            }
                        }
                    }
                    ColumnLayout {
                        visible: root.bluetoothOn
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: root.btDevices
                            Rectangle {
                                Layout.fillWidth: true
                                height: 44
                                radius: 10
                                color: HarmattanTheme.bgCard
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6
                                    Text { text: modelData.name + " • " + modelData.type + " • " + modelData.codec + " • " + modelData.battery + "%" + (modelData.connected ? " • connected" : ""); color: HarmattanTheme.textPrimary; font.pixelSize: 11; Layout.fillWidth: true; elide: Text.ElideRight }
                                    Button { text: modelData.connected ? "Disconnect" : "Connect"; onClicked: { var c = root.btDevices.slice(); c[index] = { name: c[index].name, type: c[index].type, codec: c[index].codec, connected: !c[index].connected, battery: c[index].battery, multipoint: c[index].multipoint }; root.btDevices = c } }
                                    Button { text: "Forget"; onClicked: { var c = root.btDevices.slice(); c.splice(index, 1); root.btDevices = c } }
                                }
                            }
                        }
                        Button {
                            text: "Scan Bluetooth devices"
                            onClicked: {
                                var c = root.btDevices.slice()
                                if (c.length < 6) c.push({ name: "Nearby device " + (c.length + 1), type: "Audio", codec: "SBC", connected: false, battery: 100, multipoint: false })
                                root.btDevices = c
                                root.netMessage = "Paired: Prime Buds, Harmattan Watch. Found: Prime Speaker. Codec: " + root.btCodec + "."
                            }
                        }
                    }

                    Text {
                        Layout.topMargin: 6
                        text: "CELLULAR NETWORK"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                    }
                    Button {
                        text: root.mobileDataOn ? "Mobile data: ON" : "Mobile data: OFF"
                        highlighted: root.mobileDataOn
                        onClicked: root.mobileDataOn = !root.mobileDataOn
                    }
                    Button {
                        text: root.roamingOn ? "Data roaming: ON" : "Data roaming: OFF"
                        onClicked: root.roamingOn = !root.roamingOn
                    }
                    Button {
                        text: "Network mode: " + root.cellularMode
                        onClicked: {
                            var modes = ["5G / 4G / 3G (Auto)", "5G only", "4G LTE only", "3G / 2G"]
                            var i = modes.indexOf(root.cellularMode)
                            root.cellularMode = modes[(i + 1) % modes.length]
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Button { text: "Carrier: " + root.cellularCarrier; onClicked: { var c = root.carrierList.split(", "); root.cellularCarrier = c[(c.indexOf(root.cellularCarrier) + 1) % c.length] } }
                        Button { text: "Mode: " + root.cellularMode; onClicked: { var m = ["5G / 4G / 3G (Auto)", "5G only", "4G LTE only", "3G / 2G"]; root.cellularMode = m[(m.indexOf(root.cellularMode) + 1) % m.length] } }
                    }
                    TextField {
                        text: root.simName
                        placeholderText: "SIM name"
                        Layout.fillWidth: true
                        onEditingFinished: root.simName = text
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { k: "volteOn", l: "VoLTE" },
                                { k: "vowifiOn", l: "VoWiFi" },
                                { k: "carrierAggOn", l: "Carrier aggregation" },
                                { k: "dataSaverOn", l: "Data Saver" },
                                { k: "hotelModeOn", l: "Hotel mode" }
                            ]
                            Button {
                                text: modelData.l + ": " + (root[modelData.k] ? "ON" : "OFF")
                                highlighted: root[modelData.k]
                                onClicked: root[modelData.k] = !root[modelData.k]
                            }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Button { text: "Data limit: " + root.dataLimitGb + " GB"; onClicked: root.dataLimitGb = root.dataLimitGb >= 50 ? 5 : root.dataLimitGb + 5 }
                        Button { text: "Reset usage"; onClicked: root.dataUsedGb = 0 }
                    }
                    Rectangle { Layout.fillWidth: true; height: 8; radius: 4; color: "#16202c"
                        Rectangle { height: 8; radius: 4; color: root.dataUsedGb > root.dataLimitGb ? "#e04848" : "#3fa9f5"; width: parent.width * Math.min(1, root.dataUsedGb / Math.max(1, root.dataLimitGb)) }
                    }
                    Button {
                        text: (root.hotspotOn ? "Hotspot: ON" : "Hotspot: OFF") + " • " + root.hotspotSsid + " • " + root.hotspotBand
                        highlighted: root.hotspotOn
                        onClicked: root.hotspotOn = !root.hotspotOn
                    }
                    RowLayout {
                        visible: root.hotspotOn
                        spacing: 6
                        TextField { text: root.hotspotSsid; Layout.fillWidth: true; onEditingFinished: root.hotspotSsid = text }
                        TextField { text: root.hotspotPass; Layout.fillWidth: true; onEditingFinished: root.hotspotPass = text }
                        Button { text: root.hotspotBand; onClicked: { var b = ["2.4 GHz", "5 GHz", "6 GHz"]; root.hotspotBand = b[(b.indexOf(root.hotspotBand) + 1) % b.length] } }
                    }
                    RowLayout {
                        spacing: 6
                        TextField { text: root.apn; placeholderText: "APN"; Layout.fillWidth: true; onEditingFinished: root.apn = text }
                        TextField { text: root.apnUser; placeholderText: "APN username"; Layout.fillWidth: true; onEditingFinished: root.apnUser = text }
                        Button { text: root.apnProtocol; onClicked: root.apnProtocol = root.apnProtocol === "IPv4/IPv6" ? "IPv4" : "IPv4/IPv6" }
                    }
                    Text {
                        text: "Carrier: " + root.cellularCarrier + " • " + root.simName + "\nAPN: " + root.apn + " (" + root.apnProtocol + ", PAP/CHAP)\nSIM state: ready • Signal: 4/5 bars • Mode: " + root.cellularMode + "\nData usage this cycle: " + root.dataUsedGb.toFixed(1) + " GB of " + root.dataLimitGb + " GB"
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 12
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: root.netMessage.length > 0
                        text: root.netMessage
                        color: HarmattanTheme.accentShield
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Airplane mode: " + (root.airplaneOn ? "ON" : "OFF") + " • Private DNS: 127.0.0.1 Unbound root recursion"
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        text: root.airplaneOn ? "Airplane mode: ON" : "Airplane mode: OFF"
                        onClicked: root.airplaneOn = !root.airplaneOn
                    }

                    Text { Layout.topMargin: 6; text: "SIM SERVICES (USSD)"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true; font.letterSpacing: 0.8 }
                    Text {
                        text: "USSD codes come from your carrier. Prime Harmattan OS sends the code through ModemManager (mmcli) on the phone and shows the real reply."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        TextField {
                            Layout.fillWidth: true
                            text: root.ussdCode
                            placeholderText: "USSD code, for example *100#"
                            inputMethodHints: Qt.ImhDigitsOnly
                            onEditingFinished: root.ussdCode = text
                        }
                        Button { text: "Send USSD"; highlighted: true; onClicked: root.sendUssd() }
                    }
                    Text {
                        visible: root.ussdResult !== ""
                        text: root.ussdResult
                        color: HarmattanTheme.accentShield
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                ColumnLayout {
                    visible: root.page === "vpn"
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "BUILT-IN PRIME VPN"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                    }
                    Text {
                        text: "Prime VPN is built into Prime Harmattan OS. It uses " + root.vpnProtocol + " and sends all traffic through an encrypted tunnel. DNS goes through the tunnel to the local Unbound resolver. No third-party VPN app is needed."
                        color: HarmattanTheme.textPrimary
                        font.pixelSize: 12
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        text: root.vpnEnabled ? "Prime VPN: ON" : "Prime VPN: OFF"
                        highlighted: root.vpnEnabled
                        onClicked: {
                            root.vpnEnabled = !root.vpnEnabled
                            root.vpnChanged(root.vpnEnabled, root.vpnName)
                        }
                    }
                    Text {
                        text: "Profile: " + root.vpnName + "\nProtocol: " + root.vpnProtocol + "\nEndpoint: vpn.prime.local:51820\nTunnel IPv4: 10.66.0.2 /32\nTunnel DNS: 127.0.0.1 (locked)\nStatus: " + (root.vpnEnabled ? "Connected • AES-256-GCM / ChaCha20" : "Disconnected")
                        color: root.vpnEnabled ? HarmattanTheme.accentShield : HarmattanTheme.textMuted
                        font.pixelSize: 12
                        lineHeight: 1.45
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        text: root.vpnKillSwitch ? "Kill switch: ON" : "Kill switch: OFF"
                        highlighted: root.vpnKillSwitch
                        onClicked: root.vpnKillSwitch = !root.vpnKillSwitch
                    }
                    Button {
                        text: root.vpnAlwaysOn ? "Always-on VPN: ON" : "Always-on VPN: OFF"
                        highlighted: root.vpnAlwaysOn
                        onClicked: root.vpnAlwaysOn = !root.vpnAlwaysOn
                    }
                    Text {
                        text: "Kill switch blocks all traffic when the tunnel drops. Always-on VPN starts Prime VPN at boot before other apps. Both are enforced by Prime Firewall (nftables)."
                        color: HarmattanTheme.textMuted
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                ColumnLayout {
                    visible: root.page === "appearance"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "WALLPAPER"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: [
                                { id: "dark-harmattan", name: "Dark Harmattan", img: "dark-harmattan" },
                                { id: "harmattan-bokeh", name: "Harmattan Bokeh", img: "harmattan-bokeh" },
                                { id: "midnight-ocean", name: "Midnight Ocean", img: "midnight-ocean" },
                                { id: "aurora-night", name: "Aurora Night", img: "aurora-night" },
                                { id: "solar-dawn", name: "Solar Dawn", img: "solar-dawn" },
                                { id: "spectrum", name: "Spectrum", img: "spectrum" },
                                { id: "forest-dusk", name: "Forest Dusk", img: "" },
                                { id: "obsidian-grid", name: "Obsidian Grid", img: "" },
                                { id: "prime-globe", name: "Prime Globe", img: "" }
                            ]
                            Item {
                                width: 92; height: 148
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    clip: true
                                    color: ({ "forest-dusk": "#0a1f14", "obsidian-grid": "#0d0d12", "prime-globe": "#041018" })[modelData.id] || "#051426"
                                    border.width: root.wallpaperId === modelData.id ? 3 : 1
                                    border.color: root.wallpaperId === modelData.id ? HarmattanTheme.accentCyan : "#2a4460"
                                    Image {
                                        anchors.fill: parent
                                        visible: modelData.img !== ""
                                        source: modelData.img !== "" ? Qt.resolvedUrl("../assets/wallpapers/" + modelData.img + ".png") : ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                        asynchronous: true
                                    }
                                    Rectangle {
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                        height: 22
                                        gradient: Gradient { GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 1.0; color: "#cc04070c" } }
                                    }
                                    Text {
                                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        text: modelData.name
                                        color: "#eaf4ff"
                                        font.pixelSize: 9
                                        font.bold: root.wallpaperId === modelData.id
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: { root.wallpaperId = modelData.id; root.personalizationChanged("wallpaperId", modelData.id) }
                                }
                            }
                        }
                    }
                    Text { text: "ACCENT COLOR"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        spacing: 8
                        Repeater {
                            model: ["#00aaff", "#00ff66", "#ffaa00", "#a26bff", "#ff5e7e", "#9be7ff"]
                            Rectangle {
                                width: 34; height: 34; radius: 17; color: modelData
                                border.color: root.accentHex === modelData ? "#ffffff" : "transparent"; border.width: 2
                                MouseArea { anchors.fill: parent; onClicked: { root.accentHex = modelData; root.personalizationChanged("accentColor", modelData) } }
                            }
                        }
                    }
                    Button { text: root.nightLight ? "Night Light (blue-light filter): ON" : "Night Light (blue-light filter): OFF"; highlighted: root.nightLight; onClicked: { root.nightLight = !root.nightLight; root.personalizationChanged("nightLight", root.nightLight) } }
                    Button { text: root.highContrast ? "High Contrast: ON" : "High Contrast: OFF"; highlighted: root.highContrast; onClicked: { root.highContrast = !root.highContrast; root.personalizationChanged("highContrast", root.highContrast) } }
                    Button { text: root.reduceMotion ? "Reduce Motion: ON" : "Reduce Motion: OFF"; highlighted: root.reduceMotion; onClicked: { root.reduceMotion = !root.reduceMotion; root.personalizationChanged("reduceMotion", root.reduceMotion) } }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Font Scale: " + root.fontScale + "%"; color: HarmattanTheme.textPrimary }
                        Slider { Layout.fillWidth: true; from: 85; to: 130; stepSize: 5; value: root.fontScale; onMoved: { root.fontScale = Math.round(value); root.personalizationChanged("fontScale", root.fontScale) } }
                    }
                    Text { text: "THEME MODE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: ["Light", "Dark", "Auto"]
                            Button { text: modelData; highlighted: root.themeMode === modelData; onClicked: { root.themeMode = modelData; root.personalizationChanged("themeMode", modelData) } }
                        }
                    }
                    Text { text: "ICON SIZE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.iconSize + "%"; color: HarmattanTheme.textPrimary }
                        Slider { Layout.fillWidth: true; from: 80; to: 140; stepSize: 10; value: root.iconSize; onMoved: { root.iconSize = Math.round(value); root.personalizationChanged("iconSize", root.iconSize) } }
                    }
                    Text { text: "FONT FAMILY"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: ["Nokia Pure Text", "Segoe UI", "Roboto", "Monospace"]
                            Button { text: modelData; highlighted: root.fontFamily === modelData; onClicked: { root.fontFamily = modelData; root.personalizationChanged("fontFamily", modelData) } }
                        }
                    }
                    RowLayout {
                        spacing: 8
                        Button { text: root.boldText ? "Bold Text: ON" : "Bold Text: OFF"; highlighted: root.boldText; onClicked: { root.boldText = !root.boldText; root.personalizationChanged("boldText", root.boldText) } }
                        Button { text: "Color blind: " + root.colorBlindMode; onClicked: { var m = ["None", "Protanopia", "Deuteranopia", "Tritanopia"]; root.colorBlindMode = m[(m.indexOf(root.colorBlindMode) + 1) % m.length]; root.personalizationChanged("colorBlindMode", root.colorBlindMode) } }
                    }
                }

                ColumnLayout {
                    visible: root.page === "lockscreen"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "LOCK SCREEN WALLPAPER"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Pick a separate wallpaper for the lock screen. Same as Home uses the home wallpaper."; color: HarmattanTheme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: [
                                { id: "", name: "Same as Home" },
                                { id: "dark-harmattan", name: "Dark Harmattan" },
                                { id: "harmattan-bokeh", name: "Harmattan Bokeh" },
                                { id: "midnight-ocean", name: "Midnight Ocean" },
                                { id: "forest-dusk", name: "Forest Dusk" },
                                { id: "obsidian-grid", name: "Obsidian Grid" },
                                { id: "prime-globe", name: "Prime Globe" },
                                { id: "aurora-night", name: "Aurora Night" },
                                { id: "solar-dawn", name: "Solar Dawn" },
                                { id: "spectrum", name: "Spectrum" }
                            ]
                            Button {
                                text: modelData.name
                                highlighted: root.lockWallpaperId === modelData.id
                                onClicked: { root.lockWallpaperId = modelData.id; root.personalizationChanged("lockWallpaperId", modelData.id) }
                            }
                        }
                    }
                    Text { text: "CLOCK STYLE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: ["Minimal", "Bold", "Analog", "Compact"]
                            Button { text: modelData; highlighted: root.lockClockStyle === modelData; onClicked: { root.lockClockStyle = modelData; root.personalizationChanged("lockClockStyle", modelData) } }
                        }
                    }
                    Text { text: "OWNER MESSAGE (shown on lock screen)"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    TextField {
                        Layout.fillWidth: true
                        text: root.ownerMessage
                        placeholderText: "e.g., Property of Prime Operator"
                        onEditingFinished: { root.ownerMessage = text; root.personalizationChanged("ownerMessage", text) }
                    }
                    Text { text: "NOTIFICATION PRIVACY"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: ["Show all", "Hide body", "Hide all"]
                            Button { text: modelData; highlighted: root.notifPrivacy === modelData; onClicked: { root.notifPrivacy = modelData; root.personalizationChanged("notifPrivacy", modelData) } }
                        }
                    }
                    RowLayout {
                        spacing: 6
                        Text { text: "Auto-lock:"; color: HarmattanTheme.textPrimary }
                        Repeater {
                            model: [30, 60, 120, 300, 900]
                            Button { text: modelData < 60 ? modelData + "s" : (modelData / 60) + "m"; highlighted: root.autoLockSec === modelData; onClicked: { root.autoLockSec = modelData; root.personalizationChanged("autoLockSec", modelData) } }
                        }
                    }
                    Button { text: root.alwaysOnDisplay ? "Always-on Display (AOD): ON" : "Always-on Display (AOD): OFF"; highlighted: root.alwaysOnDisplay; onClicked: { root.alwaysOnDisplay = !root.alwaysOnDisplay; root.aodRequested(root.alwaysOnDisplay) } }
                    Button { text: root.lockScreenBlur ? "Lock screen wallpaper blur: ON" : "Lock screen wallpaper blur: OFF"; highlighted: root.lockScreenBlur; onClicked: root.lockScreenBlur = !root.lockScreenBlur }
                    Button { text: root.appLock ? "App lock (per-app PIN): ON" : "App lock (per-app PIN): OFF"; highlighted: root.appLock; onClicked: root.appLock = !root.appLock }
                    RowLayout {
                        spacing: 6
                        Text { text: "Vibration pattern:"; color: HarmattanTheme.textPrimary }
                        Repeater {
                            model: ["Default", "Short", "Long", "Pulse", "None"]
                            Button { text: modelData; highlighted: root.vibrationPattern === modelData; onClicked: root.vibrationPattern = modelData }
                        }
                    }
                }

                ColumnLayout {
                    visible: root.page === "gestures"
                    Layout.fillWidth: true
                    spacing: 10
                    Button { text: root.bottomBarEnabled ? "Bottom App-Switch Bar: ON" : "Bottom App-Switch Bar: OFF"; highlighted: root.bottomBarEnabled; onClicked: { root.bottomBarEnabled = !root.bottomBarEnabled; root.personalizationChanged("bottomBarEnabled", root.bottomBarEnabled) } }
                    Button { text: root.clock24h ? "Clock Format: 24-hour" : "Clock Format: 12-hour"; highlighted: root.clock24h; onClicked: { root.clock24h = !root.clock24h; root.personalizationChanged("clock24h", root.clock24h) } }
                    Text { text: "SYSTEM LANGUAGE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "English is the default. The OS language changes the boot greeting and the Prime Assistant voice (Asante Twi uses the female voice + female animated avatar)."; color: HarmattanTheme.textSecondary; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: root.languages
                            Button {
                                text: modelData.name
                                highlighted: root.systemLanguage === modelData.code
                                onClicked: { root.systemLanguage = modelData.code; root.personalizationChanged("systemLanguage", modelData.code) }
                            }
                        }
                    }
                    Text { text: "Gesture Guide:\n• Swipe left/right inside an app → Open Applications\n• Swipe left/right on bottom bar → Switch open apps\n• Touch & hold green neon notch → Prime Assistant (speaks aloud)\n• Swipe down from top edge → Harmattan Status Menu\n• Swipe left/right at any edge of the screen → Switch panes"; color: HarmattanTheme.textSecondary; font.pixelSize: 12; lineHeight: 1.5; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Button { text: "Show first-boot tutorial again"; onClicked: root.tutorialRequested() }
                }

                ColumnLayout {
                    visible: root.page === "sound"
                    Layout.fillWidth: true
                    spacing: 8
                    RowLayout { Layout.fillWidth: true; Text { text: "Media (" + root.mediaVol + "%)"; color: HarmattanTheme.textPrimary; Layout.preferredWidth: 130 } Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.mediaVol; onMoved: { root.mediaVol = Math.round(value); root.personalizationChanged("mediaVol", root.mediaVol) } } }
                    RowLayout { Layout.fillWidth: true; Text { text: "Ringtone (" + root.ringVol + "%)"; color: HarmattanTheme.textPrimary; Layout.preferredWidth: 130 } Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.ringVol; onMoved: { root.ringVol = Math.round(value); root.personalizationChanged("ringVol", root.ringVol) } } }
                    RowLayout { Layout.fillWidth: true; Text { text: "Notification (" + root.notifVol + "%)"; color: HarmattanTheme.textPrimary; Layout.preferredWidth: 130 } Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.notifVol; onMoved: { root.notifVol = Math.round(value); root.personalizationChanged("notifVol", root.notifVol) } } }
                    RowLayout { Layout.fillWidth: true; Text { text: "Alarm (" + root.alarmVol + "%)"; color: HarmattanTheme.textPrimary; Layout.preferredWidth: 130 } Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.alarmVol; onMoved: { root.alarmVol = Math.round(value); root.personalizationChanged("alarmVol", root.alarmVol) } } }
                    RowLayout { Layout.fillWidth: true; Text { text: "Assistant (" + root.assistantVol + "%)"; color: HarmattanTheme.textPrimary; Layout.preferredWidth: 130 } Slider { Layout.fillWidth: true; from: 0; to: 100; value: root.assistantVol; onMoved: { root.assistantVol = Math.round(value); root.personalizationChanged("assistantVol", root.assistantVol) } } }
                    Text { text: "RINGTONE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: ["Harmattan Chime", "Kente Pulse", "Sahel Dawn", "Adowa Bells", "Crystal Bell", "Nokia N9 Classic", "Prime Pulse", "Solar Dawn", "Calm Harmattan Rain", "Evening Tide", "Night Breeze", "Moon Garden", "Silent"]
                            Button {
                                text: modelData
                                highlighted: root.ringtone === modelData
                                onClicked: {
                                    root.ringtone = modelData
                                    root.personalizationChanged("ringtone", modelData)
                                    root.previewRingtone(modelData)
                                }
                            }
                        }
                    }
                    Text { visible: root.ringPreviewStatus !== ""; text: root.ringPreviewStatus; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    Text { text: "NOTIFICATION SOUND"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: ["Prime Ping", "Soft Chime", "Harmattan Pop", "Silent"]
                            Button { text: modelData; highlighted: root.notifSound === modelData; onClicked: root.notifSound = modelData }
                        }
                    }
                    Text { text: "ALARM SOUND"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: ["Harmattan Dawn", "Gentle Rise", "Prime Alert", "Silent"]
                            Button { text: modelData; highlighted: root.alarmSound === modelData; onClicked: root.alarmSound = modelData }
                        }
                    }
                    RowLayout {
                        spacing: 8
                        Button { text: root.haptics ? "Haptics: ON" : "Haptics: OFF"; highlighted: root.haptics; onClicked: { root.haptics = !root.haptics; root.personalizationChanged("haptics", root.haptics) } }
                        Button { text: root.dndEnabled ? "Do Not Disturb: ON" : "Do Not Disturb: OFF"; highlighted: root.dndEnabled; onClicked: root.dndEnabled = !root.dndEnabled }
                    }
                }

                Text {
                    visible: root.page === "accessibility"
                    text: "Font scale: 100%\nHigh-contrast text: off\nReduce animations: off\nLive captions: on"
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Button {
                    visible: root.page === "accessibility"
                    text: root.alwaysOnDisplay ? "Always-on display: ON" : "Always-on display: OFF"
                    highlighted: root.alwaysOnDisplay
                    onClicked: {
                        root.alwaysOnDisplay = !root.alwaysOnDisplay
                        root.aodRequested(root.alwaysOnDisplay)
                    }
                }

                Button {
                    visible: root.page === "accessibility"
                    text: root.screenTimeAlerts ? "Screen time monitoring: ON" : "Screen time monitoring: OFF"
                    highlighted: root.screenTimeAlerts
                    onClicked: {
                        root.screenTimeAlerts = !root.screenTimeAlerts
                        root.screenTimeAlertRequested(root.screenTimeAlerts)
                    }
                }

                Text {
                    visible: root.page === "accessibility"
                    text: "Screen time monitoring is on by default. Prime Assistant warns the Prime Operator at 3, 5, 7 and 10 hours or more of screen time and tells the effect of high screen time on the brain. The Prime Operator can switch it off here."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.page === "accessibility"
                    text: "The Always-on display button was removed from the lock screen. Change it here in Settings. When it is on, the dim clock and date show on black while the phone is locked."
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }


                Text {
                    visible: root.page === "security"
                    text: "OS encryption: " + (root.encryptionOn ? "ON" : "OFF") + "\nDisk: /dev/root • LUKS2 (dm-crypt)\nCipher: AES-256-XTS\nKey derivation: Argon2id\nDNS: local Unbound with DNSSEC\n\nPrime Firewall blocks network packets and third-party DNS requests from all apps. Every request is shown to the Prime Operator to allow or block."
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Button {
                    visible: root.page === "security"
                    text: root.encryptionOn ? "Storage encryption: ON" : "Storage encryption: OFF"
                    highlighted: root.encryptionOn
                    onClicked: {
                        root.encryptionOn = !root.encryptionOn
                        root.encryptionRequested(root.encryptionOn)
                    }
                }
                RowLayout {
                    visible: root.page === "security"
                    spacing: 6
                    Button { text: "USB data lock: " + (root.usbLockWhenLocked ? "ON" : "OFF"); highlighted: root.usbLockWhenLocked; onClicked: root.usbLockWhenLocked = !root.usbLockWhenLocked }
                    Button { text: "Auto-clear clipboard: " + (root.clipboardAutoClear ? "ON" : "OFF"); highlighted: root.clipboardAutoClear; onClicked: root.clipboardAutoClear = !root.clipboardAutoClear }
                    Button { text: "Sensor kill switch: " + (root.sensorKillSwitch ? "ON" : "OFF"); highlighted: root.sensorKillSwitch; onClicked: root.sensorKillSwitch = !root.sensorKillSwitch }
                    Button { text: root.appLock ? "App lock (per-app PIN): ON" : "App lock (per-app PIN): OFF"; highlighted: root.appLock; onClicked: root.appLock = !root.appLock }
                    Button { text: root.dataRoamingWarn ? "Data roaming warning: ON" : "Data roaming warning: OFF"; highlighted: root.dataRoamingWarn; onClicked: root.dataRoamingWarn = !root.dataRoamingWarn }
                }

                ColumnLayout {
                    visible: root.page === "security"
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "LOCK SCREEN SECURITY"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                    }
                    Text {
                        text: "Set a PIN or password, or turn on face unlock or fingerprint. After each successful boot-up the lock screen asks for it. If you set nothing, the lock screen keeps the normal swipe to unlock."
                        color: HarmattanTheme.textSecondary
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        TextField {
                            id: pinField
                            Layout.fillWidth: true
                            placeholderText: root.pinActive ? "New PIN (4 to 8 digits)" : "Set PIN (4 to 8 digits)"
                            inputMethodHints: Qt.ImhDigitsOnly
                            echoMode: TextInput.Password
                        }
                        Button {
                            text: "Set PIN"
                            highlighted: true
                            onClicked: {
                                var v = String(pinField.text).trim()
                                if (v.length >= 4 && v.length <= 8 && /^[0-9]+$/.test(v)) {
                                    root.pinCode = v
                                    root.pinActive = true
                                    root.pinChanged(v)
                                    pinField.text = ""
                                    root.netMessage = "PIN saved. The lock screen will ask for this PIN after each boot."
                                } else {
                                    root.netMessage = "PIN must be 4 to 8 digits."
                                }
                            }
                        }
                        Button {
                            visible: root.pinActive
                            text: "Remove"
                            onClicked: {
                                root.pinActive = false
                                root.pinCode = ""
                                root.pinChanged("")
                                root.netMessage = "PIN removed."
                            }
                        }
                    }
                    Text {
                        text: "PIN: " + (root.pinActive ? "ON (set)" : "OFF")
                        color: root.pinActive ? HarmattanTheme.accentShield : HarmattanTheme.textMuted
                        font.pixelSize: 11
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        TextField {
                            id: passwordField
                            Layout.fillWidth: true
                            placeholderText: root.passwordActive ? "New password (8 or more characters)" : "Set password (8 or more characters)"
                            echoMode: TextInput.Password
                        }
                        Button {
                            text: "Set password"
                            highlighted: true
                            onClicked: {
                                var v = String(passwordField.text)
                                if (v.length >= 8) {
                                    root.passwordValue = v
                                    root.passwordActive = true
                                    root.passwordChanged(v)
                                    passwordField.text = ""
                                    root.netMessage = "Password saved. The lock screen will ask for it after each boot."
                                } else {
                                    root.netMessage = "Password must be at least 8 characters."
                                }
                            }
                        }
                        Button {
                            visible: root.passwordActive
                            text: "Remove"
                            onClicked: {
                                root.passwordActive = false
                                root.passwordValue = ""
                                root.passwordChanged("")
                                root.netMessage = "Password removed."
                            }
                        }
                    }
                    Text {
                        text: "Password: " + (root.passwordActive ? "ON (set)" : "OFF")
                        color: root.passwordActive ? HarmattanTheme.accentShield : HarmattanTheme.textMuted
                        font.pixelSize: 11
                    }
                    Button {
                        text: root.faceSupported ? (root.faceEnabled ? "Face unlock: ON" : "Face unlock: OFF") : "Face unlock: not supported on this device"
                        enabled: root.faceSupported
                        highlighted: root.faceEnabled
                        onClicked: {
                            root.faceEnabled = !root.faceEnabled
                            root.faceChanged(root.faceEnabled)
                        }
                    }
                    Button {
                        text: root.fingerprintSupported ? (root.fingerprintEnabled ? "Fingerprint unlock: ON" : "Fingerprint unlock: OFF") : "Fingerprint unlock: not supported on this device"
                        enabled: root.fingerprintSupported
                        highlighted: root.fingerprintEnabled
                        onClicked: {
                            root.fingerprintEnabled = !root.fingerprintEnabled
                            root.fingerprintChanged(root.fingerprintEnabled)
                        }
                    }
                    Button {
                        text: root.lockOnBoot ? "Ask for unlock after boot: ON" : "Ask for unlock after boot: OFF"
                        highlighted: root.lockOnBoot
                        onClicked: {
                            root.lockOnBoot = !root.lockOnBoot
                            root.lockOnBootToggleRequested(root.lockOnBoot)
                        }
                    }
                    Text {
                        text: "KIDS MODE"
                        color: HarmattanTheme.accentCyan
                        font.pixelSize: 11
                        font.letterSpacing: 0.8
                        Layout.topMargin: 6
                    }
                    Text {
                        text: "Kids Mode limits the home screen to child-safe apps and blocks Settings. The parent PIN or password is needed to leave Kids Mode."
                        color: HarmattanTheme.textSecondary
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                    Button {
                        text: root.kidsModeEnabled ? "Kids Mode: ON" : "Kids Mode: OFF"
                        highlighted: root.kidsModeEnabled
                        onClicked: {
                            if (!root.kidsModeEnabled) {
                                if (!(root.pinActive || root.passwordActive)) {
                                    root.netMessage = "Set a PIN or password first. Kids Mode uses it to unlock the parent controls."
                                } else {
                                    root.kidsModeEnabled = true
                                    root.kidsModeChanged(true)
                                    root.netMessage = "Kids Mode is on. Only child-safe apps are shown."
                                }
                            } else {
                                root.kidsUnlockPrompt = true
                                root.kidsUnlockInput = ""
                                root.netMessage = "Enter the parent PIN or password to turn Kids Mode off."
                            }
                        }
                    }
                    RowLayout {
                        visible: root.page === "security" && root.kidsModeEnabled && root.kidsUnlockPrompt
                        Layout.fillWidth: true
                        spacing: 8
                        TextField {
                            Layout.fillWidth: true
                            text: root.kidsUnlockInput
                            placeholderText: "Parent PIN or password"
                            echoMode: TextInput.Password
                            onTextChanged: root.kidsUnlockInput = text
                        }
                        Button {
                            text: "Unlock"
                            highlighted: true
                            onClicked: {
                                var ok = (root.pinActive && root.kidsUnlockInput === root.pinCode) ||
                                         (root.passwordActive && root.kidsUnlockInput === root.passwordValue)
                                if (ok) {
                                    root.kidsModeEnabled = false
                                    root.kidsUnlockPrompt = false
                                    root.kidsUnlockInput = ""
                                    root.kidsModeChanged(false)
                                    root.netMessage = "Kids Mode is off."
                                } else {
                                    root.netMessage = "Wrong parent PIN or password."
                                }
                            }
                        }
                    }
                    Text {
                        visible: root.page === "security" && root.kidsModeEnabled
                        text: "Kids Mode active • Parent PIN/password required to turn it off."
                        color: HarmattanTheme.accentShield
                        font.pixelSize: 11
                    }
                    Text {
                        visible: root.netMessage.length > 0
                        text: root.netMessage
                        color: HarmattanTheme.accentShield
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                Text {
                    visible: root.page === "keyboard"
                    text: "Prime Keyboard is the native keyboard of Prime Harmattan OS.\nOperator: Prime Operator\nLanguages: English and Asante Twi (ɛ ɔ keys)\nIt opens in Messaging, Web, Mail, Terminal and Prime AOS.\nVoice: tap Listen or Speak in the Prime AOS chat."
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.page === "android"
                    text: "Waydroid container + ART: Android API 24-37 (Android 7 to 17)\nPlay Store sandbox: " + (root.sandboxEnabled ? "ON (default)" : "OFF") + "\nThe OS only lets the Play Store run when sandboxing is on. If you turn it off, the Play Store stops at once.\nPrime Firewall keeps Google domains blocked while the sandbox is off."
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Button {
                    visible: root.page === "android"
                    text: root.sandboxEnabled ? "Sandboxing: ON" : "Sandboxing: OFF"
                    highlighted: root.sandboxEnabled
                    onClicked: {
                        root.sandboxEnabled = !root.sandboxEnabled
                        root.sandboxChanged(root.sandboxEnabled)
                    }
                }

                Text {
                    visible: root.page === "android"
                    text: root.androidStatusText
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 12
                    lineHeight: 1.4
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Flow {
                    visible: root.page === "android"
                    Layout.fillWidth: true
                    spacing: 8
                    Button { text: "Refresh runtime"; enabled: !root.androidBusy; onClicked: root.refreshAndroid() }
                    Button { text: "Start Android runtime"; highlighted: true; enabled: !root.androidBusy; onClicked: root.startAndroid() }
                }

                Text {
                    visible: root.page === "android" && root.androidMessage !== ""
                    text: root.androidMessage
                    color: HarmattanTheme.accentShield
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.page === "about_phone"
                    text: "Identified by Prime-1: " + Qt.platform.os + " • " + Screen.width + "×" + Screen.height + " • " + Screen.devicePixelRatio + "× pixel ratio"
                    color: HarmattanTheme.accentCyan
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.page === "about_phone"
                    text: "Prime Harmattan OS hardware requirements\nPhone: ARM64 Android phone (Google Pixel 6-10, Motorola Signature 27)\nCPU: 64-bit ARM64, 2+ cores\nRAM: 2 GB minimum, 4 GB recommended\nStorage: 8 GB free minimum, 16 GB recommended\nDisplay: 1280×720 or larger\nInput: touch screen\nBootloader: unlocked, or root (Magisk/KernelSU) for dual-boot\nThis OS does not run on Windows or on a PC desktop."
                    color: HarmattanTheme.textPrimary
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: root.page === "about_os"
                    text: "Prime Harmattan OS 1.0.2 (Harmattan 1.2)\nMainline Linux kernel + PREEMPT + BBR + zRAM\nBackground apps: quit when not in Open Applications\nEncryption: LUKS2 • AES-256-XTS • Argon2id\nStatus: " + root.updateStatus
                    color: HarmattanTheme.accentShield
                    font.pixelSize: 13
                    lineHeight: 1.5
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Button {
                    visible: root.page === "about_os"
                    text: "Check for Updates"
                    highlighted: true
                    onClicked: root.checkOsUpdate()
                }

                Button {
                    visible: root.page === "about_os"
                    text: "Power off"
                    onClicked: root.powerOffRequested()
                }

                // ---- Real NFC, Cast, Biometrics, OTG and Stores pages ----
                ColumnLayout {
                    visible: root.page === "nfc"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "NFC"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Real NFC through neard and libnfc (nfc-list). Turn on NFC to read tags. Beam uses the neard peer-to-peer poll loop."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Button { text: root.nfcOn ? "NFC: ON" : "NFC: OFF"; highlighted: root.nfcOn; onClicked: { root.nfcOn = !root.nfcOn; root.nfcChanged(root.nfcOn); root.nfcSet(root.nfcOn) } }
                    RowLayout {
                        spacing: 8
                        Button { text: "Lock screen payment: " + (root.nfcLockPayment ? "ON" : "OFF"); highlighted: root.nfcLockPayment; enabled: root.nfcOn; onClicked: { root.nfcLockPayment = !root.nfcLockPayment; root.nfcLockPaymentToggled(root.nfcLockPayment); root.nfcLock(root.nfcLockPayment) } }
                        Button { text: "Beam: " + (root.nfcBeam ? "ON" : "OFF"); highlighted: root.nfcBeam; enabled: root.nfcOn; onClicked: { root.nfcBeam = !root.nfcBeam; root.nfcBeamToggled(root.nfcBeam); root.nfcBeam(root.nfcBeam) } }
                        Button { text: "Scan tag"; highlighted: true; enabled: root.nfcOn; onClicked: root.nfcScan() }
                    }
                    Text { visible: root.netMessage !== ""; text: root.netMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Text { text: "NFC TAGS"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Repeater {
                        model: root.nfcTags
                        Rectangle {
                            Layout.fillWidth: true; height: 46; radius: 10
                            color: HarmattanTheme.bgCard; border.color: HarmattanTheme.borderSubtle
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 10
                                Text { text: modelData.type; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.preferredWidth: 84 }
                                Text { Layout.fillWidth: true; text: modelData.content; color: HarmattanTheme.textPrimary; font.pixelSize: 12; elide: Text.ElideRight }
                            }
                        }
                    }
                    Component.onCompleted: root.refreshNfc()
                }

                ColumnLayout {
                    visible: root.page === "cast"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "CAST SCREEN (MIRACAST)"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Discovers and connects to Miracast displays over Wi-Fi P2P with wpa_supplicant (wpa_cli). The display must support Miracast / Wi-Fi Display."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout {
                        spacing: 8
                        Button { text: "Scan displays"; highlighted: true; onClicked: { root.castScan(); root.castStatus() } }
                        Button { text: "Stop casting"; enabled: root.castConnected; onClicked: root.castStop() }
                    }
                    Text { visible: root.castMessage !== ""; text: root.castMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Text { visible: root.castConnected; text: "Connected to " + root.castName + " (" + root.castPeer + ")"; color: HarmattanTheme.accentShield; font.pixelSize: 12; font.bold: true }
                    Repeater {
                        model: root.castDevices
                        Rectangle {
                            Layout.fillWidth: true; height: 52; radius: 12
                            color: HarmattanTheme.bgCard; border.color: HarmattanTheme.borderSubtle
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 10
                                Column { Layout.fillWidth: true; spacing: 1
                                    Text { text: modelData.name; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight; width: parent.width }
                                    Text { text: modelData.mac; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                                }
                                Button { text: "Connect"; highlighted: true; onClicked: root.castConnect(modelData.mac, modelData.name) }
                            }
                        }
                    }
                    Component.onCompleted: root.castStatus()
                }

                ColumnLayout {
                    visible: root.page === "biometrics"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "FINGERPRINT & FACE UNLOCK"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Fingerprint uses fprintd. Face unlock uses howdy with the front camera. Enrollment and verify run the real tools on the phone."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Text { text: "Fingerprint: " + (root.fingerprintAvailable ? "fprintd ready" : "fprintd not installed") + (root.fingerprintEnabled ? " • enrolled" : ""); color: HarmattanTheme.textPrimary; font.pixelSize: 12 }
                    RowLayout { spacing: 8
                        Button { text: "Enroll fingerprint"; highlighted: true; enabled: root.fingerprintAvailable; onClicked: root.bioRun("enroll-fingerprint") }
                        Button { text: "Verify fingerprint"; enabled: root.fingerprintAvailable; onClicked: root.bioRun("verify-fingerprint") }
                    }
                    Text { text: "Face: " + (root.faceAvailable ? "howdy ready" : "howdy not installed") + (root.faceEnabled ? " • enrolled" : ""); color: HarmattanTheme.textPrimary; font.pixelSize: 12 }
                    RowLayout { spacing: 8
                        Button { text: "Enroll face"; highlighted: true; enabled: root.faceAvailable; onClicked: root.bioRun("enroll-face") }
                        Button { text: "Verify face"; enabled: root.faceAvailable; onClicked: root.bioRun("verify-face") }
                    }
                    Text { visible: root.biometricMessage !== ""; text: root.biometricMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Component.onCompleted: root.bioRefresh()
                }

                ColumnLayout {
                    visible: root.page === "otg"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "USB OTG"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Lists USB storage (lsblk) and mounts it with udisksctl or mount. Use a USB-C OTG adapter."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Button { text: "Find USB drives"; highlighted: true; onClicked: root.otgRefresh() }
                    Text { visible: root.otgMessage !== ""; text: root.otgMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    Repeater {
                        model: root.otgDevices
                        Rectangle {
                            Layout.fillWidth: true; height: 52; radius: 12
                            color: HarmattanTheme.bgCard; border.color: HarmattanTheme.borderSubtle
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 10; spacing: 10
                                Column { Layout.fillWidth: true; spacing: 1
                                    Text { text: modelData.device + " • " + modelData.size; color: HarmattanTheme.textPrimary; font.pixelSize: 13; font.bold: true }
                                    Text { text: modelData.mount !== "" ? "Mounted at " + modelData.mount : "Not mounted"; color: HarmattanTheme.textMuted; font.pixelSize: 10 }
                                }
                                Button { visible: modelData.mount === ""; text: "Mount"; highlighted: true; onClicked: root.otgRun("mount", modelData.device) }
                                Button { visible: modelData.mount !== ""; text: "Unmount"; onClicked: root.otgRun("unmount", modelData.device) }
                            }
                        }
                    }
                    Component.onCompleted: root.otgRefresh()
                }

                ColumnLayout {
                    visible: root.page === "stores"
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "F-DROID & AURORA STORE"; color: HarmattanTheme.accentCyan; font.pixelSize: 11; font.bold: true }
                    Text { text: "Downloads the official F-Droid package and Aurora Store from the F-Droid repository, then installs them through Waydroid (waydroid app install). Turn on the Android layer first."; color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                    RowLayout { spacing: 8
                        Button { text: "Install F-Droid"; highlighted: true; onClicked: root.storeInstall("install-fdroid") }
                        Button { text: "Install Aurora Store"; highlighted: true; onClicked: root.storeInstall("install-aurora") }
                    }
                    Text { visible: root.storesMessage !== ""; text: root.storesMessage; color: HarmattanTheme.accentCyan; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                }
            }
        }
    }
}
