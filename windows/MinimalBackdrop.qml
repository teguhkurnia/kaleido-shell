import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

// Latar layout minimal: bingkai gelap + wallpaper rounded inset + tab bar di tepi atas
PanelWindow {
  id: root
  property var pal: Theme
  property color bgColor: pal.bg

  readonly property string wallpaperPath: {
    const key = String(Theme.monitorKeys[root.screen?.name ?? ""] ?? "")
    return key.startsWith("image:") ? key.slice(6) : ""
  }
  readonly property string wallpaperUrl: wallpaperPath !== "" ? "file://" + wallpaperPath : ""
  readonly property bool ready: Settings.layoutMode === "minimal"

  readonly property real cardX: Math.round(width * 0.048)
  readonly property real cardY: Math.round(height * 0.05)
  readonly property real cardR: 24

  visible: ready
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusiveZone: -1
  WlrLayershell.layer: WlrLayer.Background
  WlrLayershell.namespace: "kaleido-backdrop"
  mask: Region {}

  onWallpaperPathChanged: canvas.requestPaint()
  onBgColorChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()

  Image {
    id: wallLoader
    visible: false
    source: root.wallpaperUrl
    asynchronous: true
    onStatusChanged: if (status === Image.Ready) canvas.requestPaint()
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    onPaint: {
      const ctx = getContext("2d")
      ctx.reset()
      const w = width
      const h = height
      const cx = root.cardX
      const cy = root.cardY
      const cw = w - cx * 2
      const ch = h - cy * 2
      const r = root.cardR

      // Latar gelap penuh
      ctx.fillStyle = root.bgColor
      ctx.fillRect(0, 0, w, h)

      function roundRect(x, y, ww, hh, rr) {
        ctx.beginPath()
        ctx.moveTo(x + rr, y)
        ctx.lineTo(x + ww - rr, y)
        ctx.quadraticCurveTo(x + ww, y, x + ww, y + rr)
        ctx.lineTo(x + ww, y + hh - rr)
        ctx.quadraticCurveTo(x + ww, y + hh, x + ww - rr, y + hh)
        ctx.lineTo(x + rr, y + hh)
        ctx.quadraticCurveTo(x, y + hh, x, y + hh - rr)
        ctx.lineTo(x, y + rr)
        ctx.quadraticCurveTo(x, y, x + rr, y)
        ctx.closePath()
      }

      // Kartu wallpaper rounded
      ctx.save()
      roundRect(cx, cy, cw, ch, r)
      ctx.clip()
      ctx.fillStyle = root.pal.card
      ctx.fillRect(cx, cy, cw, ch)
      if (wallLoader.status === Image.Ready && wallLoader.implicitWidth > 0 && wallLoader.implicitHeight > 0) {
        const iw = wallLoader.implicitWidth
        const ih = wallLoader.implicitHeight
        const scale = Math.max(cw / iw, ch / ih)
        const sw = cw / scale
        const sh = ch / scale
        const sx = (iw - sw) / 2
        const sy = (ih - sh) / 2
        ctx.drawImage(root.wallpaperUrl, sx, sy, sw, sh, cx, cy, cw, ch)
      }
      ctx.restore()

      // Border tipis kartu
      ctx.save()
      roundRect(cx, cy, cw, ch, r)
      ctx.strokeStyle = Qt.rgba(root.pal.fg.r, root.pal.fg.g, root.pal.fg.b, 0.08)
      ctx.lineWidth = 1
      ctx.stroke()
      ctx.restore()

      // Tab kiri (menempel tepi kiri kartu)
      const tabH = 32
      const leftW = 142
      ctx.fillStyle = root.bgColor
      ctx.beginPath()
      ctx.moveTo(cx, cy)
      ctx.lineTo(cx + leftW, cy)
      ctx.lineTo(cx + leftW, cy + tabH - 16)
      ctx.quadraticCurveTo(cx + leftW, cy + tabH, cx + leftW - 16, cy + tabH)
      ctx.lineTo(cx, cy + tabH)
      ctx.closePath()
      ctx.fill()

      // Tab kanan (menempel tepi kanan kartu)
      const rightW = 148
      ctx.beginPath()
      ctx.moveTo(cx + cw, cy)
      ctx.lineTo(cx + cw - rightW, cy)
      ctx.lineTo(cx + cw - rightW, cy + tabH - 16)
      ctx.quadraticCurveTo(cx + cw - rightW, cy + tabH, cx + cw - rightW + 16, cy + tabH)
      ctx.lineTo(cx + cw, cy + tabH)
      ctx.closePath()
      ctx.fill()

      // Tab tengah (rounded bawah kiri-kanan)
      const centerW = Math.min(340, Math.round(w * 0.14) + 160)
      const midX = w / 2 - centerW / 2
      ctx.beginPath()
      ctx.moveTo(midX, cy)
      ctx.lineTo(midX + centerW, cy)
      ctx.lineTo(midX + centerW, cy + tabH - 16)
      ctx.quadraticCurveTo(midX + centerW, cy + tabH, midX + centerW - 16, cy + tabH)
      ctx.lineTo(midX + 16, cy + tabH)
      ctx.quadraticCurveTo(midX, cy + tabH, midX, cy + tabH - 16)
      ctx.closePath()
      ctx.fill()
    }
  }
}
