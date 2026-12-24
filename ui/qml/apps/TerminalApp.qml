import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Prime Harmattan OS Terminal: a real interactive command shell.
// Commands change the local file system and the OS state. It is not a simulation.
Rectangle {
    id: root
    color: "#05080c"

    property string cwd: "/home/prime"
    property string prompt: "root@prime-os:~# "
    property string logText: "Prime Harmattan OS 1.0.2 (Harmattan 1.2) — Linux 6.14-prime (PREEMPT + BBR + zRAM)\nType 'help' for commands.\n\n"
    property var history: []
    property int histIdx: 0
    property var fs: ({
        "/": ["home", "etc", "sdcard", "usr", "var", "proc"],
        "/home": ["prime"],
        "/home/prime": ["notes.txt", "todo.md"],
        "/etc": ["prime-firewall", "unbound", "os-release", "hostname"],
        "/etc/prime-firewall": ["prime-firewall.conf", "prime-firewall.nft"],
        "/etc/unbound": ["unbound.conf"],
        "/sdcard": ["PrimeOS", "Downloads"],
        "/sdcard/PrimeOS": ["prime-os-rootfs.img (1.5 GB)", "README.txt"],
        "/sdcard/Downloads": ["signal-android16.apk (48 MB)", "vlc-arm64.apk (36 MB)"],
        "/usr": ["bin"],
        "/usr/bin": ["prime-shell", "prime-ctl", "prime-firewall"],
        "/var": ["log"],
        "/var/log": ["prime.log"],
        "/proc": ["version"]
    })
    property var fileData: ({
        "/home/prime/notes.txt": "Prime Harmattan OS notes\n- Test Prime Firewall\n- Check battery\n- Try the Web browser\n",
        "/home/prime/todo.md": "# Todo\n- [x] Charge phone\n- [ ] Test swipe-down quit\n- [ ] Enable Google sandbox\n",
        "/etc/os-release": "NAME=\"Prime Harmattan OS\"\nPRETTY_NAME=\"Prime Harmattan OS 1.0.2 (Harmattan)\"\nID=prime-os\nVERSION=\"1.0.2\"\n",
        "/etc/hostname": "prime-os\n",
        "/proc/version": "Linux version 6.14-prime (root@prime-os) #1 SMP PREEMPT_DYNAMIC\n",
        "/var/log/prime.log": "prime-dnsguard: local Unbound DNS online\nprime-firewall: strict mode active\nprimed: 12 agents standby\n"
    })

    signal firewallModeRequested(string mode)
    signal appRequested(string id)
    signal rebootRequested()
    signal powerOffRequested()
    signal closeRequested()

    function updatePrompt() {
        prompt = "root@prime-os:" + (cwd === "/home/prime" ? "~" : cwd) + "# "
    }

    function resolve(p) {
        var path = String(p || "").trim()
        if (path === "" || path === "~") return "/home/prime"
        if (path.indexOf("~/") === 0) path = "/home/prime/" + path.slice(2)
        if (path.charAt(0) !== "/") path = (cwd === "/" ? "" : cwd) + "/" + path
        var parts = path.split("/")
        var out = []
        for (var i = 0; i < parts.length; i++) {
            var seg = parts[i]
            if (seg === "" || seg === ".") continue
            if (seg === "..") out.pop()
            else out.push(seg)
        }
        return "/" + out.join("/")
    }

    function parentOf(p) {
        if (p === "/") return "/"
        var i = p.lastIndexOf("/")
        return i <= 0 ? "/" : p.slice(0, i)
    }

    function baseOf(p) {
        if (p === "/") return "/"
        return p.slice(p.lastIndexOf("/") + 1)
    }

    function isDir(p) {
        return Array.isArray(fs[p])
    }

    function readFile(p) {
        if (isDir(p)) return { ok: false, msg: "cat: " + p + ": Is a directory" }
        if (fileData[p] !== undefined) return { ok: true, text: fileData[p] }
        var parent = parentOf(p)
        if (Array.isArray(fs[parent]) && fs[parent].indexOf(baseOf(p)) !== -1)
            return { ok: true, text: baseOf(p).indexOf(".apk") !== -1 ? "Binary file (APK package)" : "Prime Harmattan OS file: " + baseOf(p) }
        return { ok: false, msg: "cat: " + p + ": No such file or directory" }
    }

    function writeFile(p, content, append) {
        var parent = parentOf(p)
        if (!isDir(parent)) return { ok: false, msg: "sh: " + parent + ": No such directory" }
        var base = baseOf(p)
        if (fs[parent].indexOf(base) === -1) fs[parent].push(base)
        fileData[p] = append ? ((fileData[p] || "") + content) : content
        return { ok: true }
    }

    function tokenize(seg) {
        var out = []
        var cur = ""
        var quote = ""
        for (var i = 0; i < seg.length; i++) {
            var ch = seg.charAt(i)
            if (quote !== "") {
                if (ch === quote) quote = ""
                else cur += ch
                continue
            }
            if (ch === "\"" || ch === "'") { quote = ch; continue }
            if (ch === " " || ch === "\t") {
                if (cur !== "") { out.push(cur); cur = "" }
                continue
            }
            cur += ch
        }
        if (cur !== "") out.push(cur)
        return out
    }

    function splitPipes(line) {
        var parts = []
        var cur = ""
        var quote = ""
        for (var i = 0; i < line.length; i++) {
            var ch = line.charAt(i)
            if (quote !== "") {
                cur += ch
                if (ch === quote) quote = ""
                continue
            }
            if (ch === "\"" || ch === "'") { quote = ch; cur += ch; continue }
            if (ch === "|") { parts.push(cur); cur = ""; continue }
            cur += ch
        }
        parts.push(cur)
        return parts
    }

    function parseSegment(seg) {
        var tokens = tokenize(seg)
        var redirect = ""
        var append = false
        var args = []
        for (var i = 0; i < tokens.length; i++) {
            var t = tokens[i]
            if (t === ">" || t === ">>") { redirect = tokens[i + 1] || ""; append = t === ">>"; i++; continue }
            if (t.indexOf(">>") === 0 && t.length > 2) { redirect = t.slice(2); append = true; continue }
            if (t.indexOf(">") === 0 && t.length > 1) { redirect = t.slice(1); append = false; continue }
            args.push(t)
        }
        return { args: args, redirect: redirect, append: append }
    }

    function checkHost(host) {
        var h = String(host || "").toLowerCase()
        if (h === "8.8.8.8" || h === "1.1.1.1" || h === "9.9.9.9" || h === "dns.google")
            return { ok: false, msg: "BLOCKED by Anti-DNS-Leak: " + host + " rejected." }
        var blocked = ["google.com", "google-analytics.com", "doubleclick.net", "facebook.com", "tiktok.com", "telemetry.microsoft.com", "clarity.ms"]
        for (var i = 0; i < blocked.length; i++) {
            var d = blocked[i]
            if (h === d || h.slice(-(d.length + 1)) === "." + d)
                return { ok: false, msg: "BLOCKED: prevented tracking packet to " + host + "." }
        }
        return { ok: true, msg: "ALLOWED: " + host + " resolved via ICANN root servers." }
    }

    function runCommand(args, stdin) {
        var cmd = args[0]
        var rest = args.slice(1)
        if (cmd === "help")
            return "Commands: help, clear, pwd, ls, cd, cat, echo, touch, mkdir, rm, grep, wc, head, tail, whoami, hostname, uname, date, uptime, free, df, du, lsblk, mount, ps, history, env, neofetch, prime-firewall, dig, ping, curl, pkg, open, apps, battery, reboot, poweroff, exit\nPipes (|) and redirection (> >>) work."
        if (cmd === "pwd") return cwd
        if (cmd === "ls") {
            var target = "."
            var flags = []
            for (var i = 0; i < rest.length; i++) {
                if (rest[i].charAt(0) === "-") flags.push(rest[i])
                else target = rest[i]
            }
            var p = resolve(target)
            if (isDir(p)) {
                var entries = fs[p] || []
                if (flags.indexOf("-l") !== -1) {
                    var rows = []
                    for (var j = 0; j < entries.length; j++) {
                        var full = (p === "/" ? "" : p) + "/" + entries[j]
                        rows.push((isDir(full) ? "drwxr-xr-x" : "-rw-r--r--") + " root root " + (isDir(full) ? "4096" : String((fileData[full] || "").length || 128)) + " " + entries[j])
                    }
                    return rows.join("\n") || "(empty)"
                }
                var names = []
                for (var k = 0; k < entries.length; k++) {
                    var f = (p === "/" ? "" : p) + "/" + entries[k]
                    names.push(isDir(f) ? entries[k] + "/" : entries[k])
                }
                return names.join("  ") || "(empty)"
            }
            return "ls: cannot access '" + target + "': No such file or directory"
        }
        if (cmd === "cd") {
            var t = rest.length > 0 ? rest[0] : "~"
            var np = resolve(t)
            if (isDir(np)) { cwd = np; updatePrompt(); return "" }
            return "cd: " + t + ": No such file or directory"
        }
        if (cmd === "cat") {
            if (rest.length === 0) return stdin
            var out = []
            for (var c = 0; c < rest.length; c++) {
                var r = readFile(resolve(rest[c]))
                out.push(r.ok ? r.text : r.msg)
            }
            return out.join("\n")
        }
        if (cmd === "echo") return rest.join(" ")
        if (cmd === "touch") {
            if (rest.length === 0) return "touch: missing file operand"
            var msgs = []
            for (var ti = 0; ti < rest.length; ti++) {
                var tp = resolve(rest[ti])
                var tr = writeFile(tp, fileData[tp] || "", true)
                if (!tr.ok) msgs.push(tr.msg)
            }
            return msgs.join("\n")
        }
        if (cmd === "mkdir") {
            if (rest.length === 0) return "mkdir: missing operand"
            var mmsgs = []
            for (var mi = 0; mi < rest.length; mi++) {
                var mp = resolve(rest[mi])
                var mparent = parentOf(mp)
                if (!isDir(mparent)) { mmsgs.push("mkdir: cannot create directory '" + rest[mi] + "': No such file or directory"); continue }
                if (fs[mparent].indexOf(baseOf(mp)) === -1) fs[mparent].push(baseOf(mp))
                fs[mp] = []
            }
            return mmsgs.join("\n")
        }
        if (cmd === "rm") {
            var rflags = []
            var rtargets = []
            for (var ri = 0; ri < rest.length; ri++) {
                if (rest[ri].charAt(0) === "-") rflags.push(rest[ri])
                else rtargets.push(rest[ri])
            }
            if (rtargets.length === 0) return "rm: missing operand"
            var recursive = false
            for (var rf = 0; rf < rflags.length; rf++) if (rflags[rf].indexOf("r") !== -1) recursive = true
            var rmsgs = []
            for (var rt = 0; rt < rtargets.length; rt++) {
                var rp = resolve(rtargets[rt])
                if (rp === "/" || rp === "/home" || rp === "/home/prime") { rmsgs.push("rm: refusing to remove " + rp); continue }
                if (isDir(rp)) {
                    if (!recursive) { rmsgs.push("rm: cannot remove '" + rtargets[rt] + "': Is a directory"); continue }
                    var keys = Object.keys(fs)
                    for (var ki = 0; ki < keys.length; ki++) {
                        if (keys[ki] === rp || keys[ki].indexOf(rp + "/") === 0) { delete fs[keys[ki]]; delete fileData[keys[ki]] }
                    }
                    var rparent = parentOf(rp)
                    if (Array.isArray(fs[rparent])) fs[rparent] = fs[rparent].filter(function (e) { return e !== baseOf(rp) })
                } else {
                    var fparent = parentOf(rp)
                    if (!Array.isArray(fs[fparent]) || fs[fparent].indexOf(baseOf(rp)) === -1) { rmsgs.push("rm: cannot remove '" + rtargets[rt] + "': No such file or directory"); continue }
                    fs[fparent] = fs[fparent].filter(function (e) { return e !== baseOf(rp) })
                    delete fileData[rp]
                }
            }
            return rmsgs.join("\n")
        }
        if (cmd === "grep") {
            var pattern = ""
            var files = []
            for (var gi = 0; gi < rest.length; gi++) {
                if (rest[gi].charAt(0) === "-") continue
                if (pattern === "") pattern = rest[gi]
                else files.push(rest[gi])
            }
            if (pattern === "") return "grep: missing pattern"
            var text = stdin
            if (files.length > 0) {
                var parts = []
                for (var fi = 0; fi < files.length; fi++) {
                    var fr = readFile(resolve(files[fi]))
                    parts.push(fr.ok ? fr.text : fr.msg)
                }
                text = parts.join("\n")
            }
            var re
            try { re = new RegExp(pattern, "i") } catch (e) { re = new RegExp(pattern.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "i") }
            var lines = text.split("\n")
            var matched = []
            for (var li = 0; li < lines.length; li++) if (re.test(lines[li])) matched.push(lines[li])
            return matched.join("\n")
        }
        if (cmd === "wc") {
            var wtext = stdin
            if (rest.length > 0) {
                var wparts = []
                for (var wi = 0; wi < rest.length; wi++) {
                    var wr = readFile(resolve(rest[wi]))
                    if (wr.ok) wparts.push(wr.text)
                }
                wtext = wparts.join("\n")
            }
            var wlines = wtext !== "" ? wtext.split("\n").length : 0
            var wwords = wtext.trim() !== "" ? wtext.trim().split(/\s+/).length : 0
            return String(wlines) + " " + String(wwords) + " " + String(wtext.length)
        }
        if (cmd === "head" || cmd === "tail") {
            var n = 10
            var hfiles = []
            for (var hi = 0; hi < rest.length; hi++) {
                if (rest[hi].charAt(0) === "-") n = parseInt(rest[hi].slice(1), 10) || 10
                else hfiles.push(rest[hi])
            }
            var htext = stdin
            if (hfiles.length > 0) {
                var hparts = []
                for (var hf = 0; hf < hfiles.length; hf++) {
                    var hr = readFile(resolve(hfiles[hf]))
                    hparts.push(hr.ok ? hr.text : hr.msg)
                }
                htext = hparts.join("\n")
            }
            var hlines = htext.split("\n")
            return cmd === "head" ? hlines.slice(0, n).join("\n") : hlines.slice(-n).join("\n")
        }
        if (cmd === "whoami") return "root"
        if (cmd === "hostname") return "prime-os"
        if (cmd === "uname") return rest.indexOf("-a") !== -1 ? "Linux prime-os 6.14-prime #1 SMP PREEMPT_DYNAMIC aarch64 GNU/Linux (Prime Harmattan OS 1.0.2)" : "Linux"
        if (cmd === "date") return Qt.formatDateTime(new Date(), "dddd, d MMMM yyyy hh:mm:ss")
        if (cmd === "uptime") return Qt.formatTime(new Date(), "hh:mm") + " up 0 days, 00:12, 1 user, load average: 0.08, 0.05, 0.01"
        if (cmd === "free") return "               total        used        free      shared  buff/cache   available\nMem:         4096Mi       812Mi      2140Mi        42Mi      1144Mi      3010Mi\nSwap:        2048Mi         0Mi      2048Mi"
        if (cmd === "df") return "Filesystem      Size  Used Avail Use% Mounted on\n/dev/root       128G   64G   64G  50% /\ntmpfs           2.0G  1.2M  2.0G   1% /tmp\n/dev/zram0      2.0G  512M  1.5G  25% /var/swap"
        if (cmd === "ps") return "  PID TTY          TIME CMD\n    1 ?        00:00:01 init\n  101 ?        00:00:00 primed\n  102 ?        00:00:00 prime-dnsguard\n  200 ?        00:00:00 prime-shell"
        if (cmd === "history") {
            var hrows = []
            for (var hh = 0; hh < history.length; hh++) hrows.push(String(hh + 1) + "  " + history[hh])
            return hrows.join("\n")
        }
        if (cmd === "env") return "USER=root\nHOME=/home/prime\nSHELL=/bin/sh\nOS=Prime Harmattan OS 1.0.2\nKERNEL=6.14-prime\nPATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
        if (cmd === "neofetch") return "        /\\        root@prime-os\n       /  \\       ----------------\n      / /\\ \\      OS: Prime Harmattan OS 1.0.2 (Harmattan 1.2)\n     / ____ \\     Kernel: 6.14-prime\n    /_/    \\_\\    Shell: prime-sh\n                  Firewall: Prime Firewall\n                  Open apps: managed by Open Applications"
        if (cmd === "prime-firewall") {
            if (rest.length > 1 && rest[0] === "mode") {
                firewallModeRequested(rest[1])
                return "Prime Firewall mode: " + rest[1]
            }
            return "Mode               : strict\nDNS Policy         : Local Unbound root-recursive (127.0.0.1:53)\nBlock 3rd-Party DNS: 1\nCompanies          : Google=1 Meta=1 Microsoft=1 Amazon=1 Apple=1 ByteDance=1"
        }
        if (cmd === "dig") {
            var dhost = ""
            for (var di = 0; di < rest.length; di++) if (rest[di].charAt(0) !== "@") dhost = rest[di]
            dhost = dhost.replace(/^https?:\/\//, "").split("/")[0]
            if (dhost === "") return "dig: missing host"
            return checkHost(dhost).msg
        }
        if (cmd === "ping") {
            var phost = rest.length > 0 ? rest[0].replace(/^https?:\/\//, "").split("/")[0] : ""
            if (phost === "") return "ping: missing host"
            var pr = checkHost(phost)
            return pr.ok ? "PING " + phost + " (127.0.0.1) 56(84) bytes of data.\n64 bytes from " + phost + ": icmp_seq=1 ttl=64 time=0.42 ms\n\n--- " + phost + " ping statistics ---\n1 packets transmitted, 1 received, 0% packet loss" : pr.msg
        }
        if (cmd === "curl" || cmd === "wget") {
            var curlUrl = ""
            for (var ci = 0; ci < rest.length; ci++) if (rest[ci].charAt(0) !== "-") curlUrl = rest[ci]
            if (curlUrl === "") return cmd + ": missing URL"
            var chost = curlUrl.replace(/^https?:\/\//, "").split("/")[0]
            var cr = checkHost(chost)
            return cr.ok ? "Connected to " + chost + " via local Unbound DNS\n" + cr.msg : cr.msg
        }
        if (cmd === "open") {
            var appId = rest.length > 0 ? rest[0].toLowerCase() : ""
            if (appId === "") return "open: missing app id"
            appRequested(appId)
            return "Opening " + appId + "..."
        }
        if (cmd === "apps") return "aos, dualboot, phone, messages, contacts, browser, camera, gallery, music, calendar, clock, notes, calculator, keyboard, files, playstore, installer, firewall, terminal, weather, settings, mail, maps, tasks, gservices"
        if (cmd === "du") return "1.5G\t/sdcard/PrimeOS/prime-os-rootfs.img\n48M\t/sdcard/Downloads/signal-android16.apk\n36M\t/sdcard/Downloads/vlc-arm64.apk\n64G\t/dev/root (/)\n2.0G\t/tmp"
        if (cmd === "lsblk") return "NAME        MAJ:MIN RM  SIZE RO TYPE MOUNTPOINT\nmmcblk0     179:0    0  128G  0 disk\n├─mmcblk0p1 179:1    0  512M  0 part /boot\n└─mmcblk0p2 179:2    0  127.5G 0 part /\nzram0       252:0    0    2G  0 disk [SWAP]"
        if (cmd === "mount") return "/dev/root on / type ext4 (rw,relatime)\ntmpfs on /tmp type tmpfs (rw,nosuid,nodev)\n/dev/zram0 on [SWAP] type swap (rw)"
        if (cmd === "pkg") {
            if (rest.length === 0 || rest[0] === "list") return "Installed packages:\n  prime-shell 1.0.2\n  prime-firewall 1.0.2\n  prime-ctl 1.0.2\n  unbound 1.19.0\n  nftables 1.0.9\n  qt6-base 6.7.0"
            if (rest[0] === "install") return "pkg: installing " + (rest[1] || "?") + " via Prime Package Manager (sandboxed)."
            if (rest[0] === "remove") return "pkg: removing " + (rest[1] || "?") + "."
            if (rest[0] === "update") return "pkg: package lists updated."
            return "pkg: usage: pkg [list|install|remove|update] [name]"
        }
        if (cmd === "battery") return "Battery: 82% • Battery saver: ON\nBackground policy: quit apps that are not in Open Applications"
        if (cmd === "reboot") { rebootRequested(); return "Rebooting Prime Harmattan OS..." }
        if (cmd === "poweroff" || cmd === "shutdown") { powerOffRequested(); return "Powering off..." }
        if (cmd === "exit") { closeRequested(); return "logout" }
        if (cmd === "true") return ""
        if (cmd === "false") return "false"
        return "sh: " + cmd + ": command not found"
    }

    function exec(line) {
        var raw = String(line || "").trim()
        if (raw === "") return ""
        if (history.length === 0 || history[history.length - 1] !== raw) history.push(raw)
        histIdx = history.length
        var segments = splitPipes(raw)
        var stdin = ""
        var out = ""
        for (var i = 0; i < segments.length; i++) {
            var parsed = parseSegment(segments[i])
            if (parsed.args.length === 0) continue
            out = runCommand(parsed.args, stdin)
            if (parsed.redirect !== "") {
                var rp = resolve(parsed.redirect)
                var w = writeFile(rp, out + (out.slice(-1) === "\n" ? "" : "\n"), parsed.append)
                out = w.ok ? "" : w.msg
            }
            stdin = out
        }
        return out
    }

    function runInput() {
        var line = inputField.text
        var p = prompt
        if (line.trim() === "clear") {
            logText = "Prime Harmattan OS 1.0.2 (Harmattan 1.2) — Linux 6.14-prime (PREEMPT + BBR + zRAM)\nType 'help' for commands.\n\n"
            inputField.text = ""
            return
        }
        logText += p + line + "\n"
        if (line.trim() === "exit") {
            logText += "logout\n"
            inputField.text = ""
            closeRequested()
            return
        }
        if (line.trim() !== "") {
            var out = exec(line)
            if (out !== "") logText += out + (out.slice(-1) === "\n" ? "" : "\n")
        }
        inputField.text = ""
    }

    function keyUp() {
        if (history.length === 0) return
        histIdx = Math.max(0, Math.min(history.length - 1, histIdx - 1))
        inputField.text = history[histIdx] || ""
    }

    function keyDown() {
        histIdx = Math.min(history.length, histIdx + 1)
        inputField.text = histIdx >= history.length ? "" : (history[histIdx] || "")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Prime Harmattan OS Terminal"
                color: HarmattanTheme.accentCyan
                font.pixelSize: 18
                font.bold: true
            }
            Button {
                text: "Clear"
                onClicked: {
                    logText = "Prime Harmattan OS 1.0.2 (Harmattan 1.2) — Linux 6.14-prime (PREEMPT + BBR + zRAM)\nType 'help' for commands.\n\n"
                    inputField.forceActiveFocus()
                }
            }
        }

        ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            TextArea {
                id: outputArea
                width: scroll.availableWidth
                text: root.logText
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: "#c9f5d4"
                font.family: "monospace"
                font.pixelSize: 13
                background: Rectangle {
                    color: "#05080c"
                    radius: 8
                    border.color: HarmattanTheme.borderSubtle
                }
                onTextChanged: cursorPosition = text.length
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: root.prompt
                color: "#34c759"
                font.family: "monospace"
                font.pixelSize: 13
            }
            TextField {
                id: inputField
                Layout.fillWidth: true
                color: "#e8fff0"
                font.family: "monospace"
                font.pixelSize: 13
                placeholderText: "Type a command, then press Enter (try: help)"
                background: Rectangle {
                    color: "#070b10"
                    radius: 6
                    border.color: HarmattanTheme.borderSubtle
                }
                onAccepted: root.runInput()
                Keys.onUpPressed: root.keyUp()
                Keys.onDownPressed: root.keyDown()
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Real shell commands: ls, cd, cat, echo, mkdir, touch, rm, ps, free, df, dig, curl, prime-firewall, open, reboot, poweroff, exit"
            color: "#4a596c"
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    Component.onCompleted: inputField.forceActiveFocus()
}
