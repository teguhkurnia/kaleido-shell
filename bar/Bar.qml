import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../services"
import "../components"
import "../panels"
import "../windows"

PanelWindow {
  id: bar
  property var pal: Theme
  property bool settingsOpen: false
  property string settingsPage: "appearance"
  property bool launcherOpen: false
  property string launcherMode: "apps"
  property bool keybindingsOpen: false
  readonly property bool portrait: screen.height > screen.width
  readonly property bool secondary: screen !== Quickshell.screens[0]
  readonly property bool minimal: Settings.layoutMode === "minimal"
  readonly property int minimalHeight: Theme.minimalTabHeight

  function openControlCenter(tab) {
    controlCenter.openTab(tab ?? "utama")
  }

  function openNotchControlCenter() {
    if (!bar.minimal) return
    controlCenter.openNotchModal()
  }

  function setNotchHover(hovered) {
    if (!bar.minimal) return
    controlCenter.setNotchHover(hovered)
  }

  function openSettingsWindow(page) {
    bar.settingsPage = page || "appearance"
    if (!bar.settingsOpen) {
      bar.settingsOpen = true
    } else if (settingsLoader.item) {
      settingsLoader.item.showPage(bar.settingsPage)
    }
  }

  function closeSettingsWindow() {
    if (settingsLoader.item) settingsLoader.item.close()
    bar.settingsOpen = false
  }

  function toggleSettingsWindow(page) {
    if (bar.settingsOpen) bar.closeSettingsWindow()
    else bar.openSettingsWindow(page)
  }

  function isFocusedScreen() {
    const focused = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
    return (bar.screen?.name ?? "") === focused
  }

  function applyLauncherMode() {
    const item = launcherLoader.item
    if (!item) return
    switch (bar.launcherMode) {
    case "clipboard": item.openClipboard(); break
    case "emoji": item.openEmoji(); break
    case "windows": item.openWindows(); break
    default: item.openApps(); break
    }
  }

  function openLauncher(mode) {
    bar.launcherMode = mode || "apps"
    if (!bar.launcherOpen) bar.launcherOpen = true
    else bar.applyLauncherMode()
  }

  function closeLauncher() {
    if (launcherLoader.item) launcherLoader.item.close()
    else bar.launcherOpen = false
  }

  function toggleLauncher(mode) {
    const m = mode || "apps"
    if (bar.launcherOpen && bar.launcherMode === m) bar.closeLauncher()
    else bar.openLauncher(m)
  }

  function toggleKeybindings() {
    bar.keybindingsOpen = !bar.keybindingsOpen
  }

  Connections {
    target: Ipc
    function onSettingsToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleSettingsWindow("appearance")
    }
    function onLauncherToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleLauncher("apps")
    }
    function onClipboardToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleLauncher("clipboard")
    }
    function onEmojiToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleLauncher("emoji")
    }
    function onWindowsToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleLauncher("windows")
    }
    function onKeybindingsToggleRequested() {
      if (!bar.isFocusedScreen()) return
      bar.toggleKeybindings()
    }
  }

  Loader {
    id: minimalBackdropLoader
    active: bar.minimal
    sourceComponent: MinimalBackdrop { screen: bar.screen; pal: bar.pal }
  }

  Loader {
    id: minimalFrameLoader
    active: bar.minimal
    sourceComponent: MinimalFrame { screen: bar.screen; pal: bar.pal }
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
    onSettingsRequested: bar.toggleSettingsWindow("appearance")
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

  Loader {
    id: statusLoader
    active: !bar.minimal
    anchors { right: parent.right; rightMargin: 10; top: parent.top }
    width: item ? item.implicitWidth : 0
    height: bar.pal.barHeight
    sourceComponent: StatusArea {
      barWindow: bar
      pal: bar.pal
      compact: bar.portrait || bar.secondary
      secondary: bar.secondary
      height: bar.pal.barHeight
    }
  }

  ControlCenter {
    id: controlCenter
    barWindow: bar
    pal: bar.pal
    x: bar.minimal ? Theme.minimalSidePadding : 10
    y: 5
  }

  Loader {
    id: settingsLoader
    active: bar.settingsOpen
    sourceComponent: SettingsWindow {
      barWindow: bar
      pal: bar.pal
      open: true
      onDismissRequested: bar.settingsOpen = false
    }
    onLoaded: if (item) item.showPage(bar.settingsPage)
  }

  Loader {
    id: keybindingsLoader
    active: bar.keybindingsOpen
    sourceComponent: KeybindingsOverlay {
      barWindow: bar
      pal: bar.pal
      open: true
      onDismissRequested: bar.keybindingsOpen = false
    }
  }

  Loader {
    id: launcherLoader
    active: bar.launcherOpen
    sourceComponent: Launcher {
      screen: bar.screen
      pal: bar.pal
      onDismissRequested: Qt.callLater(function() {
        if (!launcherLoader.item || !launcherLoader.item.open) bar.launcherOpen = false
      })
    }
    onLoaded: bar.applyLauncherMode()
  }
}
