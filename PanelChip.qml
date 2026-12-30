import Quickshell
import QtQuick

Rectangle {
  id: chip
  property string text: ""
  property string icon: ""
  property string tooltip: ""
  property bool active: false
  property bool enabled: true
  signal clicked()

  readonly property bool hasText: text.length > 0
  readonly property bool hasIcon: icon.length > 0
  width: hasIcon && !hasText ? 30 : (22 + (hasIcon ? 22 : 0) + (hasText ? label.implicitWidth : 0))
  height: 26
  radius: 13
  opacity: enabled ? 1 : 0.55
  color: active ? Theme.accent : (mouse.containsMouse && enabled ? Theme.dim : Theme.card)

  Row {
    anchors.centerIn: parent
    spacing: 6

    Text {
      visible: chip.hasIcon
      anchors.verticalCenter: parent.verticalCenter
      text: chip.icon
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: chip.active ? Theme.bg : Theme.fg
    }

    Text {
      id: label
      visible: chip.hasText
      anchors.verticalCenter: parent.verticalCenter
      text: chip.text
      font.pixelSize: 11
      color: chip.active ? Theme.bg : Theme.fg
    }
  }

  HoverTip {
    id: tip
    anchorItem: chip
    text: chip.tooltip
  }

  Timer {
    id: tipTimer
    interval: 350
    repeat: false
    onTriggered: {
      if (mouse.containsMouse && chip.enabled && chip.tooltip !== "") tip.visible = true
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: chip.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onEntered: tipTimer.restart()
    onExited: {
      tipTimer.stop()
      tip.visible = false
    }
    onPressed: {
      tipTimer.stop()
      tip.visible = false
    }
    onClicked: if (chip.enabled) chip.clicked()
  }
}
