pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Pengaturan persisten di ~/.config/quickshell/settings.json (layout + font + widget)
Singleton {
  id: settings

  readonly property string path: (Quickshell.env("HOME") ?? "") + "/.config/quickshell/settings.json"
  property bool loaded: false
  property string pendingSave: ""

  property bool themeAutoSchedule: false
  property int themeLightStart: 6
  property int themeDarkStart: 18

  property bool dndSchedule: false
  property int dndStartHour: 22
  property int dndEndHour: 7

  property bool slideshowEnabled: false
  property int slideshowMinutes: 15
  property bool slideshowFavoritesOnly: false
  property string wallpaperSource: "local"
  property string wallpaperSort: "top"
  property string wallpaperMonitor: "all"
  property string wallpaperOrientation: "all"
  property var monitorNames: []
  property var monitorConfig: ({})
  property var monitorWallpapers: ({})

  property bool nightLightEnabled: false
  property bool nightLightSchedule: false
  property int nightLightStart: 18
  property int nightLightEnd: 6
  property int nightLightTemperature: 4000

  property int idleDimMinutes: 5
  property int idleLockMinutes: 10
  property int idleSleepMinutes: 20

  property string layoutMode: "classic"
  property string fontFamily: ""
  property real fontScale: 1.0

  property var colorHistory: []
  property var reminders: []
  property real timerEnd: 0
  property string importIcsPath: ""
  property string icsMessage: ""

  Component.onCompleted: loadProc.running = true

  Process {
    id: loadProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", settings.path]
    stdout: StdioCollector {
      onStreamFinished: settings.loadState(text)
    }
  }

  Process {
    id: saveProc
    onExited: (exitCode, exitStatus) => {
      if (settings.pendingSave !== "") {
        const payload = settings.pendingSave
        settings.pendingSave = ""
        saveProc.exec([
          "sh", "-c",
          'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
          "sh", settings.path, payload
        ])
      }
    }
  }

  Process {
    id: backupProc
    onExited: (exitCode, exitStatus) => {}
  }

  Process {
    id: restoreProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", settings.path + ".bak"]
    stdout: StdioCollector {
      onStreamFinished: {
        const t = String(text ?? "").trim()
        if (t === "") return
        settings.loadState(t)
        settings.saveState()
      }
    }
  }

  Process {
    id: icsProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", settings.importIcsPath]
    stdout: StdioCollector {
      onStreamFinished: settings.parseICS(text)
    }
  }

  function loadState(txt) {
    try {
      const d = JSON.parse(txt)
      if (d && typeof d === "object") {
        const t = d.theme ?? {}
        settings.themeAutoSchedule = !!t.autoSchedule
        settings.themeLightStart = Number(t.lightStart ?? 6)
        settings.themeDarkStart = Number(t.darkStart ?? 18)
        const n = d.dnd ?? {}
        settings.dndSchedule = !!n.schedule
        settings.dndStartHour = Number(n.startHour ?? 22)
        settings.dndEndHour = Number(n.endHour ?? 7)
        const w = d.wallpaper ?? {}
        settings.slideshowEnabled = !!w.slideshow
        settings.slideshowMinutes = Number(w.intervalMinutes ?? 15)
        settings.slideshowFavoritesOnly = !!w.slideshowFavorites
        settings.wallpaperSource = String(w.source ?? "local")
        settings.wallpaperSort = String(w.sort ?? "top")
        settings.wallpaperMonitor = String(w.monitor ?? "all")
        settings.wallpaperOrientation = String(w.orientation ?? "all")
        settings.monitorNames = Array.isArray(w.monitors) ? w.monitors.map(String) : []
        settings.monitorConfig = (w.byMonitor && typeof w.byMonitor === "object") ? w.byMonitor : ({})
        settings.monitorWallpapers = (w.wallpapers && typeof w.wallpapers === "object") ? w.wallpapers : ({})
        const nl = d.nightLight ?? {}
        settings.nightLightEnabled = !!nl.enabled
        settings.nightLightSchedule = !!nl.schedule
        settings.nightLightStart = Number(nl.startHour ?? 18)
        settings.nightLightEnd = Number(nl.endHour ?? 6)
        settings.nightLightTemperature = Number(nl.temperature ?? 4000)
        const idl = d.idle ?? {}
        settings.idleDimMinutes = Number(idl.dimMinutes ?? 5)
        settings.idleLockMinutes = Number(idl.lockMinutes ?? 10)
        settings.idleSleepMinutes = Number(idl.sleepMinutes ?? 20)
        const ap = d.appearance ?? {}
        settings.layoutMode = String(ap.layout ?? "classic")
        settings.fontFamily = String(ap.fontFamily ?? "")
        settings.fontScale = Number(ap.fontScale ?? 1.0)
        settings.colorHistory = Array.isArray(d.colorHistory) ? d.colorHistory.map(String) : []
        settings.reminders = Array.isArray(d.reminders) ? d.reminders : []
        settings.timerEnd = Number(d.timerEnd ?? 0)
      }
    } catch (e) {}
    settings.loaded = true
    if (settings.pendingSave !== "") {
      const payload = settings.pendingSave
      settings.pendingSave = ""
      settings.writeState(payload)
    } else if (txt.trim() === "") {
      settings.saveState()
    }
  }

  function snapshot() {
    return {
      theme: {
        autoSchedule: settings.themeAutoSchedule,
        lightStart: settings.themeLightStart,
        darkStart: settings.themeDarkStart
      },
      dnd: {
        schedule: settings.dndSchedule,
        startHour: settings.dndStartHour,
        endHour: settings.dndEndHour
      },
      wallpaper: {
        slideshow: settings.slideshowEnabled,
        intervalMinutes: settings.slideshowMinutes,
        slideshowFavorites: settings.slideshowFavoritesOnly,
        source: settings.wallpaperSource,
        sort: settings.wallpaperSort,
        monitor: settings.wallpaperMonitor,
        orientation: settings.wallpaperOrientation,
        monitors: settings.monitorNames,
        byMonitor: settings.monitorConfig,
        wallpapers: settings.monitorWallpapers
      },
      nightLight: {
        enabled: settings.nightLightEnabled,
        schedule: settings.nightLightSchedule,
        startHour: settings.nightLightStart,
        endHour: settings.nightLightEnd,
        temperature: settings.nightLightTemperature
      },
      appearance: {
        layout: settings.layoutMode,
        fontFamily: settings.fontFamily,
        fontScale: settings.fontScale
      },
      idle: {
        dimMinutes: settings.idleDimMinutes,
        lockMinutes: settings.idleLockMinutes,
        sleepMinutes: settings.idleSleepMinutes
      },
      colorHistory: settings.colorHistory,
      reminders: settings.reminders,
      timerEnd: settings.timerEnd
    }
  }

  function writeState(payload) {
    if (saveProc.running) {
      settings.pendingSave = payload
      return
    }
    saveProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", settings.path, payload
    ])
  }

  function saveState() {
    const payload = JSON.stringify(settings.snapshot(), null, 2)
    if (!settings.loaded) {
      settings.pendingSave = payload
      return
    }
    settings.writeState(payload)
  }

  function setThemeSchedule(enabled) {
    settings.themeAutoSchedule = !!enabled
    settings.saveState()
  }

  function setThemeHours(lightStart, darkStart) {
    if (lightStart !== undefined) settings.themeLightStart = Math.max(0, Math.min(23, Number(lightStart)))
    if (darkStart !== undefined) settings.themeDarkStart = Math.max(0, Math.min(23, Number(darkStart)))
    settings.saveState()
  }

  function setDndSchedule(enabled) {
    settings.dndSchedule = !!enabled
    settings.saveState()
  }

  function setDndHours(startHour, endHour) {
    if (startHour !== undefined) settings.dndStartHour = Math.max(0, Math.min(23, Number(startHour)))
    if (endHour !== undefined) settings.dndEndHour = Math.max(0, Math.min(23, Number(endHour)))
    settings.saveState()
  }

  function setIdleMinutes(dimMinutes, lockMinutes, sleepMinutes) {
    if (dimMinutes !== undefined) settings.idleDimMinutes = Math.max(1, Math.min(240, Number(dimMinutes)))
    if (lockMinutes !== undefined) settings.idleLockMinutes = Math.max(1, Math.min(480, Number(lockMinutes)))
    if (sleepMinutes !== undefined) settings.idleSleepMinutes = Math.max(1, Math.min(720, Number(sleepMinutes)))
    settings.saveState()
  }

  function backupState() {
    const payload = JSON.stringify(settings.snapshot(), null, 2)
    backupProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", settings.path + ".bak", payload
    ])
  }

  function restoreState() {
    if (!restoreProc.running) restoreProc.running = true
  }

  function setSlideshow(enabled, minutes) {
    settings.slideshowEnabled = !!enabled
    if (minutes !== undefined) settings.slideshowMinutes = Number(minutes)
    settings.saveState()
  }

  function setLayoutMode(mode) {
    settings.layoutMode = mode === "minimal" ? "minimal" : "classic"
    settings.saveState()
  }

  function setFontFamily(family) {
    settings.fontFamily = String(family ?? "")
    settings.saveState()
  }

  function setFontScale(scale) {
    settings.fontScale = Math.max(0.8, Math.min(1.4, Math.round(Number(scale) * 100) / 100))
    settings.saveState()
  }

  function setSlideshowFavoritesOnly(enabled) {
    settings.slideshowFavoritesOnly = !!enabled
    settings.saveState()
  }

  function setWallpaperSource(source) {
    settings.wallpaperSource = String(source)
    settings.saveState()
  }

  function setWallpaperSort(sort) {
    settings.wallpaperSort = String(sort)
    settings.saveState()
  }

  function setWallpaperMonitor(mon) {
    settings.wallpaperMonitor = String(mon)
    settings.saveState()
  }

  function setWallpaperOrientation(orient) {
    settings.wallpaperOrientation = String(orient)
    settings.saveState()
  }

  function ensureMonitors(names) {
    const list = Array.from(new Set((names ?? []).map(String).filter(n => n !== "")))
    const cfg = Object.assign({}, settings.monitorConfig ?? {})
    let changed = JSON.stringify(list) !== JSON.stringify(settings.monitorNames ?? [])
    for (const n of list) {
      if (!cfg[n]) {
        cfg[n] = { orientation: "landscape" }
        changed = true
      }
    }
    if (changed) {
      settings.monitorNames = list
      settings.monitorConfig = cfg
      settings.saveState()
    }
  }

  function setMonitorWallpaper(name, path) {
    if (!name) return
    const map = Object.assign({}, settings.monitorWallpapers ?? {})
    map[String(name)] = String(path ?? "")
    settings.monitorWallpapers = map
    settings.saveState()
  }

  function setNightLight(enabled, schedule, temperature, startHour, endHour) {
    if (enabled !== undefined) settings.nightLightEnabled = !!enabled
    if (schedule !== undefined) settings.nightLightSchedule = !!schedule
    if (temperature !== undefined) settings.nightLightTemperature = Number(temperature)
    if (startHour !== undefined) settings.nightLightStart = Math.max(0, Math.min(23, Number(startHour)))
    if (endHour !== undefined) settings.nightLightEnd = Math.max(0, Math.min(23, Number(endHour)))
    settings.saveState()
  }

  function addColor(hex) {
    const h = String(hex ?? "").trim().toLowerCase()
    if (!/^#[0-9a-f]{6}$/.test(h)) return
    const list = (settings.colorHistory ?? []).filter(c => c !== h)
    list.unshift(h)
    settings.colorHistory = list.slice(0, 12)
    settings.saveState()
  }

  function addReminder(dateStr, timeStr, title, repeat) {
    const t = String(title ?? "").trim()
    if (t === "" || !/^\d{2}:\d{2}$/.test(String(timeStr ?? ""))) return false
    const id = "r:" + Date.now() + ":" + Math.random().toString(16).slice(2, 6)
    const list = (settings.reminders ?? []).slice()
    list.push({
      id: id,
      date: String(dateStr ?? ""),
      time: String(timeStr),
      title: t,
      fired: false,
      repeat: String(repeat ?? "none")
    })
    settings.reminders = list
    settings.saveState()
    return true
  }

  function updateReminder(id, patch) {
    const next = (settings.reminders ?? []).map(r => r && r.id === id ? Object.assign({}, r, patch ?? {}) : r)
    settings.reminders = next
    settings.saveState()
  }

  function removeReminder(id) {
    settings.reminders = (settings.reminders ?? []).filter(r => r.id !== id)
    settings.saveState()
  }

  function importICS(path) {
    const p = String(path ?? "").trim()
    if (p === "") return
    settings.importIcsPath = p
    if (!icsProc.running) icsProc.running = true
  }

  function parseICS(txt) {
    const blocks = String(txt ?? "").split("BEGIN:VEVENT").slice(1)
    const list = (settings.reminders ?? []).slice()
    let added = 0
    for (const block of blocks) {
      const body = block.split("END:VEVENT")[0]
      const lines = body.split(/\r?\n/).map(l => l.trim())
      let summary = ""
      let dt = ""
      let repeat = "none"
      for (const line of lines) {
        if (line.startsWith("SUMMARY:")) {
          summary = line.slice(8).replace(/\\,/g, ",").replace(/\\n/g, " ").trim()
        } else if (line.startsWith("DTSTART")) {
          dt = line.includes(":") ? line.slice(line.indexOf(":") + 1) : ""
        } else if (line.startsWith("RRULE:")) {
          if (/FREQ=DAILY/i.test(line)) repeat = "daily"
          else if (/FREQ=WEEKLY/i.test(line)) repeat = "weekly"
        }
      }
      const m = String(dt).match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2}))?/)
      if (!m || summary === "") continue
      const date = m[1] + "-" + m[2] + "-" + m[3]
      const time = (m[4] ?? "09") + ":" + (m[5] ?? "00")
      if (list.some(r => r && r.date === date && r.time === time && r.title === summary)) continue
      const id = "r:" + Date.now() + ":" + Math.random().toString(16).slice(2, 6)
      list.push({ id: id, date: date, time: time, title: summary, fired: false, repeat: repeat })
      added++
    }
    if (added > 0) {
      settings.reminders = list
      settings.saveState()
    }
    settings.icsMessage = added > 0 ? ("Impor " + added + " pengingat") : "Tidak ada VEVENT yang bisa diimpor"
  }

  function clearReminders() {
    settings.reminders = []
    settings.saveState()
  }

  function setTimerEnd(ts) {
    settings.timerEnd = Number(ts ?? 0)
    settings.saveState()
  }
}
