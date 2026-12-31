import Quickshell
import QtQuick
import "../services"

// Kartu riwayat notifikasi tersimpan (tidak dapat diberi aksi)
Rectangle {
  id: card
  property var pal: Theme.resolvePalette(parent)
  required property var record
  property color cardColor: pal.card

  readonly property string iconSource: {
    const img = String(card.record?.image ?? "")
    if (img.startsWith("image://icon//")) return "file://" + img.slice("image://icon/".length)
    if (img !== "") return img
    const ic = String(card.record?.appIcon ?? "")
    if (ic === "") return ""
    if (ic.startsWith("/")) return "file://" + ic
    if (ic.startsWith("file:") || ic.startsWith("image:")) return ic
    return Quickshell.iconPath(ic, "")
  }
  readonly property string timeText: {
    const t = Number(card.record?.time ?? 0)
    if (!t) return ""
    const d = new Date(t)
    const hh = String(d.getHours()).padStart(2, "0")
    const mm = String(d.getMinutes()).padStart(2, "0")
    return hh + ":" + mm
  }

  height: body.implicitHeight + 20
  radius: 14
  color: cardColor
  border.width: 1
  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)
  opacity: 0.85

  Column {
    id: body
    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 10; leftMargin: 10; rightMargin: 10 }
    spacing: 6

    Row {
      width: parent.width
      spacing: 8

      Rectangle {
        width: 28; height: 28; radius: 8
        color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)

        Image {
          id: appIcon
          anchors.centerIn: parent
          width: 18; height: 18
          asynchronous: true
          sourceSize { width: 36; height: 36 }
          source: card.iconSource
          fillMode: Image.PreserveAspectFit
          visible: status === Image.Ready
        }

        Text {
          visible: !appIcon.visible
          anchors.centerIn: parent
          text: "notifications"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 16
          color: pal.accent
        }
      }

      Column {
        width: parent.width - 28 - 8 - 22 - 12
        spacing: 1

        Text {
          width: parent.width
          visible: text !== ""
          text: (card.record?.appName ?? "") + (card.timeText !== "" ? " • " + card.timeText : "")
          color: pal.dim
          font.pixelSize: 10
          elide: Text.ElideRight
        }

        Text {
          width: parent.width
          text: card.record?.summary ?? ""
          color: pal.fg
          font.pixelSize: 12
          font.weight: Font.DemiBold
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }

        Text {
          width: parent.width
          visible: text !== ""
          text: card.record?.body ?? ""
          color: pal.fg
          font.pixelSize: 10
          wrapMode: Text.Wrap
          maximumLineCount: 3
          elide: Text.ElideRight
        }
      }

      Rectangle {
        id: closeBtn
        width: 22; height: 22; radius: 11
        color: closeMouse.containsMouse ? pal.dim : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)

        Text {
          anchors.centerIn: parent
          text: "close"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 13
          color: closeMouse.containsMouse ? pal.bg : pal.accent
        }

        MouseArea {
          id: closeMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: Notifier.removeSaved(card.record)
        }

        HoverTip {
          anchorItem: closeBtn
          visible: closeMouse.containsMouse
          text: "Delete from history"
        }
      }
    }
  }
}
