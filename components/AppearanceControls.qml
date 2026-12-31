import Quickshell
import QtQuick
import "../services"

// Kontrol tampilan (mode, jadwal, skema, ikuti wallpaper, layout, riwayat warna)
Column {
  id: root
  property var pal: Theme.resolvePalette(parent)

  readonly property var modes: [
    { label: "Dark", value: "dark", icon: "dark_mode" },
    { label: "Light", value: "light", icon: "light_mode" }
  ]
  readonly property var schemes: [
    { label: "Tonal Spot", value: "scheme-tonal-spot" },
    { label: "Content", value: "scheme-content" },
    { label: "Expressive", value: "scheme-expressive" },
    { label: "Fidelity", value: "scheme-fidelity" },
    { label: "Fruit Salad", value: "scheme-fruit-salad" },
    { label: "Monochrome", value: "scheme-monochrome" },
    { label: "Neutral", value: "scheme-neutral" },
    { label: "Rainbow", value: "scheme-rainbow" }
  ]

  spacing: 8

  function setMode(value) {
    if (Theme.matugenMode === value) return
    Theme.matugenMode = value
    Theme.refreshPalette()
  }

  function setScheme(type) {
    if (Theme.matugenType === type) return
    Theme.matugenType = type
    Theme.refreshPalette()
  }

  function toggleThemeSchedule() {
    Theme.setAutoThemeSchedule(!Theme.autoThemeSchedule)
  }

  function toggleAuto() {
    Theme.autoWallpaperPalette = !Theme.autoWallpaperPalette
    if (Theme.autoWallpaperPalette) Theme.refreshPalette()
  }

  Flow {
    width: parent.width
    spacing: 6

    Repeater {
      model: root.modes
      IconChip {
        required property var modelData
        icon: modelData.icon
        active: root.pal.matugenMode === modelData.value
        tooltip: "Palette mode: " + modelData.label
        onClicked: root.setMode(modelData.value)
      }
    }

    PanelChip {
      text: "Schedule 06:00–18:00"
      active: root.pal.autoThemeSchedule
      tooltip: "Auto theme schedule: " + (root.pal.autoThemeSchedule ? "Yes" : "No")
      onClicked: root.toggleThemeSchedule()
    }
  }

  Flow {
    width: parent.width
    spacing: 6

    Repeater {
      model: root.schemes
      PanelChip {
        required property var modelData
        text: modelData.label
        active: root.pal.matugenType === modelData.value
        onClicked: root.setScheme(modelData.value)
      }
    }
  }

  Rectangle {
    id: autoWallButton
    width: parent.width
    height: 36
    radius: 18
    color: root.pal.autoWallpaperPalette
      ? root.pal.accent
      : Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
    border.width: root.pal.autoWallpaperPalette ? 0 : 1
    border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)

    Text {
      anchors.centerIn: parent
      text: "Follow wallpaper"
      color: root.pal.autoWallpaperPalette ? root.pal.bg : root.pal.fg
      font.pixelSize: 12
      font.weight: Font.DemiBold
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.toggleAuto()
    }
  }

  Text {
    text: "Layout"
    color: root.pal.dim
    font.pixelSize: 10
  }

  Flow {
    width: parent.width
    spacing: 6

    PanelChip {
      text: "Classic"
      active: Settings.layoutMode !== "minimal"
      tooltip: "Classic topbar + left Control Center"
      onClicked: Settings.setLayoutMode("classic")
    }
    PanelChip {
      text: "Minimal"
      active: Settings.layoutMode === "minimal"
      tooltip: "Minimal pill topbar + centered Settings window"
      onClicked: Settings.setLayoutMode("minimal")
    }
  }

  Text {
    visible: (Settings.colorHistory ?? []).length > 0
    text: "Recent colors"
    color: root.pal.dim
    font.pixelSize: 10
  }

  Flow {
    visible: (Settings.colorHistory ?? []).length > 0
    width: parent.width
    spacing: 6

    Repeater {
      model: Settings.colorHistory ?? []

      Rectangle {
        id: colorSwatch
        required property string modelData
        width: swatchRow.implicitWidth + 18
        height: 26
        radius: 13
        color: swatchMouse.containsMouse
          ? Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10)
          : Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
        border.width: 1
        border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.06)

        Row {
          id: swatchRow
          anchors.centerIn: parent
          spacing: 6

          Rectangle {
            width: 14; height: 14; radius: 7
            color: colorSwatch.modelData
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.25)
          }

          Text {
            text: colorSwatch.modelData
            color: root.pal.fg
            font.pixelSize: 10
          }
        }

        MouseArea {
          id: swatchMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: Quickshell.execDetached(["wl-copy", String(colorSwatch.modelData)])
        }

        HoverTip {
          anchorItem: colorSwatch
          text: "Copy " + colorSwatch.modelData
          visible: swatchMouse.containsMouse
        }
      }
    }
  }
}
