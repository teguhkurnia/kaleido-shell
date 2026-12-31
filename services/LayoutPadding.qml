import Quickshell
import Quickshell.Io
import QtQuick

// Padding Hyprland mengikuti layout shell (klasik: baseline; minimal: gap + 8 px).
// Minimal menambah gap 8 px agar window tetap punya padding di dalam frame bezel.
Item {
  id: bus
  visible: false
  width: 0
  height: 0

  property bool ready: false
  property bool pending: false
  property int baseGapsIn: 3
  property int baseGapsOut: 5

  readonly property int gapsIn: Settings.layoutMode === "minimal" ? 4 : bus.baseGapsIn
  readonly property int gapsOut: Settings.layoutMode === "minimal" ? bus.baseGapsOut + 8 : bus.baseGapsOut

  function apply() {
    if (!bus.ready) {
      if (!readProc.running) readProc.running = true
      return
    }
    if (proc.running) {
      bus.pending = true
      return
    }
    const cmd = `hyprctl eval 'hl.config({ general = { gaps_in = ${bus.gapsIn}, gaps_out = ${bus.gapsOut} } })'`
    proc.exec(["sh", "-c", cmd])
  }

  Connections {
    target: Settings
    function onLayoutModeChanged() { bus.apply() }
  }

  Connections {
    target: Theme
    function onPaletteReloaded() { reapplyTimer.restart() }
  }

  Timer {
    id: reapplyTimer
    interval: 700
    repeat: false
    onTriggered: bus.apply()
  }

  Component.onCompleted: bus.apply()

  Process {
    id: readProc
    command: ["sh", "-c", 'cat "$HOME/.config/hypr/hyprland-gui.lua" 2>/dev/null || cat "$HOME/.config/hypr/default/appearance.lua" 2>/dev/null']
    stdout: StdioCollector {
      onStreamFinished: {
        const mi = text.match(/gaps_in\s*=\s*(\d+)/)
        const mo = text.match(/gaps_out\s*=\s*(\d+)/)
        if (mi) bus.baseGapsIn = Number(mi[1])
        if (mo) bus.baseGapsOut = Number(mo[1])
        bus.ready = true
        bus.apply()
      }
    }
  }

  Process {
    id: proc
    onExited: (exitCode, exitStatus) => {
      if (bus.pending) {
        bus.pending = false
        bus.apply()
      }
    }
  }
}
