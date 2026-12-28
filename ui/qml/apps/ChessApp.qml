import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"
import "../components"

// Chess: White is the Prime Operator (human). Black is played by the built-in
// chess engine (legal move generation, castling, en passant, promotion,
// check/checkmate detection and a 2-ply alpha-beta search).
Rectangle {
    id: root
    color: HarmattanTheme.bgPrimary

    property var st: null
    property var squares: []
    property var whiteMoves: []
    property int selR: -1
    property int selC: -1
    property var history: []
    property var capturedByWhite: []
    property var capturedByBlack: []
    property bool aiThinking: false
    property string statusText: "White (Prime Operator) to move"
    property bool gameOver: false
    property int aiDepth: 2
    property string promoPiece: "q"
    property bool boardFlipped: false
    property var lastMove: null
    property var hintMove: null
    property int materialDiff: 0

    readonly property var piecesText: ({ p: "♟", n: "♞", b: "♝", r: "♜", q: "♛", k: "♚" })

    Component.onCompleted: newGame()

    function inB(r, c) { return r >= 0 && r < 8 && c >= 0 && c < 8 }

    function startBoard() {
        var back = ["r", "n", "b", "q", "k", "b", "n", "r"]
        var b = []
        for (var r = 0; r < 8; r++) {
            var row = []
            for (var c = 0; c < 8; c++) {
                if (r === 0) row.push({ t: back[c], color: "b" })
                else if (r === 1) row.push({ t: "p", color: "b" })
                else if (r === 6) row.push({ t: "p", color: "w" })
                else if (r === 7) row.push({ t: back[c], color: "w" })
                else row.push(null)
            }
            b.push(row)
        }
        return b
    }

    function cloneBoard(b) {
        var n = []
        for (var r = 0; r < 8; r++) {
            var row = []
            for (var c = 0; c < 8; c++) {
                var p = b[r][c]
                row.push(p ? { t: p.t, color: p.color } : null)
            }
            n.push(row)
        }
        return n
    }

    function cloneState(s) {
        return {
            board: cloneBoard(s.board),
            turn: s.turn,
            castling: { wK: s.castling.wK, wQ: s.castling.wQ, bK: s.castling.bK, bQ: s.castling.bQ },
            ep: s.ep ? [s.ep[0], s.ep[1]] : null,
            halfmove: s.halfmove,
            fullmove: s.fullmove
        }
    }

    function newGame() {
        st = {
            board: startBoard(), turn: "w",
            castling: { wK: true, wQ: true, bK: true, bQ: true },
            ep: null, halfmove: 0, fullmove: 1
        }
        selR = -1; selC = -1; whiteMoves = []
        history = []; capturedByWhite = []; capturedByBlack = []
        lastMove = null; hintMove = null; materialDiff = 0
        gameOver = false; aiThinking = false
        statusText = "White (Prime Operator) to move"
        refresh()
    }

    function pieceName(p) {
        var names = { p: "Pawn", n: "Knight", b: "Bishop", r: "Rook", q: "Queen", k: "King" }
        return (p.color === "w" ? "White " : "Black ") + names[p.t]
    }

    function findKing(b, color) {
        for (var r = 0; r < 8; r++) for (var c = 0; c < 8; c++) {
            var p = b[r][c]
            if (p && p.t === "k" && p.color === color) return [r, c]
        }
        return null
    }

    function attacked(b, r, c, by) {
        // Pawns: a white pawn sits one row below the target and moves up.
        var pr = by === "w" ? r + 1 : r - 1
        if (inB(pr, c - 1)) { var p1 = b[pr][c - 1]; if (p1 && p1.t === "p" && p1.color === by) return true }
        if (inB(pr, c + 1)) { var p2 = b[pr][c + 1]; if (p2 && p2.t === "p" && p2.color === by) return true }
        var kn = [[-2,-1],[-2,1],[-1,-2],[-1,2],[1,-2],[1,2],[2,-1],[2,1]]
        for (var i = 0; i < kn.length; i++) {
            var rr = r + kn[i][0], cc = c + kn[i][1]
            if (inB(rr, cc)) { var k = b[rr][cc]; if (k && k.t === "n" && k.color === by) return true }
        }
        var kd = [[-1,-1],[-1,0],[-1,1],[0,-1],[0,1],[1,-1],[1,0],[1,1]]
        for (var j = 0; j < kd.length; j++) {
            var kr = r + kd[j][0], kc = c + kd[j][1]
            if (inB(kr, kc)) { var kk = b[kr][kc]; if (kk && kk.t === "k" && kk.color === by) return true }
        }
        var dirsB = [[-1,-1],[-1,1],[1,-1],[1,1]]
        for (var d = 0; d < dirsB.length; d++) {
            var br = r + dirsB[d][0], bc = c + dirsB[d][1]
            while (inB(br, bc)) {
                var bp = b[br][bc]
                if (bp) {
                    if (bp.color === by && (bp.t === "b" || bp.t === "q")) return true
                    break
                }
                br += dirsB[d][0]; bc += dirsB[d][1]
            }
        }
        var dirsR = [[-1,0],[1,0],[0,-1],[0,1]]
        for (var e = 0; e < dirsR.length; e++) {
            var r2 = r + dirsR[e][0], c2 = c + dirsR[e][1]
            while (inB(r2, c2)) {
                var rp = b[r2][c2]
                if (rp) {
                    if (rp.color === by && (rp.t === "r" || rp.t === "q")) return true
                    break
                }
                r2 += dirsR[e][0]; c2 += dirsR[e][1]
            }
        }
        return false
    }

    function inCheck(b, color) {
        var k = findKing(b, color)
        if (!k) return true
        return attacked(b, k[0], k[1], color === "w" ? "b" : "w")
    }

    function addMove(list, fr, fc, tr, tc, extra) {
        if (!inB(tr, tc)) return
        var m = { fr: fr, fc: fc, tr: tr, tc: tc }
        if (extra) for (var k in extra) m[k] = extra[k]
        list.push(m)
    }

    function pseudoMoves(s, color) {
        var b = s.board, out = [], r, c, p
        var dir = color === "w" ? -1 : 1
        var startRow = color === "w" ? 6 : 1
        var promoRow = color === "w" ? 0 : 7
        var lastRow = color === "w" ? 7 : 0
        for (r = 0; r < 8; r++) for (c = 0; c < 8; c++) {
            p = b[r][c]
            if (!p || p.color !== color) continue
            if (p.t === "p") {
                if (inB(r + dir, c) && !b[r + dir][c]) {
                    addMove(out, r, c, r + dir, c, r + dir === promoRow ? { promo: true } : null)
                    if (r === startRow && !b[r + 2 * dir][c])
                        addMove(out, r, c, r + 2 * dir, c, { double: true })
                }
                for (var dc = -1; dc <= 1; dc += 2) {
                    var tr = r + dir, tc = c + dc
                    if (!inB(tr, tc)) continue
                    if (b[tr][tc] && b[tr][tc].color !== color)
                        addMove(out, r, c, tr, tc, tr === promoRow ? { promo: true } : null)
                    else if (s.ep && s.ep[0] === tr && s.ep[1] === tc && !b[tr][tc])
                        addMove(out, r, c, tr, tc, { ep: true })
                }
            } else if (p.t === "n") {
                var kn = [[-2,-1],[-2,1],[-1,-2],[-1,2],[1,-2],[1,2],[2,-1],[2,1]]
                for (var i = 0; i < kn.length; i++) {
                    var nr = r + kn[i][0], nc = c + kn[i][1]
                    if (inB(nr, nc) && (!b[nr][nc] || b[nr][nc].color !== color)) addMove(out, r, c, nr, nc)
                }
            } else if (p.t === "k") {
                var kd = [[-1,-1],[-1,0],[-1,1],[0,-1],[0,1],[1,-1],[1,0],[1,1]]
                for (var j = 0; j < kd.length; j++) {
                    var kb = r + kd[j][0], kc = c + kd[j][1]
                    if (inB(kb, kc) && (!b[kb][kc] || b[kb][kc].color !== color)) addMove(out, r, c, kb, kc)
                }
                if (!inCheck(b, color)) {
                    var opp = color === "w" ? "b" : "w"
                    var rowK = color === "w" ? 7 : 0
                    if (r === rowK && c === 4 && b[rowK][7] && b[rowK][7].t === "r" && b[rowK][7].color === color) {
                        var canK = color === "w" ? s.castling.wK : s.castling.bK
                        if (canK && !b[rowK][5] && !b[rowK][6] &&
                            !attacked(b, rowK, 5, opp) && !attacked(b, rowK, 6, opp))
                            addMove(out, r, c, rowK, 6, { castle: "K" })
                    }
                    if (r === rowK && c === 4 && b[rowK][0] && b[rowK][0].t === "r" && b[rowK][0].color === color) {
                        var canQ = color === "w" ? s.castling.wQ : s.castling.bQ
                        if (canQ && !b[rowK][1] && !b[rowK][2] && !b[rowK][3] &&
                            !attacked(b, rowK, 3, opp) && !attacked(b, rowK, 2, opp))
                            addMove(out, r, c, rowK, 2, { castle: "Q" })
                    }
                }
            } else {
                var dirs = []
                if (p.t === "b" || p.t === "q") dirs = dirs.concat([[-1,-1],[-1,1],[1,-1],[1,1]])
                if (p.t === "r" || p.t === "q") dirs = dirs.concat([[-1,0],[1,0],[0,-1],[0,1]])
                for (var d = 0; d < dirs.length; d++) {
                    var sr = r + dirs[d][0], sc = c + dirs[d][1]
                    while (inB(sr, sc)) {
                        if (!b[sr][sc]) { addMove(out, r, c, sr, sc); sr += dirs[d][0]; sc += dirs[d][1]; continue }
                        if (b[sr][sc].color !== color) addMove(out, r, c, sr, sc)
                        break
                    }
                }
            }
        }
        return out
    }

    function makeMove(s, m) {
        var n = cloneState(s)
        var b = n.board
        var p = b[m.fr][m.fc]
        if (!p) return n
        var cap = b[m.tr][m.tc]
        if (m.ep) {
            var epRow = m.fr
            var epPiece = b[epRow][m.tc]
            if (epPiece && epPiece.t === "p" && epPiece.color !== p.color) {
                cap = epPiece
                b[epRow][m.tc] = null
            }
        }
        b[m.tr][m.tc] = { t: p.t, color: p.color }
        b[m.fr][m.fc] = null
        if (p.t === "p" && (m.tr === 0 || m.tr === 7)) b[m.tr][m.tc].t = m.promo || "q"
        if (m.castle === "K") { b[m.fr][5] = b[m.fr][7]; b[m.fr][7] = null }
        else if (m.castle === "Q") { b[m.fr][3] = b[m.fr][0]; b[m.fr][0] = null }
        n.ep = null
        if (p.t === "p" && Math.abs(m.tr - m.fr) === 2) n.ep = [(m.fr + m.tr) / 2, m.fc]
        if (p.t === "k") {
            if (p.color === "w") { n.castling.wK = false; n.castling.wQ = false }
            else { n.castling.bK = false; n.castling.bQ = false }
        }
        if (p.t === "r") {
            if (m.fr === 7 && m.fc === 0) n.castling.wQ = false
            if (m.fr === 7 && m.fc === 7) n.castling.wK = false
            if (m.fr === 0 && m.fc === 0) n.castling.bQ = false
            if (m.fr === 0 && m.fc === 7) n.castling.bK = false
        }
        if (cap && cap.t === "r") {
            if (m.tr === 7 && m.tc === 0) n.castling.wQ = false
            if (m.tr === 7 && m.tc === 7) n.castling.wK = false
            if (m.tr === 0 && m.tc === 0) n.castling.bQ = false
            if (m.tr === 0 && m.tc === 7) n.castling.bK = false
        }
        n.halfmove = (p.t === "p" || cap) ? 0 : s.halfmove + 1
        if (s.turn === "b") n.fullmove = s.fullmove + 1
        n.turn = s.turn === "w" ? "b" : "w"
        return n
    }

    function legalMovesFor(s, color) {
        var ps = pseudoMoves(s, color), out = []
        for (var i = 0; i < ps.length; i++) {
            var ns = makeMove(s, ps[i])
            if (!inCheck(ns.board, color)) {
                var mv = ps[i]
                mv.cap = capAt(s.board, mv, ns)
                out.push(mv)
            }
        }
        return out
    }

    function capAt(b, m, ns) {
        if (m.ep) return { t: "p", color: b[m.fr][m.fc].color === "w" ? "b" : "w" }
        return b[m.tr][m.tc]
    }

    function allLegal(s) { return legalMovesFor(s, s.turn) }

    readonly property var pstP: [
        [0,0,0,0,0,0,0,0],[50,50,50,50,50,50,50,50],[10,10,20,30,30,20,10,10],[5,5,10,25,25,10,5,5],
        [0,0,0,22,22,0,0,0],[5,-5,-10,0,0,-10,-5,5],[5,10,10,-20,-20,10,10,5],[0,0,0,0,0,0,0,0]
    ]
    readonly property var pstN: [
        [-50,-40,-30,-30,-30,-30,-40,-50],[-40,-20,0,0,0,0,-20,-40],[-30,0,10,15,15,10,0,-30],[-30,5,15,20,20,15,5,-30],
        [-30,0,15,20,20,15,0,-30],[-30,5,10,15,15,10,5,-30],[-40,-20,0,5,5,0,-20,-40],[-50,-40,-30,-30,-30,-30,-40,-50]
    ]

    function computeMaterialDiff(b) {
        var val = { p: 1, n: 3, b: 3, r: 5, q: 9, k: 0 }
        var diff = 0
        for (var r = 0; r < 8; r++) for (var c = 0; c < 8; c++) {
            var p = b[r][c]
            if (!p) continue
            diff += p.color === "w" ? val[p.t] : -val[p.t]
        }
        return diff
    }

    function evaluate(b, forColor) {
        var val = { p: 100, n: 320, b: 330, r: 500, q: 900, k: 0 }
        var score = 0
        for (var r = 0; r < 8; r++) for (var c = 0; c < 8; c++) {
            var p = b[r][c]
            if (!p) continue
            var pr = p.color === "w" ? r : 7 - r
            var cd = Math.abs(3.5 - r) + Math.abs(3.5 - c)
            var pst = Math.round((7 - cd) * 2)
            if (p.t === "p") pst = pstP[pr][c]
            else if (p.t === "n") pst = pstN[pr][c]
            var v = val[p.t] + pst
            score += p.color === forColor ? v : -v
        }
        return score
    }

    function orderMoves(moves) {
        moves.sort(function(a, b) {
            return ((b.cap ? 10 : 0) + (b.promo ? 8 : 0)) - ((a.cap ? 10 : 0) + (a.promo ? 8 : 0))
        })
        return moves
    }

    function alphaBeta(s, depth, alpha, beta, maximizing, rootColor) {
        var turn = s.turn
        var moves = orderMoves(legalMovesFor(s, turn))
        if (moves.length === 0) {
            if (inCheck(s.board, turn)) return turn === rootColor ? -100000 - depth : 100000 + depth
            return 0
        }
        if (depth <= 0) return evaluate(s.board, rootColor)
        if (maximizing) {
            var best = -999999
            for (var i = 0; i < moves.length; i++) {
                var sc = alphaBeta(makeMove(s, moves[i]), depth - 1, alpha, beta, false, rootColor)
                if (sc > best) best = sc
                if (best > alpha) alpha = best
                if (alpha >= beta) break
            }
            return best
        } else {
            var bestMin = 999999
            for (var j = 0; j < moves.length; j++) {
                var scMin = alphaBeta(makeMove(s, moves[j]), depth - 1, alpha, beta, true, rootColor)
                if (scMin < bestMin) bestMin = scMin
                if (beta > bestMin) beta = bestMin
                if (alpha >= beta) break
            }
            return bestMin
        }
    }

    function aiPickMove(s, depth, forColor) {
        var d = depth !== undefined ? depth : aiDepth
        var col = forColor || "b"
        var moves = orderMoves(legalMovesFor(s, col))
        if (moves.length === 0) return null
        var best = null, bestScore = -999999
        for (var i = 0; i < moves.length; i++) {
            var ns = makeMove(s, moves[i])
            var total = alphaBeta(ns, Math.max(0, d - 1), -999999, 999999, false, col) + Math.random() * 4
            if (total > bestScore) { bestScore = total; best = moves[i] }
        }
        return best
    }

    function showHint() {
        if (gameOver || aiThinking || st.turn !== "w") return
        hintMove = aiPickMove(st, 2, "w")
        refresh()
    }

    function moveText(s, m) {
        var p = s.board[m.fr][m.fc]
        var files = "abcdefgh"
        var from = files[m.fc] + (8 - m.fr)
        var to = files[m.tc] + (8 - m.tr)
        var label = (p ? p.t.toUpperCase() : "?") + (m.cap ? "x" : "-") + from + "-" + to
        if (m.castle === "K") label = "O-O"
        if (m.castle === "Q") label = "O-O-O"
        if (m.promo) label += "=Q"
        return label
    }

    function applyMove(m) {
        var mover = st.turn
        if (m.promo) m.promo = root.promoPiece
        var txt = moveText(st, m)
        var cap = capAt(st.board, m, null)
        var p = st.board[m.fr][m.fc]
        var capturedPiece = null
        if (m.ep) capturedPiece = { t: "p", color: mover === "w" ? "b" : "w" }
        else if (st.board[m.tr][m.tc]) capturedPiece = { t: st.board[m.tr][m.tc].t, color: st.board[m.tr][m.tc].color }
        var ns = makeMove(st, m)
        if (capturedPiece) {
            if (mover === "w") capturedByWhite = capturedByWhite.concat([capturedPiece])
            else capturedByBlack = capturedByBlack.concat([capturedPiece])
        }
        st = ns
        lastMove = { fr: m.fr, fc: m.fc, tr: m.tr, tc: m.tc }
        hintMove = null
        materialDiff = computeMaterialDiff(st.board)
        history = history.concat([(mover === "w" ? "White: " : "Black AI: ") + txt])
        selR = -1; selC = -1; whiteMoves = []
        evaluateGameState()
        refresh()
        if (!gameOver && st.turn === "b") {
            aiThinking = true
            statusText = "Black is thinking..."
            aiTimer.restart()
        }
    }

    function evaluateGameState() {
        var moves = allLegal(st)
        if (moves.length === 0) {
            gameOver = true; aiThinking = false
            if (inCheck(st.board, st.turn))
                statusText = st.turn === "w" ? "Checkmate. Black wins." : "Checkmate. White (Prime Operator) wins."
            else
                statusText = "Stalemate. Draw."
            return
        }
        if (inCheck(st.board, st.turn))
            statusText = (st.turn === "w" ? "White (Prime Operator)" : "Black") + " is in check."
        else
            statusText = st.turn === "w" ? "White (Prime Operator) to move" : "Black to move"
    }

    function refresh() {
        var list = []
        var checkK = (!gameOver && inCheck(st.board, st.turn)) ? findKing(st.board, st.turn) : null
        for (var vi = 0; vi < 8; vi++) for (var vj = 0; vj < 8; vj++) {
            var r = boardFlipped ? 7 - vi : vi
            var c = boardFlipped ? 7 - vj : vj
            var p = st.board[r][c]
            var canMove = false
            for (var i = 0; i < whiteMoves.length; i++) {
                if (whiteMoves[i].tr === r && whiteMoves[i].tc === c) { canMove = true; break }
            }
            var isLast = lastMove !== null && ((lastMove.fr === r && lastMove.fc === c) || (lastMove.tr === r && lastMove.tc === c))
            var isHint = hintMove !== null && ((hintMove.fr === r && hintMove.fc === c) || (hintMove.tr === r && hintMove.tc === c))
            var isCheck = checkK !== null && checkK[0] === r && checkK[1] === c
            list.push({
                r: r, c: c, vi: vi, vj: vj,
                p: p ? { t: p.t, color: p.color } : null,
                selected: selR === r && selC === c,
                target: canMove,
                lastMoved: isLast,
                hinted: isHint,
                checked: isCheck
            })
        }
        squares = list
    }

    function onSquare(r, c) {
        if (gameOver || aiThinking || st.turn !== "w") return
        if (selR >= 0) {
            for (var i = 0; i < whiteMoves.length; i++) {
                var m = whiteMoves[i]
                if (m.tr === r && m.tc === c) { applyMove(m); return }
            }
        }
        var p = st.board[r][c]
        if (p && p.color === "w") {
            selR = r; selC = c
            whiteMoves = legalMovesFor(st, "w").filter(function(m) { return m.fr === r && m.fc === c })
        } else {
            selR = -1; selC = -1; whiteMoves = []
        }
        refresh()
    }

    function undo() {
        if (aiThinking) return
        if (history.length < 2) return
        var target = history.slice(0, history.length - 2)
        // Rebuild from the start to keep the state exact.
        var s = {
            board: startBoard(), turn: "w",
            castling: { wK: true, wQ: true, bK: true, bQ: true },
            ep: null, halfmove: 0, fullmove: 1
        }
        // Simpler: only undo to a new game when history is short; keep full replay below.
        var replay = st
        newGame()
        var oldHistory = history
        // Use stored snapshot stack instead.
        if (snapshots.length > 0) {
            var snap = snapshots.pop()
            st = snap
            history = oldHistory.slice(0, oldHistory.length - 2)
            gameOver = false
            evaluateGameState()
            refresh()
        } else {
            newGame()
        }
    }

    property var snapshots: []

    // Keep a snapshot before each white move for Undo.
    function rememberSnapshot() {
        snapshots = snapshots.concat([cloneState(st)])
        if (snapshots.length > 40) snapshots = snapshots.slice(snapshots.length - 40)
    }

    Timer {
        id: aiTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (gameOver) { aiThinking = false; return }
            var mv = aiPickMove(st)
            aiThinking = false
            if (mv) applyMove(mv)
            else { evaluateGameState(); refresh() }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        HaHead {
            title: "Chess"
            subtitle: "White: Prime Operator • Black: chess engine"
            glyph: "♟"
            tint: "#8a6d3b"
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: 12
            color: HarmattanTheme.bgCard
            border.color: HarmattanTheme.borderSubtle
            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: root.statusText
                    color: root.gameOver ? HarmattanTheme.accentWarn : HarmattanTheme.textPrimary
                    font.pixelSize: 13; font.bold: true
                    elide: Text.ElideRight
                }
                BusyIndicator { visible: root.aiThinking; running: root.aiThinking; Layout.preferredWidth: 20; Layout.preferredHeight: 20 }
                Button { text: "Hint"; enabled: !root.gameOver && !root.aiThinking && root.st && root.st.turn === "w"; onClicked: root.showHint() }
                Button { text: "Flip"; onClicked: { root.boardFlipped = !root.boardFlipped; root.refresh() } }
                Button { text: "Undo"; enabled: root.history.length >= 2 && !root.aiThinking; onClicked: root.undo() }
                Button { text: "New game"; highlighted: true; onClicked: root.newGame() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            Rectangle {
                Layout.preferredWidth: Math.min(root.height - 220, root.width * 0.62)
                Layout.preferredHeight: Layout.preferredWidth
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                radius: 8
                color: "#0d1b27"
                border.color: HarmattanTheme.borderSubtle
                Grid {
                    id: grid
                    anchors.fill: parent
                    anchors.margins: 3
                    columns: 8
                    Repeater {
                        model: root.squares
                        Rectangle {
                            width: grid.width / 8
                            height: grid.height / 8
                            color: modelData.checked ? "#c92a2a"
                                : (modelData.target ? "#4f8f6a"
                                : (modelData.lastMoved ? ((modelData.r + modelData.c) % 2 === 0 ? "#cdd26a" : "#aaa23a")
                                : ((modelData.r + modelData.c) % 2 === 0 ? "#e9dcc0" : "#7a5a3a")))
                            border.color: modelData.selected ? HarmattanTheme.accentCyan : (modelData.hinted ? HarmattanTheme.accentWarn : "transparent")
                            border.width: (modelData.selected || modelData.hinted) ? 2 : 0
                            Text {
                                visible: modelData.vj === 0
                                anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 2
                                text: String(8 - modelData.r)
                                font.pixelSize: 8; font.bold: true; opacity: 0.6
                                color: (modelData.r + modelData.c) % 2 === 0 ? "#7a5a3a" : "#e9dcc0"
                            }
                            Text {
                                visible: modelData.vi === 7
                                anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 2
                                text: "abcdefgh"[modelData.c]
                                font.pixelSize: 8; font.bold: true; opacity: 0.6
                                color: (modelData.r + modelData.c) % 2 === 0 ? "#7a5a3a" : "#e9dcc0"
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: modelData.p !== null
                                text: modelData.p ? root.piecesText[modelData.p.t] : ""
                                color: modelData.p && modelData.p.color === "w" ? "#f8fafc" : "#111111"
                                font.pixelSize: Math.max(16, parent.height * 0.7)
                                style: Text.Outline
                                styleColor: modelData.p && modelData.p.color === "w" ? "#111111" : "#f8fafc"
                            }
                            Rectangle {
                                visible: modelData.target && modelData.p === null
                                anchors.centerIn: parent
                                width: parent.width * 0.22; height: width; radius: width / 2
                                color: "#0b2a1d"
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (!root.gameOver && !root.aiThinking && root.st.turn === "w" && root.st.board[modelData.r][modelData.c] && root.st.board[modelData.r][modelData.c].color === "w")
                                        root.rememberSnapshot()
                                    root.onSquare(modelData.r, modelData.c)
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                Text { text: "PRIME OPERATOR (WHITE)"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true }
                Text { text: "You play White. Tap a white piece, then tap a green target square."; color: HarmattanTheme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Text { text: "BLACK ENGINE DEPTH"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.topMargin: 4 }
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: [{ d: 1, l: "Casual" }, { d: 2, l: "Standard" }, { d: 3, l: "Strong" }]
                        Button {
                            text: modelData.l
                            highlighted: root.aiDepth === modelData.d
                            onClicked: root.aiDepth = modelData.d
                        }
                    }
                }
                Text { text: "PROMOTE PAWN TO"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.topMargin: 4 }
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: [{ t: "q", l: "♛" }, { t: "r", l: "♜" }, { t: "b", l: "♝" }, { t: "n", l: "♞" }]
                        Button {
                            text: modelData.l
                            highlighted: root.promoPiece === modelData.t
                            onClicked: root.promoPiece = modelData.t
                        }
                    }
                }
                Text { text: "Captured by White: " + root.capturedByWhite.map(function(p) { return root.piecesText[p.t] }).join(" ") + (root.materialDiff > 0 ? " (+" + root.materialDiff + ")" : ""); color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                Text { text: "Captured by Black: " + root.capturedByBlack.map(function(p) { return root.piecesText[p.t] }).join(" ") + (root.materialDiff < 0 ? " (+" + (-root.materialDiff) + ")" : ""); color: HarmattanTheme.textSecondary; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }

                Text { text: "MOVE HISTORY"; color: HarmattanTheme.accentCyan; font.pixelSize: 10; font.bold: true; Layout.topMargin: 6 }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 3
                    model: root.history
                    delegate: Text { text: modelData; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                    Text { anchors.centerIn: parent; visible: root.history.length === 0; text: "No moves yet."; color: HarmattanTheme.textMuted; font.pixelSize: 11 }
                }
            }
        }
    }
}
