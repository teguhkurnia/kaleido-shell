pragma Singleton
import Quickshell
import QtQuick

// Pemeriksa pengingat & timer dari kalender
Singleton {
  id: rem

  property string remainingText: ""
  readonly property bool timerActive: Settings.timerEnd > 0

  Timer {
    interval: 1000
    running: rem.timerActive
    repeat: true
    triggeredOnStart: true
    onTriggered: rem.updateTimer()
  }

  Timer {
    interval: 15000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: rem.checkReminders()
  }

  function updateTimer() {
    const end = Settings.timerEnd
    if (!end || end <= 0) {
      rem.remainingText = ""
      return
    }
    const ms = end - Date.now()
    if (ms <= 0) {
      rem.remainingText = ""
      Settings.setTimerEnd(0)
      Quickshell.execDetached(["notify-send", "-a", "Kaleido", "Timer selesai", "Waktu timer habis."])
      return
    }
    const total = Math.ceil(ms / 1000)
    const m = Math.floor(total / 60)
    const s = total % 60
    rem.remainingText = (m < 10 ? "0" + m : String(m)) + ":" + (s < 10 ? "0" + s : String(s))
  }

  function startTimer(minutes) {
    Settings.setTimerEnd(Date.now() + Number(minutes) * 60000)
    rem.updateTimer()
  }

  function cancelTimer() {
    Settings.setTimerEnd(0)
    rem.remainingText = ""
  }

  function checkReminders() {
    const list = (Settings.reminders ?? []).slice()
    const now = Date.now()
    for (const r of list) {
      if (!r || r.fired) continue
      const due = new Date(String(r.date ?? "") + "T" + String(r.time ?? "00:00") + ":00").getTime()
      if (!isNaN(due) && due <= now) {
        Quickshell.execDetached([
          "notify-send", "-a", "Kaleido", "Pengingat",
          String(r.title ?? "") + " — " + String(r.time ?? "")
        ])
        const rep = String(r.repeat ?? "none")
        if (rep === "daily" || rep === "weekly") {
          const stepDays = rep === "weekly" ? 7 : 1
          const next = new Date(due)
          while (next.getTime() <= now) next.setDate(next.getDate() + stepDays)
          const yy = next.getFullYear()
          const mm = String(next.getMonth() + 1).padStart(2, "0")
          const dd = String(next.getDate()).padStart(2, "0")
          Settings.updateReminder(r.id, { date: yy + "-" + mm + "-" + dd, fired: false })
        } else {
          Settings.removeReminder(r.id)
        }
      }
    }
  }
}
