import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// Overlay cheat-sheet keybinding Hyprland (data dari `hyprctl binds -j`).
PanelWindow {
  id: root
  required property var barWindow
  property var pal: Theme
  property bool open: false
  signal dismissRequested()

  property bool loading: false
  property string loadError: ""
  property var binds: []
  property string query: ""

  readonly property var filteredBinds: {
    const q = root.query.trim().toLowerCase()
    if (q === "") return root.binds
    return root.binds.filter(b =>
      (b.combo + " " + b.description + " " + b.submap).toLowerCase().indexOf(q) !== -1)
  }

  screen: barWindow.screen
  visible: open
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"

  function close() {
    root.open = false
    root.dismissRequested()
  }

  function refresh() {
    if (bindsProc.running) return
    root.loading = true
    root.loadError = ""
    bindsProc.running = true
  }

  function modNames(mask) {
    const m = Number(mask || 0)
    const out = []
    if (m & 64) out.push("SUPER")
    if (m & 4) out.push("CTRL")
    if (m & 8) out.push("ALT")
    if (m & 1) out.push("SHIFT")
    if (m & 16) out.push("MOD2")
    if (m & 32) out.push("MOD3")
    if (m & 128) out.push("MOD5")
    return out
  }

  function keyName(b) {
    const key = String(b?.key ?? "").trim()
    if (key !== "") return key.length === 1 ? key.toUpperCase() : key
    if (Number(b?.keycode ?? 0) > 0) return "Code " + b.keycode
    if (b?.catch_all) return "Any"
    return "?"
  }

  function fallbackDescription(b) {
    const d = String(b?.dispatcher ?? "")
      .replace(/^HL\.Dispatcher\(/i, "").replace(/\)$/, "")
      .replace(/_/g, " ")
      .trim()
    return d !== "" ? d.charAt(0).toUpperCase() + d.slice(1) : "Hyprland action"
  }

  function parseBinds(text) {
    try {
      const data = JSON.parse(String(text ?? ""))
      const rows = []
      if (Array.isArray(data)) {
        for (const b of data) {
          if (!b || b.mouse) continue
          const mods = root.modNames(b.modmask)
          const key = root.keyName(b)
          const combo = mods.concat([key]).join(" + ")
          const desc = String(b.description ?? "").trim()
          rows.push({
            combo: combo,
            key: key,
            mods: mods,
            description: desc !== "" ? desc : root.fallbackDescription(b),
            submap: String(b.submap ?? ""),
            release: !!b.release,
            locked: !!b.locked
          })
        }
      }
      root.binds = rows
      root.loadError = rows.length === 0 ? "No keybindings found" : ""
    } catch (e) {
      root.binds = []
      root.loadError = "Unable to load keybindings"
    }
    root.loading = false
  }

  onOpenChanged: {
    if (open) {
      query = ""
      searchInput.text = ""
      refresh()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    }
  }

  Component.onCompleted: {
    if (open) {
      refresh()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    }
  }

  Process {
    id: bindsProc
    command: ["hyprctl", "binds", "-j"]
    stdout: StdioCollector {
      id: bindsOut
      waitForEnd: true
    }
    onExited: function(exitCode) {
      root.parseBinds(exitCode === 0 ? bindsOut.text : "")
    }
  }

  Rectangle {
    id: backdrop
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.45)
    focus: true
    Keys.onEscapePressed: root.close()

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: Math.min(780, parent.width - 80)
      height: Math.min(660, parent.height - 80)
      radius: 20
      color: root.pal.bg
      border.width: 1
      border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10)

      MouseArea { anchors.fill: parent }

      Column {
        anchors { fill: parent; margins: 20 }
        spacing: 12

        Item {
          width: parent.width
          height: 34

          Row {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            spacing: 10

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "keyboard"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 20
              color: root.pal.accent
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Keybindings"
              color: root.pal.fg
              font.pixelSize: 19
              font.weight: Font.DemiBold
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: root.binds.length + " shortcuts"
              color: root.pal.dim
              font.pixelSize: 10
            }
          }

          Rectangle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 28; height: 28; radius: 9
            color: closeMouse.containsMouse ? Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.10) : "transparent"
            Text {
              anchors.centerIn: parent
              text: "close"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 17
              color: root.pal.fg
            }
            MouseArea {
              id: closeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.close()
            }
          }
        }

        Rectangle {
          width: parent.width
          height: 40
          radius: 14
          color: Qt.rgba(root.pal.bg.r, root.pal.bg.g, root.pal.bg.b, 0.55)
          border.width: 1
          border.color: searchInput.activeFocus ? root.pal.accent : Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)

          Text {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            text: "search"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 17
            color: root.pal.dim
          }
          TextInput {
            id: searchInput
            anchors { left: parent.left; leftMargin: 38; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            color: root.pal.fg
            font.pixelSize: 12
            selectionColor: root.pal.accent
            selectedTextColor: root.pal.bg
            clip: true
            onTextChanged: root.query = text
            Keys.onEscapePressed: root.close()
          }
          Text {
            anchors { left: parent.left; leftMargin: 38; verticalCenter: parent.verticalCenter }
            visible: searchInput.text.length === 0
            text: "Search shortcuts, keys, or descriptions..."
            color: root.pal.dim
            font.pixelSize: 12
          }
        }

        Rectangle {
          width: parent.width
          height: parent.height - 34 - 40 - 24
          radius: 14
          color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.025)
          border.width: 1
          border.color: Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.07)
          clip: true

          ListView {
            id: listView
            anchors { fill: parent; margins: 6 }
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: root.filteredBinds
            delegate: Rectangle {
              required property var modelData
              width: listView.width
              height: 38
              radius: 9
              color: rowMouse.containsMouse ? Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.07) : "transparent"

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
              }

              Item {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }

                Text {
                  id: comboText
                  anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                  width: Math.min(190, parent.width * 0.42)
                  text: modelData.combo + (modelData.release ? " (release)" : "")
                  color: root.pal.accent
                  font.pixelSize: 11
                  font.weight: Font.DemiBold
                  elide: Text.ElideRight
                }

                Row {
                  anchors { left: comboText.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                  spacing: 6

                  Text {
                    visible: modelData.submap !== ""
                    text: modelData.submap
                    color: root.pal.accent
                    font.pixelSize: 9
                    font.weight: Font.Medium
                  }
                  Text {
                    width: parent.width - (modelData.submap !== "" ? submapText.implicitWidth + 6 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.description
                    color: root.pal.fg
                    font.pixelSize: 11
                    elide: Text.ElideRight
                  }
                }

                Text {
                  id: submapText
                  visible: false
                  text: modelData.submap
                }
              }
            }
          }

          Column {
            visible: root.loading || root.loadError !== "" || root.filteredBinds.length === 0
            anchors.centerIn: parent
            spacing: 8

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: root.loading ? "progress_activity" : (root.loadError !== "" ? "error" : "search_off")
              font.family: "Material Symbols Rounded"
              font.pixelSize: 28
              color: root.pal.dim
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: root.loading ? "Loading keybindings..." : (root.loadError !== "" ? root.loadError : "No matching shortcuts")
              color: root.pal.dim
              font.pixelSize: 11
            }
          }
        }
      }
    }
  }
}
