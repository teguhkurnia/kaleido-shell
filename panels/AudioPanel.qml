import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "../services"
import "../components"

// Panel Audio (halaman SettingsWindow): output, input, dan volume per aplikasi
Item {
  id: panel
  property var pal: Theme.resolvePalette(parent)

  onVisibleChanged: if (!visible) audioMenu = ""

  // Audio: track semua kandidat sink/source agar pilihan device lengkap dan reaktif
  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
  PwObjectTracker { objects: panel.audioSinkCandidates }
  PwObjectTracker { objects: panel.audioSourceCandidates }
  PwObjectTracker { objects: panel.appStreams }
  readonly property var audioSinkCandidates: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.isSink && !n.isStream && (n.type & PwNodeType.Audio) !== 0)
  readonly property var audioSourceCandidates: (Pipewire.nodes.values ?? []).filter(n =>
    n && !n.isSink && !n.isStream && (n.type & PwNodeType.Audio) !== 0)
  readonly property var audioSinks: audioSinkCandidates.filter(n => n.ready)
  readonly property var audioSources: audioSourceCandidates.filter(n => n.ready)
  readonly property bool hasAudio: audioSinks.length > 0 || audioSources.length > 0
  readonly property var defaultSinkAudio: Pipewire.defaultAudioSink?.audio ?? null
  readonly property var defaultSourceAudio: Pipewire.defaultAudioSource?.audio ?? null
  readonly property int sinkPercent: Math.round((panel.defaultSinkAudio?.volume ?? 0) * 100)
  readonly property int sourcePercent: Math.round((panel.defaultSourceAudio?.volume ?? 0) * 100)
  readonly property string defaultSinkName: panel.shortAudioName(Pipewire.defaultAudioSink)
  readonly property string defaultSourceName: panel.shortAudioName(Pipewire.defaultAudioSource)
  readonly property var appStreams: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.isStream && n.isSink && (n.type & PwNodeType.Audio) !== 0)

  function streamName(node) {
    if (!node) return ""
    const p = node.properties ?? {}
    return String(p["application.name"] || p["media.name"] || node.description || node.nickname || node.name || ("#" + node.id))
  }

  function audioName(node) {
    if (!node) return ""
    return String(node.description || node.nickname || node.properties?.["node.description"] || node.name || ("#" + node.id))
  }

  function shortAudioName(node) {
    const n = panel.audioName(node)
    if (n === "") return "-"
    return n.replace(/\s*Analog Stereo$/i, "")
      .replace(/\s*Digital Stereo.*$/i, "")
      .replace(/\s*\(.*\)$/i, "")
      .trim() || n
  }

  property string audioMenu: ""
  readonly property var audioMenuItems: panel.audioMenu === "output" ? panel.audioSinks : panel.audioSources
  readonly property var currentAudioNode: panel.audioMenu === "output" ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource

  function toggleAudioMenu(kind) {
    panel.audioMenu = panel.audioMenu === kind ? "" : kind
  }

  function chooseAudio(node) {
    if (!node) return
    if (panel.audioMenu === "output") panel.setSink(node)
    else if (panel.audioMenu === "input") panel.setSource(node)
    panel.audioMenu = ""
  }

  function setSink(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSink = node
  }

  function setSource(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSource = node
  }

  Flickable {
    id: flick
    anchors.fill: parent
    contentWidth: width
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: col
      width: flick.width
      spacing: 12

      Rectangle {
        visible: panel.hasAudio
        width: parent.width
        height: audioCol.implicitHeight + 28
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: audioCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 10

          Item {
            width: parent.width
            height: 40

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Output"
              color: pal.fg
              font.pixelSize: 11
            }

            Rectangle {
              id: outputSelector
              anchors { left: parent.left; leftMargin: 58; right: parent.right }
              height: 40
              radius: 20
              color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Row {
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.defaultSinkName
                  color: pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioMenu === "output" ? "expand_less" : "expand_more"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 16
                  color: pal.dim
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.toggleAudioMenu("output")
              }
            }
          }

          AudioLevel {
            width: parent.width
            icon: "volume_up"
            mutedIcon: "volume_off"
            muted: !!panel.defaultSinkAudio?.muted
            enabled: panel.defaultSinkAudio !== null
            value: panel.defaultSinkAudio?.volume ?? 0
            maxValue: 1
            valueText: panel.sinkPercent + "%"
            onSetValue: v => {
              if (panel.defaultSinkAudio)
                panel.defaultSinkAudio.volume = Math.max(0, Math.min(1, v))
            }
            onToggleMute: {
              if (panel.defaultSinkAudio)
                panel.defaultSinkAudio.muted = !panel.defaultSinkAudio.muted
            }
          }

          Item {
            width: parent.width
            height: 40

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Input"
              color: pal.fg
              font.pixelSize: 11
            }

            Rectangle {
              id: inputSelector
              anchors { left: parent.left; leftMargin: 58; right: parent.right }
              height: 40
              radius: 20
              color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Row {
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.defaultSourceName
                  color: pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioMenu === "input" ? "expand_less" : "expand_more"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 16
                  color: pal.dim
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.toggleAudioMenu("input")
              }
            }
          }

          AudioLevel {
            width: parent.width
            icon: "mic"
            mutedIcon: "mic_off"
            muted: !!panel.defaultSourceAudio?.muted
            enabled: panel.defaultSourceAudio !== null
            value: panel.defaultSourceAudio?.volume ?? 0
            maxValue: 1.5
            valueText: panel.sourcePercent + "%"
            onSetValue: v => {
              if (panel.defaultSourceAudio)
                panel.defaultSourceAudio.volume = Math.max(0, Math.min(1.5, v))
            }
            onToggleMute: {
              if (panel.defaultSourceAudio)
                panel.defaultSourceAudio.muted = !panel.defaultSourceAudio.muted
            }
          }

          Text {
            visible: panel.appStreams.length > 0
            text: "Per aplikasi"
            color: pal.dim
            font.pixelSize: 10
          }

          Repeater {
            model: panel.appStreams

            Row {
              required property var modelData
              width: parent.width
              height: 32
              spacing: 6

              Text {
                width: 104
                anchors.verticalCenter: parent.verticalCenter
                text: panel.streamName(modelData).replace(/\.exe$/i, "").replace(/-bin$/i, "")
                color: pal.fg
                font.pixelSize: 11
                elide: Text.ElideRight
              }

              AudioLevel {
                width: parent.width - 110
                anchors.verticalCenter: parent.verticalCenter
                icon: "volume_up"
                mutedIcon: "volume_off"
                muted: !!modelData?.audio?.muted
                enabled: !!modelData?.audio
                value: modelData?.audio?.volume ?? 0
                maxValue: 1
                valueText: Math.round((modelData?.audio?.volume ?? 0) * 100) + "%"
                onSetValue: v => {
                  if (modelData?.audio)
                    modelData.audio.volume = Math.max(0, Math.min(1, v))
                }
                onToggleMute: {
                  if (modelData?.audio)
                    modelData.audio.muted = !modelData.audio.muted
                }
              }
            }
          }
        }
      }

      Text {
        visible: !panel.hasAudio
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 24
        text: "Tidak ada perangkat audio"
        color: pal.dim
        font.pixelSize: 11
      }
    }
  }

  // Dropdown pemilihan perangkat audio
  Item {
    id: audioMenuLayer
    anchors.fill: parent
    visible: panel.audioMenu !== ""
    z: 200

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton
      onPressed: panel.audioMenu = ""
    }

    Rectangle {
      id: audioMenuCard
      readonly property Item sourceItem: panel.audioMenu === "input" ? inputSelector : outputSelector
      readonly property point sourcePos: {
        const it = sourceItem
        if (!it) return Qt.point(0, 0)
        return it.mapToItem(panel, 0, 0)
      }
      width: sourceItem ? Math.min(panel.width - sourcePos.x, sourceItem.width) : 220
      height: Math.min(280, menuCol.implicitHeight + 16)
      x: sourcePos.x
      y: Math.max(8, Math.min(panel.height - height - 8, sourcePos.y + (sourceItem ? sourceItem.height : 40) + 6))
      radius: 14
      color: pal.card
      border.width: 1
      border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)

      MouseArea {
        anchors.fill: parent
        onPressed: mouse.accepted = true
      }

      Flickable {
        id: menuFlick
        anchors.fill: parent
        anchors.margins: 6
        contentWidth: width
        contentHeight: menuCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: menuCol
          width: menuFlick.width
          spacing: 2

          Repeater {
            model: panel.audioMenuItems

            Rectangle {
              id: menuRow
              required property var modelData
              readonly property bool selected: panel.currentAudioNode?.id === modelData.id
              width: parent.width
              height: 36
              radius: 9
              color: menuRowMouse.containsMouse || menuRowMouse.pressed
                ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.1)
                : (selected ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.16) : "transparent")

              Row {
                anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioName(modelData)
                  color: menuRow.selected ? pal.accent : pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  visible: menuRow.selected
                  anchors.verticalCenter: parent.verticalCenter
                  text: "check"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 15
                  color: pal.accent
                }
              }

              MouseArea {
                id: menuRowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.chooseAudio(modelData)
              }
            }
          }
        }
      }
    }
  }
}
