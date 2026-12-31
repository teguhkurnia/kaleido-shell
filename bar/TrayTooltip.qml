import Quickshell
import QtQuick
import "../services"

// Tooltip kustom untuk ikon system tray
PopupWindow {
  id: tip
  property var pal: Theme.resolvePalette(anchorItem)
  property Item anchorItem
  property string title: ""
  property string description: ""

  visible: false
  grabFocus: false
  color: "transparent"
  anchor.item: anchorItem
  anchor.edges: Edges.Bottom | Edges.Right
  anchor.gravity: Edges.Bottom | Edges.Left
  implicitWidth: card.width
  implicitHeight: card.height

  Rectangle {
    id: card
    width: col.implicitWidth + 16
    height: col.implicitHeight + 10
    radius: 8
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)

    Column {
      id: col
      x: 8
      y: 5
      spacing: 2

      Text {
        visible: tip.title.length > 0
        text: tip.title
        color: pal.fg
        font.pixelSize: 12
        width: Math.min(implicitWidth, 220)
        elide: Text.ElideRight
      }

      Text {
        visible: tip.description.length > 0
        text: tip.description
        color: pal.dim
        font.pixelSize: 11
        width: Math.min(implicitWidth, 220)
        wrapMode: Text.Wrap
      }
    }
  }
}
