import QtQuick
import "../services"

// Kartu seksi ringkas tanpa accordion: judul + isi selalu tampil
Item {
  id: root

  property var pal: Theme.resolvePalette(parent)
  property string title: ""
  property int cardPadding: 8
  default property alias content: inner.data

  width: parent ? parent.width : implicitWidth
  implicitHeight: card.height
  height: implicitHeight

  Rectangle {
    id: card
    width: parent.width
    height: inner.y + inner.implicitHeight + root.cardPadding
    radius: 12
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Text {
      id: titleText
      x: root.cardPadding
      y: 7
      visible: root.title !== ""
      text: root.title
      color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
      font.pixelSize: 11
      font.weight: Font.Medium
    }

    Column {
      id: inner
      x: root.cardPadding
      y: titleText.visible ? titleText.y + titleText.implicitHeight + 5 : root.cardPadding
      width: parent.width - root.cardPadding * 2
      spacing: 5
    }
  }
}
