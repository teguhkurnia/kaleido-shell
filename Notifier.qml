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

  readonly property var tracked: server.trackedNotifications.values ?? []
  readonly property var history: tracked.slice().reverse()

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
      notification.closed.connect(function(reason) {
        notifier.removePopup(notification)
      })
      if (!notifier.dnd && !notification.lastGeneration) notifier.showPopup(notification)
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
    notification.dismiss()
  }

  function clearAll() {
    const list = notifier.tracked.slice()
    notifier.popups = []
    for (const n of list) n.dismiss()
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
