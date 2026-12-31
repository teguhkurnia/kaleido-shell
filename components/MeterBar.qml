import Quickshell
import QtQuick
import "../services"

// Baris meter label + bar progres + persentase
Item {
  id: meter
  property var pal: Theme.resolvePalette(parent)
  property string label: ""
  property real value: 0
  property int labelWidth: 54

  width: parent ? parent.width : 200
  height: 18

  Text {
    id: lab
    anchors.verticalCenter: parent.verticalCenter
    width: meter.labelWidth
    text: meter.label
    color: pal.fg
    font.pixelSize: 10
    elide: Text.ElideRight
  }

  Rectangle {
    id: track
    anchors {
      left: lab.right
      right: pct.left
      leftMargin: 6
      rightMargin: 8
      verticalCenter: parent.verticalCenter
    }
    height: 6
    radius: 3
    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)

    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, meter.value))
      height: parent.height
      radius: 3
      color: pal.accent
    }
  }

  Text {
    id: pct
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    width: 32
    horizontalAlignment: Text.AlignRight
    text: Math.round(meter.value * 100) + "%"
    color: pal.dim
    font.pixelSize: 10
  }
}
