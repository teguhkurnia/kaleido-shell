import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../services"
import "../components"

// Topbar minimal: pill kiri (workspace), media di tengah, aksi di kanan
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow

  signal settingsRequested()

  // Pill kiri: tombol ControlCenter (sparkle) berada di atas pill dari Bar.qml
  Rectangle {
    x: 8
    y: 4
    width: 128
    height: 32
    radius: 16
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Row {
      x: 42
      anchors.verticalCenter: parent.verticalCenter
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

  // Media di tengah
  MediaPill {
    id: centerMedia
    barWindow: root.barWindow
    showArtist: true
    anchors.horizontalCenter: parent.horizontalCenter
    y: 5
  }

  // Pill kanan: Settings, DND, Brightness/ControlCenter, Power
  Rectangle {
    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
    height: 32
    radius: 16
    width: rightRow.implicitWidth + 12
    color: pal.card
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Row {
      id: rightRow
      anchors.centerIn: parent
      spacing: 2

      Item {
        width: 26; height: 26
        Text {
          anchors.centerIn: parent
          text: "tune"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 16
          color: pal.fg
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
          color: Notifier.dnd ? pal.accent : pal.fg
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
          color: pal.fg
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
