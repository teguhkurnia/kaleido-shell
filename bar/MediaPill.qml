import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"

Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow

  property bool open: false
  property real anchorX: 0
  property bool showArtist: false
  property bool flat: false
  property bool hideIcon: false

  readonly property real cardW: 360
  readonly property real pillCenterX: root.anchorX + root.width / 2
  readonly property real popupX: {
    const screenW = root.barWindow.screen?.width ?? 1920
    const maxX = Math.max(12, screenW - root.cardW - 12)
    return Math.max(12, Math.min(maxX, root.pillCenterX - root.cardW / 2))
  }

  readonly property var player: {
    const list = Mpris.players.values ?? []
    return list.find(p => p.isPlaying) ?? list.find(p => p.trackTitle) ?? list[0] ?? null
  }
  readonly property bool hasPlayer: root.player !== null && root.player !== undefined
  readonly property real trackLength: root.hasPlayer ? Number(root.player.length ?? 0) : 0
  readonly property real trackPosition: root.hasPlayer ? Number(root.player.position ?? 0) : 0
  readonly property real progress: root.trackLength > 0
    ? Math.max(0, Math.min(1, root.trackPosition / root.trackLength))
    : 0
  readonly property string artSource: {
    const u = String(root.player?.trackArtUrl ?? "")
    if (u === "") return ""
    if (u.startsWith("file:") || u.startsWith("http://") || u.startsWith("https://") || u.startsWith("image:")) return u
    if (u.startsWith("/")) return "file://" + u
    return u
  }

  width: mediaPill.width
  height: mediaPill.height

  Pill {
    id: mediaPill
    color: root.flat ? "transparent" : root.pal.card

    BarIcon {
      visible: !root.hideIcon
      text: root.player?.isPlaying ? "pause" : "music_note"
    }
    BarLabel {
      width: Math.min(implicitWidth, root.showArtist ? 190 : 180)
      elide: Text.ElideRight
      text: {
        const title = String(root.player?.trackTitle ?? "")
        const artist = String(root.player?.trackArtist ?? "")
        if (title === "") return "No media playing"
        return root.showArtist && artist !== "" ? title + " - " + artist : title
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (root.open) root.closePopup()
      else root.openPopup()
    }
  }

  onVisibleChanged: {
    if (!visible) root.closePopup()
  }

  // Perbarui posisi selama popup terbuka dan lagu berputar
  Timer {
    interval: 1000
    repeat: true
    running: root.open && root.hasPlayer && root.player.isPlaying && root.player.positionSupported
    onTriggered: if (root.player) root.player.positionChanged()
  }

  function openPopup() {
    // Posisikan popup tepat di bawah pill media (koordinat layar/bar)
    const p = root.mapToItem(null, 0, 0)
    root.anchorX = p.x
    root.open = true
    if (root.player) root.player.positionChanged()
  }

  function closePopup() {
    root.open = false
  }

  function seekRatio(ratio) {
    const p = root.player
    if (!p || !p.canSeek || !p.positionSupported || !p.lengthSupported) return
    if (root.trackLength <= 0) return
    p.position = Math.max(0, Math.min(1, ratio)) * root.trackLength
    p.positionChanged()
  }

  function formatTime(seconds) {
    const s = Math.max(0, Math.floor(Number(seconds) || 0))
    const h = Math.floor(s / 3600)
    const m = Math.floor((s % 3600) / 60)
    const sec = s % 60
    const mm = (h > 0 && m < 10 ? "0" : "") + m
    const ss = (sec < 10 ? "0" : "") + sec
    return h > 0 ? h + ":" + mm + ":" + ss : m + ":" + ss
  }

  // Popup media di bawah topbar pada layer Overlay
  PanelWindow {
    id: modal
    screen: root.barWindow.screen
    visible: root.open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onVisibleChanged: {
      if (visible) backdrop.forceActiveFocus()
    }

    Rectangle {
      id: backdrop
      property var pal: root.pal
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.25)
      focus: true
      Keys.onEscapePressed: root.closePopup()
      Keys.onSpacePressed: if (root.hasPlayer) root.player.togglePlaying()

      MouseArea {
        anchors.fill: parent
        onClicked: root.closePopup()
      }

      Rectangle {
        id: card
        anchors { top: parent.top; topMargin: pal.barHeight + 10 }
        x: root.popupX
        width: root.cardW
        height: contentCol.implicitHeight + 36
        radius: 18
        color: pal.bg
        border.width: 1
        border.color: pal.card

        // Cegah klik pada kartu menutup popup
        MouseArea { anchors.fill: parent }

        Column {
          id: contentCol
          anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 18; leftMargin: 20; rightMargin: 20 }
          spacing: 10

          // Artwork
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 160; height: 160
            radius: 16
            color: pal.card

            Image {
              id: art
              anchors.centerIn: parent
              width: 148; height: 148
              source: root.hasPlayer ? root.artSource : ""
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              sourceSize { width: 320; height: 320 }
              visible: status === Image.Ready
            }

            Text {
              anchors.centerIn: parent
              visible: !art.visible
              text: "music_note"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 56
              color: root.hasPlayer ? pal.accent : pal.dim
            }
          }

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.hasPlayer ? (root.player.trackTitle || "Untitled") : "No media playing"
            color: pal.fg
            font.pixelSize: 15
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            textFormat: Text.PlainText
          }

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: root.hasPlayer && text !== ""
            text: root.hasPlayer ? (root.player.trackArtist ?? "") : ""
            color: pal.dim
            font.pixelSize: 12
            elide: Text.ElideRight
          }

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: root.hasPlayer && text !== ""
            text: root.hasPlayer ? (root.player.trackAlbum ?? "") : ""
            color: pal.dim
            font.pixelSize: 10
            elide: Text.ElideRight
          }

          // Progress bar (klik untuk seek jika didukung player)
          Column {
            width: parent.width
            visible: root.hasPlayer && root.trackLength > 0
            spacing: 4

            Rectangle {
              width: parent.width
              height: 6
              radius: 3
              color: pal.card

              Rectangle {
                width: parent.width * root.progress
                height: parent.height
                radius: 3
                color: pal.accent
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: root.player?.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: mouse => root.seekRatio(mouse.x / width)
              }
            }

            Item {
              width: parent.width
              height: 12

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.formatTime(root.trackPosition)
                color: pal.dim
                font.pixelSize: 10
              }
              Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                text: root.formatTime(root.trackLength)
                color: pal.dim
                font.pixelSize: 10
              }
            }
          }

          // Kontrol media
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14

            Rectangle {
              width: 36; height: 36; radius: 18
              anchors.verticalCenter: parent.verticalCenter
              color: prevMouse.containsMouse && root.player?.canGoPrevious ? pal.dim : pal.card
              opacity: root.player?.canGoPrevious ? 1 : 0.4

              Text {
                anchors.centerIn: parent
                text: "skip_previous"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                color: pal.accent
              }
              MouseArea {
                id: prevMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.player?.canGoPrevious ?? false
                onClicked: root.player.previous()
              }
            }

            Rectangle {
              width: 48; height: 48; radius: 24
              anchors.verticalCenter: parent.verticalCenter
              color: playMouse.containsMouse ? pal.fg : pal.accent
              opacity: root.hasPlayer ? 1 : 0.4

              Text {
                anchors.centerIn: parent
                text: root.player?.isPlaying ? "pause" : "play_arrow"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 26
                color: pal.bg
              }
              MouseArea {
                id: playMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.hasPlayer
                onClicked: root.player.togglePlaying()
              }
            }

            Rectangle {
              width: 36; height: 36; radius: 18
              anchors.verticalCenter: parent.verticalCenter
              color: nextMouse.containsMouse && root.player?.canGoNext ? pal.dim : pal.card
              opacity: root.player?.canGoNext ? 1 : 0.4

              Text {
                anchors.centerIn: parent
                text: "skip_next"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                color: pal.accent
              }
              MouseArea {
                id: nextMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: root.player?.canGoNext ?? false
                onClicked: root.player.next()
              }
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hasPlayer
              ? "Space: play/pause • Esc to close"
              : "Press Esc or click outside to close"
            color: pal.dim
            font.pixelSize: 10
          }
        }
      }
    }
  }
}
