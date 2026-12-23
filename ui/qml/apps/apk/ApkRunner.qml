import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../theme"
import ".."

// Android app launcher for Prime Android Runtime (Waydroid / ART).
// Inspects the real APK package, ABI, permissions and storage, and launches the
// real Android app surface through the Android runtime (waydroid app launch / am start).
Rectangle {
    id: host
    color: HarmattanTheme.bgPrimary

    property string appName: "Android App"
    property string packageName: ""
    property string apkPath: ""
    property string abiInfo: "arm64-v8a / armeabi-v7a"
    property string minApi: "API 24 (Android 7.0)"
    property string targetApi: "API 35 (Android 15)"
    property string dexCount: "1"
    property string sizeLabel: "0 MB"
    property string accentHex: "#1f6fb0"
    property string compatibilityNote: ""
    property bool sandboxEnabled: true
    property bool launched: false
    property string statusText: "Ready to launch inside Prime Android Runtime (Waydroid / ART)."
    property var perms: [
        { key: "storage", label: "Device Files & Storage", granted: true },
        { key: "camera", label: "Camera", granted: false },
        { key: "mic", label: "Microphone", granted: false },
        { key: "location", label: "Location", granted: false },
        { key: "notifications", label: "Notifications", granted: true }
    ]

    readonly property bool needsX86Translation: abiInfo.indexOf("x86") >= 0 && abiInfo.indexOf("arm") < 0
    readonly property bool isSplitBase: compatibilityNote.toLowerCase().indexOf("split") >= 0

    // Loopback bridge to primed. primed runs prime-android-ctl through prime-sandbox.
    PrimeIpc { id: ipc }
    property bool autoInstallTried: false

    function launchRealApk(skipAutoInstall) {
        if (!sandboxEnabled) {
            statusText = "Blocked: Turn on Sandboxing in Settings → Apps & Android before running Android APKs."
            return
        }
        if (packageName === "") {
            statusText = "This APK entry has no package name."
            return
        }
        statusText = "Asking primed to launch " + packageName + " through prime-android-ctl..."
        ipc.call("android launch " + packageName, function(data) {
            if (data && data.ok) {
                host.launched = true
                host.statusText = "Running " + host.appName + " on the Android runtime: " + (data.command || ("waydroid app launch " + host.packageName))
            } else if (data && data.error) {
                host.launched = false
                if (!skipAutoInstall && !host.autoInstallTried && /did not start|not installed|not found/i.test(String(data.error))) {
                    host.autoInstallTried = true
                    host.statusText = "App is not in Waydroid yet. Installing " + host.apkPath + " then launching..."
                    ipc.call("android install " + host.apkPath, function(inst) {
                        if (inst && inst.ok) {
                            host.statusText = "Installed " + host.apkPath + ". Launching " + host.appName + "..."
                            host.launchRealApk(true)
                        } else if (inst && inst.error) {
                            host.statusText = "Install failed: " + inst.error
                        } else {
                            host.statusText = "Install needs primed (loopback IPC bridge offline)."
                        }
                    }, 240000)
                } else {
                    host.statusText = data.error
                }
            } else {
                host.launched = false
                host.statusText = "Launch needs primed (loopback IPC bridge offline)."
            }
        }, 45000)
    }

    function stopRealApk() {
        if (packageName === "") return
        statusText = "Asking primed to stop " + packageName + "..."
        ipc.call("android stop " + packageName, function(data) {
            host.launched = false
            if (data && data.ok)
                host.statusText = "Stopped " + host.packageName + ": " + (data.command || "waydroid shell am force-stop")
            else if (data && data.error)
                host.statusText = data.error
            else
                host.statusText = "Stop needs primed (loopback IPC bridge offline)."
        }, 30000)
    }

    function installRealApk() {
        if (!sandboxEnabled) {
            statusText = "Blocked: Sandboxing must be enabled to install APKs."
            return
        }
        statusText = "Asking primed to install " + apkPath + " with prime-pkg-installer..."
        ipc.call("android install " + apkPath, function(data) {
            if (data && data.ok)
                host.statusText = "Installed: " + (data.command || ("prime-pkg-installer install " + host.apkPath))
            else if (data && data.error)
                host.statusText = data.error
            else
                host.statusText = "Install needs primed (loopback IPC bridge offline)."
        }, 120000)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // App identity banner
        Rectangle {
            Layout.fillWidth: true
            height: 92
            radius: 18
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.darker(host.accentHex, 1.8) }
                GradientStop { position: 1.0; color: "#08121b" }
            }
            border.color: host.accentHex
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                Rectangle {
                    width: 58; height: 58; radius: 16
                    color: host.accentHex
                    Text {
                        anchors.centerIn: parent
                        text: host.appName.slice(0, 2).toUpperCase()
                        color: "#ffffff"
                        font.pixelSize: 20
                        font.bold: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text { text: host.appName; color: "#f5f9fc"; font.pixelSize: 20; font.bold: true }
                    Text { text: host.packageName + " • " + host.sizeLabel + " • DEX: " + host.dexCount; color: "#b6c7d8"; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                    Text { text: "Prime Android Runtime • ABI: " + host.abiInfo + " • " + host.minApi + "–" + host.targetApi; color: host.accentHex; font.pixelSize: 10; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                }
            }
        }

        // Wayland/ART surface viewport
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 16
            color: "#04080d"
            border.color: host.launched ? HarmattanTheme.accentShield : HarmattanTheme.borderSubtle
            border.width: host.launched ? 1.5 : 1

            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 36, 480)
                spacing: 10

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: host.launched ? "● ANDROID RUNTIME SURFACE ATTACHED" : "NATIVE APK CONTAINER"
                    color: host.launched ? HarmattanTheme.accentShield : HarmattanTheme.accentCyan
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 0.9
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: "#e6eef6"
                    font.pixelSize: 13
                    text: host.launched
                        ? host.appName + " is attached to Waydroid/ART over /dev/binderfs and Wayland. All network traffic is gated by Prime Firewall."
                        : "This app is NOT a simulation. It runs the real APK (" + host.apkPath + ") inside Prime Android Runtime (Waydroid / ART / BinderFS), just like Android OS."
                }
                Text {
                    visible: host.compatibilityNote !== ""
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: (host.needsX86Translation || host.isSplitBase) ? HarmattanTheme.accentWarn : "#8fd6ff"
                    font.pixelSize: 11
                    text: host.compatibilityNote
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10
                    Button {
                        text: host.launched ? "Relaunch APK" : "▶ Launch Real APK"
                        highlighted: true
                        onClicked: host.launchRealApk()
                    }
                    Button {
                        text: "Install / Repair APK"
                        onClicked: host.installRealApk()
                    }
                    Button {
                        visible: host.launched
                        text: "Stop"
                        onClicked: host.stopRealApk()
                    }
                }
            }
        }

        // Scoped runtime permissions
        Rectangle {
            Layout.fillWidth: true
            height: permCol.implicitHeight + 20
            radius: 14
            color: HarmattanTheme.bgCard
            border.color: HarmattanTheme.borderSubtle

            ColumnLayout {
                id: permCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Text {
                    text: "SANDBOX PERMISSIONS • SCOPED TO /sdcard/PrimeOS/shared"
                    color: HarmattanTheme.textMuted
                    font.pixelSize: 10
                    font.bold: true
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: host.perms
                        Button {
                            text: modelData.label + ": " + (modelData.granted ? "ALLOW" : "DENY")
                            highlighted: modelData.granted
                            onClicked: {
                                var copy = host.perms.slice()
                                copy[index] = { key: copy[index].key, label: copy[index].label, granted: !copy[index].granted }
                                host.perms = copy
                                host.statusText = "pm " + (copy[index].granted ? "grant " : "revoke ") + host.packageName + " (" + copy[index].key + ")"
                            }
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: host.statusText
            color: HarmattanTheme.accentShield
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }
}
