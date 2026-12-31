pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Rekaman layar via wf-recorder; area dipilih dengan slurp
Singleton {
  id: recorder
  readonly property string home: Quickshell.env("HOME") ?? ""

  property bool available: false
  property bool slurpAvailable: false
  property bool recording: false
  property bool paused: false
  property bool audioEnabled: false
  property double startedAt: 0
  property int elapsed: 0
  property string currentFile: ""
  property string error: ""
  property bool stopping: false

  Component.onCompleted: probeProc.running = true

  function probe() {
    if (!probeProc.running) probeProc.running = true
  }

  function formatElapsed(sec) {
    const s = Math.max(0, Math.floor(sec))
    const m = Math.floor(s / 60)
    const r = s % 60
    return (m < 10 ? "0" + m : String(m)) + ":" + (r < 10 ? "0" + r : String(r))
  }

  function startFull() {
    if (!recorder.available || recorder.recording) return
    recorder.beginRecording("")
  }

  function startRegion() {
    if (!recorder.available || !recorder.slurpAvailable || recorder.recording) return
    recorder.error = ""
    if (slurpProc.running) return
    slurpProc.running = true
  }

  function beginRecording(geometry) {
    if (!recorder.available || recorder.recording) return
    const now = new Date()
    const pad = n => n < 10 ? "0" + n : String(n)
    const stamp = now.getFullYear() + pad(now.getMonth() + 1) + pad(now.getDate())
      + "-" + pad(now.getHours()) + pad(now.getMinutes()) + pad(now.getSeconds())
    const file = recorder.home + "/Videos/kaleido-rec-" + stamp + ".mp4"
    recorder.error = ""
    recorder.stopping = false
    recorder.paused = false
    recorder.currentFile = file
    const audio = recorder.audioEnabled ? " --audio" : ""
    const args = geometry !== ""
      ? ["sh", "-c", 'mkdir -p "$HOME/Videos" && exec wf-recorder -g "$1"' + audio + ' -f "$2"', "sh", geometry, file]
      : ["sh", "-c", 'mkdir -p "$HOME/Videos" && exec wf-recorder' + audio + ' -f "$1"', "sh", file]
    const ok = recProc.exec(args)
    if (!ok) {
      recorder.error = "Failed to start wf-recorder"
      recorder.recording = false
      return
    }
    recorder.recording = true
    recorder.startedAt = Date.now()
    recorder.elapsed = 0
    recTimer.restart()
  }

  function pause() {
    if (!recorder.recording || recorder.paused) return
    recorder.paused = true
    pauseProc.exec(["pkill", "-STOP", "-x", "wf-recorder"])
  }

  function resume() {
    if (!recorder.recording || !recorder.paused) return
    recorder.paused = false
    pauseProc.exec(["pkill", "-CONT", "-x", "wf-recorder"])
  }

  function togglePause() {
    if (recorder.paused) recorder.resume()
    else recorder.pause()
  }

  function stop() {
    if (!recorder.recording) return
    recorder.stopping = true
    recorder.paused = false
    if (!stopProc.running) stopProc.running = true
  }

  function toggleFull() {
    if (recorder.recording) recorder.stop()
    else recorder.startFull()
  }

  Process {
    id: probeProc
    command: [
      "sh", "-c",
      'if command -v wf-recorder >/dev/null 2>&1; then echo wf=1; else echo wf=0; fi; ' +
      'if command -v slurp >/dev/null 2>&1; then echo slurp=1; else echo slurp=0; fi'
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        for (const line of text.split("\n")) {
          if (line === "wf=1") recorder.available = true
          else if (line === "wf=0") recorder.available = false
          else if (line === "slurp=1") recorder.slurpAvailable = true
          else if (line === "slurp=0") recorder.slurpAvailable = false
        }
      }
    }
  }

  Process {
    id: slurpProc
    command: ["slurp", "-f", "%wx%h+%x+%y"]
    stdout: StdioCollector {
      onStreamFinished: {
        const geo = text.trim()
        if (geo !== "") recorder.beginRecording(geo)
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) recorder.error = ""
    }
  }

  Process {
    id: recProc
    onExited: (exitCode, exitStatus) => {
      recorder.recording = false
      recorder.paused = false
      recorder.elapsed = 0
      if (exitCode !== 0 && !recorder.stopping)
        recorder.error = "wf-recorder stopped with an error"
      recorder.stopping = false
      recTimer.stop()
    }
  }

  Process {
    id: stopProc
    command: ["pkill", "-INT", "-x", "wf-recorder"]
  }

  Process {
    id: pauseProc
    onExited: (exitCode, exitStatus) => {}
  }

  Timer {
    id: recTimer
    interval: 1000
    repeat: true
    onTriggered: {
      if (recorder.recording)
        recorder.elapsed = Math.floor((Date.now() - recorder.startedAt) / 1000)
    }
  }
}
