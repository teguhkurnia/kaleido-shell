import Quickshell
import QtQuick
import "../services"

// Kartu seksi ala Pusat Kontrol baru: judul kecil di atas kartu
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  property string title: ""
  default property alias content: inner.data
  property int cardPadding: 12

  width: parent ? parent.width : implicitWidth
  implicitHeight: (titleText.visible ? titleText.implicitHeight + 6 : 0) + card.height
  height: implicitHeight

  Text {
    id: titleText
    visible: root.title !== ""
    text: root.title
    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
    font.pixelSize: 12
    font.weight: Font.Medium
  }

  Rectangle {
    id: card
    anchors.top: titleText.bottom
    anchors.topMargin: titleText.visible ? 6 : 0
    width: parent.width
    height: inner.implicitHeight + root.cardPadding * 2
    radius: 14
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Column {
      id: inner
      x: root.cardPadding
      y: root.cardPadding
      width: parent.width - root.cardPadding * 2
      spacing: 8
    }
  }
}
