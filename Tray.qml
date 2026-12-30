import Quickshell.Services.SystemTray
import QtQuick

// Ikon system tray (StatusNotifierItem) di kanan bar
Row {
  id: tray
  readonly property var items: SystemTray.items.values ?? []
  spacing: 2
  height: 26
  visible: items.length > 0

  // Klik kiri aktifkan aplikasi, klik tengah aksi sekunder, klik kanan menu konteks
  Repeater {
    model: tray.items

    Item {
      id: entry
      required property var modelData
      width: 26
      height: 26

      Rectangle {
        anchors.fill: parent
        radius: 8
        color: entryMouse.containsMouse ? Theme.card : "transparent"
      }

      Image {
        id: icon
        anchors.centerIn: parent
        width: 18
        height: 18
        source: entry.modelData.icon ?? ""
        sourceSize { width: 36; height: 36 }
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: status === Image.Ready
      }

      Text {
        anchors.centerIn: parent
        visible: icon.status !== Image.Ready
        text: "extension"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 17
        color: Theme.dim
      }

      TrayMenu {
        id: trayMenu
        anchorItem: entry
        trayMenuHandle: entry.modelData.menu
      }

      MouseArea {
        id: entryMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        function openMenu() {
          if (!entry.modelData.hasMenu) return
          trayMenu.visible = !trayMenu.visible
        }

        onClicked: mouse => {
          if (mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && entry.modelData.onlyMenu)) {
            openMenu()
          } else if (mouse.button === Qt.MiddleButton) {
            entry.modelData.secondaryActivate()
          } else if (mouse.button === Qt.LeftButton) {
            entry.modelData.activate()
          }
        }

        onWheel: wheel => {
          entry.modelData.scroll(wheel.angleDelta.y > 0 ? 1 : -1, false)
        }
      }
    }
  }
}
