import QtQuick
import "../services"
import "../components"

// Indikator layout keyboard, Caps Lock, dan submap Hyprland di topbar
Item {
  id: root
  property var pal: Theme.resolvePalette(parent)
  visible: KeyboardState.available
  implicitWidth: kbPill.width
  implicitHeight: kbPill.height

  Pill {
    id: kbPill
    anchors.centerIn: parent
    BarIcon {
      text: KeyboardState.capsLock ? "keyboard_capslock" : "keyboard"
      color: KeyboardState.capsLock ? pal.accent : pal.fg
    }
    BarLabel {
      text: {
        const code = (KeyboardState.layout || "").toUpperCase()
        const sub = KeyboardState.submap !== "default" ? " • " + KeyboardState.submap : ""
        return (code !== "" ? code : "KB") + sub
      }
    }
  }

  MouseArea {
    id: kbMouse
    anchors.fill: parent
    hoverEnabled: true
  }

  HoverTip {
    anchorItem: root
    text: (KeyboardState.activeKeymap || KeyboardState.layout || "Keyboard")
      + (KeyboardState.capsLock ? "\nCaps Lock aktif" : "")
      + (KeyboardState.submap !== "default" ? "\nSubmap: " + KeyboardState.submap : "")
    visible: kbMouse.containsMouse
  }
}
