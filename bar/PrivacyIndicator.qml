import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "../services"
import "../components"

// Indikator privasi: mikrofon, kamera, dan berbagi layar / rekaman
Row {
  id: root
  property var pal: Theme.resolvePalette(parent)
  spacing: 4
  visible: micActive || cameraActive || screenActive

  readonly property var nodes: Pipewire.nodes.values ?? []
  readonly property var streamNodes: nodes.filter(n => n && n.isStream)
  readonly property bool micActive: nodes.some(n =>
    n && n.isStream && String(n.properties?.["media.class"] ?? "").toLowerCase() === "stream/input/audio")
  readonly property bool videoStream: nodes.some(n =>
    n && n.isStream && String(n.properties?.["media.class"] ?? "").toLowerCase().indexOf("video") !== -1)
  readonly property bool portalScreenStream: nodes.some(n => {
    if (!n || !n.isStream) return false
    const cls = String(n.properties?.["media.class"] ?? "").toLowerCase()
    if (cls.indexOf("video") === -1) return false
    const hay = (String(n.name ?? "") + " " + String(n.description ?? "") + " "
      + String(n.properties?.["media.name"] ?? "") + " " + String(n.properties?.["application.name"] ?? "")).toLowerCase()
    return /screen|monitor|desktop|portal|screencast|share/.test(hay)
  })
  readonly property bool cameraStream: videoStream && !portalScreenStream
  property bool cameraPresent: false
  property bool cameraOpen: false
  readonly property bool screenActive: Recorder.recording || portalScreenStream
  readonly property bool cameraActive: cameraOpen || cameraStream

  PwObjectTracker { objects: root.streamNodes }

  Component.onCompleted: camPresenceProc.running = true

  Process {
    id: camPresenceProc
    command: ["sh", "-c", "ls /dev/video* 2>/dev/null | head -n1"]
    stdout: StdioCollector {
      onStreamFinished: root.cameraPresent = text.trim() !== ""
    }
  }

  Process {
    id: camPollProc
    command: ["sh", "-c", "fuser /dev/video* 2>/dev/null || true"]
    stdout: StdioCollector {
      onStreamFinished: root.cameraOpen = text.trim() !== ""
    }
  }

  Timer {
    interval: 2500
    running: root.cameraPresent
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!camPollProc.running) camPollProc.running = true
  }

  Item {
    visible: root.micActive
    width: 24; height: 24

    Rectangle {
      anchors.fill: parent
      radius: 12
      color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)
    }

    Text {
      anchors.centerIn: parent
      text: "mic"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: pal.accent
    }

    MouseArea {
      id: micMouse
      anchors.fill: parent
      hoverEnabled: true
    }

    HoverTip {
      anchorItem: parent
      text: "Mikrofon sedang digunakan"
      visible: micMouse.containsMouse
    }
  }

  Item {
    visible: root.cameraActive
    width: 24; height: 24

    Rectangle {
      anchors.fill: parent
      radius: 12
      color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)
    }

    Text {
      anchors.centerIn: parent
      text: "videocam"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: pal.accent
    }

    MouseArea {
      id: camMouse
      anchors.fill: parent
      hoverEnabled: true
    }

    HoverTip {
      anchorItem: parent
      text: "Kamera sedang digunakan"
      visible: camMouse.containsMouse
    }
  }

  Item {
    visible: root.screenActive
    width: 24; height: 24

    Rectangle {
      anchors.fill: parent
      radius: 12
      color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)
    }

    Text {
      anchors.centerIn: parent
      text: "screen_share"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: pal.accent
    }

    MouseArea {
      id: shareMouse
      anchors.fill: parent
      hoverEnabled: true
    }

    HoverTip {
      anchorItem: parent
      text: "Layar sedang dibagikan / direkam"
      visible: shareMouse.containsMouse
    }
  }
}
