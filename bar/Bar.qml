import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"
import "../panels"
import "../windows"

PanelWindow {
  id: bar
  property var pal: Theme
  readonly property bool portrait: screen.height > screen.width
  readonly property bool secondary: screen !== Quickshell.screens[0]
  readonly property bool minimal: Settings.layoutMode === "minimal"
  readonly property int minimalMarginX: Math.round((screen?.width ?? 0) * 0.048)
  readonly property int minimalMarginY: Math.round((screen?.height ?? 0) * 0.05)
  readonly property int minimalHeight: minimalMarginY + 32

  function openControlCenter(tab) {
    controlCenter.openTab(tab ?? "utama")
  }

  IdleInhibitor {
    window: bar
    enabled: IdleManager.inhibited
  }

  anchors { left: true; right: true; top: true }
  implicitHeight: minimal ? minimalHeight : pal.barHeight + pal.corner
  exclusiveZone: minimal ? minimalHeight : pal.barHeight
  color: "transparent"
  mask: Region { item: bar.minimal ? minimalMask : barBg }

  Item {
    id: minimalMask
    width: parent.width
    height: bar.minimalHeight
  }

  Rectangle {
    id: barBg
    visible: !bar.minimal
    width: parent.width; height: pal.barHeight
    color: pal.bg
  }

  // Sudut cekung kiri dan kanan
  Repeater {
    model: bar.minimal ? 0 : 2
    Canvas {
      id: cornerCanvas
      required property int index
      readonly property color fillColor: pal.bg
      onFillColorChanged: requestPaint()
      x: index === 0 ? 0 : parent.width - width
      y: pal.barHeight
      width: pal.corner; height: pal.corner
      onPaint: {
        const c = getContext("2d")
        const r = width
        c.reset()
        if (index === 1) { c.translate(r, 0); c.scale(-1, 1) }
        c.fillStyle = pal.bg
        c.beginPath()
        c.moveTo(0, 0)
        c.lineTo(r, 0)
        c.arc(r, r, r, 1.5 * Math.PI, Math.PI, true)
        c.closePath()
        c.fill()
      }
    }
  }

  MinimalBar {
    visible: bar.minimal
    anchors.fill: parent
    barWindow: bar
    pal: bar.pal
    onSettingsRequested: settingsWindow.toggle("appearance")
  }

  Row {
    visible: !bar.minimal
    x: 48; height: pal.barHeight; spacing: 8
    BarLabel {
      pal: bar.pal
      width: bar.portrait ? 120 : 260
      elide: Text.ElideRight
      text: ToplevelManager.activeToplevel?.title ?? "Desktop"
    }
  }

  Row {
    visible: !bar.minimal
    spacing: 8
    height: pal.barHeight
    anchors.horizontalCenter: parent.horizontalCenter

    Workspaces {
      pal: bar.pal
      firstWs: bar.portrait ? 11 : 1
      anchors.verticalCenter: parent.verticalCenter
    }

    ClockPill {
      barWindow: bar
      pal: bar.pal
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  StatusArea {
    visible: !bar.minimal
    barWindow: bar
    pal: bar.pal
    compact: bar.portrait || bar.secondary
    secondary: bar.secondary
    anchors { right: parent.right; rightMargin: 10 }
    height: pal.barHeight
  }

  ControlCenter {
    id: controlCenter
    barWindow: bar
    pal: bar.pal
    x: bar.minimal ? bar.minimalMarginX + 4 : 10
    y: bar.minimal ? bar.minimalMarginY + 1 : 5
  }

  SettingsWindow {
    id: settingsWindow
    barWindow: bar
    pal: bar.pal
  }
}
