import Quickshell
import QtQuick
import "../services"

Rectangle {
  id: chip
  property var pal: Theme.resolvePalette(parent)
  property string text: ""
  property string icon: ""
  property string tooltip: ""
  property bool active: false
  property bool enabled: true
  signal clicked()

  readonly property bool hasText: text.length > 0
  readonly property bool hasIcon: icon.length > 0
  width: hasIcon && !hasText ? 28 : (24 + (hasIcon ? 22 : 0) + (hasText ? label.implicitWidth : 0))
  height: 28
  radius: 14
  opacity: enabled ? 1 : 0.55
  scale: mouse.pressed ? 0.95 : (mouse.containsMouse && enabled ? 1.035 : 1)
  color: active
    ? pal.accent
    : (mouse.containsMouse && enabled
      ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
      : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55))
  border.width: active ? 0 : 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)
  Behavior on scale { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
  Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }

  Row {
    anchors.centerIn: parent
    spacing: 6

    Text {
      visible: chip.hasIcon
      anchors.verticalCenter: parent.verticalCenter
      text: chip.icon
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: chip.active ? pal.bg : pal.fg
    }

    Text {
      id: label
      visible: chip.hasText
      anchors.verticalCenter: parent.verticalCenter
      text: chip.text
      font.pixelSize: 11
      color: chip.active ? pal.bg : pal.fg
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
