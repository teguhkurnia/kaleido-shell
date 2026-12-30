import QtQuick

Rectangle {
  default property alias content: row.data
  height: 30
  radius: 15
  color: Theme.card
  width: row.width + 24

  Row {
    id: row
    anchors.centerIn: parent
    height: parent.height
    spacing: 6
  }
}
