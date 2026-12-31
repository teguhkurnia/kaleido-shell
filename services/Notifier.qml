pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

Singleton {
  id: notifier

  // Notifikasi yang sedang tampil sebagai popup (riwayat tetap tersimpan)
  property var popups: []
  property bool dnd: false
  readonly property int maxPopups: 4

  // Riwayat persisten + pengaturan DND terjadwal / mute per aplikasi
  readonly property string statePath: (Quickshell.env("HOME") ?? "") + "/.local/state/quickshell/notifier-state.json"
  property var savedHistory: []
  property var liveKeys: ({})
  property var pendingGeneration: ({})
  property var mutedApps: []
  readonly property bool dndSchedule: Settings.dndSchedule
  readonly property int dndStartHour: Settings.dndStartHour
  readonly property int dndEndHour: Settings.dndEndHour
  property string pendingSave: ""
  property bool loaded: false
  property bool saveQueued: false

  readonly property var tracked: server.trackedNotifications.values ?? []
  readonly property var history: tracked.slice().reverse()
  readonly property var persistedOnly: {
    const live = notifier.liveKeys ?? {}
    const vals = Object.values(live)
    return (notifier.savedHistory ?? []).filter(r => vals.indexOf(r.key) === -1)
  }

  signal togglePanelRequested()

  NotificationServer {
    id: server
    keepOnReload: true
    persistenceSupported: true
    bodySupported: true
    actionsSupported: true
    imageSupported: true

    onNotification: (notification) => {
      notification.tracked = true
      notifier.trackLive(notification)
      notification.closed.connect(function(reason) {
        notifier.removePopup(notification)
        notifier.forgetLive(notification)
      })
      if (!notifier.dnd && !notification.lastGeneration && !notifier.isAppMuted(notification.appName))
        notifier.showPopup(notification)
    }
  }

  IpcHandler {
    target: "notif"

    function toggleDnd(): bool { return notifier.toggleDnd() }
    function setDnd(enabled: bool): void { notifier.setDnd(enabled) }
    function getDnd(): bool { return notifier.dnd }
    function clear(): void { notifier.clearAll() }
    function togglePanel(): void { notifier.togglePanelRequested() }
  }

  Process {
    id: loadProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", notifier.statePath]
    stdout: StdioCollector {
      onStreamFinished: notifier.loadState(text)
    }
  }

  Component.onCompleted: loadProc.running = true

  Process {
    id: saveProc
    onExited: (exitCode, exitStatus) => {
      if (notifier.pendingSave !== "") {
        const payload = notifier.pendingSave
        notifier.pendingSave = ""
        saveProc.exec([
          "sh", "-c",
          'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
          "sh", notifier.statePath, payload
        ])
      }
    }
  }

  Timer {
    id: scheduleTimer
    interval: 30000
    running: notifier.dndSchedule
    repeat: true
    triggeredOnStart: true
    onTriggered: notifier.checkDndSchedule()
  }

  function loadState(txt) {
    try {
      const data = JSON.parse(txt)
      const currentHistory = notifier.savedHistory ?? []
      const loadedHistory = Array.isArray(data?.history) ? data.history : []
      const seen = {}
      const merged = []
      for (const r of currentHistory.concat(loadedHistory)) {
        if (!r || !r.key || seen[r.key]) continue
        seen[r.key] = true
        merged.push(r)
      }
      notifier.savedHistory = merged.slice(0, 50)
      const muted = (notifier.mutedApps ?? []).concat(Array.isArray(data?.mutedApps) ? data.mutedApps : [])
      notifier.mutedApps = Array.from(new Set(muted.map(String)))
    } catch (e) {}
    notifier.loaded = true
    notifier.resolvePendingGeneration()
    if (notifier.saveQueued) {
      notifier.saveQueued = false
      notifier.saveState()
    }
  }

  function saveState() {
    if (!notifier.loaded) {
      notifier.saveQueued = true
      return
    }
    const payload = JSON.stringify({
      history: notifier.savedHistory ?? [],
      mutedApps: notifier.mutedApps ?? [],
    })
    if (saveProc.running) {
      notifier.pendingSave = payload
      return
    }
    saveProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", notifier.statePath, payload
    ])
  }

  function recordKey(nid) {
    return String(nid) + ":" + Date.now()
  }

  function resolvePendingGeneration() {
    const pending = notifier.pendingGeneration ?? {}
    const ids = Object.keys(pending)
    if (ids.length === 0) return
    const nextKeys = Object.assign({}, notifier.liveKeys ?? {})
    const history = (notifier.savedHistory ?? []).slice()
    const used = Object.values(nextKeys)
    for (const nid of ids) {
      const p = pending[nid]
      const existing = history.find(r =>
        used.indexOf(r.key) === -1
        && r.appName === String(p.appName ?? "")
        && r.summary === String(p.summary ?? "")
        && r.body === String(p.body ?? ""))
      if (existing) {
        nextKeys[nid] = existing.key
        used.push(existing.key)
      } else {
        const key = notifier.recordKey(nid)
        nextKeys[nid] = key
        used.push(key)
        history.unshift({
          key: key,
          appName: String(p.appName ?? ""),
          appIcon: String(p.appIcon ?? ""),
          image: String(p.image ?? ""),
          summary: String(p.summary ?? ""),
          body: String(p.body ?? ""),
          urgency: Number(p.urgency ?? 1),
          time: Date.now()
        })
      }
    }
    notifier.liveKeys = nextKeys
    notifier.savedHistory = history.slice(0, 50)
    notifier.pendingGeneration = ({})
    notifier.saveState()
  }

  function trackLive(notification) {
    const nid = String(notification.id)
    let key = notifier.liveKeys?.[nid] ?? ""
    if (key === "" && notification.lastGeneration) {
      const vals = Object.values(notifier.liveKeys ?? {})
      const existing = (notifier.savedHistory ?? []).find(r =>
        vals.indexOf(r.key) === -1
        && r.appName === String(notification.appName ?? "")
        && r.summary === String(notification.summary ?? "")
        && r.body === String(notification.body ?? ""))
      if (existing) {
        key = existing.key
        const next = Object.assign({}, notifier.liveKeys ?? {})
        next[nid] = key
        notifier.liveKeys = next
        return
      }
      if (!notifier.loaded) {
        const pending = Object.assign({}, notifier.pendingGeneration ?? {})
        pending[nid] = {
          appName: String(notification.appName ?? ""),
          appIcon: String(notification.appIcon ?? ""),
          image: String(notification.image ?? ""),
          summary: String(notification.summary ?? ""),
          body: String(notification.body ?? ""),
          urgency: Number(notification.urgency ?? 1)
        }
        notifier.pendingGeneration = pending
        return
      }
    }
    if (key === "") {
      key = notifier.recordKey(notification.id)
      const next = Object.assign({}, notifier.liveKeys ?? {})
      next[nid] = key
      notifier.liveKeys = next
      const record = {
        key: key,
        appName: String(notification.appName ?? ""),
        appIcon: String(notification.appIcon ?? ""),
        image: String(notification.image ?? ""),
        summary: String(notification.summary ?? ""),
        body: String(notification.body ?? ""),
        urgency: Number(notification.urgency ?? 1),
        time: Date.now()
      }
      notifier.savedHistory = [record].concat(notifier.savedHistory ?? []).slice(0, 50)
      notifier.saveState()
    }
  }

  function forgetLive(notification) {
    const nid = String(notification.id)
    const pending = notifier.pendingGeneration ?? {}
    if (pending[nid]) {
      const nextPending = Object.assign({}, pending)
      delete nextPending[nid]
      notifier.pendingGeneration = nextPending
    }
    const key = notifier.liveKeys?.[nid] ?? ""
    if (key === "") return
    const next = Object.assign({}, notifier.liveKeys)
    delete next[nid]
    notifier.liveKeys = next
    notifier.removeRecord(key)
  }

  function removeRecord(key) {
    const list = notifier.savedHistory ?? []
    const filtered = list.filter(r => r.key !== key)
    if (filtered.length === list.length) return
    notifier.savedHistory = filtered
    notifier.saveState()
  }

  function removeSaved(record) {
    if (record?.key) notifier.removeRecord(record.key)
  }

  function isAppMuted(app) {
    const name = String(app ?? "")
    return name !== "" && (notifier.mutedApps ?? []).indexOf(name) !== -1
  }

  function toggleAppMute(app) {
    const name = String(app ?? "")
    if (name === "") return
    const list = (notifier.mutedApps ?? []).slice()
    const i = list.indexOf(name)
    if (i === -1) list.push(name)
    else list.splice(i, 1)
    notifier.mutedApps = list
    notifier.saveState()
  }

  function checkDndSchedule() {
    if (!notifier.dndSchedule) return
    const h = new Date().getHours()
    const active = notifier.dndStartHour < notifier.dndEndHour
      ? (h >= notifier.dndStartHour && h < notifier.dndEndHour)
      : (h >= notifier.dndStartHour || h < notifier.dndEndHour)
    if (notifier.dnd !== active) notifier.setDnd(active)
  }

  function setDndSchedule(enabled) {
    Settings.setDndSchedule(enabled)
    if (enabled) notifier.checkDndSchedule()
  }

  function showPopup(notification) {
    if (notifier.popups.indexOf(notification) !== -1) return
    notifier.popups = [notification].concat(notifier.popups).slice(0, notifier.maxPopups)
  }

  function removePopup(notification) {
    if (notifier.popups.indexOf(notification) === -1) return
    notifier.popups = notifier.popups.filter(n => n !== notification)
  }

  // Tutup popup sekaligus hapus dari riwayat
  function dismiss(notification) {
    notifier.removePopup(notification)
    notifier.forgetLive(notification)
    notification.dismiss()
  }

  function clearAll() {
    const list = notifier.tracked.slice()
    notifier.popups = []
    for (const n of list) {
      notifier.removePopup(n)
      n.dismiss()
    }
    notifier.liveKeys = ({})
    notifier.savedHistory = []
    notifier.saveState()
  }

  function clearApp(app) {
    const name = String(app ?? "")
    if (name === "") return
    const nextKeys = Object.assign({}, notifier.liveKeys ?? {})
    for (const n of notifier.tracked.slice()) {
      if (String(n?.appName ?? "") !== name) continue
      notifier.removePopup(n)
      delete nextKeys[String(n.id)]
      n.dismiss()
    }
    notifier.liveKeys = nextKeys
    notifier.savedHistory = (notifier.savedHistory ?? []).filter(r => String(r?.appName ?? "") !== name)
    notifier.saveState()
  }

  function setDnd(enabled) {
    notifier.dnd = !!enabled
    if (notifier.dnd) notifier.popups = []
  }

  function toggleDnd() {
    notifier.setDnd(!notifier.dnd)
    return notifier.dnd
  }

  function invokeAction(notification, action) {
    notifier.removePopup(notification)
    action.invoke()
  }

  // Timeout popup mengikuti konfigurasi swaync lama: normal 6 dtk, low 3 dtk, critical tetap
  function popupTimeout(notification) {
    if (!notification) return 6000
    if (notification.urgency === NotificationUrgency.Critical) return 0
    if (notification.expireTimeout > 0) return notification.expireTimeout
    return notification.urgency === NotificationUrgency.Low ? 3000 : 6000
  }
}
