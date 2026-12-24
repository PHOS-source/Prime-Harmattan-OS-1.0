import QtQuick

// Prime Assistant animated avatar.
// Clean vector drawing on a Canvas: no photos, no image files, no video.
// Male for English, female for Asante Twi.
// Mouth opens with lipLevel (speech sync) and the face changes with expression:
// idle, listening, thinking, seeing and speaking.
Item {
    id: root

    property string variant: "male"       // "male" (English) | "female" (Asante Twi)
    property string expression: "idle"    // idle | listening | thinking | seeing | speaking
    property real lipLevel: 0.0           // 0..1 mouth opening from the speech timer
    property real breathPhase: 0.0        // radians, drives breathing and visemes
    property bool blink: false
    property real gazeX: 0.0              // -1..1
    property real gazeY: 0.0              // -1..1
    property color accent: "#5ce1e6"

    onVariantChanged: canvas.requestPaint()
    onExpressionChanged: canvas.requestPaint()
    onLipLevelChanged: canvas.requestPaint()
    onBreathPhaseChanged: canvas.requestPaint()
    onBlinkChanged: canvas.requestPaint()
    onGazeXChanged: canvas.requestPaint()
    onGazeYChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    // Ellipse path built from four Bezier curves. Works in QML Canvas and HTML canvas.
    function oval(ctx, cx, cy, rx, ry) {
        var k = 0.5522848
        ctx.beginPath()
        ctx.moveTo(cx + rx, cy)
        ctx.bezierCurveTo(cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry)
        ctx.bezierCurveTo(cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy)
        ctx.bezierCurveTo(cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry)
        ctx.bezierCurveTo(cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy)
        ctx.closePath()
    }

    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    function paintAvatar(ctx, w, h) {
        // Draw in a fixed 300 x 214 design space, scaled to the item.
        var sx = w / 300
        var sy = h / 214
        var female = variant === "female"
        var expr = expression
        var lip = clamp01(lipLevel)
        if (expr === "speaking" && lip < 0.07) lip = 0.07
        if (expr === "listening" && lip < 0.16) lip = 0.16
        var breathe = Math.sin(breathPhase) * 1.1
        var tilt = expr === "listening" ? -0.035
            : (expr === "thinking" ? 0.045
            : (expr === "speaking" ? Math.sin(breathPhase * 0.9) * 0.02 : Math.sin(breathPhase * 0.4) * 0.01))
        var skin = female ? "#a8674b" : "#c98f6f"
        var skinShade = female ? "#8e523b" : "#ad7357"
        var skinLight = female ? "#bb7a5c" : "#d9a384"
        var hair = "#1b1718"
        var shirt = female ? "#0d5a5c" : "#17466b"
        var shirtDark = female ? "#093f41" : "#103552"
        var lipTone = female ? "#b34d66" : "#96525a"
        var gold = "#e0b14a"
        var eyeWhite = "#f7f4ee"
        var iris = female ? "#5a3a28" : "#2f6f84"
        var lashColor = "#211417"

        ctx.save()
        ctx.scale(sx, sy)
        ctx.clearRect(0, 0, 300, 214)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        // ---- Shoulders and clothing ----
        ctx.beginPath()
        ctx.moveTo(38, 214)
        ctx.quadraticCurveTo(58, 170, 122, 158)
        ctx.lineTo(178, 158)
        ctx.quadraticCurveTo(242, 170, 262, 214)
        ctx.closePath()
        ctx.fillStyle = shirt
        ctx.fill()

        // Neck
        ctx.beginPath()
        ctx.moveTo(132, 148)
        ctx.lineTo(126, 172)
        ctx.quadraticCurveTo(150, 184, 174, 172)
        ctx.lineTo(168, 148)
        ctx.closePath()
        ctx.fillStyle = skinShade
        ctx.fill()

        if (female) {
            // Rounded neckline and a small gold necklace.
            ctx.beginPath()
            ctx.moveTo(122, 158)
            ctx.quadraticCurveTo(150, 176, 178, 158)
            ctx.lineTo(190, 171)
            ctx.quadraticCurveTo(150, 197, 110, 171)
            ctx.closePath()
            ctx.fillStyle = shirtDark
            ctx.fill()
            ctx.beginPath()
            ctx.arc(150, 176, 21, 0.12 * Math.PI, 0.88 * Math.PI)
            ctx.strokeStyle = gold
            ctx.lineWidth = 2.4
            ctx.stroke()
            oval(ctx, 150, 195, 4, 4)
            ctx.fillStyle = gold
            ctx.fill()
        } else {
            // Open collar and white collar points.
            ctx.beginPath()
            ctx.moveTo(128, 160)
            ctx.lineTo(150, 181)
            ctx.lineTo(172, 160)
            ctx.closePath()
            ctx.fillStyle = shirtDark
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(128, 158)
            ctx.lineTo(112, 164)
            ctx.lineTo(140, 176)
            ctx.lineTo(148, 168)
            ctx.closePath()
            ctx.fillStyle = "#d7e3ec"
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(172, 158)
            ctx.lineTo(188, 164)
            ctx.lineTo(160, 176)
            ctx.lineTo(152, 168)
            ctx.closePath()
            ctx.fillStyle = "#d7e3ec"
            ctx.fill()
        }

        // ---- Head group (breathing, tilt, gaze) ----
        ctx.save()
        ctx.translate(150, 150 + breathe)
        ctx.rotate(tilt)
        ctx.translate(-150, -150)

        var headCy = 99
        var headRx = female ? 49 : 52
        var headRy = female ? 57 : 58

        // Hair behind the head.
        ctx.fillStyle = hair
        if (female) {
            // Full braided hair, bun on top and a gold band.
            oval(ctx, 150, 86, 68, 68)
            ctx.fill()
            oval(ctx, 150, 27, 24, 22)
            ctx.fill()
            // Gold wrap at the bun base.
            oval(ctx, 150, 47, 25, 8)
            ctx.fillStyle = gold
            ctx.fill()
            oval(ctx, 127, 43, 6, 4)
            ctx.fillStyle = "#b2363f"
            ctx.fill()
            oval(ctx, 142, 50, 5, 3.4)
            ctx.fillStyle = "#1f7a8a"
            ctx.fill()
            oval(ctx, 160, 49, 5, 3.4)
            ctx.fillStyle = "#b2363f"
            ctx.fill()
            oval(ctx, 173, 42, 5.5, 3.8)
            ctx.fillStyle = "#1f7a8a"
            ctx.fill()
        } else {
            // Short cropped hair.
            oval(ctx, 150, 84, 55, 54)
            ctx.fill()
        }

        // Ears.
        oval(ctx, 150 - headRx + 2, 103, 9, 14)
        ctx.fillStyle = skinShade
        ctx.fill()
        oval(ctx, 150 + headRx - 2, 103, 9, 14)
        ctx.fillStyle = skinShade
        ctx.fill()
        if (female) {
            // Gold earrings.
            oval(ctx, 150 - headRx - 1, 118, 4.2, 5.2)
            ctx.fillStyle = gold
            ctx.fill()
            oval(ctx, 150 + headRx + 1, 118, 4.2, 5.2)
            ctx.fillStyle = gold
            ctx.fill()
        }

        // Face shape.
        oval(ctx, 150, headCy, headRx, headRy)
        ctx.fillStyle = skin
        ctx.fill()
        // Soft forehead highlight.
        oval(ctx, 136, 78, 19, 12)
        ctx.fillStyle = skinLight
        ctx.globalAlpha = 0.35
        ctx.fill()
        ctx.globalAlpha = 1.0

        // Hair top / fringe in front of the face.
        ctx.fillStyle = hair
        if (female) {
            // Center-parted hair framing the face.
            ctx.beginPath()
            ctx.moveTo(150, 45)
            ctx.bezierCurveTo(118, 44, 94, 64, 92, 102)
            ctx.bezierCurveTo(101, 78, 122, 62, 150, 58)
            ctx.closePath()
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(150, 45)
            ctx.bezierCurveTo(182, 44, 206, 64, 208, 102)
            ctx.bezierCurveTo(199, 78, 178, 62, 150, 58)
            ctx.closePath()
            ctx.fill()
            // Gold hair band across the top.
            ctx.beginPath()
            ctx.moveTo(102, 68)
            ctx.quadraticCurveTo(150, 38, 198, 68)
            ctx.strokeStyle = gold
            ctx.lineWidth = 5
            ctx.stroke()
        } else {
            ctx.beginPath()
            ctx.moveTo(96, 92)
            ctx.bezierCurveTo(96, 46, 124, 38, 152, 38)
            ctx.bezierCurveTo(185, 38, 206, 56, 205, 92)
            ctx.bezierCurveTo(190, 72, 170, 63, 150, 63)
            ctx.bezierCurveTo(128, 63, 108, 72, 96, 92)
            ctx.closePath()
            ctx.fill()
            // Short sideburns.
            ctx.beginPath()
            ctx.moveTo(98, 88)
            ctx.lineTo(98, 106)
            ctx.lineTo(104, 104)
            ctx.lineTo(104, 80)
            ctx.closePath()
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(202, 88)
            ctx.lineTo(202, 106)
            ctx.lineTo(196, 104)
            ctx.lineTo(196, 80)
            ctx.closePath()
            ctx.fill()
        }

        // ---- Facial expression channels ----
        var browLift = expr === "listening" ? -6 : (expr === "speaking" ? -2 : 0)
        var browTiltL = expr === "thinking" ? 0.12 : (expr === "seeing" ? 0.10 : -0.04)
        var browTiltR = expr === "thinking" ? -0.05 : (expr === "seeing" ? -0.10 : 0.04)
        if (expr === "thinking") browLift = -1
        if (expr === "seeing") browLift = 3
        var browY = 80 + browLift + (expr === "thinking" ? 3 : 0)
        ctx.strokeStyle = hair
        ctx.lineWidth = 4.2
        // Left brow.
        ctx.save()
        ctx.translate(129, browY + (expr === "thinking" ? 2 : 0))
        ctx.rotate(browTiltL)
        ctx.beginPath()
        ctx.moveTo(-13, 0)
        ctx.quadraticCurveTo(0, -4, 13, 0)
        ctx.stroke()
        ctx.restore()
        // Right brow.
        ctx.save()
        ctx.translate(171, browY + (expr === "thinking" ? -3 : 0))
        ctx.rotate(browTiltR)
        ctx.beginPath()
        ctx.moveTo(-13, 0)
        ctx.quadraticCurveTo(0, -4, 13, 0)
        ctx.stroke()
        ctx.restore()

        // ---- Eyes ----
        var eyeY = 99
        var eyeRx = 11.5
        var eyeRy = expr === "seeing" ? 5.2 : (expr === "listening" ? 7.4 : 6.4)
        var lookingUp = expr === "thinking"
        var gx = gazeX * 2.8
        var gy = gazeY * 2.2 + (lookingUp ? -2.2 : 0)
        if (blink) {
            // Closed eyelids.
            ctx.strokeStyle = lashColor
            ctx.lineWidth = 2.2
            ;[129, 171].forEach(function (ex) {
                ctx.beginPath()
                ctx.moveTo(ex - 10, eyeY + 1)
                ctx.quadraticCurveTo(ex, eyeY + 5, ex + 10, eyeY + 1)
                ctx.stroke()
            })
        } else {
            ;[129, 171].forEach(function (ex) {
                oval(ctx, ex, eyeY, eyeRx, eyeRy)
                ctx.fillStyle = eyeWhite
                ctx.fill()
                // Iris and pupil.
                oval(ctx, ex + gx, eyeY + gy, 4.6, 4.6)
                ctx.fillStyle = iris
                ctx.fill()
                oval(ctx, ex + gx, eyeY + gy, 2.3, 2.3)
                ctx.fillStyle = "#14100f"
                ctx.fill()
                oval(ctx, ex + gx + 1.3, eyeY + gy - 1.4, 1.0, 1.0)
                ctx.fillStyle = "#ffffff"
                ctx.fill()
                // Upper lid line and small lashes for the female avatar.
                ctx.beginPath()
                ctx.moveTo(ex - 11, eyeY - eyeRy + 1)
                ctx.quadraticCurveTo(ex, eyeY - eyeRy - 3, ex + 11, eyeY - eyeRy + 1)
                ctx.strokeStyle = lashColor
                ctx.lineWidth = female ? 2.2 : 1.7
                ctx.stroke()
                if (female) {
                    ctx.beginPath()
                    ctx.moveTo(ex + 9, eyeY - eyeRy)
                    ctx.lineTo(ex + 14, eyeY - eyeRy - 3)
                    ctx.stroke()
                }
            })
        }

        // Nose.
        ctx.strokeStyle = skinShade
        ctx.lineWidth = 1.8
        ctx.beginPath()
        ctx.moveTo(150, 104)
        ctx.quadraticCurveTo(146, 115, 151, 117)
        ctx.stroke()

        // Cheeks.
        oval(ctx, 116, 119, 12, 6)
        ctx.fillStyle = female ? "#c45b63" : "#c97a63"
        ctx.globalAlpha = female ? 0.24 : 0.14
        ctx.fill()
        oval(ctx, 184, 119, 12, 6)
        ctx.fillStyle = female ? "#c45b63" : "#c97a63"
        ctx.fill()
        ctx.globalAlpha = 1.0

        // ---- Mouth: real time lip sync with expression shapes ----
        var mouthY = female ? 136 : 137
        var jawDrop = lip * 3.0
        mouthY += jawDrop
        var smile = expr === "idle" || expr === "speaking" ? 1.0
            : (expr === "listening" ? 0.55 : 0)
        var mouthW = female ? 31 : 34
        if (smile > 0) mouthW += smile * 5

        if (lip < 0.06) {
            // Closed mouth with a calm smile or a flat thoughtful line.
            ctx.strokeStyle = lipTone
            ctx.lineWidth = female ? 3.2 : 2.7
            ctx.beginPath()
            ctx.moveTo(150 - mouthW / 2, mouthY - 1.5)
            ctx.quadraticCurveTo(150, mouthY + (smile > 0 ? 7.5 : 1.5), 150 + mouthW / 2, mouthY - 1.5)
            ctx.stroke()
            if (female) {
                ctx.beginPath()
                ctx.moveTo(150 - mouthW / 2 + 3, mouthY + 1)
                ctx.quadraticCurveTo(150, mouthY + 6.5, 150 + mouthW / 2 - 3, mouthY + 1)
                ctx.strokeStyle = "rgba(255,255,255,0.22)"
                ctx.lineWidth = 1.4
                ctx.stroke()
            }
        } else {
            var mw = mouthW
            if (expr === "listening") mw = 19
            if (expr === "thinking") mw = 21
            var mh = 4 + lip * 27
            if (expr === "listening") mh = 8 + lip * 10
            if (expr === "thinking") mh = 5 + lip * 4
            var rx = mw / 2
            var ry = mh / 2

            // Inner mouth cavity.
            oval(ctx, 150, mouthY, rx, ry)
            ctx.fillStyle = "#32101a"
            ctx.fill()

            // Tongue and teeth clipped inside the cavity.
            ctx.save()
            oval(ctx, 150, mouthY, rx, ry)
            ctx.clip()
            oval(ctx, 150, mouthY + ry * 0.72, rx * 0.62, Math.max(2, ry * 0.52))
            ctx.fillStyle = "#c45a63"
            ctx.fill()
            if (mh > 7) {
                ctx.fillStyle = "#f7f1e4"
                ctx.fillRect(150 - rx * 0.72, mouthY - ry, rx * 1.44, Math.min(6.5, ry * 0.52))
                if (mh > 17) {
                    ctx.globalAlpha = 0.75
                    ctx.fillRect(150 - rx * 0.52, mouthY + ry - Math.min(4.5, ry * 0.30), rx * 1.04, Math.min(4.5, ry * 0.30))
                    ctx.globalAlpha = 1.0
                }
            }
            ctx.restore()

            // Upper lip.
            ctx.fillStyle = lipTone
            ctx.beginPath()
            ctx.moveTo(150 - rx - 3, mouthY - ry + 1)
            ctx.quadraticCurveTo(150 - rx * 0.35, mouthY - ry - (female ? 4.6 : 3.2), 150, mouthY - ry - (female ? 2.4 : 1.6))
            ctx.quadraticCurveTo(150 + rx * 0.35, mouthY - ry - (female ? 4.6 : 3.2), 150 + rx + 3, mouthY - ry + 1)
            ctx.quadraticCurveTo(150, mouthY - ry + 3.4, 150 - rx - 3, mouthY - ry + 1)
            ctx.closePath()
            ctx.fill()

            // Lower lip.
            ctx.beginPath()
            ctx.moveTo(150 - rx - 2, mouthY + ry - 1)
            ctx.quadraticCurveTo(150, mouthY + ry + (female ? 7.2 : 5.4), 150 + rx + 2, mouthY + ry - 1)
            ctx.quadraticCurveTo(150, mouthY + ry + 1.5, 150 - rx - 2, mouthY + ry - 1)
            ctx.closePath()
            ctx.fill()
            if (female) {
                oval(ctx, 150, mouthY + ry + 2.6, rx * 0.42, 1.5)
                ctx.fillStyle = "rgba(255,255,255,0.30)"
                ctx.fill()
            }
        }

        ctx.restore() // end head group
        ctx.restore() // end design space
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d")
            root.paintAvatar(ctx, width, height)
        }
    }
}
