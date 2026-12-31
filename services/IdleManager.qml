pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Manajemen idle dari shell: redup → kunci → tidur, plus "Tetap Terjaga"
Singleton {
  id: idle
  property bool inhibited: false
  property bool dimmed: false

  readonly property int dimTimeout: Math.max(0, Math.round(Settings.idleDimMinutes * 60))
  readonly property int lockTimeout: Math.max(0, Math.round(Settings.idleLockMinutes * 60))
  readonly property int sleepTimeout: Math.max(0, Math.round(Settings.idleSleepMinutes * 60))

  function toggleInhibit() {
    idle.inhibited = !idle.inhibited
    if (idle.inhibited) idle.dimmed = false
  }

  IdleMonitor {
    id: dimMonitor
    enabled: !idle.inhibited && Settings.idleDimMinutes > 0
    timeout: idle.dimTimeout
    respectInhibitors: true
    onIsIdleChanged: {
      if (idle.inhibited || Settings.idleDimMinutes <= 0) {
        idle.dimmed = false
        return
      }
      idle.dimmed = isIdle
    }
  }

  IdleMonitor {
    id: lockMonitor
    enabled: !idle.inhibited && Settings.idleLockMinutes > 0
    timeout: idle.lockTimeout
    respectInhibitors: true
    onIsIdleChanged: {
      if (!isIdle || idle.inhibited) return
      idle.dimmed = false
      Ipc.lockRequested()
    }
  }

  IdleMonitor {
    id: sleepMonitor
    enabled: !idle.inhibited && Settings.idleSleepMinutes > 0
    timeout: idle.sleepTimeout
    respectInhibitors: true
    onIsIdleChanged: {
      if (!isIdle || idle.inhibited) return
      if (!suspendProc.running) suspendProc.running = true
    }
  }

  Process {
    id: suspendProc
    command: ["systemctl", "suspend"]
  }
}
