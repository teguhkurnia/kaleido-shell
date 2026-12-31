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
      text: "fiber_manual_record"
      font.family: "Material Symbols Rounded"
      font.pixelSize: 15
      color: "#ff6b6b"
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Recorder.formatElapsed(Recorder.elapsed)
      color: pal.fg
      font.pixelSize: 11
      font.weight: Font.Medium
    }
  }

  MouseArea {
    id: recMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: Recorder.stop()
  }

  HoverTip {
    anchorItem: root
    text: "Rekam layar — klik untuk berhenti" + (Recorder.currentFile !== "" ? "\n" + Recorder.currentFile : "")
    visible: recMouse.containsMouse
  }
}
