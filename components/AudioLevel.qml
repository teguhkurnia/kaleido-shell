import QtQuick
import "../services"

// Baris slider audio compact: tombol ikon mute + track + persentase
Item {
  id: root

  property var pal: Theme.resolvePalette(parent)
  property string icon: "volume_up"
  property string mutedIcon: "volume_off"
  property bool muted: false
  property bool enabled: true
  property real value: 0
  property real maxValue: 1
  property string valueText: ""
  signal setValue(real v)
  signal toggleMute()

  height: 32

  Rectangle {
    id: iconBtn
    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
    width: 28
    height: 28
    radius: 14
    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

    Text {
      anchors.centerIn: parent
      text: root.muted ? root.mutedIcon : root.icon
      font.family: "Material Symbols Rounded"
      font.pixelSize: 16
      color: root.enabled ? pal.fg : pal.dim
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (root.enabled) root.toggleMute()
    }
  }

  Item {
    id: trackArea
    anchors {
      left: iconBtn.right
      leftMargin: 8
      right: valueLabel.left
      rightMargin: 8
      verticalCenter: parent.verticalCenter
    }
    height: 20

    Rectangle {
      id: track
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: 8
      radius: 4
      color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.12)

      Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value / Math.max(0.01, root.maxValue)))
        height: parent.height
        radius: 4
        color: root.muted ? pal.dim : pal.accent
      }
    }

    Rectangle {
      width: 12
      height: 12
      radius: 6
      color: root.muted ? pal.dim : pal.accent
      anchors.verticalCenter: parent.verticalCenter
      x: Math.max(0, Math.min(track.width - width,
        track.width * Math.max(0, Math.min(1, root.value / Math.max(0.01, root.maxValue))) - width / 2))
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.enabled
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onPressed: mouse => {
        if (enabled && track.width > 0)
          root.setValue(Math.max(0, Math.min(root.maxValue, mouse.x / track.width * root.maxValue)))
      }
      onPositionChanged: mouse => {
        if (pressed && enabled && track.width > 0)
          root.setValue(Math.max(0, Math.min(root.maxValue, mouse.x / track.width * root.maxValue)))
      }
    }
  }

  Text {
    id: valueLabel
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    width: 38
    horizontalAlignment: Text.AlignRight
    text: root.valueText
    color: root.enabled ? pal.fg : pal.dim
    font.pixelSize: 11
  }
}
