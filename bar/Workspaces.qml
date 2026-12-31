import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import "../components"

Pill {
  property int firstWs: 1
  id: pill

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
      color: ws?.active ? pal.accent : "transparent"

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
