import QtQuick
import QtMultimedia

// Prime Mic: real microphone capture for Prime Assistant on the phone.
// Opens the default microphone with QtMultimedia, records the operator voice to
// a small audio file and emits recorded(path) when the operator stops talking.
Item {
    id: mic
    visible: false
    width: 0
    height: 0

    property bool active: false
    property int inputCount: 0
    property string inputName: ""
    property string status: "idle"
    property string errorText: ""
    readonly property string outputPath: "file:///tmp/prime-operator-voice.wav"

    signal recorded(string path)
    signal failed(string message)

    MediaDevices {
        id: devices
        onAudioInputsChanged: {
            mic.inputCount = devices.audioInputs.length
            mic.inputName = devices.audioInputs.length > 0 ? devices.defaultAudioInput.description : ""
        }
    }

    CaptureSession {
        id: captureSession
        audioInput: AudioInput {
            id: audioInput
            muted: !mic.active
        }
        recorder: MediaRecorder {
            id: recorder
            outputLocation: mic.outputPath
            onRecorderStateChanged: {
                if (recorder.recorderState === MediaRecorder.StoppedState && mic.active) {
                    mic.active = false
                    mic.status = "recorded"
                    mic.recorded(mic.outputPath)
                }
            }
            onErrorOccurred: function(error, errorString) {
                mic.active = false
                mic.status = "error"
                mic.errorText = String(errorString || "Microphone capture failed.")
                mic.failed(mic.errorText)
            }
        }
    }

    Component.onCompleted: {
        inputCount = devices.audioInputs.length
        inputName = devices.audioInputs.length > 0 ? devices.defaultAudioInput.description : ""
    }

    function start() {
        errorText = ""
        if (devices.audioInputs.length === 0) {
            status = "error"
            errorText = "No microphone found on this device."
            failed(errorText)
            return false
        }
        active = true
        status = "listening"
        recorder.record()
        // Safety stop after 15 seconds so the microphone never stays open.
        safetyTimer.restart()
        return true
    }

    function stop() {
        safetyTimer.stop()
        if (!active) return
        status = "processing"
        recorder.stop()
    }

    Timer {
        id: safetyTimer
        interval: 15000
        repeat: false
        onTriggered: mic.stop()
    }
}
