import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import "../services"

PanelWindow {
  id: osd
  property var pal: Theme
  property bool showing: false
  property bool ready: false
  property int lastPercent: -1
  property bool lastMuted: false

  readonly property var sinkAudio: Pipewire.defaultAudioSink?.audio ?? null
  readonly property int volumePercent: Math.round((sinkAudio?.volume ?? 0) * 100)
  readonly property bool isMuted: !!(sinkAudio?.muted)
  readonly property bool isTarget: (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "") === osd.screen.name
  readonly property int filledSegments: {
    if (osd.isMuted || osd.volumePercent <= 0) return 0
    return Math.max(1, Math.min(16, Math.round(osd.volumePercent / 100 * 16)))
  }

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

  PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

  function syncState(showIfChanged) {
    if (!osd.sinkAudio) return
    const pct = Math.round((osd.sinkAudio.volume ?? 0) * 100)
    const muted = !!(osd.sinkAudio.muted)
    const changed = pct !== osd.lastPercent || muted !== osd.lastMuted
    osd.lastPercent = pct
    osd.lastMuted = muted
    if (showIfChanged && osd.ready && changed && osd.isTarget) {
      osd.showing = true
      hideTimer.restart()
    }
  }

  // Tunda aktivasi agar inisialisasi awal PipeWire tidak memicu OSD
  Timer {
    interval: 500
    running: true
    onTriggered: {
      osd.syncState(false)
      osd.ready = true
    }
  }

  Timer {
    id: hideTimer
    interval: 1600
    onTriggered: osd.showing = false
  }

  Connections {
    target: Pipewire
    function onDefaultAudioSinkChanged() {
      osd.syncState(false)
    }
  }

  Connections {
    target: osd.sinkAudio
    function onVolumesChanged() {
      osd.syncState(true)
    }
    function onMutedChanged() {
      osd.syncState(true)
    }
  }

  // Card OSD bergaya macOS (ikon besar + persentase + 16 segmen bar)
  Rectangle {
    id: card
    anchors.fill: parent
    radius: 26
    color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.90)
    border.width: 1
    border.color: pal.card
    opacity: osd.showing ? 1 : 0
    scale: osd.showing ? 1 : 0.94

    Behavior on opacity {
      NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }
    Behavior on scale {
      NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    Column {
      anchors.centerIn: parent
      spacing: 10

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        font.family: "Material Symbols Rounded"
        font.pixelSize: 68
        color: osd.isMuted || osd.volumePercent <= 0 ? pal.dim : pal.accent
        text: {
          if (osd.isMuted || osd.volumePercent <= 0) return "volume_off"
          if (osd.volumePercent < 50) return "volume_down"
          return "volume_up"
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: osd.isMuted ? "Bisukan" : osd.volumePercent + "%"
        font.pixelSize: 13
        font.weight: Font.Medium
        color: osd.isMuted ? pal.dim : pal.fg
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
            color: index < osd.filledSegments
              ? (osd.isMuted ? pal.dim : pal.accent)
              : pal.card
          }
        }
      }
    }
  }
}
