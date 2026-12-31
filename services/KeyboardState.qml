pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Layout keyboard, Caps Lock, dan submap Hyprland (polling hyprctl)
Singleton {
  id: kb

  property bool available: false
  property string layout: ""
  property string activeKeymap: ""
  property bool capsLock: false
  property string submap: "default"
  property int seq: 0
  property string lastSummary: ""

  Component.onCompleted: pollProc.running = true

  Timer {
    interval: 1500
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!pollProc.running) pollProc.running = true
    }
  }

  Process {
    id: pollProc
    command: ["sh", "-c", "hyprctl devices -j 2>/dev/null; printf '\\n---SUBMAP---\\n'; hyprctl submap 2>/dev/null || true"]
    stdout: StdioCollector {
      onStreamFinished: {
        const raw = String(text ?? "")
        const parts = raw.split("\n---SUBMAP---\n")
        let keymap = kb.activeKeymap
        let lay = kb.layout
        let caps = kb.capsLock
        let ok = false
        try {
          const data = JSON.parse(parts[0])
          const list = Array.isArray(data?.keyboards) ? data.keyboards : []
          const primary = list.find(k => k?.main) ?? list[0] ?? null
          if (primary) {
            lay = String(primary.layout ?? "")
            keymap = String(primary.active_keymap ?? "")
            caps = !!primary.capsLock
            ok = true
          }
        } catch (e) {}
        if (!ok) {
          kb.available = false
          return
        }
        const sub = String(parts[1] ?? "").trim() || "default"
        const summary = keymap + "|" + sub + "|" + (caps ? "1" : "0")
        if (kb.available && summary !== kb.lastSummary && kb.lastSummary !== "")
          kb.seq++
        kb.layout = lay
        kb.activeKeymap = keymap
        kb.capsLock = caps
        kb.submap = sub
        kb.lastSummary = summary
        kb.available = true
      }
    }
  }
}
