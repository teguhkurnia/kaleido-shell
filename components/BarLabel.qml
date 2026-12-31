import QtQuick
import "../services"

Text {
  property var pal: Theme.resolvePalette(parent)
  color: pal.fg
  font.pixelSize: 13
  anchors.verticalCenter: parent?.verticalCenter
}
