import QtQuick
import "../services"

// Toggle switch untuk jendela Settings
Rectangle {
  id: root
  property var pal: Theme.resolvePalette(parent)
  property bool checked: false
  property bool enabled: true

  signal toggled()

  width: 36
  height: 20
  radius: 10
  color: checked
    ? pal.accent
    : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.18)
  opacity: enabled ? 1 : 0.45

  Rectangle {
    width: 16
    height: 16
    radius: 8
    y: 2
    x: root.checked ? root.width - width - 2 : 2
    color: root.pal.bg
    Behavior on x { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.toggled()
  }
}
