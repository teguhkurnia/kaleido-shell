import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"
import "../panels"

PanelWindow {
  id: bar
  property var pal: Theme
  readonly property bool portrait: screen.height > screen.width
  readonly property bool secondary: screen !== Quickshell.screens[0]

  IdleInhibitor {
    window: bar
    enabled: IdleManager.inhibited
  }

  anchors { left: true; right: true; top: true }
  implicitHeight: pal.barHeight + pal.corner
  exclusiveZone: pal.barHeight
  color: "transparent"
  mask: Region { item: barBg }

  Rectangle {
    id: barBg
    width: parent.width; height: pal.barHeight
    color: pal.bg
  }

  // Sudut cekung kiri dan kanan
  Repeater {
    model: 2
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

  Row {
    x: 10; height: pal.barHeight; spacing: 8
    ControlCenter {
      barWindow: bar
      pal: bar.pal
      anchors.verticalCenter: parent.verticalCenter
    }
    BarLabel {
      pal: bar.pal
      width: bar.portrait ? 120 : 260
      elide: Text.ElideRight
      text: ToplevelManager.activeToplevel?.title ?? "Desktop"
    }
  }

  Row {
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

    KeyboardIndicator {
      pal: bar.pal
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  StatusArea {
    barWindow: bar
    pal: bar.pal
    compact: bar.portrait || bar.secondary
    secondary: bar.secondary
    anchors { right: parent.right; rightMargin: 10 }
    height: pal.barHeight
  }
}
