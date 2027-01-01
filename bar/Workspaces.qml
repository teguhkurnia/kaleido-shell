import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../services"
import "../components"

Pill {
  property int firstWs: 1
  id: pill

  readonly property int activeIndex: {
    const values = Hyprland.workspaces?.values ?? []
    for (let i = 0; i < 10; i++) {
      const wsId = pill.firstWs + i
      const ws = values.find(w => w?.id === wsId)
      if (ws?.active) return i
    }
    return -1
  }

  // Background active yang meluncur antar-slot workspace
  background: Component {
    Item {
      width: pill.width
      height: pill.height

      Rectangle {
        width: 24
        height: 24
        radius: 12
        y: (pill.height - height) / 2
        visible: pill.activeIndex >= 0
        color: pill.pal.accent
        x: 12 + Math.max(0, pill.activeIndex) * (24 + 6)
        Behavior on x {
          NumberAnimation {
            duration: Theme.motionDuration("fastSpatial")
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.motionCurve("defaultSpatial")
          }
        }
      }
    }
  }

  Repeater {
    model: 10

    Rectangle {
      required property int index
      readonly property int wsId: pill.firstWs + index
      readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
      readonly property var win: ws?.toplevels.values[0] ?? null
      readonly property string appId: win?.wayland?.appId ?? ""

      anchors.verticalCenter: parent.verticalCenter
      width: 24; height: 24; radius: 12
      color: "transparent"

      IconImage {
        anchors.centerIn: parent
        implicitSize: 16
        visible: parent.appId !== ""
        source: visible ? Quickshell.iconPath(
          DesktopEntries.heuristicLookup(parent.appId)?.icon ?? parent.appId,
          "application-x-executable") : ""
      }
      Rectangle {
        anchors.centerIn: parent
        visible: parent.appId === ""
        width: 6; height: 6; radius: 3
        color: parent.ws?.active ? pal.bg : pal.dim
      }
      MouseArea {
        anchors.fill: parent
        onClicked: Hyprland.dispatch(pal.luaConfig
          ? `hl.dsp.focus({ workspace = ${parent.wsId} })`
          : `workspace ${parent.wsId}`)
      }
    }
  }
}
