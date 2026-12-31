import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import "../services"

Rectangle {
  id: card
  property var pal: Theme.resolvePalette(parent)
  required property var notification
  property color cardColor: pal.card
  property bool clickToDismiss: false
  property bool autoHide: false

  readonly property bool critical: notification?.urgency === NotificationUrgency.Critical
  readonly property bool hovered: cardMouse.containsMouse
  readonly property string iconSource: {
    // notification.image berasal dari hint image-path (bisa image://icon/... atau file:)
    const img = String(notification?.image ?? "")
    if (img.startsWith("image://icon//")) return "file://" + img.slice("image://icon/".length)
    if (img !== "") return img
    const ic = String(notification?.appIcon ?? "")
    if (ic === "") return ""
    if (ic.startsWith("/")) return "file://" + ic
    if (ic.startsWith("file:") || ic.startsWith("image:")) return ic
    return Quickshell.iconPath(ic, "")
  }

  height: body.implicitHeight + 24
  radius: 14
  opacity: 0
  scale: 0.96
  transformOrigin: Item.Center
  color: cardColor
  border.width: 1
  border.color: card.critical ? pal.accent : pal.card
  Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }

  ParallelAnimation {
    id: introAnim
    NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: Theme.motionDuration("fastEffects"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastEffects") }
    NumberAnimation { target: card; property: "scale"; from: 0.96; to: 1; duration: Theme.motionDuration("defaultSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("defaultSpatial") }
  }
  Component.onCompleted: introAnim.restart()

  Timer {
    interval: Notifier.popupTimeout(card.notification)
    running: card.autoHide && !card.hovered && interval > 0
    onTriggered: Notifier.removePopup(card.notification)
  }

  // Klik kartu (khusus popup) untuk menutup notifikasi
  MouseArea {
    id: cardMouse
    anchors.fill: parent
    enabled: card.clickToDismiss
    hoverEnabled: true
    cursorShape: card.clickToDismiss ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: Notifier.dismiss(card.notification)
  }

  Column {
    id: body
    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 12; leftMargin: 12; rightMargin: 12 }
    spacing: 8

    Row {
      width: parent.width
      spacing: 10

      Rectangle {
        width: 36; height: 36; radius: 10
        color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)

        Image {
          id: appIcon
          anchors.centerIn: parent
          width: 24; height: 24
          asynchronous: true
          sourceSize { width: 48; height: 48 }
          source: card.iconSource
          fillMode: Image.PreserveAspectFit
          visible: status === Image.Ready
        }

        Text {
          visible: !appIcon.visible
          anchors.centerIn: parent
          text: "notifications"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 20
          color: pal.accent
        }
      }

      Column {
        width: parent.width - 36 - 22 - 22 - 30
        spacing: 2

        Text {
          width: parent.width
          visible: text !== ""
          text: card.notification?.appName ?? ""
          color: pal.dim
          font.pixelSize: 10
          elide: Text.ElideRight
        }

        Text {
          width: parent.width
          text: card.notification?.summary ?? ""
          color: pal.fg
          font.pixelSize: 13
          font.weight: Font.DemiBold
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
          textFormat: Text.PlainText
        }

        Text {
          width: parent.width
          visible: text !== ""
          text: card.notification?.body ?? ""
          color: pal.fg
          font.pixelSize: 11
          wrapMode: Text.Wrap
          maximumLineCount: 4
          elide: Text.ElideRight
          textFormat: Text.PlainText
        }
      }

      Rectangle {
        id: muteBtn
        width: 22; height: 22; radius: 11
        color: muteMouse.containsMouse ? pal.dim : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)

        Text {
          anchors.centerIn: parent
          text: Notifier.isAppMuted(card.notification?.appName) ? "notifications_off" : "notifications"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 13
          color: Notifier.isAppMuted(card.notification?.appName)
            ? pal.accent
            : (muteMouse.containsMouse ? pal.bg : pal.fg)
        }

        MouseArea {
          id: muteMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: Notifier.toggleAppMute(card.notification?.appName)
        }

        HoverTip {
          anchorItem: muteBtn
          visible: muteMouse.containsMouse
          text: Notifier.isAppMuted(card.notification?.appName)
            ? "Enable notifications for this app"
            : "Mute notifications for this app"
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
          onClicked: Notifier.dismiss(card.notification)
        }

        HoverTip {
          anchorItem: closeBtn
          visible: closeMouse.containsMouse
          text: "Close notification"
        }
      }
    }

    // Tombol aksi notifikasi (jika dikirim aplikasi)
    Flow {
      visible: (card.notification?.actions?.length ?? 0) > 0
      width: parent.width
      spacing: 6

      Repeater {
        model: card.notification?.actions ?? []

        Rectangle {
          id: actionChip
          required property var modelData
          width: actionLabel.implicitWidth + 20
          height: 24
          radius: 12
          color: actionMouse.containsMouse ? pal.accent : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)

          Text {
            id: actionLabel
            anchors.centerIn: parent
            text: actionChip.modelData?.text ?? ""
            font.pixelSize: 11
            color: actionMouse.containsMouse ? pal.bg : pal.fg
          }

          MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifier.invokeAction(card.notification, actionChip.modelData)
          }
        }
      }
    }
  }
}
