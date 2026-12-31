import Quickshell
import QtQuick
import "../services"
import "../components"

// Indikator rekam layar di bar
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  visible: Recorder.recording
  width: recRow.implicitWidth
  height: 24

  Row {
    id: recRow
    anchors.verticalCenter: parent.verticalCenter
    spacing: 4

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Recorder.paused ? "pause_circle" : "fiber_manual_record"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: Recorder.paused ? pal.accent : "#ff6b6b"
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Recorder.formatElapsed(Recorder.elapsed) + (Recorder.paused ? " (paused)" : "") + (Recorder.audioEnabled ? " • audio" : "")
      color: pal.fg
      font.pixelSize: 11
      font.weight: Font.Medium
    }
  }

  MouseArea {
    id: recMouse
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton) Recorder.togglePause()
      else Recorder.stop()
    }
  }

  HoverTip {
    anchorItem: root
    text: "Screen recording — left click stops, right click pauses/resumes" + (Recorder.currentFile !== "" ? "\n" + Recorder.currentFile : "")
    visible: recMouse.containsMouse
  }
}
