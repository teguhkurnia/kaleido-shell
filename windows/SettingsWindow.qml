import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"
import "../panels"

// Jendela Settings tengah (layout minimal) dengan sidebar + halaman Appearance
// Di-lazy-load via Loader di Bar.qml; Wallpaper & System kini halaman SettingsWindow.
PanelWindow {
  id: root
  required property var barWindow
  property var pal: Theme
  property bool open: false
  property string page: "appearance"
  signal dismissRequested()
  property bool schemeOpen: false
  property bool fontOpen: false
  property var fonts: ["System Default"]

  readonly property string uiFont: Settings.fontFamily !== "" ? Settings.fontFamily : ""
  readonly property var schemeOptions: [
    { label: "Default", value: "scheme-tonal-spot" },
    { label: "Content", value: "scheme-content" },
    { label: "Expressive", value: "scheme-expressive" },
    { label: "Fidelity", value: "scheme-fidelity" },
    { label: "Fruit Salad", value: "scheme-fruit-salad" },
    { label: "Monochrome", value: "scheme-monochrome" },
    { label: "Neutral", value: "scheme-neutral" },
    { label: "Rainbow", value: "scheme-rainbow" }
  ]
  readonly property var sidebar: [
    { section: "DESKTOP" },
    { key: "appearance", label: "Appearance", icon: "palette" },
    { key: "wallpaper", label: "Wallpaper", icon: "image" },
    { key: "desktopbar", label: "Desktop Bar", icon: "view_quilt" },
    { key: "effects", label: "Visual Effects", icon: "auto_awesome" },
    { key: "windows", label: "Windows & Display", icon: "desktop_windows" },
    { section: "INPUT & HARDWARE" },
    { key: "mouse", label: "Mouse & Touchpad", icon: "mouse" },
    { key: "keyboard", label: "Keyboard & Clipboard", icon: "keyboard" },
    { section: "MANAGEMENT" },
    { key: "integrations", label: "Integrations & Apps", icon: "apps" },
    { key: "calendar", label: "Calendar", icon: "calendar_month" },
    { section: "SYSTEM" },
    { key: "audio", label: "Audio", icon: "volume_up" },
    { key: "system", label: "System", icon: "monitor_heart" }
  ]

  screen: barWindow.screen
  visible: open
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"

  function showPage(p) {
    root.page = p || "appearance"
    root.schemeOpen = false
    root.fontOpen = false
    root.open = true
  }

  function close() {
    root.open = false
    root.schemeOpen = false
    root.fontOpen = false
    root.dismissRequested()
    FontManager.settingsWindowClosed()
  }

  function schemeLabel(value) {
    for (const opt of root.schemeOptions)
      if (opt.value === value) return opt.label
    return "Default"
  }

  function selectItem(item) {
    if (!item || item.section !== undefined) return
    if (["appearance", "desktopbar", "wallpaper", "audio", "system", "calendar"].indexOf(item.key) !== -1) {
      root.page = item.key
      root.schemeOpen = false
      root.fontOpen = false
      return
    }
    if (item.key === "effects") {
      root.page = "appearance"
      root.schemeOpen = false
      root.fontOpen = false
      return
    }
    if (item.key === "mouse") {
      root.page = "system"
      root.schemeOpen = false
      root.fontOpen = false
      return
    }
    root.close()
    switch (item.key) {
    case "windows":
      Ipc.windowsToggleRequested()
      break
    case "keyboard":
      Ipc.clipboardToggleRequested()
      break
    case "integrations":
      Ipc.launcherToggleRequested()
      break
    }
  }

  function toggleAutoPalette() {
    Theme.autoWallpaperPalette = !Theme.autoWallpaperPalette
    if (Theme.autoWallpaperPalette) Theme.refreshPalette()
  }

  function setDynamicScheme(value) {
    if (Theme.matugenType === value) return
    Theme.matugenType = value
    Theme.refreshPalette()
  }

  function toggleDark() {
    Theme.matugenMode = Theme.matugenMode === "dark" ? "light" : "dark"
    Theme.refreshPalette()
  }

  Process {
    id: fontsProc
    command: ["sh", "-c", "fc-list : family 2>/dev/null | cut -d, -f1 | sort -u | head -n 60"]
    stdout: StdioCollector {
      onStreamFinished: {
        const list = text.split("\n").map(s => s.trim()).filter(s => s !== "")
        root.fonts = ["System Default"].concat(list.filter(f => f !== "System Default"))
      }
    }
  }

  Component.onCompleted: if (!fontsProc.running) fontsProc.running = true

  onVisibleChanged: {
    if (visible) {
      backdrop.forceActiveFocus()
      openAnim.restart()
    } else {
      schemeOpen = false
      fontOpen = false
    }
  }

  Rectangle {
    id: backdrop
    anchors.fill: parent
    color: "transparent"
    focus: true
    Keys.onEscapePressed: root.close()

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: Math.min(1100, parent.width - 96)
      height: Math.min(700, parent.height - 80)
      radius: 20
      opacity: 0
      scale: 0.96
      transformOrigin: Item.Center
      color: root.pal.bg
      border.width: 1
      border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10)

      ParallelAnimation {
        id: openAnim
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: Theme.motionDuration("fastEffects"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastEffects") }
        NumberAnimation { target: card; property: "scale"; from: 0.96; to: 1; duration: Theme.motionDuration("defaultSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("defaultSpatial") }
      }

      MouseArea {
        anchors.fill: parent
        onPressed: mouse.accepted = true
      }

      // ================= SIDEBAR =================
      Rectangle {
        id: sidebar
        width: 206
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        radius: 20
        color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.025)

        Column {
          x: 14
          y: 16
          width: parent.width - 28
          spacing: 3

          Text {
            text: "SETTINGS"
            color: root.pal.fg
            font.family: root.uiFont
            font.pixelSize: 16
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
          }
          Text {
            text: "PREFERENCES & CUSTOMIZATION"
            color: root.pal.dim
            font.family: root.uiFont
            font.pixelSize: 8
            font.letterSpacing: 0.8
          }
          Item { width: 1; height: 8 }

          Repeater {
            model: root.sidebar

            Item {
              required property var modelData
              width: parent.width
              height: modelData.section !== undefined ? 28 : 30

              Text {
                visible: modelData.section !== undefined
                anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                text: modelData.section !== undefined ? modelData.section : ""
                color: root.pal.dim
                font.family: root.uiFont
                font.pixelSize: 8
                font.weight: Font.Medium
                font.letterSpacing: 0.8
              }

              Rectangle {
                visible: modelData.section === undefined
                anchors.fill: parent
                radius: 9
                color: {
                  if (modelData.section !== undefined) return "transparent"
                  if (root.page === modelData.key)
                    return Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.09)
                  return sideMouse.containsMouse ? Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.05) : "transparent"
                }

                Row {
                  anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                  spacing: 8

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: modelData.section === undefined
                    text: modelData.section === undefined ? (modelData.icon ?? "") : ""
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: root.page === modelData.key ? root.pal.fg : root.pal.dim
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: modelData.section === undefined
                    text: modelData.section === undefined ? (modelData.label ?? "") : ""
                    color: root.page === modelData.key ? root.pal.fg : Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.74)
                    font.family: root.uiFont
                    font.pixelSize: 10
                    font.weight: root.page === modelData.key ? Font.DemiBold : Font.Normal
                  }
                }

                MouseArea {
                  id: sideMouse
                  anchors.fill: parent
                  enabled: modelData.section === undefined
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.selectItem(modelData)
                }
              }
            }
          }
        }
      }

      Rectangle {
        anchors { left: sidebar.right; top: parent.top; bottom: parent.bottom }
        width: 1
        color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)
      }

      // ================= CONTENT =================
      Item {
        id: content
        anchors { left: sidebar.right; leftMargin: 24; right: parent.right; rightMargin: 24; top: parent.top; topMargin: 20; bottom: parent.bottom; bottomMargin: 20 }

        Row {
          id: headerRow
          width: parent.width
          height: 30
          spacing: 8

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.page === "desktopbar" ? "Desktop Bar"
              : (root.page === "wallpaper" ? "Wallpaper"
                : (root.page === "system" ? "System"
                  : (root.page === "audio" ? "Audio"
                    : (root.page === "calendar" ? "Calendar" : "Appearance"))))
            color: root.pal.fg
            font.family: root.uiFont
            font.pixelSize: 19
            font.weight: Font.DemiBold
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "•"
            color: root.pal.dim
            font.pixelSize: 12
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: ["appearance", "wallpaper", "desktopbar"].indexOf(root.page) !== -1 ? "DESKTOP"
              : (root.page === "calendar" ? "MANAGEMENT" : "SYSTEM")
            color: root.pal.dim
            font.family: root.uiFont
            font.pixelSize: 9
            font.letterSpacing: 0.8
            font.weight: Font.Medium
          }
        }

        Text {
          anchors { top: headerRow.bottom; topMargin: 2; left: parent.left }
          text: root.page === "desktopbar"
            ? "Choose the topbar layout for this shell"
            : (root.page === "wallpaper"
              ? "Wallpaper browser, favorites, and slideshow"
              : (root.page === "system"
                ? "Performance, metrics, and session tools"
                : (root.page === "audio"
                  ? "Output, input, and per-app volume"
                  : (root.page === "calendar"
                    ? "External calendar subscriptions and synchronization"
                    : "Themes, dynamic colors, and system typography"))))
          color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.62)
          font.family: root.uiFont
          font.pixelSize: 10
        }

        Rectangle {
          id: headerLine
          anchors { top: parent.top; topMargin: 54; left: parent.left; right: parent.right }
          height: 1
          color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)
        }

        Flickable {
          visible: root.page !== "wallpaper" && root.page !== "audio" && root.page !== "system" && root.page !== "calendar"
          anchors { top: headerLine.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
          contentWidth: width
          contentHeight: pageCol.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: pageCol
            width: parent.width
            spacing: 14

            // ===== APPEARANCE =====
            Column {
              visible: root.page === "appearance"
              width: parent.width
              spacing: 14

              Rectangle {
                width: parent.width
                height: colorCol.implicitHeight + 28
                radius: 12
                color: Qt.rgba(root.pal.card.r, root.pal.card.g, root.pal.card.b, 0.42)
                border.width: 1
                border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)

                Column {
                  id: colorCol
                  x: 16
                  y: 14
                  width: parent.width - 32
                  spacing: 12

                  Row {
                    spacing: 6
                    Text {
                      text: "palette"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 13
                      color: root.pal.dim
                    }
                    Text {
                      text: "COLOR THEME"
                      color: root.pal.dim
                      font.family: root.uiFont
                      font.pixelSize: 9
                      font.weight: Font.Medium
                      font.letterSpacing: 0.8
                    }
                  }

                  Item {
                    width: parent.width
                    height: 40
                    Column {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      spacing: 1
                      Text {
                        text: "Dynamic Colors"
                        color: root.pal.fg
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                      Text {
                        text: "Generate color scheme from current wallpaper"
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                      }
                    }
                    SettingsToggle {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      checked: Theme.autoWallpaperPalette
                      onToggled: root.toggleAutoPalette()
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.07)
                  }

                  Item {
                    width: parent.width
                    height: 40
                    Column {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      spacing: 1
                      Text {
                        text: "Static Theme"
                        color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, Theme.autoWallpaperPalette ? 0.42 : 1)
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                      Text {
                        text: "Color scheme when dynamic colors are off"
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                      }
                    }
                    Rectangle {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      width: 170
                      height: 28
                      radius: 8
                      color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
                      border.width: 1
                      border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10)
                      opacity: Theme.autoWallpaperPalette ? 0.45 : 1

                      Row {
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        Text {
                          width: parent.width - 20
                          anchors.verticalCenter: parent.verticalCenter
                          text: root.schemeLabel(Theme.matugenType)
                          color: root.pal.fg
                          font.family: root.uiFont
                          font.pixelSize: 10
                          elide: Text.ElideRight
                        }
                        Text {
                          anchors.verticalCenter: parent.verticalCenter
                          text: root.schemeOpen ? "expand_less" : "expand_more"
                          font.family: "Material Symbols Rounded"
                          font.pixelSize: 15
                          color: root.pal.dim
                        }
                      }
                      MouseArea {
                        anchors.fill: parent
                        enabled: !Theme.autoWallpaperPalette
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.schemeOpen = !root.schemeOpen
                      }
                    }
                  }

                  Column {
                    visible: root.schemeOpen && !Theme.autoWallpaperPalette
                    width: parent.width
                    spacing: 2

                    Flow {
                      width: parent.width
                      spacing: 6
                      Repeater {
                        model: root.schemeOptions
                        PanelChip {
                          required property var modelData
                          text: modelData.label
                          active: Theme.matugenType === modelData.value
                          onClicked: {
                            root.setDynamicScheme(modelData.value)
                            root.schemeOpen = false
                          }
                        }
                      }
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.07)
                  }

                  Item {
                    width: parent.width
                    height: 36
                    Column {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      spacing: 1
                      Text {
                        text: "Dark Mode"
                        color: root.pal.fg
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                      Text {
                        text: "Use dark variant of the selected theme"
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                      }
                    }
                    SettingsToggle {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      checked: Theme.matugenMode === "dark"
                      onToggled: root.toggleDark()
                    }
                  }
                }
              }

              // SYSTEM FONTS
              Rectangle {
                width: parent.width
                height: fontCol.implicitHeight + 28
                radius: 12
                color: Qt.rgba(root.pal.card.r, root.pal.card.g, root.pal.card.b, 0.42)
                border.width: 1
                border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)

                Column {
                  id: fontCol
                  x: 16
                  y: 14
                  width: parent.width - 32
                  spacing: 12

                  Row {
                    spacing: 6
                    Text {
                      text: "font_download"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 13
                      color: root.pal.dim
                    }
                    Text {
                      text: "SYSTEM FONTS"
                      color: root.pal.dim
                      font.family: root.uiFont
                      font.pixelSize: 9
                      font.weight: Font.Medium
                      font.letterSpacing: 0.8
                    }
                  }

                  Item {
                    width: parent.width
                    height: 40
                    Column {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      spacing: 1
                      Text {
                        text: "System Font"
                        color: root.pal.fg
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                      Text {
                        text: "Global font for GTK, Qt and Shell"
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                      }
                    }
                    Rectangle {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      width: 210
                      height: 28
                      radius: 8
                      color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
                      border.width: 1
                      border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10)

                      Row {
                        anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        Text {
                          width: parent.width - 20
                          anchors.verticalCenter: parent.verticalCenter
                          text: Settings.fontFamily !== "" ? Settings.fontFamily : "System Default"
                          color: root.pal.fg
                          font.family: root.uiFont
                          font.pixelSize: 10
                          elide: Text.ElideRight
                        }
                        Text {
                          anchors.verticalCenter: parent.verticalCenter
                          text: root.fontOpen ? "expand_less" : "expand_more"
                          font.family: "Material Symbols Rounded"
                          font.pixelSize: 15
                          color: root.pal.dim
                        }
                      }
                      MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.fontOpen = !root.fontOpen
                      }
                    }
                  }

                  Flickable {
                    visible: root.fontOpen
                    width: parent.width
                    height: visible ? 140 : 0
                    contentWidth: width
                    contentHeight: fontList.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Flow {
                      id: fontList
                      width: parent.width
                      spacing: 6

                      Repeater {
                        model: root.fonts
                        PanelChip {
                          required property string modelData
                          text: modelData
                          active: (Settings.fontFamily === "" && modelData === "System Default") || Settings.fontFamily === modelData
                          onClicked: {
                            Settings.setFontFamily(modelData === "System Default" ? "" : modelData)
                            root.fontOpen = false
                          }
                        }
                      }
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: 1
                    color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.07)
                  }

                  Item {
                    width: parent.width
                    height: 36
                    Column {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      spacing: 1
                      Text {
                        text: "Global Font Scale"
                        color: root.pal.fg
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                      Text {
                        text: "Scales fonts across GTK, Qt and system apps"
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                      }
                    }
                    Row {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      spacing: 6
                      Rectangle {
                        width: 24; height: 24; radius: 7
                        color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
                        Text { anchors.centerIn: parent; text: "−"; color: root.pal.fg; font.pixelSize: 14 }
                        MouseArea {
                          anchors.fill: parent
                          cursorShape: Qt.PointingHandCursor
                          onClicked: Settings.setFontScale(Settings.fontScale - 0.05)
                        }
                      }
                      Rectangle {
                        width: 54; height: 24; radius: 7
                        color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
                        Text {
                          anchors.centerIn: parent
                          text: Number(Settings.fontScale).toFixed(2) + " x"
                          color: root.pal.fg
                          font.pixelSize: 10
                        }
                      }
                      Rectangle {
                        width: 24; height: 24; radius: 7
                        color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
                        Text { anchors.centerIn: parent; text: "+"; color: root.pal.fg; font.pixelSize: 14 }
                        MouseArea {
                          anchors.fill: parent
                          cursorShape: Qt.PointingHandCursor
                          onClicked: Settings.setFontScale(Settings.fontScale + 0.05)
                        }
                      }
                    }
                  }
                }
              }
            }

            // ===== DESKTOP BAR =====
            Column {
              visible: root.page === "desktopbar"
              width: parent.width
              spacing: 10

              Repeater {
                model: [
                  { value: "classic", label: "Classic", desc: "Full topbar with title, workspaces, clock, full status, and left-side Control Center." },
                  { value: "minimal", label: "Minimal", desc: "Pill topbar: workspaces on the left, media in the center, actions on the right, and a centered Settings window." }
                ]

                Rectangle {
                  id: layoutCard
                  required property var modelData
                  readonly property bool active: Settings.layoutMode === modelData.value
                  width: parent.width
                  height: 74
                  radius: 12
                  color: active
                    ? Qt.rgba(root.pal.accent.r, root.pal.accent.g, root.pal.accent.b, 0.14)
                    : Qt.rgba(root.pal.card.r, root.pal.card.g, root.pal.card.b, 0.42)
                  border.width: 1
                  border.color: active
                    ? root.pal.accent
                    : Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)

                  Row {
                    anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 12

                    Column {
                      width: parent.width - 34
                      spacing: 3
                      Text {
                        text: modelData.label
                        color: root.pal.fg
                        font.family: root.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                      }
                      Text {
                        width: parent.width
                        text: modelData.desc
                        color: root.pal.dim
                        font.family: root.uiFont
                        font.pixelSize: 9
                        wrapMode: Text.Wrap
                      }
                    }
                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      visible: layoutCard.active
                      text: "check_circle"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 20
                      color: root.pal.accent
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.setLayoutMode(modelData.value)
                  }
                }
              }
            }
          }
        }

        Loader {
          id: wallpaperPageLoader
          active: root.page === "wallpaper"
          anchors { top: headerLine.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
          source: active ? "../panels/WallpaperPanel.qml" : ""
          onLoaded: if (item) item.pal = root.pal
        }

        Loader {
          id: calendarPageLoader
          active: root.page === "calendar"
          anchors { top: headerLine.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
          source: active ? "../panels/CalendarPanel.qml" : ""
          onLoaded: if (item) item.pal = root.pal
        }

        Loader {
          id: audioPageLoader
          active: root.page === "audio"
          anchors { top: headerLine.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
          source: active ? "../panels/AudioPanel.qml" : ""
          onLoaded: if (item) item.pal = root.pal
        }

        Loader {
          id: systemPageLoader
          active: root.page === "system"
          anchors { top: headerLine.bottom; topMargin: 14; left: parent.left; right: parent.right; bottom: parent.bottom }
          sourceComponent: SystemPanel {
            anchors.fill: parent
          }
        }
      }
    }
  }
}
