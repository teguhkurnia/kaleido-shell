pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Sinkronisasi kalender eksternal via ICS URL/file lokal.
// Config: ~/.config/kaleido-calendars.json
//   { "intervalMinutes": 30, "calendars": [ { "name": "Google", "url": "https://..." } ] }
// Cache: ~/.local/state/quickshell/calendar-cache.json
Singleton {
  id: cal

  readonly property string home: Quickshell.env("HOME") ?? ""
  readonly property string configPath: home + "/.config/kaleido-calendars.json"
  readonly property string cachePath: home + "/.local/state/quickshell/calendar-cache.json"

  property var configs: []
  property int intervalMinutes: 30
  property bool configLoaded: false
  property bool loading: false
  property bool configLoading: false
  property string error: ""
  property double lastSync: 0
  property var rawEvents: []
  property var fetchQueue: []
  property var collectedEvents: []
  property var succeededCalendars: []
  property var previousEvents: []
  property int fetchOk: 0
  property int fetchFail: 0
  property string currentCalendar: ""
  property string pendingCache: ""
  property var cacheEvents: []
  property double cacheUpdatedAt: 0
  property string pendingConfig: ""
  property bool resyncPending: false

  readonly property string statusText: {
    if (!cal.configLoaded) return "Loading calendars..."
    if (cal.loading) return "Syncing calendars..."
    if (cal.configs.length === 0) return "No calendars configured"
    if (cal.error !== "") return cal.error
    if (cal.lastSync > 0) return "Synced " + Qt.formatDateTime(new Date(cal.lastSync), "HH:mm")
    return ""
  }

  Component.onCompleted: {
    if (!cacheProc.running) cacheProc.running = true
    cal.syncNow()
  }

  Connections {
    target: Ipc
    function onCalendarSyncRequested() { cal.syncNow() }
  }

  Timer {
    interval: Math.max(1, cal.intervalMinutes) * 60000
    running: cal.configLoaded && cal.configs.length > 0
    repeat: true
    onTriggered: cal.syncNow()
  }

  Process {
    id: configProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", cal.configPath]
    stdout: StdioCollector {
      id: configOut
      waitForEnd: true
    }
    onExited: function(exitCode) {
      cal.configLoading = false
      cal.parseConfig(exitCode === 0 ? configOut.text : "")
    }
  }

  Process {
    id: cacheProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", cal.cachePath]
    stdout: StdioCollector {
      id: cacheOut
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) return
      try {
        const d = JSON.parse(String(cacheOut.text || ""))
        if (d && Array.isArray(d.events)) {
          cal.cacheEvents = d.events
          cal.cacheUpdatedAt = Number(d.updatedAt ?? 0)
          if (cal.configLoaded && cal.configs.length > 0 && cal.rawEvents.length === 0 && !cal.loading) {
            cal.rawEvents = cal.cacheEvents
            cal.lastSync = cal.cacheUpdatedAt
          }
        }
      } catch (e) {}
    }
  }

  Process {
    id: configWriteProc
    onExited: function() {
      if (cal.pendingConfig !== "") {
        const payload = cal.pendingConfig
        cal.pendingConfig = ""
        configWriteProc.exec([
          "sh", "-c",
          'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
          "sh", cal.configPath, payload
        ])
      }
    }
  }

  Process {
    id: fetchProc
    stdout: StdioCollector {
      id: fetchOut
      waitForEnd: true
    }
    onExited: function(exitCode) {
      cal.handleFetch(exitCode, fetchOut.text)
    }
  }

  Process {
    id: cacheWriteProc
    onExited: function() {
      if (cal.pendingCache !== "") {
        const payload = cal.pendingCache
        cal.pendingCache = ""
        cacheWriteProc.exec([
          "sh", "-c",
          'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
          "sh", cal.cachePath, payload
        ])
      }
    }
  }

  readonly property string fetchScript: 'url="$1"; '
    + 'case "$url" in '
    + 'http://*|https://*) exec curl -fsSL --max-time 25 "$url" ;; '
    + 'webcal://*) exec curl -fsSL --max-time 25 "https://${url#webcal://}" ;; '
    + 'file://*) exec cat "${url#file://}" ;; '
    + '*) exec cat "$url" ;; esac'

  function syncNow() {
    if (cal.loading || cal.configLoading) return
    cal.configLoading = true
    if (!configProc.running) configProc.running = true
  }

  function ensureFresh() {
    if (!cal.configLoaded || cal.configs.length === 0) {
      cal.syncNow()
      return
    }
    if (cal.lastSync <= 0 || Date.now() - cal.lastSync > Math.max(1, cal.intervalMinutes) * 60000)
      cal.syncNow()
  }

  function parseConfig(txt) {
    let list = []
    let interval = 30
    let parseError = ""
    try {
      const raw = String(txt ?? "").replace(/^\uFEFF/, "").trim()
      const d = raw !== "" ? JSON.parse(raw) : null
      const arr = Array.isArray(d) ? d : (d && Array.isArray(d.calendars) ? d.calendars : [])
      if (d && !Array.isArray(d) && Number(d.intervalMinutes) > 0)
        interval = Math.max(1, Math.min(1440, Number(d.intervalMinutes)))
      for (let i = 0; i < arr.length; i++) {
        const c = arr[i]
        if (!c) continue
        let url = ""
        let name = ""
        if (typeof c === "string") url = c.trim()
        else if (typeof c === "object") {
          url = String(c.url ?? "").trim()
          name = String(c.name ?? c.label ?? "").trim()
        }
        if (url === "") continue
        if (name === "") {
          const hm = url.match(/^[a-z][a-z0-9+.-]*:\/\/([^/]+)/i)
          name = (hm && hm[1]) ? hm[1] : ("Calendar " + (list.length + 1))
        }
        list.push({ name: name, url: url })
      }
    } catch (e) {
      parseError = "Invalid calendars config"
      list = []
    }
    cal.configs = list
    cal.intervalMinutes = interval
    cal.configLoaded = true
    if (list.length > 0) {
      if (cal.rawEvents.length === 0 && cal.cacheEvents.length > 0) {
        cal.rawEvents = cal.cacheEvents
        cal.lastSync = cal.cacheUpdatedAt
      }
      cal.beginFetch()
    } else {
      cal.rawEvents = []
      cal.lastSync = 0
      cal.error = parseError
    }
  }

  function beginFetch() {
    if (cal.loading) return
    cal.loading = true
    cal.error = ""
    cal.fetchQueue = cal.configs.slice()
    cal.collectedEvents = []
    cal.succeededCalendars = []
    cal.previousEvents = (cal.rawEvents ?? []).slice()
    cal.fetchOk = 0
    cal.fetchFail = 0
    cal.startNextFetch()
  }

  function startNextFetch() {
    if (cal.fetchQueue.length === 0) {
      cal.finishFetch()
      return
    }
    const job = cal.fetchQueue.shift()
    cal.currentCalendar = job.name
    fetchProc.exec(["sh", "-c", cal.fetchScript, "sh", job.url])
  }

  function handleFetch(exitCode, text) {
    const body = String(text ?? "")
    if (exitCode === 0 && body.trim() !== "") {
      const events = cal.parseICS(body, cal.currentCalendar)
      cal.collectedEvents = cal.collectedEvents.concat(events)
      cal.succeededCalendars.push(cal.currentCalendar)
      cal.fetchOk++
    } else {
      cal.fetchFail++
    }
    cal.startNextFetch()
  }

  function finishFetch() {
    if ((cal.configs ?? []).length === 0) {
      cal.rawEvents = []
      cal.lastSync = 0
      cal.error = ""
      cal.loading = false
      cal.fetchQueue = []
      return
    }
    const okNames = cal.succeededCalendars
    if (cal.fetchOk > 0) {
      let merged = cal.collectedEvents
      if (cal.fetchFail > 0) {
        const old = cal.previousEvents.filter(e => okNames.indexOf(e.calendar) === -1)
        merged = merged.concat(old)
      }
      cal.rawEvents = merged
      cal.lastSync = Date.now()
      cal.saveCache()
    } else if (cal.previousEvents.length > 0) {
      cal.rawEvents = cal.previousEvents
    }
    cal.error = cal.fetchFail > 0 ? (cal.fetchOk > 0 ? "Some calendars failed" : "Calendar sync failed") : ""
    cal.loading = false
    if (cal.resyncPending) {
      cal.resyncPending = false
      cal.beginFetch()
    }
  }

  function saveCache() {
    const payload = JSON.stringify({ updatedAt: cal.lastSync, events: cal.rawEvents })
    if (cacheWriteProc.running) {
      cal.pendingCache = payload
      return
    }
    cacheWriteProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", cal.cachePath, payload
    ])
  }

  function clampInterval(v) {
    return Math.max(1, Math.min(1440, Math.round(Number(v) || 30)))
  }

  function writeConfigFile() {
    const payload = JSON.stringify({ intervalMinutes: cal.intervalMinutes, calendars: cal.configs }, null, 2)
    if (configWriteProc.running) {
      cal.pendingConfig = payload
      return
    }
    configWriteProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", cal.configPath, payload
    ])
  }

  function saveConfig(list, interval, fetch) {
    const next = []
    for (const c of (list ?? [])) {
      if (!c) continue
      const url = String(c.url ?? "").trim()
      if (url === "") continue
      let name = String(c.name ?? "").trim()
      if (name === "") {
        const hm = url.match(/^[a-z][a-z0-9+.-]*:\/\/([^/]+)/i)
        name = (hm && hm[1]) ? hm[1] : ("Calendar " + (next.length + 1))
      }
      next.push({ name: name, url: url })
    }
    cal.configs = next
    cal.intervalMinutes = cal.clampInterval(interval)
    cal.configLoaded = true
    cal.error = ""
    cal.writeConfigFile()
    if (fetch && next.length > 0) {
      if (cal.loading) cal.resyncPending = true
      else cal.beginFetch()
    } else if (next.length === 0) {
      cal.rawEvents = []
      cal.lastSync = 0
      cal.loading = false
    }
  }

  function addCalendar(name, url) {
    const u = String(url ?? "").trim()
    if (u === "") return false
    if ((cal.configs ?? []).some(c => c.url === u)) return false
    const list = (cal.configs ?? []).slice()
    list.push({ name: String(name ?? "").trim(), url: u })
    cal.saveConfig(list, cal.intervalMinutes, true)
    return true
  }

  function removeCalendar(index) {
    const i = Number(index)
    if (i < 0 || i >= (cal.configs ?? []).length) return
    const list = (cal.configs ?? []).slice()
    list.splice(i, 1)
    cal.saveConfig(list, cal.intervalMinutes, list.length > 0)
  }

  function setIntervalMinutes(value) {
    cal.saveConfig(cal.configs ?? [], cal.clampInterval(value), false)
  }

  function pad2(n) { return (n < 10 ? "0" : "") + n }
  function isoDate(d) { return d.getFullYear() + "-" + cal.pad2(d.getMonth() + 1) + "-" + cal.pad2(d.getDate()) }
  function unescapeText(s) {
    return String(s ?? "").replace(/\\,/g, ",").replace(/\\;/g, ";").replace(/\\n/gi, " ").replace(/\\\\/g, "\\")
  }

  function parseIcsDate(value) {
    const s = String(value ?? "").trim()
    const m = s.match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?)?(Z)?$/i)
    if (!m) return null
    if (!m[4]) {
      return { date: m[1] + "-" + m[2] + "-" + m[3], time: "", allDay: true }
    }
    let d
    if (m[7])
      d = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6] ?? 0)))
    else
      d = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6] ?? 0))
    if (isNaN(d.getTime())) return null
    return { date: cal.isoDate(d), time: cal.pad2(d.getHours()) + ":" + cal.pad2(d.getMinutes()), allDay: false }
  }

  function parseRule(text) {
    const out = { repeat: "none", interval: 1, until: "", byDays: [] }
    const parts = String(text ?? "").split(";")
    const map = {}
    for (const p of parts) {
      const i = p.indexOf("=")
      if (i > 0) map[p.slice(0, i).toUpperCase()] = p.slice(i + 1)
    }
    const freq = String(map.FREQ ?? "").toLowerCase()
    if (["daily", "weekly", "monthly", "yearly"].indexOf(freq) !== -1) out.repeat = freq
    out.interval = Math.max(1, Number(map.INTERVAL ?? 1) || 1)
    if (map.UNTIL) {
      const u = cal.parseIcsDate(map.UNTIL)
      if (u) out.until = u.date
    }
    if (map.BYDAY) {
      const dayMap = { SU: 0, MO: 1, TU: 2, WE: 3, TH: 4, FR: 5, SA: 6 }
      for (const raw of map.BYDAY.split(",")) {
        const code = raw.replace(/^[+-]?\d+/, "").toUpperCase()
        if (dayMap[code] !== undefined) out.byDays.push(dayMap[code])
      }
    }
    return out
  }

  function parseICS(text, calendarName) {
    const unfolded = String(text ?? "").replace(/\r\n/g, "\n").replace(/\r/g, "\n").replace(/\n[ \t]/g, "")
    const blocks = unfolded.split("BEGIN:VEVENT").slice(1)
    const events = []
    for (const block of blocks) {
      const body = block.split("END:VEVENT")[0]
      const lines = body.split("\n")
      let title = ""
      let location = ""
      let uid = ""
      let dtStart = ""
      let dtEnd = ""
      let rrule = ""
      let status = ""
      for (const rawLine of lines) {
        const line = rawLine.trim()
        if (line === "") continue
        const idx = line.indexOf(":")
        if (idx <= 0) continue
        const keyPart = line.slice(0, idx)
        const key = keyPart.split(";")[0].toUpperCase()
        const value = line.slice(idx + 1).trim()
        if (key === "SUMMARY") title = cal.unescapeText(value)
        else if (key === "LOCATION") location = cal.unescapeText(value)
        else if (key === "UID") uid = value
        else if (key === "DTSTART") dtStart = value
        else if (key === "DTEND") dtEnd = value
        else if (key === "RRULE") rrule = value
        else if (key === "STATUS") status = value.toUpperCase()
      }
      if (title === "" || status === "CANCELLED") continue
      const s = cal.parseIcsDate(dtStart)
      if (!s) continue
      const e = dtEnd !== "" ? cal.parseIcsDate(dtEnd) : null
      const rule = rrule !== "" ? cal.parseRule(rrule) : { repeat: "none", interval: 1, until: "", byDays: [] }
      events.push({
        uid: uid !== "" ? uid : (calendarName + "|" + title + "|" + s.date + "|" + s.time),
        calendar: String(calendarName ?? ""),
        title: title,
        location: location,
        startDate: s.date,
        startTime: s.time,
        allDay: s.allDay,
        endDate: e ? e.date : s.date,
        endTime: e ? e.time : "",
        repeat: rule.repeat,
        interval: rule.interval,
        until: rule.until,
        byDays: rule.byDays
      })
    }
    return events
  }

  function occursOn(ev, dateStr) {
    if (!ev || !ev.startDate || !dateStr || dateStr < ev.startDate) return false
    const start = Date.parse(ev.startDate + "T00:00:00Z")
    const target = Date.parse(dateStr + "T00:00:00Z")
    if (isNaN(start) || isNaN(target)) return false
    const diffDays = Math.round((target - start) / 86400000)
    if (ev.repeat === "none") {
      if (ev.endDate && ev.endDate > ev.startDate) {
        const end = Date.parse(ev.endDate + "T00:00:00Z")
        if (ev.allDay) return target >= start && target < end
        return target >= start && target <= end
      }
      return dateStr === ev.startDate
    }
    if (ev.until && dateStr > ev.until) return false
    const interval = Math.max(1, Number(ev.interval ?? 1))
    const targetDay = new Date(target).getUTCDay()
    if (ev.repeat === "daily") {
      if (ev.byDays && ev.byDays.length > 0 && ev.byDays.indexOf(targetDay) === -1) return false
      return diffDays % interval === 0
    }
    if (ev.repeat === "weekly") {
      if (ev.byDays && ev.byDays.length > 0) {
        if (ev.byDays.indexOf(targetDay) === -1) return false
        return Math.floor(diffDays / 7) % interval === 0
      }
      return diffDays % (7 * interval) === 0
    }
    const sd = new Date(start)
    const td = new Date(target)
    if (ev.repeat === "monthly") {
      if (sd.getUTCDate() !== td.getUTCDate()) return false
      const months = (td.getUTCFullYear() - sd.getUTCFullYear()) * 12 + (td.getUTCMonth() - sd.getUTCMonth())
      return months >= 0 && months % interval === 0
    }
    if (ev.repeat === "yearly") {
      if (sd.getUTCMonth() !== td.getUTCMonth() || sd.getUTCDate() !== td.getUTCDate()) return false
      const years = td.getUTCFullYear() - sd.getUTCFullYear()
      return years >= 0 && years % interval === 0
    }
    return false
  }

  function eventsForDate(dateStr) {
    const ds = String(dateStr ?? "")
    if (ds === "") return []
    const out = []
    const list = cal.rawEvents ?? []
    for (const ev of list) {
      if (cal.occursOn(ev, ds)) out.push(ev)
    }
    out.sort((a, b) => {
      if (!!a.allDay !== !!b.allDay) return a.allDay ? -1 : 1
      const ta = String(a.startTime ?? "")
      const tb = String(b.startTime ?? "")
      if (ta !== tb) return ta.localeCompare(tb)
      return String(a.title ?? "").localeCompare(String(b.title ?? ""))
    })
    return out
  }

  function hasEvents(dateStr) {
    return cal.eventsForDate(dateStr).length > 0
  }
}
