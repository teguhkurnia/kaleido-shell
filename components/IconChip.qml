import Quickshell
import QtQuick
import "../services"

// Tombol ikon dengan tooltip (prioritas ikon di Pusat Kontrol)
Rectangle {
  id: chip
  property var pal: Theme.resolvePalette(parent)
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
  scale: mouse.pressed ? 0.92 : (mouse.containsMouse && enabled ? 1.06 : 1)
  color: active
    ? pal.accent
    : (mouse.containsMouse && enabled
      ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
      : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55))
  border.width: active ? 0 : 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)
  Behavior on scale { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
  Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }

  Text {
    anchors.centerIn: parent
    text: chip.icon
    font.family: "Material Symbols Rounded"
    font.pixelSize: Math.round(chip.buttonSize * 0.56)
    color: chip.active ? pal.bg : pal.fg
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
