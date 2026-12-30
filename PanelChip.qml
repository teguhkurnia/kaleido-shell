import Quickshell
import QtQuick

Rectangle {
  id: chip
  property string text: ""
  property bool active: false
  property bool enabled: true
  signal clicked()

  width: label.implicitWidth + 22
  height: 26
  radius: 13
  opacity: enabled ? 1 : 0.55
  color: active ? Theme.accent : (mouse.containsMouse && enabled ? Theme.dim : Theme.card)

  Text {
    id: label
    anchors.centerIn: parent
    text: chip.text
    font.pixelSize: 11
    color: chip.active ? Theme.bg : Theme.fg
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: chip.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (chip.enabled) chip.clicked()
  }
}
