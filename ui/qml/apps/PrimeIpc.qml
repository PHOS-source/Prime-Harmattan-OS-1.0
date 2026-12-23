import QtQuick

// PrimeIpc talks to primed over its loopback HTTP bridge (127.0.0.1:47731).
// The bridge only accepts the X-Prime-IPC header, so web pages in Web cannot call it.
// Each call sends one primed request line and gets one JSON object back.
QtObject {
    id: ipc

    property string endpoint: "http://127.0.0.1:47731/ctl"
    property bool online: false
    property int timeoutMs: 15000

    function call(command, callback, timeout) {
        var xhr = new XMLHttpRequest()
        var finished = false
        xhr.open("POST", endpoint, true)
        xhr.setRequestHeader("X-Prime-IPC", "1")
        xhr.setRequestHeader("Content-Type", "text/plain")
        xhr.timeout = timeout || timeoutMs
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || finished) return
            finished = true
            var data = null
            try { data = JSON.parse(xhr.responseText) } catch (e) { data = null }
            if (data && data.ok !== undefined) online = true
            if (callback) callback(data)
        }
        try {
            xhr.send(String(command || ""))
        } catch (e) {
            if (!finished) {
                finished = true
                if (callback) callback(null)
            }
        }
        return xhr
    }

    function ping(callback) {
        call("ping", callback)
    }
}
