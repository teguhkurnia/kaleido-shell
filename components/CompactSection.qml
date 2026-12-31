import QtQuick
import "../services"

// Kartu seksi ringkas: header satu baris + isi dapat dibuka/tutup
Item {
  id: root

  property var pal: Theme.resolvePalette(parent)
  property string title: ""
  property string summary: ""
  property bool expanded: false
  default property alias content: inner.data

  width: parent ? parent.width : implicitWidth
  implicitHeight: card.height
  height: implicitHeight

  Rectangle {
    id: card
    width: parent.width
    height: headerRow.height + (root.expanded ? inner.implicitHeight + 12 : 0)
    radius: 12
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Item {
      id: headerRow
      x: 12
      y: 0
      width: parent.width - 24
      height: 38

      Text {
        id: titleText
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: pal.fg
        font.pixelSize: 12
        font.weight: Font.DemiBold
      }

      Text {
        anchors {
          left: titleText.right
          leftMargin: 10
          right: chevron.left
          rightMargin: 10
          verticalCenter: parent.verticalCenter
        }
        text: root.summary
        color: pal.dim
        font.pixelSize: 10
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
      }

      Text {
        id: chevron
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: root.expanded ? "expand_less" : "expand_more"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 18
        color: pal.dim
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expanded = !root.expanded
      }
    }

    Column {
      id: inner
      visible: root.expanded
      x: 12
      y: headerRow.height
      width: parent.width - 24
      spacing: 6
    }
  }
}
