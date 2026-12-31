import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "../services"

// Latar layout minimal: bar convex ala minflair (bridge atas + flare tab kiri/center/kanan)
PanelWindow {
  id: root
  property var pal: Theme
  property color bgColor: pal.bg

  readonly property bool ready: Settings.layoutMode === "minimal"
  readonly property int tabH: Theme.minimalTabHeight
  readonly property int bezel: Theme.minimalTopBezel
  readonly property int flareW: Theme.minimalFlareWidth
  readonly property int flareH: Theme.minimalFlareHeight
  readonly property int radius: Theme.minimalBottomRadius
  readonly property int frameBezel: Theme.minimalTopBezel
  readonly property int frameRadius: Theme.minimalTabHeight
  readonly property int leftW: Theme.minimalLeftWidth
  readonly property int centerW: Math.min(Theme.minimalCenterWidth, width - leftW - Theme.minimalRightWidth)
  readonly property int rightW: Theme.minimalRightWidth
  readonly property int centerX: Math.round((width - centerW) / 2)

  visible: ready
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusiveZone: -1
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.namespace: "kaleido-backdrop"
  mask: Region {}

  // Port ConvexFrameBezel: outer gelap minus lubang desktop rounded (padding kiri/kanan/bawah)
  function framePath(W, H, b, r) {
    if (W <= 0 || H <= 0) return ""
    const inX = b
    const inY = 0
    const inW = W - 2 * b
    const inH = H - b
    const k = r * 0.552285
    let p = `M 0 0 L ${W} 0 L ${W} ${H} L 0 ${H} Z `
    p += `M ${inX} ${inY + r} `
    p += `L ${inX} ${inY + inH - r} `
    p += `C ${inX} ${inY + inH - r + k}, ${inX + r - k} ${inY + inH}, ${inX + r} ${inY + inH} `
    p += `L ${inX + inW - r} ${inY + inH} `
    p += `C ${inX + inW - r + k} ${inY + inH}, ${inX + inW} ${inY + inH - r + k}, ${inX + inW} ${inY + inH - r} `
    p += `L ${inX + inW} ${inY + r} `
    p += `C ${inX + inW} ${inY + r - k}, ${inX + inW - r + k} ${inY}, ${inX + inW - r} ${inY} `
    p += `L ${inX + r} ${inY} `
    p += `C ${inX + r - k} ${inY}, ${inX} ${inY + r - k}, ${inX} ${inY + r} Z`
    return p
  }

  function convexPath(w, h, lW, cX, cW, rW) {
    if (w <= 0 || h <= 0) return ""
    const bh = h
    const tb = root.bezel
    const fw = root.flareW
    const fh = root.flareH
    const br = root.radius
    const cbr = root.radius
    const cH = h
    let p = `M 0 0 `
    // 1. Tab kiri dari tepi kiri + flare menuju bridge
    p += `L 0 ${bh} `
    p += `L ${lW - fw - br} ${bh} `
    p += `C ${lW - fw - br * 0.45} ${bh}, ${lW - fw} ${bh - br * 0.45}, ${lW - fw} ${bh - br} `
    if (bh - br > fh + tb) p += `L ${lW - fw} ${fh + tb} `
    p += `C ${lW - fw} ${fh * 0.45 + tb}, ${lW - fw * 0.55} ${tb}, ${lW} ${tb} `
    // 2. Bridge ke center
    p += `L ${cX} ${tb} `
    // 3. Flare masuk notch center
    p += `C ${cX + fw * 0.55} ${tb}, ${cX + fw} ${fh * 0.45 + tb}, ${cX + fw} ${fh + tb} `
    if (cH - cbr > fh + tb) p += `L ${cX + fw} ${cH - cbr} `
    p += `C ${cX + fw} ${cH - cbr * 0.45}, ${cX + fw + cbr * 0.45} ${cH}, ${cX + fw + cbr} ${cH} `
    // 4. Bawah center
    p += `L ${cX + cW - fw - cbr} ${cH} `
    p += `C ${cX + cW - fw - cbr * 0.45} ${cH}, ${cX + cW - fw} ${cH - cbr * 0.45}, ${cX + cW - fw} ${cH - cbr} `
    if (cH - cbr > fh + tb) p += `L ${cX + cW - fw} ${fh + tb} `
    p += `C ${cX + cW - fw} ${fh * 0.45 + tb}, ${cX + cW - fw * 0.55} ${tb}, ${cX + cW} ${tb} `
    // 5. Bridge ke tab kanan
    const rX = w - rW
    p += `L ${rX} ${tb} `
    // 6. Flare masuk tab kanan
    p += `C ${rX + fw * 0.55} ${tb}, ${rX + fw} ${fh * 0.45 + tb}, ${rX + fw} ${fh + tb} `
    if (bh - br > fh + tb) p += `L ${rX + fw} ${bh - br} `
    p += `C ${rX + fw} ${bh - br * 0.45}, ${rX + fw + br * 0.45} ${bh}, ${rX + fw + br} ${bh} `
    // 7. Tab kanan sampai tepi kanan
    p += `L ${w} ${bh} `
    p += `L ${w} 0 `
    p += `Z`
    return p
  }

  Shape {
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: root.tabH
    preferredRendererType: Shape.CurveRenderer
    layer.enabled: false

    ShapePath {
      strokeWidth: 0
      fillColor: root.bgColor
      PathSvg {
        path: root.convexPath(root.width, root.tabH, root.leftW, root.centerX, root.centerW, root.rightW)
      }
    }
  }

  Shape {
    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: root.tabH; bottom: parent.bottom }
    preferredRendererType: Shape.CurveRenderer
    layer.enabled: false

    ShapePath {
      strokeWidth: 0
      fillColor: root.bgColor
      fillRule: ShapePath.OddEvenFill
      PathSvg {
        path: root.framePath(root.width, root.height - root.tabH, root.frameBezel, root.frameRadius)
      }
    }
  }
}
