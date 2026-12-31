import Quickshell.Services.SystemTray
import QtQuick
import "../services"

// Ikon system tray (StatusNotifierItem) di kanan bar
Row {
  id: tray
  property var pal: Theme.resolvePalette(parent)
  property bool enabled: true
  readonly property var items: SystemTray.items.values ?? []
  spacing: 2
  height: 26
  visible: enabled && items.length > 0

  // Klik kiri aktifkan aplikasi, klik tengah aksi sekunder, klik kanan menu konteks
  Repeater {
    model: tray.items

    Item {
      id: entry
      required property var modelData
      readonly property string tipTitle: (modelData.tooltipTitle || modelData.title || modelData.id || "").trim()
      readonly property string tipDescription: (modelData.tooltipDescription || "").trim()
      width: 26
      height: 26

      Rectangle {
        anchors.fill: parent
        radius: 8
        color: entryMouse.containsMouse ? pal.card : "transparent"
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
        color: pal.dim
      }

      TrayMenu {
        id: trayMenu
        anchorItem: entry
        trayMenuHandle: entry.modelData.menu
        onVisibleChanged: if (visible) trayTip.visible = false
      }

      TrayTooltip {
        id: trayTip
        anchorItem: entry
      }

      Timer {
        id: tipTimer
        interval: 450
        repeat: false
        onTriggered: {
          if (!entryMouse.containsMouse || trayMenu.visible) return
          if (entry.tipTitle.length === 0 && entry.tipDescription.length === 0) return
          trayTip.title = entry.tipTitle
          trayTip.description = entry.tipDescription
          trayTip.visible = true
        }
      }

      MouseArea {
        id: entryMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onEntered: {
          if (!trayMenu.visible) tipTimer.restart()
        }
        onExited: {
          tipTimer.stop()
          trayTip.visible = false
        }
        onPressed: {
          tipTimer.stop()
          trayTip.visible = false
        }

        function openMenu() {
          if (!entry.modelData.hasMenu) return
          trayTip.visible = false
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
