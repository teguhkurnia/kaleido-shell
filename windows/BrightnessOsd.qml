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
  readonly property int percent: Osd.brightness
  readonly property bool isTarget: (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "") === osd.screen.name
  readonly property int filledSegments: Math.max(1, Math.min(16, Math.round(osd.percent / 100 * 16)))

  visible: osd.showing || card.opacity > 0
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { bottom: true }
  margins { bottom: 120 }
  implicitWidth: 180
  implicitHeight: 180
  color: "transparent"
  mask: Region {}

  Timer {
    interval: 500
    running: true
    onTriggered: osd.ready = true
  }

  Timer {
    id: hideTimer
    interval: 1600
    onTriggered: osd.showing = false
  }

  Connections {
    target: Osd
    function onBrightnessSeqChanged() {
      if (!osd.ready || !osd.isTarget) return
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
      spacing: 10

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        font.family: "Material Symbols Rounded"
        font.pixelSize: 68
        color: osd.percent <= 10 ? pal.dim : pal.accent
        text: osd.percent <= 30 ? "brightness_low" : (osd.percent <= 70 ? "brightness_6" : "brightness_high")
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: osd.percent + "%"
        font.pixelSize: 13
        font.weight: Font.Medium
        color: osd.percent <= 10 ? pal.dim : pal.fg
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 3

        Repeater {
          model: 16

          Rectangle {
            required property int index
            width: 6
            height: 7
            radius: 2
            color: index < osd.filledSegments ? pal.accent : pal.card
          }
        }
      }
    }
  }
}
