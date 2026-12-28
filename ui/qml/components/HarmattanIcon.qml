import QtQuick
import "../theme"

// Renders MeeGo Harmattan 1.2 Squircle Pebble Icons with vector artwork on Canvas
Item {
    id: root
    property string appId: "phone"
    property color baseColor: "#38a832"
    width: 68
    height: 68

    Rectangle {
        id: squircle
        anchors.fill: parent
        radius: HarmattanTheme.squircleRadius
        color: root.baseColor
        border.color: "#ffffff40"
        border.width: 1

        // N9 glossy top highlight crescent
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: parent.height * 0.48
            radius: HarmattanTheme.squircleRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#40ffffff" }
                GradientStop { position: 1.0; color: "#05ffffff" }
            }
        }

        Canvas {
            id: iconCanvas
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width, h = height
                ctx.strokeStyle = "#ffffff"
                ctx.fillStyle = "#ffffff"
                ctx.lineWidth = 2.6
                ctx.lineCap = "round"
                ctx.lineJoin = "round"

                if (root.appId === "phone") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.32, h*0.28)
                    ctx.quadraticCurveTo(w*0.28, h*0.56, w*0.58, h*0.72)
                    ctx.lineTo(w*0.70, h*0.64)
                    ctx.lineTo(w*0.62, h*0.54)
                    ctx.lineTo(w*0.54, h*0.58)
                    ctx.quadraticCurveTo(w*0.42, h*0.50, w*0.40, h*0.38)
                    ctx.lineTo(w*0.46, h*0.32)
                    ctx.closePath()
                    ctx.fill()
                } else if (root.appId === "messages") {
                    ctx.beginPath()
                    ctx.roundedRect(w*0.22, h*0.26, w*0.56, h*0.38, 8, 8)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.moveTo(w*0.34, h*0.63)
                    ctx.lineTo(w*0.30, h*0.76)
                    ctx.lineTo(w*0.46, h*0.63)
                    ctx.fill()
                } else if (root.appId === "contacts") {
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.36, w*0.13, 0, Math.PI*2)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.74, w*0.24, Math.PI, 0)
                    ctx.fill()
                } else if (root.appId === "browser") {
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.26, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(w*0.24, h*0.5); ctx.lineTo(w*0.76, h*0.5)
                    ctx.moveTo(w*0.5, h*0.24); ctx.lineTo(w*0.5, h*0.76)
                    ctx.stroke()
                } else if (root.appId === "camera") {
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.24, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.fillStyle = "#00b4ff"
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.12, 0, Math.PI*2)
                    ctx.fill()
                } else if (root.appId === "clock") {
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.26, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(w*0.5, h*0.5); ctx.lineTo(w*0.5, h*0.34)
                    ctx.moveTo(w*0.5, h*0.5); ctx.lineTo(w*0.64, h*0.5)
                    ctx.stroke()
                } else if (root.appId === "firewall") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.5, h*0.22)
                    ctx.lineTo(w*0.74, h*0.32)
                    ctx.lineTo(w*0.70, h*0.58)
                    ctx.lineTo(w*0.5, h*0.78)
                    ctx.lineTo(w*0.30, h*0.58)
                    ctx.lineTo(w*0.26, h*0.32)
                    ctx.closePath()
                    ctx.stroke()
                } else if (root.appId === "files") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.22, h*0.32); ctx.lineTo(w*0.42, h*0.32)
                    ctx.lineTo(w*0.48, h*0.38); ctx.lineTo(w*0.78, h*0.38)
                    ctx.lineTo(w*0.78, h*0.70); ctx.lineTo(w*0.22, h*0.70)
                    ctx.closePath()
                    ctx.fill()
                } else if (root.appId === "calendar") {
                    // Calendar icon shows today's day number.
                    ctx.fillStyle = "#d93626"
                    ctx.fillRect(w*0.16, h*0.16, w*0.68, h*0.20)
                    ctx.fillStyle = "#1b2430"
                    ctx.font = "bold " + Math.round(h * 0.40) + "px sans-serif"
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    ctx.fillText(String(new Date().getDate()), w*0.5, h*0.64)
                } else if (root.appId === "playstore") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.32, h*0.24); ctx.lineTo(w*0.74, h*0.50); ctx.lineTo(w*0.32, h*0.76)
                    ctx.closePath(); ctx.fill()
                } else if (root.appId === "aos") {
                    // Neural network: three nodes joined by links
                    ctx.strokeStyle = "#ffffff"
                    ctx.beginPath()
                    ctx.arc(w*0.50, h*0.26, w*0.09, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(w*0.27, h*0.70, w*0.09, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(w*0.73, h*0.70, w*0.09, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(w*0.50, h*0.35); ctx.lineTo(w*0.32, h*0.61)
                    ctx.moveTo(w*0.50, h*0.35); ctx.lineTo(w*0.68, h*0.61)
                    ctx.moveTo(w*0.36, h*0.70); ctx.lineTo(w*0.64, h*0.70)
                    ctx.stroke()
                    ctx.fillStyle = "#ffffff"
                    ctx.beginPath()
                    ctx.arc(w*0.50, h*0.48, w*0.055, 0, Math.PI*2)
                    ctx.fill()
                } else if (root.appId === "mail") {
                    ctx.strokeRect(w*0.24, h*0.32, w*0.52, h*0.36)
                    ctx.beginPath()
                    ctx.moveTo(w*0.24, h*0.34); ctx.lineTo(w*0.50, h*0.54); ctx.lineTo(w*0.76, h*0.34)
                    ctx.stroke()
                } else if (root.appId === "maps") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.50, h*0.24)
                    ctx.quadraticCurveTo(w*0.72, h*0.44, w*0.50, h*0.76)
                    ctx.quadraticCurveTo(w*0.28, h*0.44, w*0.50, h*0.24)
                    ctx.closePath()
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(w*0.50, h*0.42, w*0.07, 0, Math.PI*2)
                    ctx.fill()
                } else if (root.appId === "tasks") {
                    ctx.beginPath()
                    ctx.moveTo(w*0.26, h*0.36); ctx.lineTo(w*0.34, h*0.44); ctx.lineTo(w*0.46, h*0.28)
                    ctx.moveTo(w*0.26, h*0.62); ctx.lineTo(w*0.34, h*0.70); ctx.lineTo(w*0.46, h*0.54)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(w*0.55, h*0.36); ctx.lineTo(w*0.74, h*0.36)
                    ctx.moveTo(w*0.55, h*0.62); ctx.lineTo(w*0.74, h*0.62)
                    ctx.stroke()
                } else if (root.appId === "gservices") {
                    ctx.strokeStyle = "#1a73e8"
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.26, 0, Math.PI*2)
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(w*0.5, h*0.5); ctx.lineTo(w*0.72, h*0.5)
                    ctx.moveTo(w*0.5, h*0.24); ctx.lineTo(w*0.5, h*0.5)
                    ctx.stroke()
                } else if (root.appId === "dualboot") {
                    // Dual Boot: two screens with an arrow between them
                    ctx.strokeRect(w*0.18, h*0.24, w*0.26, h*0.52)
                    ctx.strokeRect(w*0.56, h*0.24, w*0.26, h*0.52)
                    ctx.beginPath()
                    ctx.moveTo(w*0.40, h*0.50); ctx.lineTo(w*0.58, h*0.50)
                    ctx.moveTo(w*0.52, h*0.43); ctx.lineTo(w*0.59, h*0.50); ctx.lineTo(w*0.52, h*0.57)
                    ctx.stroke()
                } else if (root.appId === "keyboard") {
                    // Keyboard: a key grid in a rounded frame
                    ctx.strokeRect(w*0.20, h*0.30, w*0.60, h*0.40)
                    ctx.fillStyle = "#ffffff"
                    for (var ky = 0; ky < 3; ky++) {
                        for (var kx = 0; kx < 5; kx++) {
                            ctx.fillRect(w*(0.25 + kx*0.105), h*(0.36 + ky*0.09), w*0.06, h*0.045)
                        }
                    }
                    ctx.fillRect(w*0.30, h*0.63, w*0.40, h*0.035)
                } else if (root.appId === "installer") {
                    ctx.strokeRect(w*0.26, h*0.28, w*0.48, h*0.44)
                    ctx.beginPath()
                    ctx.moveTo(w*0.50, h*0.36); ctx.lineTo(w*0.50, h*0.62)
                    ctx.moveTo(w*0.40, h*0.52); ctx.lineTo(w*0.50, h*0.62); ctx.lineTo(w*0.60, h*0.52)
                    ctx.stroke()
                } else if (root.appId === "chess") {
                    // 2x2 subtle chessboard corners + sculpted white knight silhouette
                    ctx.fillStyle = "rgba(255,255,255,0.16)"
                    ctx.fillRect(w*0.14, h*0.14, w*0.36, h*0.36)
                    ctx.fillRect(w*0.50, h*0.50, w*0.36, h*0.36)
                    ctx.fillStyle = "#ffffff"
                    ctx.beginPath()
                    ctx.moveTo(w*0.34, h*0.75)
                    ctx.lineTo(w*0.68, h*0.75)
                    ctx.lineTo(w*0.68, h*0.82)
                    ctx.lineTo(w*0.30, h*0.82)
                    ctx.lineTo(w*0.30, h*0.75)
                    ctx.lineTo(w*0.34, h*0.68)
                    ctx.quadraticCurveTo(w*0.42, h*0.56, w*0.44, h*0.48)
                    ctx.lineTo(w*0.34, h*0.53)
                    ctx.lineTo(w*0.30, h*0.46)
                    ctx.quadraticCurveTo(w*0.38, h*0.32, w*0.48, h*0.22)
                    ctx.lineTo(w*0.53, h*0.27)
                    ctx.quadraticCurveTo(w*0.70, h*0.34, w*0.70, h*0.52)
                    ctx.quadraticCurveTo(w*0.70, h*0.64, w*0.60, h*0.75)
                    ctx.closePath()
                    ctx.fill()
                    ctx.fillStyle = root.baseColor
                    ctx.beginPath()
                    ctx.arc(w*0.49, h*0.37, w*0.032, 0, Math.PI*2)
                    ctx.fill()
                } else {
                    ctx.beginPath()
                    ctx.arc(w*0.5, h*0.5, w*0.18, 0, Math.PI*2)
                    ctx.stroke()
                }
            }
        }
    }
}
