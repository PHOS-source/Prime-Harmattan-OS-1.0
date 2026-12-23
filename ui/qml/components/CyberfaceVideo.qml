import QtQuick
import QtMultimedia

// Optional talking-head video for the Prime Assistant cyberface.
// Loaded only when a cyberface-*.mp4/webm asset exists.
Video {
    id: vid
    anchors.fill: parent
    fillMode: VideoOutput.PreserveAspectCrop
    muted: true
    loops: MediaPlayer.Infinite
    autoPlay: false
}
