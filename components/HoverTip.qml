import Quickshell
import QtQuick
import "../services"

// Tooltip ringan untuk kontrol di dalam jendela (Popups non-fokus)
PopupWindow {
  id: tip
  property var pal: Theme.resolvePalette(anchorItem)
  property Item anchorItem
  property string text: ""

  visible: false
  grabFocus: false
  color: "transparent"
  anchor.item: anchorItem
  anchor.edges: Edges.Bottom | Edges.Left
  anchor.gravity: Edges.Bottom | Edges.Right
  implicitWidth: card.width
  implicitHeight: card.height

  Rectangle {
    id: card
    width: label.implicitWidth + 16
    height: label.implicitHeight + 10
    radius: 8
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)

    Text {
      id: label
      x: 8
      y: 5
      text: tip.text
      color: pal.fg
      font.pixelSize: 11
      width: Math.min(implicitWidth, 240)
      wrapMode: Text.Wrap
    }
  }
}
