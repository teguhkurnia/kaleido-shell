pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Night light via hyprsunset dengan jadwal dari Settings
Singleton {
  id: nl
  property bool available: false
  property bool active: false
  property string error: ""
  property int activeTemperature: 0

  Component.onCompleted: probeProc.running = true

  function inSchedule() {
    if (!Settings.nightLightSchedule) return false
    const h = new Date().getHours()
    const s = Settings.nightLightStart
    const e = Settings.nightLightEnd
    return s <= e ? (h >= s && h < e) : (h >= s || h < e)
  }

  function wanted() {
    return Settings.nightLightEnabled || nl.inSchedule()
  }

  function applyState() {
    if (!nl.available) return
    const want = nl.wanted()
    if (want) {
      const temp = Math.round(Settings.nightLightTemperature)
      if (nl.active && nl.activeTemperature === temp) return
      if (nl.active) nl.stop()
      nl.error = ""
      nl.activeTemperature = temp
      const ok = sunProc.exec(["hyprsunset", "-t", String(temp)])
      if (ok) nl.active = true
      else nl.error = "Failed to start hyprsunset"
    } else {
      if (nl.active) nl.stop()
    }
  }

  function stop() {
    nl.active = false
    nl.activeTemperature = 0
    if (!stopProc.running) stopProc.running = true
  }

  Process {
    id: probeProc
    command: ["sh", "-c", "command -v hyprsunset >/dev/null 2>&1 && echo yes || echo no"]
    stdout: StdioCollector {
      onStreamFinished: {
        nl.available = text.trim() === "yes"
        if (nl.available) nl.applyState()
      }
    }
  }

  Process {
    id: sunProc
    onExited: (exitCode, exitStatus) => {
      nl.active = false
      nl.activeTemperature = 0
    }
  }

  Process {
    id: stopProc
    command: ["pkill", "-x", "hyprsunset"]
  }

  Connections {
    target: Settings
    function onNightLightEnabledChanged() { nl.applyState() }
    function onNightLightScheduleChanged() { nl.applyState() }
    function onNightLightTemperatureChanged() { nl.applyState() }
    function onNightLightStartChanged() { nl.applyState() }
    function onNightLightEndChanged() { nl.applyState() }
  }

  Timer {
    interval: 60000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: nl.applyState()
  }
}
