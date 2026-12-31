import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"

Rectangle {
  id: power
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow
  property bool open: false
  property var pendingAction: null

  readonly property var actions: [
    { label: "Kunci", icon: "lock", confirm: false, cmd: ["qs", "ipc", "call", "ui", "lock"] },
    { label: "Logout", icon: "logout", confirm: true, confirmText: "Keluar dari sesi Hyprland?", cmd: ["hyprctl", "dispatch", "exit"] },
    { label: "Tidur", icon: "bedtime", confirm: false, cmd: ["systemctl", "suspend"] },
    { label: "Restart", icon: "restart_alt", confirm: true, confirmText: "Restart PC sekarang?", cmd: ["systemctl", "reboot"] },
    { label: "Matikan", icon: "power_settings_new", confirm: true, confirmText: "Matikan PC sekarang?", cmd: ["systemctl", "poweroff"] }
  ]

  function closeModal() {
    power.open = false
    power.pendingAction = null
  }

  function runAction(action) {
    if (action.confirm) {
      power.pendingAction = action
      return
    }
    power.closeModal()
    Quickshell.execDetached(action.cmd)
  }

  width: 30
  height: 30
  radius: 15
  color: power.open || btnMouse.containsMouse ? pal.accent : pal.card

  BarIcon {
    anchors.centerIn: parent
    text: "power_settings_new"
    color: power.open || btnMouse.containsMouse ? pal.bg : pal.accent
  }

  MouseArea {
    id: btnMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (power.open) power.closeModal()
      else power.open = true
    }
  }

  // Buka/tutup modal daya dari IPC pada monitor fokus
  Connections {
    target: Ipc
    function onPowerToggleRequested() {
      const focused = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
      if ((power.barWindow.screen?.name ?? "") !== focused) return
      if (power.open) power.closeModal()
      else power.open = true
    }
  }

  // Modal penuh di tengah layar pada layer Overlay
  PanelWindow {
    id: modal
    screen: power.barWindow.screen
    visible: power.open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: power.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onVisibleChanged: {
      if (visible) {
        backdrop.forceActiveFocus()
      } else {
        power.pendingAction = null
      }
    }

    Rectangle {
      id: backdrop
      property var pal: power.pal
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.55)
      focus: true
      Keys.onEscapePressed: {
        if (power.pendingAction) power.pendingAction = null
        else power.closeModal()
      }
      Keys.onReturnPressed: {
        if (power.pendingAction) {
          const cmd = power.pendingAction.cmd
          power.closeModal()
          Quickshell.execDetached(cmd)
        }
      }
      Keys.onEnterPressed: {
        if (power.pendingAction) {
          const cmd = power.pendingAction.cmd
          power.closeModal()
          Quickshell.execDetached(cmd)
        }
      }

      // Klik area luar modal untuk menutup
      MouseArea {
        anchors.fill: parent
        onClicked: power.closeModal()
      }

      Rectangle {
        anchors.centerIn: parent
        width: (power.pendingAction ? confirmCol.implicitWidth : col.implicitWidth) + 40
        height: (power.pendingAction ? confirmCol.implicitHeight : col.implicitHeight) + 36
        radius: 20
        color: pal.bg
        border.width: 1
        border.color: pal.card

        // Cegah klik pada card menutup modal
        MouseArea { anchors.fill: parent }

        // Daftar aksi utama
        Column {
          id: col
          visible: !power.pendingAction
          anchors.centerIn: parent
          spacing: 16

          Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "Kontrol Daya"
              color: pal.fg
              font.pixelSize: 18
              font.weight: Font.DemiBold
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "Klik di luar atau tekan Esc untuk batal"
              color: pal.dim
              font.pixelSize: 12
            }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Repeater {
              model: power.actions

              Rectangle {
                id: tile
                required property var modelData
                width: 92
                height: 92
                radius: 14
                color: itemMouse.containsMouse ? pal.accent : pal.card

                Column {
                  anchors.centerIn: parent
                  spacing: 8
                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.modelData.icon
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 28
                    color: itemMouse.containsMouse ? pal.bg : pal.accent
                  }
                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.modelData.label
                    font.pixelSize: 13
                    color: itemMouse.containsMouse ? pal.bg : pal.fg
                  }
                }

                MouseArea {
                  id: itemMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: power.runAction(tile.modelData)
                }
              }
            }
          }
        }

        // Tampilan konfirmasi untuk Logout / Restart / Matikan
        Column {
          id: confirmCol
          visible: power.pendingAction !== null
          anchors.centerIn: parent
          spacing: 16

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: power.pendingAction?.icon ?? ""
            font.family: "Material Symbols Rounded"
            font.pixelSize: 36
            color: pal.accent
          }

          Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: power.pendingAction?.confirmText ?? ""
              color: pal.fg
              font.pixelSize: 17
              font.weight: Font.DemiBold
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "Tekan Enter untuk lanjut atau Esc untuk batal"
              color: pal.dim
              font.pixelSize: 12
            }
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Rectangle {
              width: 112
              height: 38
              radius: 12
              color: cancelMouse.containsMouse ? pal.dim : pal.card
              Text {
                anchors.centerIn: parent
                text: "Batal"
                color: pal.fg
                font.pixelSize: 13
              }
              MouseArea {
                id: cancelMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: power.pendingAction = null
              }
            }

            Rectangle {
              width: 132
              height: 38
              radius: 12
              color: confirmMouse.containsMouse ? pal.fg : pal.accent
              Text {
                anchors.centerIn: parent
                text: "Ya, " + (power.pendingAction?.label ?? "")
                color: pal.bg
                font.pixelSize: 13
                font.weight: Font.DemiBold
              }
              MouseArea {
                id: confirmMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  const cmd = power.pendingAction?.cmd
                  power.closeModal()
                  if (cmd) Quickshell.execDetached(cmd)
                }
              }
            }
          }
        }
      }
    }
  }
}
