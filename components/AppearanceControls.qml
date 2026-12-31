import QtQuick
import "../services"

// Kontrol tampilan (mode, jadwal, skema, ikuti wallpaper, riwayat warna)
Column {
  id: root
  property var pal: Theme.resolvePalette(parent)
  property var hub

  spacing: 8

  Flow {
    width: parent.width
    spacing: 6

    Repeater {
      model: root.hub?.modes ?? []
      IconChip {
        required property var modelData
        icon: modelData.icon
        active: root.pal.matugenMode === modelData.value
        tooltip: "Mode palette: " + modelData.label
        onClicked: root.hub.setMode(modelData.value)
      }
    }

    PanelChip {
      text: "Jadwal 06:00–18:00"
      active: root.pal.autoThemeSchedule
      tooltip: "Jadwal tema otomatis: " + (root.pal.autoThemeSchedule ? "Ya" : "Tidak")
      onClicked: root.hub.toggleThemeSchedule()
    }
  }

  Flow {
    width: parent.width
    spacing: 6

    Repeater {
      model: root.hub?.schemes ?? []
      PanelChip {
        required property var modelData
        text: modelData.label
        active: root.pal.matugenType === modelData.value
        onClicked: root.hub.setScheme(modelData.value)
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
      text: "Ikuti wallpaper"
      color: root.pal.autoWallpaperPalette ? root.pal.bg : root.pal.fg
      font.pixelSize: 12
      font.weight: Font.DemiBold
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.hub.toggleAuto()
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
      text: "Klasik"
      active: Settings.layoutMode !== "minimal"
      tooltip: "Topbar klasik + Pusat Kontrol kiri"
      onClicked: Settings.setLayoutMode("classic")
    }
    PanelChip {
      text: "Minimal"
      active: Settings.layoutMode === "minimal"
      tooltip: "Topbar pill minimal + jendela Settings tengah"
      onClicked: Settings.setLayoutMode("minimal")
    }
  }

  Text {
    visible: (Settings.colorHistory ?? []).length > 0
    text: "Warna terakhir"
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
          onClicked: root.hub.copyColor(colorSwatch.modelData)
        }

        HoverTip {
          anchorItem: colorSwatch
          text: "Salin " + colorSwatch.modelData
          visible: swatchMouse.containsMouse
        }
      }
    }
  }
}
