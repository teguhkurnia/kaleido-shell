import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../services"

PanelWindow {
  id: osd
  property var pal: Theme
  property bool showing: false
  property bool ready: false

  readonly property bool isTarget: (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "") === osd.screen.name

  visible: osd.showing || card.opacity > 0
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { bottom: true }
  margins { bottom: 120 }
  implicitWidth: 220
  implicitHeight: 156
  color: "transparent"
  mask: Region {}

  Timer {
    interval: 500
    running: true
    onTriggered: osd.ready = true
  }

  Timer {
    id: hideTimer
    interval: 1500
    onTriggered: osd.showing = false
  }

  Connections {
    target: KeyboardState
    function onSeqChanged() {
      if (!osd.ready || !osd.isTarget) return
      if (!KeyboardState.available) return
      osd.showing = true
      hideTimer.restart()
    }
  }

  Rectangle {
    id: card
    anchors.fill: parent
    radius: 26
    color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.90)
    border.width: 1
    border.color: pal.card
    opacity: osd.showing ? 1 : 0
    scale: osd.showing ? 1 : 0.94

    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Column {
      anchors.centerIn: parent
      spacing: 8

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        font.family: "Material Symbols Rounded"
        font.pixelSize: 48
        color: KeyboardState.capsLock ? pal.accent : pal.fg
        text: KeyboardState.capsLock ? "keyboard_capslock" : "keyboard"
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: KeyboardState.activeKeymap || KeyboardState.layout || "Keyboard"
        color: pal.fg
        font.pixelSize: 13
        font.weight: Font.Medium
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: KeyboardState.capsLock || KeyboardState.submap !== "default"
        text: (KeyboardState.capsLock ? "Caps Lock" : "")
          + (KeyboardState.capsLock && KeyboardState.submap !== "default" ? " • " : "")
          + (KeyboardState.submap !== "default" ? KeyboardState.submap : "")
        color: pal.dim
        font.pixelSize: 10
      }
    }
  }
}
