import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

// Overlay redup layar saat idle; click-through agar input tetap mereset idle
PanelWindow {
  id: overlay

  visible: IdleManager.dimmed
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "kaleido-dim"
  exclusiveZone: -1
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"
  mask: Region {}

  Rectangle {
    anchors.fill: parent
    color: "black"
    opacity: IdleManager.dimmed ? 0.45 : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
  }
}
