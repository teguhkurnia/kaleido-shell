import QtQuick
import "../services"

Rectangle {
  property var pal: Theme.resolvePalette(parent)
  property Component background: null
  default property alias content: row.data
  height: 30
  radius: 15
  color: pal.card
  width: row.width + 24

  Loader {
    anchors.fill: parent
    sourceComponent: background
    z: 0
  }

  Row {
    id: row
    anchors.centerIn: parent
    height: parent.height
    spacing: 6
    z: 1
  }
}
