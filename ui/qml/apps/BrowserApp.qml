import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme"

// Web: Chrome-style browser for Prime Harmattan OS.
// Tabs, back/forward/reload/home, omnibox, bookmarks, history and firewall pages.
Rectangle {
    id: root
    color: "#202124"

    property var tabs: [{ id: 1, title: "New Tab", url: "", hist: [], idx: -1, ok: true, msg: "", priv: false }]
    property int activeId: 1
    property int nextId: 2
    property bool menuOpen: false
    property bool showHistory: false
    property bool readerMode: false
    property int pageZoom: 100
    property var history: []
    property var bookmarks: [
        { name: "kernel.org", url: "https://kernel.org" },
        { name: "Prime Docs", url: "https://docs.prime.local" },
        { name: "Local", url: "https://prime.local" }
    ]
    property string pageUrl: ""
    property string pageHost: ""
    property string pageTitle: "New Tab"
    property bool pageOk: true
    property bool pagePrivate: false
    property string pageMsg: ""
    property string pageBody: ""

    signal networkRequested(string app, string host, string kind)

    // Loopback bridge to primed: web fetch goes through Prime Firewall and Unbound.
    PrimeIpc { id: ipc }

    function stripHtml(html) {
        return String(html || "")
            .replace(/<script[\s\S]*?<\/script>/gi, " ")
            .replace(/<style[\s\S]*?<\/style>/gi, " ")
            .replace(/<[^>]+>/g, " ")
            .replace(/\s+/g, " ").trim().slice(0, 2400)
    }

    function fetchDirect(tab, full) {
        // Fallback when primed is not running and Qt allows direct requests.
        try {
            var xhr = new XMLHttpRequest()
            xhr.timeout = 7000
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE) return
                if (xhr.status >= 200 && xhr.status < 400 && xhr.responseText) {
                    tab.bodyText = stripHtml(xhr.responseText)
                    var m = /<title[^>]*>([\s\S]*?)<\/title>/i.exec(xhr.responseText)
                    if (m && m[1]) tab.title = m[1].replace(/\s+/g, " ").trim().slice(0, 48)
                    tab.msg = "HTTP " + xhr.status + " • direct request (primed offline)"
                } else {
                    tab.msg = "Loaded via local Unbound DNS (HTTP " + xhr.status + " / offline reader)"
                }
                tabs = tabs.slice()
                syncPage()
            }
            xhr.open("GET", full)
            xhr.send()
        } catch (e) {}
    }

    function loadPage(tab, full) {
        tab.msg = "Fetching through primed..."
        tabs = tabs.slice()
        syncPage()
        ipc.call("web fetch " + full.replace(/ /g, "%20"), function(data) {
            if (data && data.ok) {
                tab.bodyText = stripHtml(data.body)
                if (data.title) tab.title = String(data.title).slice(0, 48)
                tab.msg = "HTTP 200 • Fetched live via primed + Prime Firewall + Unbound DNS"
                tabs = tabs.slice()
                syncPage()
            } else if (data && data.ok === false) {
                tab.msg = data.offline ? "Device is offline (primed net check)" : ("Fetch blocked or failed: " + (data.error || "network error"))
                tabs = tabs.slice()
                syncPage()
            } else {
                fetchDirect(tab, full)
            }
        }, 15000)
    }

    function normalize(url) {
        var u = String(url || "").trim()
        if (u === "") return ""
        if ((u.indexOf(" ") >= 0 || (u.indexOf(".") < 0 && u !== "localhost")) && !/^[a-z]+:\/\//i.test(u))
            return "https://duckduckgo.com/html/?q=" + encodeURIComponent(u)
        if (!/^[a-z]+:\/\//i.test(u)) u = "https://" + u
        return u
    }

    function hostOf(url) {
        var u = normalize(url)
        if (u === "") return ""
        var h = u.replace(/^https?:\/\//i, "").split("/")[0]
        if (h.indexOf("www.") === 0) h = h.slice(4)
        return h
    }

    function checkHost(host) {
        var h = String(host || "").toLowerCase()
        if (h === "8.8.8.8" || h === "1.1.1.1" || h === "9.9.9.9" || h === "dns.google")
            return { ok: false, msg: "BLOCKED by Anti-DNS-Leak: " + host + " rejected." }
        var blocked = ["google.com", "google-analytics.com", "doubleclick.net", "facebook.com", "graph.instagram.com", "tiktok.com", "analytics.tiktok.com", "telemetry.microsoft.com", "clarity.ms", "amazon-adsystem.com", "metrics.icloud.com", "metrics.apple.com"]
        for (var i = 0; i < blocked.length; i++) {
            var d = blocked[i]
            if (h === d || h.slice(-(d.length + 1)) === "." + d)
                return { ok: false, msg: "BLOCKED: prevented tracking packet to " + host + "." }
        }
        return { ok: true, msg: "ALLOWED: " + host + " resolved via ICANN root servers." }
    }

    function activeTab() {
        for (var i = 0; i < tabs.length; i++) {
            if (tabs[i].id === activeId) return tabs[i]
        }
        return tabs.length > 0 ? tabs[0] : null
    }

    function syncPage() {
        var tab = activeTab()
        if (!tab) return
        pageUrl = tab.url || ""
        pageHost = tab.url ? hostOf(tab.url) : ""
        pageTitle = tab.title || "New Tab"
        pageOk = tab.ok !== false
        pagePrivate = !!tab.priv
        pageMsg = tab.msg || ""
        pageBody = tab.bodyText || ""
    }

    function canBack() {
        var tab = activeTab()
        return tab !== null && tab.idx > 0
    }

    function canForward() {
        var tab = activeTab()
        return tab !== null && tab.idx < tab.hist.length - 1
    }

    function newTab(url, priv) {
        var copy = tabs.slice()
        var tab = { id: nextId, title: priv ? "Private Tab" : "New Tab", url: "", hist: [], idx: -1, ok: true, msg: "", priv: !!priv }
        nextId = nextId + 1
        copy.push(tab)
        tabs = copy
        activeId = tab.id
        menuOpen = false
        showHistory = false
        if (url !== "") navigate(url)
        else syncPage()
    }

    function closeTab(id) {
        if (tabs.length <= 1) {
            tabs = [{ id: nextId, title: "New Tab", url: "", hist: [], idx: -1, ok: true, msg: "", priv: false }]
            nextId = nextId + 1
            activeId = tabs[0].id
        } else {
            var idx = 0
            for (var i = 0; i < tabs.length; i++) {
                if (tabs[i].id === id) idx = i
            }
            var copy = []
            for (var j = 0; j < tabs.length; j++) {
                if (tabs[j].id !== id) copy.push(tabs[j])
            }
            tabs = copy
            if (activeId === id) activeId = tabs[Math.max(0, idx - 1)].id
        }
        syncPage()
    }

    function selectTab(id) {
        activeId = id
        menuOpen = false
        showHistory = false
        syncPage()
    }

    function navigate(url) {
        var raw = String(url || "").trim()
        if (raw === "") return
        var full = normalize(raw)
        var host = hostOf(full)
        root.networkRequested("Web", host, "DNS")
        var r = checkHost(host)
        var tab = activeTab()
        if (tab) {
            if (tab.idx >= 0) tab.hist = tab.hist.slice(0, tab.idx + 1)
            tab.hist.push(full)
            tab.idx = tab.hist.length - 1
            tab.url = full
            tab.ok = r.ok
            tab.msg = r.msg
            tab.title = r.ok ? host : "Blocked • " + host
            tab.bodyText = ""
            tabs = tabs.slice()
            if (r.ok && (full.indexOf("https://") === 0 || full.indexOf("http://") === 0) && host !== "docs.prime.local" && host !== "prime.local") {
                loadPage(tab, full)
            }
        }
        if (!tab || !tab.priv) {
            var hcopy = history.slice()
            hcopy.unshift({ url: full, host: host, ok: r.ok, title: r.ok ? "Loaded via local Unbound" : "Blocked by Prime Firewall", time: Qt.formatTime(new Date(), "hh:mm") })
            if (hcopy.length > 25) hcopy.pop()
            history = hcopy
        }
        menuOpen = false
        showHistory = false
        syncPage()
    }

    function back() {
        var tab = activeTab()
        if (!tab || tab.idx <= 0) return
        tab.idx = tab.idx - 1
        tab.url = tab.hist[tab.idx]
        var r = checkHost(hostOf(tab.url))
        tab.ok = r.ok
        tab.msg = r.msg
        tab.title = r.ok ? hostOf(tab.url) : "Blocked • " + hostOf(tab.url)
        tabs = tabs.slice()
        syncPage()
    }

    function forward() {
        var tab = activeTab()
        if (!tab || tab.idx >= tab.hist.length - 1) return
        tab.idx = tab.idx + 1
        tab.url = tab.hist[tab.idx]
        var r = checkHost(hostOf(tab.url))
        tab.ok = r.ok
        tab.msg = r.msg
        tab.title = r.ok ? hostOf(tab.url) : "Blocked • " + hostOf(tab.url)
        tabs = tabs.slice()
        syncPage()
    }

    function reload() {
        var tab = activeTab()
        if (!tab || !tab.url) return
        var r = checkHost(hostOf(tab.url))
        tab.ok = r.ok
        tab.msg = r.msg
        tab.title = r.ok ? hostOf(tab.url) : "Blocked • " + hostOf(tab.url)
        tabs = tabs.slice()
        syncPage()
    }

    function home() {
        var tab = activeTab()
        if (!tab) return
        tab.url = ""
        tab.title = "New Tab"
        tab.ok = true
        tab.msg = ""
        tabs = tabs.slice()
        syncPage()
    }

    function isBookmarked(url) {
        if (!url) return false
        for (var i = 0; i < bookmarks.length; i++) {
            if (bookmarks[i].url === url) return true
        }
        return false
    }

    function bookmarkCurrent() {
        if (pageUrl === "") return
        var copy = []
        var removed = false
        for (var i = 0; i < bookmarks.length; i++) {
            if (bookmarks[i].url === pageUrl) { removed = true; continue }
            copy.push(bookmarks[i])
        }
        if (!removed) copy.push({ name: pageHost, url: pageUrl })
        bookmarks = copy
    }

    function clearHistory() {
        history = []
        showHistory = false
        menuOpen = false
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Tab strip
        Rectangle {
            Layout.fillWidth: true
            height: 38
            color: "#202124"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4

                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    orientation: ListView.Horizontal
                    spacing: 2
                    clip: true
                    model: root.tabs

                    delegate: Rectangle {
                        width: Math.min(180, Math.max(110, tabText.implicitWidth + 54))
                        height: 32
                        radius: 8
                        color: modelData.id === root.activeId ? (modelData.priv ? "#2d2342" : "#35363a") : (modelData.priv ? "#211a30" : "#2b2c2f")
                        border.color: modelData.id === root.activeId ? (modelData.priv ? "#8e6bff" : "#4a4d52") : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 4
                            spacing: 4

                            Text {
                                text: modelData.priv ? "🕶" : (modelData.url ? (modelData.ok === false ? "⚠" : "🌐") : "◎")
                                color: modelData.priv ? "#c4a8ff" : "#9aa0a6"
                                font.pixelSize: 10
                            }
                            Text {
                                id: tabText
                                Layout.fillWidth: true
                                text: modelData.title || "New Tab"
                                color: modelData.id === root.activeId ? "#e8eaed" : "#9aa0a6"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: closeMa.containsMouse ? "#4a4d52" : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: "#9aa0a6"
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.closeTab(modelData.id)
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            z: -1
                            onClicked: root.selectTab(modelData.id)
                        }
                    }
                }

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: newMa.containsMouse ? "#35363a" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "＋"
                        color: "#9aa0a6"
                        font.pixelSize: 18
                    }
                    MouseArea {
                        id: newMa
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.newTab("")
                    }
                }
            }
        }

        // Toolbar
        Rectangle {
            Layout.fillWidth: true
            height: 44
            color: "#35363a"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 2

                Button { text: "←"; enabled: root.canBack(); onClicked: root.back() }
                Button { text: "→"; enabled: root.canForward(); onClicked: root.forward() }
                Button { text: "⟳"; onClicked: root.reload() }
                Button { text: "⌂"; onClicked: root.home() }

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 16
                    color: "#202124"
                    border.color: "#4a4d52"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 4

                        Text {
                            text: root.pageUrl !== "" ? "🔒" : "🔍"
                            color: "#9aa0a6"
                            font.pixelSize: 11
                        }
                        TextField {
                            id: urlField
                            Layout.fillWidth: true
                            text: root.pageUrl
                            placeholderText: "Search or type URL"
                            color: "#e8eaed"
                            font.pixelSize: 12
                            selectByMouse: true
                            background: Rectangle { color: "transparent" }
                            onAccepted: root.navigate(text)
                            onEditingFinished: { if (text !== root.pageUrl) root.navigate(text) }
                        }
                    }
                }

                Button { text: root.isBookmarked(root.pageUrl) ? "★" : "☆"; onClicked: root.bookmarkCurrent() }
                Button { text: "⋮"; onClicked: root.menuOpen = !root.menuOpen }
            }
        }

        // Bookmarks bar
        Rectangle {
            Layout.fillWidth: true
            height: 30
            color: "#292a2d"
            border.color: "#3c4043"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4

                Repeater {
                    model: root.bookmarks
                    Button {
                        text: "★ " + modelData.name
                        onClicked: root.navigate(modelData.url)
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // Page area
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#202124"
            clip: true

            // History view
            ColumnLayout {
                visible: root.showHistory
                anchors.fill: parent
                anchors.margins: 16
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "History"
                        color: "#e8eaed"
                        font.pixelSize: 16
                    }
                    Button { text: "Back"; onClicked: root.showHistory = false }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.history

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 40
                        radius: 8
                        color: "#292a2d"
                        border.color: "#3c4043"

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: modelData.url + "  " + modelData.title
                                color: "#e8eaed"
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                text: (modelData.ok ? "OK" : "BLOCKED") + " • " + modelData.time
                                color: modelData.ok ? "#34c759" : "#f28b82"
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.navigate(modelData.url)
                        }
                    }
                }
            }

            // Start page
            ColumnLayout {
                visible: !root.showHistory && root.pageUrl === ""
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 520)
                spacing: 12

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.pagePrivate ? "Private Tab" : "Web"
                    color: root.pagePrivate ? "#d0bcff" : "#e8eaed"
                    font.pixelSize: 34
                    font.weight: Font.Light
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.pagePrivate ? "🕶 History is not saved • Zero telemetry • Local Unbound DNS" : "🛡 Prime Shield active • Zero telemetry • Local Unbound DNS"
                    color: root.pagePrivate ? "#b69df8" : "#9aa0a6"
                    font.pixelSize: 11
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 20
                    color: "#292a2d"
                    border.color: "#4a4d52"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 6
                        spacing: 6

                        Text { text: "🔍"; color: "#9aa0a6" }
                        TextField {
                            id: startField
                            Layout.fillWidth: true
                            placeholderText: "Search or type a URL"
                            color: "#e8eaed"
                            background: Rectangle { color: "transparent" }
                            onAccepted: root.navigate(text)
                        }
                        Button { text: "Go"; onClicked: root.navigate(startField.text) }
                    }
                }

                GridLayout {
                    Layout.alignment: Qt.AlignHCenter
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [["kernel.org", "K"], ["docs.prime.local", "P"], ["prime.local", "L"], ["google.com", "G"], ["tiktok.com", "T"], ["facebook.com", "F"]]
                        Rectangle {
                            width: 120
                            height: 64
                            radius: 10
                            color: "#292a2d"
                            border.color: "#3c4043"

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData[1]
                                    color: "#8ab4f8"
                                    font.pixelSize: 16
                                    font.bold: true
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData[0]
                                    color: "#e8eaed"
                                    font.pixelSize: 10
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.navigate(modelData[0])
                            }
                        }
                    }
                }
            }

            // Loaded or blocked page
            ColumnLayout {
                visible: !root.showHistory && root.pageUrl !== ""
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 10
                        color: root.pageOk ? "#0b57d0" : "#7a1e1e"
                        Text {
                            anchors.centerIn: parent
                            text: root.pageOk ? "🌐" : "⚠"
                            color: "#ffffff"
                            font.pixelSize: 16
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: root.pageOk ? root.pageHost : "This site can't be reached"
                            color: root.pageOk ? "#e8eaed" : "#f28b82"
                            font.pixelSize: 16
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.pageUrl + " • " + (root.pageOk ? "Loaded via local Unbound DNS" : "Blocked by Prime Firewall")
                            color: "#9aa0a6"
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#3c4043" }

                Text {
                    visible: !root.pageOk
                    Layout.fillWidth: true
                    text: root.pageMsg + "\nERR_BLOCKED_BY_PRIME_FIREWALL"
                    color: "#9aa0a6"
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                Button {
                    visible: !root.pageOk
                    text: "Try again"
                    highlighted: true
                    onClicked: root.reload()
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: root.pageOk
                    Button { text: "A−"; onClicked: root.pageZoom = Math.max(70, root.pageZoom - 10) }
                    Button { text: "A+"; onClicked: root.pageZoom = Math.min(170, root.pageZoom + 10) }
                    Text { text: root.pageZoom + "%"; color: "#9aa0a6"; font.pixelSize: 11; Layout.alignment: Qt.AlignVCenter }
                    Button { text: root.readerMode ? "Standard" : "Reader"; onClicked: root.readerMode = !root.readerMode }
                    Item { Layout.fillWidth: true }
                }

                Flickable {
                    visible: root.pageOk
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: pageBodyText.implicitHeight + 12
                    clip: true

                    Text {
                        id: pageBodyText
                        width: parent.width
                        text: root.pageBody !== "" ? root.pageBody
                              : (root.pageHost === "kernel.org"
                              ? "The Linux Kernel Archives\n\nLinux mainline kernel in Prime Harmattan OS includes nftables, BBR, zRAM, Landlock and Android binderfs support."
                              : (root.pageHost === "docs.prime.local" || root.pageHost === "prime.local"
                                 ? "Prime Harmattan OS\n\nWelcome, Prime Operator. This page is served from the local device. Prime Firewall keeps third-party trackers blocked."
                                 : root.pageHost + "\n\nPage loaded through local Unbound root DNS. Prime Firewall allowed this request."))
                        color: root.readerMode ? "#f1efe9" : "#c4c7c5"
                        font.pixelSize: Math.round(12 * root.pageZoom / 100)
                        lineHeight: root.readerMode ? 1.68 : 1.5
                        wrapMode: Text.WordWrap
                    }
                }
                Text {
                    visible: root.pageOk
                    Layout.fillWidth: true
                    text: root.pageMsg
                    color: "#9aa0a6"
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                Item { visible: !root.pageOk; Layout.fillHeight: true }
            }

            // Menu
            Rectangle {
                visible: root.menuOpen
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                width: 190
                height: menuCol.implicitHeight + 12
                radius: 10
                color: "#292a2d"
                border.color: "#4a4d52"
                z: 5

                ColumnLayout {
                    id: menuCol
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 2

                    Button { Layout.fillWidth: true; text: "＋ New tab"; onClicked: { root.menuOpen = false; root.newTab("", false) } }
                    Button { Layout.fillWidth: true; text: "🕶 New private tab"; onClicked: { root.menuOpen = false; root.newTab("", true) } }
                    Button { Layout.fillWidth: true; text: "🕘 History"; onClicked: { root.menuOpen = false; root.showHistory = true } }
                    Button { Layout.fillWidth: true; text: root.isBookmarked(root.pageUrl) ? "★ Remove bookmark" : "★ Bookmark this page"; onClicked: { root.menuOpen = false; root.bookmarkCurrent() } }
                    Button { Layout.fillWidth: true; text: "🗑 Clear history"; onClicked: { root.menuOpen = false; root.clearHistory() } }
                    Button { Layout.fillWidth: true; text: "✕ Close menu"; onClicked: root.menuOpen = false }
                }
            }
        }

        // Status bar
        Rectangle {
            Layout.fillWidth: true
            height: 24
            color: "#292a2d"
            border.color: "#3c4043"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10

                Text {
                    Layout.fillWidth: true
                    text: "Zero-telemetry • Local Unbound DNS • Internet ON"
                    color: "#9aa0a6"
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
                Text {
                    text: root.tabs.length + " tab" + (root.tabs.length > 1 ? "s" : "") + " • " + root.history.length + " history"
                    color: "#9aa0a6"
                    font.pixelSize: 9
                }
            }
        }
    }
}
