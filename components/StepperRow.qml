import QtQuick
import "../services"

// Baris pengatur nilai angka kecil dengan tombol - / +
Row {
  id: root

  property var pal: Theme.resolvePalette(parent)
  property string label: ""
  property int value: 0
  property int minimum: 0
  property int maximum: 100
  property int step: 1
  property string suffix: ""
  signal changed(int newValue)

  width: parent ? parent.width : 200
  spacing: 6

  function display(v) {
    return String(v) + root.suffix
  }

  function bump(delta) {
    const next = Math.max(root.minimum, Math.min(root.maximum, root.value + delta))
    if (next !== root.value) root.changed(next)
  }

  Text {
    width: Math.max(80, parent.width - 118)
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    color: pal.fg
    font.pixelSize: 11
    elide: Text.ElideRight
  }

  Rectangle {
    width: 28; height: 28; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: minusMouse.containsMouse ? pal.accent : pal.card
    Text {
      anchors.centerIn: parent
      text: "remove"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 16
      color: minusMouse.containsMouse ? pal.bg : pal.fg
    }
    MouseArea {
      id: minusMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.bump(-root.step)
    }
  }

  Text {
    width: 44
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignHCenter
    text: root.display(root.value)
    color: pal.accent
    font.pixelSize: 11
    font.weight: Font.DemiBold
  }

  Rectangle {
    width: 28; height: 28; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: plusMouse.containsMouse ? pal.accent : pal.card
    Text {
      anchors.centerIn: parent
      text: "add"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 16
      color: plusMouse.containsMouse ? pal.bg : pal.fg
    }
    MouseArea {
      id: plusMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.bump(root.step)
    }
  }
}
