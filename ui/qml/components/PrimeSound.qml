import QtQuick

// Small sound helper for the QML shell (Qt 6 MediaPlayer + AudioOutput).
// QtMultimedia is loaded at runtime, so the shell still starts on systems
// without the QtMultimedia QML plugin. Audio plays when the plugin is present.
Item {
    id: root
    property string source: ""
    property real volume: 0.5
    property var player: null
    property bool failed: false

    function ensure() {
        if (player || failed) return
        try {
            player = Qt.createQmlObject('import QtQuick; import QtMultimedia; Item { property alias source: player.source; property alias volume: out.volume; MediaPlayer { id: player; audioOutput: AudioOutput { id: out } } }', root, "PrimeSound")
        } catch (e) {
            failed = true
            player = null
            console.log("PrimeSound: QtMultimedia is not available: " + e)
        }
        if (!player) failed = true
    }

    function play() {
        if (!source) return
        ensure()
        if (!player) return
        try {
            player.source = root.source
            player.volume = root.volume
            player.play()
        } catch (e) {
            console.log("PrimeSound: cannot play " + root.source + ": " + e)
        }
    }

    function stop() {
        if (!player) return
        try { player.stop() } catch (e) {}
    }
}
