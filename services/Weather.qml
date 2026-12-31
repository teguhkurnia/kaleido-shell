pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Cuaca ringkas untuk popup kalender (wttr.in, tanpa API key)
Singleton {
  id: weather
  readonly property string locationName: "Rancamulya"
  readonly property string locationQuery: "-7.0038,107.5928"
  property string text: ""
  property string forecast: ""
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
      "https://wttr.in/" + weather.locationQuery + "?format=j1&lang=id"
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        const raw = text.trim()
        if (raw === "") return
        try {
          const d = JSON.parse(raw)
          const cur = d.current_condition?.[0] ?? {}
          const cond = cur.weatherDesc?.[0]?.value ?? ""
          const temp = cur.temp_C ?? "?"
          const feels = cur.FeelsLikeC ?? "?"
          if (cond !== "") {
            weather.text = weather.locationName + ": " + cond + " " + temp + "°C (terasa " + feels + "°C)"
          }
          const days = Array.isArray(d.weather) ? d.weather.slice(0, 3) : []
          const names = ["Min", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab"]
          const parts = []
          for (const day of days) {
            if (!day) continue
            const date = new Date(String(day.date ?? "") + "T12:00:00")
            const label = isNaN(date.getTime()) ? String(day.date ?? "") : names[date.getDay()]
            parts.push(label + " " + String(day.mintempC ?? "?") + "/" + String(day.maxtempC ?? "?") + "°")
          }
          weather.forecast = parts.join(" • ")
          weather.updatedAt = Date.now()
        } catch (e) {
          const line = raw.split("\n")[0]?.trim() ?? ""
          if (line !== "" && !line.startsWith("{")) weather.text = line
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
