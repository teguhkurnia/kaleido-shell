import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================================
// ShotBackend — bridge to the standalone `qsua-shot` binary via Quickshell.Io.
// Lookup order: ./bin/qsua-shot, <shellDir>/bin/qsua-shot,
//               ~/.local/bin/qsua-shot, $PATH.
// ============================================================================
QtObject {
    id: backend

    property string binary: ""
    property bool resolved: false
    property bool probing: false
    property string lastError: ""

    readonly property string _home: String(Quickshell.env("HOME") || "")
    readonly property string _shellDir: String(Quickshell.shellDir || "")
    readonly property string _cwd: String(Quickshell.env("PWD") || "")
    readonly property string _configHome: String(Quickshell.env("XDG_CONFIG_HOME") || ((_home.length > 0 ? _home + "/.config" : "")))

    readonly property var _candidates: {
        var out = []
        if (_shellDir.length > 0) out.push(_shellDir + "/bin/qsua-shot")
        if (_cwd.length > 0) out.push(_cwd + "/bin/qsua-shot")
        out.push("./bin/qsua-shot")
        if (_home.length > 0) out.push(_home + "/.local/bin/qsua-shot")
        if (_configHome.length > 0) out.push(_configHome + "/quickshell-shot/bin/qsua-shot")
        return out
    }

    readonly property var _probeCommand: {
        var script = 'for p in "$@"; do if [ -n "$p" ] && [ -x "$p" ]; then printf "%s" "$p"; exit 0; fi; done; command -v qsua-shot 2>/dev/null || true'
        var cmd = ["sh", "-c", script, "qsua-shot-probe"]
        var list = backend._candidates
        for (var i = 0; i < list.length; ++i)
            cmd.push(String(list[i] || ""))
        return cmd
    }

    signal binaryResolved(string path)

    function resolve() {
        if (backend.probing)
            return
        backend.probing = true
        backend.resolved = false
        probe.running = false
        probe.running = true
    }

    function ensureBinary() {
        if (backend.binary.length === 0 && !backend.probing)
            backend.resolve()
    }

    Component.onCompleted: resolve()

    property Process probe: Process {
        running: false
        command: backend._probeCommand
        stdout: StdioCollector {
            id: probeOut
            waitForEnd: true
        }
        onExited: function(exitCode) {
            backend.probing = false
            var found = String(probeOut.text || "").trim()
            if (found.length > 0) {
                backend.binary = found
                backend.lastError = ""
                backend.resolved = true
                backend.binaryResolved(found)
            } else {
                backend.binary = ""
                backend.lastError = "qsua-shot binary not found"
                backend.resolved = true
            }
        }
    }

    // Reusable one-shot process job with collected stdio.
    component BackendJob: Process {
        id: job
        property var done: null
        stdout: StdioCollector {
            id: jobOut
            waitForEnd: true
        }
        stderr: StdioCollector {
            id: jobErr
            waitForEnd: true
        }
        onExited: function(exitCode) {
            var cb = job.done
            job.done = null
            if (cb)
                cb(exitCode, String(jobOut.text || ""), String(jobErr.text || ""))
            job.destroy()
        }
    }

    property Component jobComponent: Component {
        BackendJob {}
    }

    function _run(argv, callback) {
        if (backend.binary.length === 0) {
            if (callback)
                callback(127, "", "qsua-shot binary not found")
            return
        }
        var job = jobComponent.createObject(backend, {
            command: argv,
            done: callback
        })
        if (!job) {
            if (callback)
                callback(126, "", "failed to create backend process")
            return
        }
        job["running"] = true
    }

    function saveFile(path, callback) {
        var src = String(path || "")
        if (src.length === 0) {
            if (callback) callback(false, "", "empty path")
            return
        }
        _run([backend.binary, "save-file", src], function(code, out, err) {
            var ok = false
            var savedPath = ""
            var error = ""
            var text = String(out || "").trim()
            if (text.length > 0) {
                try {
                    var data = JSON.parse(text)
                    ok = data && data.ok === true
                    savedPath = String(data && data.savedPath ? data.savedPath : "")
                    error = String(data && data.error ? data.error : "")
                } catch (e) {
                    error = text
                }
            }
            if (code !== 0)
                ok = false
            if (!ok && error.length === 0)
                error = String(err || "").trim() || ("save-file exited with " + code)
            if (callback)
                callback(ok, savedPath, error)
        })
    }

    function reveal(path) {
        var p = String(path || "")
        if (p.length === 0) return
        _run([backend.binary, "reveal", p], null)
    }

    function removeTemp(path) {
        var p = String(path || "")
        if (p.length === 0) return
        _run([backend.binary, "remove-temp", p], null)
    }

    function copyText(text) {
        var t = String(text === undefined || text === null ? "" : text)
        if (t.length === 0) return
        // Pakai wl-copy: owner clipboard bawaan qsua-shot bisa terpotong saat wl-clip-persist mengambil alih seleksi.
        _run(["sh", "-c", "exec wl-copy -t 'text/plain;charset=utf-8' -- \"$1\"", "qsua-copy-text", t], null)
    }

    function copyImage(path) {
        var p = String(path || "")
        if (p.length === 0) return
        // wl-copy menyalin seluruh PNG; qsua-shot copy --image terpotong di 64 KiB pada clipboard yang dipersist.
        _run(["sh", "-c", "exec wl-copy -t image/png < \"$1\"", "qsua-copy-image", p], null)
    }
}
