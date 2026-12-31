import QtQuick
import "../services"

Text {
  property var pal: Theme.resolvePalette(parent)
  font.family: "Material Symbols Rounded"
  font.pixelSize: 18
  color: pal.accent
  anchors.verticalCenter: parent?.verticalCenter
}
