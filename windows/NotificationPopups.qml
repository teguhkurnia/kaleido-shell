import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"

PanelWindow {
  id: popupWindow
  property var pal: Theme
  WlrLayershell.namespace: "notifications"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { top: true; right: true }
  margins { top: pal.barHeight + pal.corner + 4; right: 10 }
  implicitWidth: 360
  implicitHeight: column.implicitHeight
  visible: Notifier.popups.length > 0
  color: "transparent"

  Column {
    id: column
    width: parent.width
    spacing: 8

    Repeater {
      model: Notifier.popups

      NotificationCard {
        required property var modelData
        pal: popupWindow.pal
        notification: modelData
        cardColor: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.90)
        clickToDismiss: true
        autoHide: true
        width: column.width
      }
    }
  }
}
