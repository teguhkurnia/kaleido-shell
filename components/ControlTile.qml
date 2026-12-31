import QtQuick
import "../services"

// Tile ikon + label untuk Pusat Kontrol ringkas
Rectangle {
  id: tile

  property var pal: Theme.resolvePalette(parent)
  property string icon: ""
  property string label: ""
  property bool active: false
  property bool enabled: true
  property string tooltip: ""

  signal clicked()

  width: 80
  height: width + 10
  radius: 18
  scale: tileMouse.pressed ? 0.96 : (tileMouse.containsMouse && tile.enabled ? 1.025 : 1)
  color: active ? pal.accent : pal.card
  opacity: enabled ? 1 : 0.48
  border.width: active ? 0 : 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)
  Behavior on scale { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
  Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }

  Column {
    anchors.centerIn: parent
    spacing: 6

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: tile.icon
      font.family: "Material Symbols Rounded"
      font.pixelSize: 24
      color: tile.active ? pal.bg : pal.fg
    }

    Text {
      width: tile.width - 10
      horizontalAlignment: Text.AlignHCenter
      text: tile.label
      elide: Text.ElideRight
      color: tile.active ? pal.bg : pal.fg
      font.pixelSize: 11
      font.weight: Font.Medium
    }
  }

  MouseArea {
    id: tileMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: tile.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (tile.enabled) tile.clicked()
  }

  HoverTip {
    anchorItem: tile
    text: tile.tooltip
    visible: tileMouse.containsMouse && tile.tooltip !== ""
  }
}
