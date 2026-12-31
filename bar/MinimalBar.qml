import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../services"
import "../components"

// Topbar minimal: konten duduk di tab gelap pada kartu wallpaper rounded
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow

  signal settingsRequested()

  readonly property int screenW: barWindow.screen?.width ?? width
  readonly property int screenH: barWindow.screen?.height ?? height
  readonly property int marginX: Math.round(screenW * 0.048)
  readonly property int marginY: Math.round(screenH * 0.05)
  readonly property int tabH: 32
  readonly property int leftW: 142
  readonly property int rightW: 148
  readonly property int centerW: Math.min(340, Math.round(screenW * 0.14) + 160)

  SystemClock { id: miniClock; precision: SystemClock.Minutes }

  // Tab kiri: tombol sparkle ControlCenter overlay dari Bar.qml; deretan dot workspace
  Item {
    x: root.marginX
    y: root.marginY
    width: root.leftW
    height: root.tabH

    Row {
      anchors { left: parent.left; leftMargin: 42; verticalCenter: parent.verticalCenter }
      spacing: 5

      Repeater {
        model: 5

        Rectangle {
          required property int index
          readonly property int wsId: index + 1
          readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null

          anchors.verticalCenter: parent.verticalCenter
          width: ws?.active ? 18 : 5
          height: 5
          radius: 2.5
          color: ws?.active ? pal.accent : pal.dim

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Hyprland.dispatch(pal.luaConfig
              ? `hl.dsp.focus({ workspace = ${parent.wsId} })`
              : `workspace ${parent.wsId}`)
          }
        }
      }
    }
  }

  // Tab tengah: jam + indikator media + judul/artis
  Item {
    x: Math.round(root.width / 2 - root.centerW / 2)
    y: root.marginY
    width: root.centerW
    height: root.tabH

    Row {
      anchors.centerIn: parent
      spacing: 7

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(miniClock.date, "h:mm AP")
        color: root.pal.fg
        font.pixelSize: 10
        font.weight: Font.Medium
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "graphic_eq"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 13
        color: root.pal.accent
      }

      MediaPill {
        barWindow: root.barWindow
        showArtist: true
        flat: true
        hideIcon: true
        anchors.verticalCenter: parent.verticalCenter
      }
    }
  }

  // Tab kanan: Settings, DND, ControlCenter/brightness, Power
  Item {
    x: root.width - root.marginX - root.rightW
    y: root.marginY
    width: root.rightW
    height: root.tabH

    Row {
      anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
      spacing: 2

      Item {
        width: 26; height: 26
        Text {
          anchors.centerIn: parent
          text: "tune"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 16
          color: root.pal.fg
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.settingsRequested()
        }
      }

      Item {
        width: 26; height: 26
        Text {
          anchors.centerIn: parent
          text: Notifier.dnd ? "notifications_off" : "notifications"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 16
          color: Notifier.dnd ? root.pal.accent : root.pal.fg
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: Notifier.toggleDnd()
        }
      }

      Item {
        width: 26; height: 26
        Text {
          anchors.centerIn: parent
          text: "brightness_6"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 16
          color: root.pal.fg
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: root.barWindow.openControlCenter("utama")
        }
      }

      PowerButton {
        barWindow: root.barWindow
        width: 26; height: 26; radius: 13
      }
    }
  }
}
