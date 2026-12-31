import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

// Latar layout minimal: tab gelap di tepi atas layar di atas wallpaper penuh
PanelWindow {
  id: root
  property var pal: Theme
  property color bgColor: pal.bg

  readonly property bool ready: Settings.layoutMode === "minimal"
  readonly property int tabH: Theme.minimalTabHeight
  readonly property int marginX: Theme.minimalTabMargin

  visible: ready
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusiveZone: -1
  WlrLayershell.layer: WlrLayer.Background
  WlrLayershell.namespace: "kaleido-backdrop"
  mask: Region {}

  onBgColorChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    anchors.fill: parent
    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      const w = width
      const h = root.tabH

      function tab(x, ww, roundedLeft, roundedRight) {
        const r = 16
        ctx.beginPath()
        ctx.moveTo(x, 0)
        ctx.lineTo(x + ww, 0)
        if (roundedRight) {
          ctx.lineTo(x + ww, h - r)
          ctx.quadraticCurveTo(x + ww, h, x + ww - r, h)
        } else {
          ctx.lineTo(x + ww, h)
        }
        if (roundedLeft) {
          ctx.lineTo(x + r, h)
          ctx.quadraticCurveTo(x, h, x, h - r)
        } else {
          ctx.lineTo(x, h)
        }
        ctx.closePath()
      }

      ctx.fillStyle = root.bgColor

      // Kiri
      tab(root.marginX, Theme.minimalLeftWidth, true, true)
      ctx.fill()

      // Tengah
      const cw = Math.min(Theme.minimalCenterWidth, w - 2 * root.marginX)
      tab(w / 2 - cw / 2, cw, true, true)
      ctx.fill()

      // Kanan
      tab(w - root.marginX - Theme.minimalRightWidth, Theme.minimalRightWidth, true, true)
      ctx.fill()
    }
  }
}
