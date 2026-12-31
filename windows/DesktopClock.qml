import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

PanelWindow {
  property var pal: Theme
  WlrLayershell.layer: WlrLayer.Bottom
  anchors { right: true; top: true }
  margins { right: 120; top: 180 }
  implicitWidth: 240
  implicitHeight: 280
  color: "transparent"

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Column {
    anchors.centerIn: parent
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatDateTime(clock.date, "HH\nmm")
      horizontalAlignment: Text.AlignHCenter
      lineHeight: 0.85
      font.pixelSize: 110
      color: pal.accent
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatDateTime(clock.date, "ddd, dd/MM")
      font.pixelSize: 18
      color: pal.accent
    }
  }
}
