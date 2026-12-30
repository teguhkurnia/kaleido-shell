import Quickshell
import QtQuick

// Popup menu kustom untuk system tray (tanpa perlu mode QApplication)
PopupWindow {
  id: popup
  property Item anchorItem
  property var trayMenuHandle

  visible: false
  grabFocus: true
  color: "transparent"
  anchor.item: anchorItem
  anchor.edges: Edges.Bottom | Edges.Right
  anchor.gravity: Edges.Bottom | Edges.Left
  implicitWidth: Math.max(250, content.implicitWidth + 12)
  implicitHeight: content.implicitHeight + 12

  QsMenuOpener {
    id: opener
    menu: popup.trayMenuHandle
  }

  Rectangle {
    anchors.fill: parent
    radius: 12
    color: Theme.card
    border.width: 1
    border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12)
    focus: true

    Keys.onEscapePressed: popup.visible = false

    Column {
      id: content
      anchors.fill: parent
      anchors.margins: 6
      spacing: 1

      Repeater {
        model: opener.children.values

        Item {
          id: entryWrap
          required property var modelData
          width: parent.width
          implicitWidth: ti.implicitWidth
          implicitHeight: ti.implicitHeight
          height: implicitHeight

          TrayMenuItem {
            id: ti
            width: parent.width
            entry: entryWrap.modelData
            menuRoot: popup
          }
        }
      }
    }
  }
}
