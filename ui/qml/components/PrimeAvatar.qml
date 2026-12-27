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
        var breathe = Math.sin(breathPhase) * 1.3
        var nod = expr === "speaking" ? Math.sin(breathPhase * 1.8) * 1.4 : (expr === "listening" ? Math.sin(breathPhase * 0.7) * 0.8 : 0)
        var tilt = expr === "listening" ? -0.042 + Math.sin(breathPhase * 0.5) * 0.012
            : (expr === "thinking" ? 0.052 + Math.cos(breathPhase * 0.4) * 0.01
            : (expr === "speaking" ? Math.sin(breathPhase * 0.9) * 0.028 : Math.sin(breathPhase * 0.4) * 0.014))
        var skin = female ? "#a8674b" : "#c98f6f"
        var skinShade = female ? "#864b35" : "#a3694e"
        var skinDeep = female ? "#6e3b28" : "#87513a"
        var skinLight = female ? "#c48465" : "#e0ac8e"
        var hair = "#181415"
        var hairHighlight = "#382f32"
        var shirt = female ? "#0d5a5c" : "#17466b"
        var shirtDark = female ? "#083739" : "#0e2b42"
        var shirtLight = female ? "#167a7d" : "#226191"
        var lipTone = female ? "#b54965" : "#96525a"
        var lipDark = female ? "#8a2f48" : "#733940"
        var gold = "#e5b64d"
        var goldBright = "#ffe08a"
        var eyeWhite = "#f8f5ef"
        var iris = female ? "#5c3b28" : "#2b6c82"
        var irisBright = female ? "#8c5c3e" : "#4ca3bd"
        var lashColor = "#1b1013"

        ctx.save()
        ctx.scale(sx, sy)
        ctx.clearRect(0, 0, 300, 214)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        // ---- Ambient studio aura ----
        var auraColor = expr === "speaking" ? "rgba(92,225,230,0.22)"
            : (expr === "listening" ? "rgba(0,255,153,0.20)"
            : (expr === "thinking" ? "rgba(162,107,255,0.20)"
            : (expr === "seeing" ? "rgba(255,176,32,0.20)" : "rgba(92,225,230,0.11)")))
        var auraGrad = ctx.createRadialGradient(150, 112, 18, 150, 112, 132)
        auraGrad.addColorStop(0, auraColor)
        auraGrad.addColorStop(1, "rgba(0,0,0,0)")
        ctx.fillStyle = auraGrad
        ctx.fillRect(0, 0, 300, 214)

        // ---- Shoulders and clothing (with subtle breathing) ----
        ctx.save()
        ctx.translate(0, breathe * 0.45)
        var shirtGrad = ctx.createLinearGradient(150, 156, 150, 214)
        shirtGrad.addColorStop(0, shirtLight)
        shirtGrad.addColorStop(0.45, shirt)
        shirtGrad.addColorStop(1, shirtDark)
        ctx.beginPath()
        ctx.moveTo(34, 216)
        ctx.quadraticCurveTo(56, 168, 122, 157)
        ctx.lineTo(178, 157)
        ctx.quadraticCurveTo(244, 168, 266, 216)
        ctx.closePath()
        ctx.fillStyle = shirtGrad
        ctx.fill()

        // Shoulder seam highlights
        ctx.beginPath()
        ctx.moveTo(50, 206)
        ctx.quadraticCurveTo(72, 174, 120, 163)
        ctx.moveTo(250, 206)
        ctx.quadraticCurveTo(228, 174, 180, 163)
        ctx.strokeStyle = "rgba(255,255,255,0.10)"
        ctx.lineWidth = 1.5
        ctx.stroke()

        // Neck with chin cast shadow
        var neckGrad = ctx.createLinearGradient(150, 146, 150, 182)
        neckGrad.addColorStop(0, skinDeep)
        neckGrad.addColorStop(0.55, skinShade)
        neckGrad.addColorStop(1, skin)
        ctx.beginPath()
        ctx.moveTo(131, 146)
        ctx.lineTo(125, 172)
        ctx.quadraticCurveTo(150, 185, 175, 172)
        ctx.lineTo(169, 146)
        ctx.closePath()
        ctx.fillStyle = neckGrad
        ctx.fill()

        if (female) {
            ctx.beginPath()
            ctx.moveTo(121, 157)
            ctx.quadraticCurveTo(150, 176, 179, 157)
            ctx.lineTo(192, 171)
            ctx.quadraticCurveTo(150, 198, 108, 171)
            ctx.closePath()
            ctx.fillStyle = shirtDark
            ctx.fill()
            ctx.beginPath()
            ctx.arc(150, 176, 21, 0.12 * Math.PI, 0.88 * Math.PI)
            ctx.strokeStyle = gold
            ctx.lineWidth = 2.6
            ctx.stroke()
            oval(ctx, 150, 196, 4.4, 4.4)
            ctx.fillStyle = gold
            ctx.fill()
            oval(ctx, 148.8, 194.8, 1.5, 1.5)
            ctx.fillStyle = goldBright
            ctx.fill()
        } else {
            ctx.beginPath()
            ctx.moveTo(127, 159)
            ctx.lineTo(150, 184)
            ctx.lineTo(173, 159)
            ctx.closePath()
            ctx.fillStyle = shirtDark
            ctx.fill()
            // Subtle inner tee
            ctx.beginPath()
            ctx.moveTo(136, 169)
            ctx.lineTo(150, 183)
            ctx.lineTo(164, 169)
            ctx.quadraticCurveTo(150, 175, 136, 169)
            ctx.fillStyle = "#c8d6e2"
            ctx.fill()
            // Crisp collar lapels
            ctx.beginPath()
            ctx.moveTo(127, 157)
            ctx.lineTo(110, 165)
            ctx.lineTo(139, 178)
            ctx.lineTo(148, 169)
            ctx.closePath()
            ctx.fillStyle = "#dfe9f2"
            ctx.fill()
            ctx.beginPath()
            ctx.moveTo(173, 157)
            ctx.lineTo(190, 165)
            ctx.lineTo(161, 178)
            ctx.lineTo(152, 169)
            ctx.closePath()
            ctx.fillStyle = "#dfe9f2"
            ctx.fill()
        }
        ctx.restore()

        // ---- Head group (breathing, nod, tilt, gaze) ----
        ctx.save()
        ctx.translate(150, 150 + breathe + nod)
        ctx.rotate(tilt)
        ctx.translate(-150, -150)

        var headCy = 99
        var headRx = female ? 49 : 52
        var headRy = female ? 57 : 58

        // Hair behind the head.
        ctx.fillStyle = hair
        if (female) {
            oval(ctx, 150, 86, 68, 68)
            ctx.fill()
            oval(ctx, 150, 27, 25, 22)
            ctx.fill()
            // Subtle bun sheen
            oval(ctx, 144, 21, 12, 7)
            ctx.fillStyle = hairHighlight
            ctx.globalAlpha = 0.55
            ctx.fill()
            ctx.globalAlpha = 1.0
            // Gold wrap at the bun base with Kente-inspired accents.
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
            oval(ctx, 150, 83, 55, 54)
            ctx.fill()
            oval(ctx, 142, 46, 22, 10)
            ctx.fillStyle = hairHighlight
            ctx.globalAlpha = 0.42
            ctx.fill()
            ctx.globalAlpha = 1.0
        }

        // Ears with inner contour.
        ;[150 - headRx + 2, 150 + headRx - 2].forEach(function (earX, idx) {
            oval(ctx, earX, 103, 9, 14)
            ctx.fillStyle = skinShade
            ctx.fill()
            oval(ctx, earX + (idx === 0 ? 1.5 : -1.5), 104, 4.5, 8)
            ctx.fillStyle = skinDeep
            ctx.globalAlpha = 0.5
            ctx.fill()
            ctx.globalAlpha = 1.0
        })
        if (female) {
            // Gold drop earrings with specular highlight.
            ;[150 - headRx - 1, 150 + headRx + 1].forEach(function (ex) {
                oval(ctx, ex, 118, 4.3, 5.4)
                ctx.fillStyle = gold
                ctx.fill()
                oval(ctx, ex - 1.1, 116.5, 1.4, 1.8)
                ctx.fillStyle = goldBright
                ctx.fill()
            })
        }

        // Face shape with dimensional radial gradient.
        var faceGrad = ctx.createRadialGradient(142, 82, 10, 150, 104, 72)
        faceGrad.addColorStop(0, skinLight)
        faceGrad.addColorStop(0.55, skin)
        faceGrad.addColorStop(1, skinShade)
        oval(ctx, 150, headCy, headRx, headRy)
        ctx.fillStyle = faceGrad
        ctx.fill()

        // Soft forehead & cheek-bridge highlights.
        oval(ctx, 138, 76, 18, 10)
        ctx.fillStyle = skinLight
        ctx.globalAlpha = 0.28
        ctx.fill()
        ctx.globalAlpha = 1.0

        // Hair top / fringe in front of the face.
        ctx.fillStyle = hair
        if (female) {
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
            // Hair strand highlights
            ctx.strokeStyle = hairHighlight
            ctx.lineWidth = 1.6
            ctx.beginPath()
            ctx.moveTo(136, 52)
            ctx.quadraticCurveTo(112, 62, 100, 86)
            ctx.moveTo(164, 52)
            ctx.quadraticCurveTo(188, 62, 200, 86)
            ctx.stroke()
            // Gold hair band across the top.
            ctx.beginPath()
            ctx.moveTo(102, 68)
            ctx.quadraticCurveTo(150, 38, 198, 68)
            ctx.strokeStyle = gold
            ctx.lineWidth = 5
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(112, 62)
            ctx.quadraticCurveTo(150, 40, 188, 62)
            ctx.strokeStyle = goldBright
            ctx.lineWidth = 1.4
            ctx.globalAlpha = 0.65
            ctx.stroke()
            ctx.globalAlpha = 1.0
        } else {
            ctx.beginPath()
            ctx.moveTo(96, 92)
            ctx.bezierCurveTo(96, 46, 124, 38, 152, 38)
            ctx.bezierCurveTo(185, 38, 206, 56, 205, 92)
            ctx.bezierCurveTo(190, 72, 170, 63, 150, 63)
            ctx.bezierCurveTo(128, 63, 108, 72, 96, 92)
            ctx.closePath()
            ctx.fill()
            // Subtle hair texture strokes
            ctx.strokeStyle = hairHighlight
            ctx.lineWidth = 1.5
            ctx.beginPath()
            ctx.moveTo(124, 48)
            ctx.quadraticCurveTo(148, 43, 174, 51)
            ctx.moveTo(114, 56)
            ctx.quadraticCurveTo(145, 51, 184, 59)
            ctx.stroke()
            // Short sideburns.
            ctx.fillStyle = hair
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
        var browLift = expr === "listening" ? -6.5 : (expr === "speaking" ? -2.5 - lip * 1.5 : 0)
        var browTiltL = expr === "thinking" ? 0.14 : (expr === "seeing" ? 0.11 : -0.05)
        var browTiltR = expr === "thinking" ? -0.06 : (expr === "seeing" ? -0.11 : 0.05)
        if (expr === "thinking") browLift = -1
        if (expr === "seeing") browLift = 2.8
        var browY = 80 + browLift + (expr === "thinking" ? 3 : 0)
        ctx.strokeStyle = hair
        ctx.lineWidth = female ? 3.8 : 4.4
        // Left brow.
        ctx.save()
        ctx.translate(129, browY + (expr === "thinking" ? 2 : 0))
        ctx.rotate(browTiltL)
        ctx.beginPath()
        ctx.moveTo(-13.5, 0.5)
        ctx.quadraticCurveTo(0, -4.5, 13.5, 0)
        ctx.stroke()
        ctx.restore()
        // Right brow.
        ctx.save()
        ctx.translate(171, browY + (expr === "thinking" ? -3 : 0))
        ctx.rotate(browTiltR)
        ctx.beginPath()
        ctx.moveTo(-13.5, 0)
        ctx.quadraticCurveTo(0, -4.5, 13.5, 0.5)
        ctx.stroke()
        ctx.restore()

        // ---- Eyes ----
        var eyeY = 99
        var eyeRx = 11.8
        var eyeRy = expr === "seeing" ? 5.2 : (expr === "listening" ? 7.6 : (expr === "speaking" ? 6.6 - lip * 0.4 : 6.4))
        var lookingUp = expr === "thinking"
        var gx = gazeX * 2.8
        var gy = gazeY * 2.2 + (lookingUp ? -2.2 : 0)
        if (blink) {
            ctx.strokeStyle = lashColor
            ctx.lineWidth = 2.3
            ;[129, 171].forEach(function (ex) {
                ctx.beginPath()
                ctx.moveTo(ex - 10.5, eyeY + 1)
                ctx.quadraticCurveTo(ex, eyeY + 5.2, ex + 10.5, eyeY + 1)
                ctx.stroke()
            })
        } else {
            ;[129, 171].forEach(function (ex) {
                oval(ctx, ex, eyeY, eyeRx, eyeRy)
                ctx.fillStyle = eyeWhite
                ctx.fill()

                // Clipped iris, pupil, limbal ring & specular catchlights
                ctx.save()
                oval(ctx, ex, eyeY, eyeRx, eyeRy)
                ctx.clip()
                var ix = ex + gx
                var iy = eyeY + gy
                var irisGrad = ctx.createRadialGradient(ix - 1.2, iy - 1.2, 0.8, ix, iy, 5.2)
                irisGrad.addColorStop(0, irisBright)
                irisGrad.addColorStop(0.65, iris)
                irisGrad.addColorStop(1, "#181312")
                oval(ctx, ix, iy, 5.0, 5.0)
                ctx.fillStyle = irisGrad
                ctx.fill()
                oval(ctx, ix, iy, 2.3, 2.3)
                ctx.fillStyle = "#110d0d"
                ctx.fill()
                // Dual catchlights
                oval(ctx, ix + 1.5, iy - 1.6, 1.2, 1.2)
                ctx.fillStyle = "#ffffff"
                ctx.fill()
                oval(ctx, ix - 1.4, iy + 1.5, 0.6, 0.6)
                ctx.fillStyle = "rgba(255,255,255,0.75)"
                ctx.fill()
                // Subtle upper-lid shadow on sclera
                ctx.fillStyle = "rgba(20,12,15,0.12)"
                ctx.fillRect(ex - eyeRx, eyeY - eyeRy, eyeRx * 2, 2.2)
                ctx.restore()

                // Upper lid line and lashes.
                ctx.beginPath()
                ctx.moveTo(ex - 11.5, eyeY - eyeRy + 1.2)
                ctx.quadraticCurveTo(ex, eyeY - eyeRy - 3.2, ex + 11.5, eyeY - eyeRy + 1.2)
                ctx.strokeStyle = lashColor
                ctx.lineWidth = female ? 2.4 : 1.8
                ctx.stroke()
                if (female) {
                    ctx.beginPath()
                    ctx.moveTo(ex + 9.5, eyeY - eyeRy)
                    ctx.lineTo(ex + 14.5, eyeY - eyeRy - 3.2)
                    ctx.moveTo(ex + 7.5, eyeY - eyeRy - 0.8)
                    ctx.lineTo(ex + 11.5, eyeY - eyeRy - 3.8)
                    ctx.stroke()
                }
            })
        }

        // Nose with soft bridge highlight and tip shadow.
        ctx.strokeStyle = skinLight
        ctx.lineWidth = 1.6
        ctx.globalAlpha = 0.45
        ctx.beginPath()
        ctx.moveTo(150, 100)
        ctx.lineTo(149, 113)
        ctx.stroke()
        ctx.globalAlpha = 1.0
        ctx.strokeStyle = skinDeep
        ctx.lineWidth = 1.8
        ctx.beginPath()
        ctx.moveTo(150, 104)
        ctx.quadraticCurveTo(146, 115, 151.5, 117)
        ctx.stroke()

        // Cheeks (warm flush + subtle lift when smiling/speaking).
        var cheekLift = (expr === "speaking" || expr === "idle") ? -1.0 : 0
        oval(ctx, 116, 119 + cheekLift, 12.5, 6.2)
        ctx.fillStyle = female ? "#c95b65" : "#cc7a63"
        ctx.globalAlpha = female ? 0.28 : 0.16
        ctx.fill()
        oval(ctx, 184, 119 + cheekLift, 12.5, 6.2)
        ctx.fillStyle = female ? "#c95b65" : "#cc7a63"
        ctx.fill()
        ctx.globalAlpha = 1.0

        // ---- Mouth: real time lip sync with expression shapes ----
        var mouthY = female ? 136 : 137
        var jawDrop = lip * 3.2
        mouthY += jawDrop
        var smile = expr === "idle" || expr === "speaking" ? 1.0
            : (expr === "listening" ? 0.55 : 0)
        var mouthW = female ? 31 : 34
        if (smile > 0) mouthW += smile * 5

        if (lip < 0.06) {
            ctx.strokeStyle = lipTone
            ctx.lineWidth = female ? 3.2 : 2.7
            ctx.beginPath()
            ctx.moveTo(150 - mouthW / 2, mouthY - 1.5)
            ctx.quadraticCurveTo(150, mouthY + (smile > 0 ? 7.8 : 1.5), 150 + mouthW / 2, mouthY - 1.5)
            ctx.stroke()
            if (female) {
                ctx.beginPath()
                ctx.moveTo(150 - mouthW / 2 + 3, mouthY + 1.2)
                ctx.quadraticCurveTo(150, mouthY + 6.8, 150 + mouthW / 2 - 3, mouthY + 1.2)
                ctx.strokeStyle = "rgba(255,255,255,0.28)"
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

            oval(ctx, 150, mouthY, rx, ry)
            ctx.fillStyle = "#2b0d16"
            ctx.fill()

            ctx.save()
            oval(ctx, 150, mouthY, rx, ry)
            ctx.clip()
            oval(ctx, 150, mouthY + ry * 0.72, rx * 0.62, Math.max(2, ry * 0.52))
            ctx.fillStyle = "#c95e68"
            ctx.fill()
            if (mh > 7) {
                ctx.fillStyle = "#f9f4e8"
                ctx.fillRect(150 - rx * 0.72, mouthY - ry, rx * 1.44, Math.min(6.5, ry * 0.52))
                if (mh > 17) {
                    ctx.globalAlpha = 0.75
                    ctx.fillRect(150 - rx * 0.52, mouthY + ry - Math.min(4.5, ry * 0.30), rx * 1.04, Math.min(4.5, ry * 0.30))
                    ctx.globalAlpha = 1.0
                }
            }
            ctx.restore()

            ctx.fillStyle = lipTone
            ctx.beginPath()
            ctx.moveTo(150 - rx - 3, mouthY - ry + 1)
            ctx.quadraticCurveTo(150 - rx * 0.35, mouthY - ry - (female ? 4.8 : 3.2), 150, mouthY - ry - (female ? 2.4 : 1.6))
            ctx.quadraticCurveTo(150 + rx * 0.35, mouthY - ry - (female ? 4.8 : 3.2), 150 + rx + 3, mouthY - ry + 1)
            ctx.quadraticCurveTo(150, mouthY - ry + 3.4, 150 - rx - 3, mouthY - ry + 1)
            ctx.closePath()
            ctx.fill()

            ctx.fillStyle = lipDark
            ctx.beginPath()
            ctx.moveTo(150 - rx - 2, mouthY + ry - 1)
            ctx.quadraticCurveTo(150, mouthY + ry + (female ? 7.4 : 5.4), 150 + rx + 2, mouthY + ry - 1)
            ctx.quadraticCurveTo(150, mouthY + ry + 1.5, 150 - rx - 2, mouthY + ry - 1)
            ctx.closePath()
            ctx.fill()
            if (female) {
                oval(ctx, 150, mouthY + ry + 2.6, rx * 0.42, 1.5)
                ctx.fillStyle = "rgba(255,255,255,0.34)"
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
