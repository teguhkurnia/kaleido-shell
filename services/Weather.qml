pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Cuaca ringkas untuk popup kalender (wttr.in, tanpa API key)
Singleton {
  id: weather
  property string text: ""
  property bool loading: false
  property double updatedAt: 0

  Component.onCompleted: refresh()

  function refresh() {
    if (weather.loading) return
    if (weather.text !== "" && Date.now() - weather.updatedAt < 30 * 60 * 1000) return
    weather.loading = true
    fetchProc.running = true
  }

  Process {
    id: fetchProc
    command: [
      "curl", "-fsSL", "--max-time", "8",
      "https://wttr.in/?format=%l:+%C+%t+(%f)&lang=id"
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        const t = text.trim()
        if (t !== "") {
          weather.text = t
          weather.updatedAt = Date.now()
        }
      }
    }
    onExited: (exitCode, exitStatus) => {
      weather.loading = false
    }
  }

  Timer {
    interval: 30 * 60 * 1000
    running: true
    repeat: true
    onTriggered: weather.refresh()
  }
}
