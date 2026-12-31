import Quickshell
import QtQuick

// Baris meter label + bar progres + persentase
Item {
  id: meter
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
    color: Theme.fg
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
    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)

    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, meter.value))
      height: parent.height
      radius: 3
      color: Theme.accent
    }
  }

  Text {
    id: pct
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    width: 32
    horizontalAlignment: Text.AlignRight
    text: Math.round(meter.value * 100) + "%"
    color: Theme.dim
    font.pixelSize: 10
  }
}
