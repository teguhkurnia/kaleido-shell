import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "../services"

// Frame bezel layout minimal (ConvexFrameBezel): padding kiri/kanan/bawah 8 px
PanelWindow {
  id: root
  property var pal: Theme
  property color bgColor: pal.bg

  readonly property bool ready: Settings.layoutMode === "minimal"
  readonly property int tabH: Theme.minimalTabHeight
  readonly property int bezel: Theme.minimalTopBezel
  readonly property int innerRadius: Theme.minimalTabHeight

  visible: ready
  color: "transparent"
  anchors { top: true; bottom: true; left: true; right: true }
  exclusiveZone: -1
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.namespace: "kaleido-frame"
  mask: Region {}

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

  Shape {
    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: root.tabH; bottom: parent.bottom }
    preferredRendererType: Shape.CurveRenderer
    layer.enabled: false

    ShapePath {
      strokeWidth: 0
      fillColor: root.bgColor
      fillRule: ShapePath.OddEvenFill
      PathSvg {
        path: root.framePath(root.width, root.height - root.tabH, root.bezel, root.innerRadius)
      }
    }
  }
}
