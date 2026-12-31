import Quickshell
import QtQuick

// Tombol ikon dengan tooltip (prioritas ikon di Pusat Kontrol)
Rectangle {
  id: chip
  property string icon: ""
  property string tooltip: ""
  property bool active: false
  property bool enabled: true
  property int buttonSize: 30
  signal clicked()

  width: buttonSize
  height: buttonSize
  radius: buttonSize / 2
  opacity: enabled ? 1 : 0.45
  color: active
    ? Theme.accent
    : (mouse.containsMouse && enabled
      ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)
      : Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.55))
  border.width: active ? 0 : 1
  border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.06)

  Text {
    anchors.centerIn: parent
    text: chip.icon
    font.family: "Material Symbols Rounded"
    font.pixelSize: Math.round(chip.buttonSize * 0.56)
    color: chip.active ? Theme.bg : Theme.fg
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
