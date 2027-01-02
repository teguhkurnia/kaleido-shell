pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: bus

  signal launcherToggleRequested()
  signal clipboardToggleRequested()
  signal emojiToggleRequested()
  signal windowsToggleRequested()
  signal powerToggleRequested()
  signal lockRequested()
  signal settingsToggleRequested()
  signal keybindingsToggleRequested()
  signal calendarSyncRequested()

  // Target IPC untuk keybinding Hyprland: qs ipc call ui launcher|clipboard|emoji|power|lock|settings|keybindings
  IpcHandler {
    target: "ui"

    function launcher(): void { bus.launcherToggleRequested() }
    function clipboard(): void { bus.clipboardToggleRequested() }
    function emoji(): void { bus.emojiToggleRequested() }
    function windows(): void { bus.windowsToggleRequested() }
    function power(): void { bus.powerToggleRequested() }
    function lock(): void { bus.lockRequested() }
    function settings(): void { bus.settingsToggleRequested() }
    function keybindings(): void { bus.keybindingsToggleRequested() }
    function calendar(): void { bus.calendarSyncRequested() }
  }
}
