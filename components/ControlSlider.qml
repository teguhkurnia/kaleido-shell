import QtQuick
import "../services"

// Kartu slider (Volume / Brightness) untuk Pusat Kontrol ringkas
Rectangle {
  id: card

  property var pal: Theme.resolvePalette(parent)
  property string leadingIcon: ""
  property string label: ""
  property string valueText: ""
  property real value: 0
  property bool enabled: true
  property bool showChevron: false

  signal setValue(real v)

  width: 300
  height: 92
  radius: 14
  color: pal.card
  opacity: enabled ? 1 : 0.58
  border.width: 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

  Text {
    id: iconText
    anchors { left: parent.left; top: parent.top; leftMargin: 14; topMargin: 14 }
    text: card.leadingIcon
    font.family: "Material Symbols Rounded"
    font.pixelSize: 20
    color: pal.fg
  }

  Text {
    anchors { left: iconText.right; leftMargin: 10; verticalCenter: iconText.verticalCenter }
    text: card.label
    color: pal.fg
    font.pixelSize: 15
    font.weight: Font.Medium
  }

  Text {
    anchors { right: chevron.left; rightMargin: 4; verticalCenter: iconText.verticalCenter }
    text: card.valueText
    color: pal.dim
    font.pixelSize: 13
  }

  Text {
    id: chevron
    visible: card.showChevron
    anchors { right: parent.right; rightMargin: 12; verticalCenter: iconText.verticalCenter }
    text: "chevron_right"
    font.family: "Material Symbols Rounded"
    font.pixelSize: 18
    color: pal.dim
  }

  Item {
    id: track
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 16 }
    height: 20

    Rectangle {
      id: bar
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: 8
      radius: 4
      color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)

      Rectangle {
        width: parent.width * Math.max(0, Math.min(1, card.value))
        height: parent.height
        radius: 4
        color: pal.fg
        opacity: card.enabled ? 0.88 : 0.45
      }
    }

    MouseArea {
      anchors.fill: parent
      enabled: card.enabled
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onPressed: mouse => card.setValue(Math.max(0, Math.min(1, mouse.x / bar.width)))
      onPositionChanged: mouse => {
        if (pressed) card.setValue(Math.max(0, Math.min(1, mouse.x / bar.width)))
      }
    }
  }
}
