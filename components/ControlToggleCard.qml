import QtQuick
import "../services"

// Kartu toggle lebar (Wi-Fi / Bluetooth) untuk Pusat Kontrol ringkas
Rectangle {
  id: card

  property var pal: Theme.resolvePalette(parent)
  property string icon: ""
  property string title: ""
  property string subtitle: ""
  property bool active: false
  property bool enabled: true
  property string tooltip: ""

  signal clicked()

  width: 200
  height: 84
  radius: 14
  color: active ? pal.accent : pal.card
  opacity: enabled ? 1 : 0.55
  border.width: active ? 0 : 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

  Row {
    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 12 }
    spacing: 10

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: card.icon
      font.family: "Material Symbols Rounded"
      font.pixelSize: 26
      color: card.active ? pal.bg : pal.fg
    }

    Column {
      width: parent.width - 36 - 14
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2

      Text {
        width: parent.width
        text: card.title
        elide: Text.ElideRight
        color: card.active ? pal.bg : pal.fg
        font.pixelSize: 15
        font.weight: Font.DemiBold
      }

      Text {
        width: parent.width
        text: card.subtitle
        elide: Text.ElideRight
        color: card.active
          ? Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.75)
          : pal.dim
        font.pixelSize: 12
      }
    }
  }

  MouseArea {
    id: cardMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: card.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (card.enabled) card.clicked()
  }

  HoverTip {
    anchorItem: card
    text: card.tooltip
    visible: cardMouse.containsMouse && card.tooltip !== ""
  }
}
