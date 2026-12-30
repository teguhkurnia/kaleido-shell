pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: bus

  signal launcherToggleRequested()
  signal clipboardToggleRequested()
  signal emojiToggleRequested()
  signal powerToggleRequested()
  signal lockRequested()

  // Target IPC untuk keybinding Hyprland: qs ipc call ui launcher|clipboard|emoji|power|lock
  IpcHandler {
    target: "ui"

    function launcher(): void { bus.launcherToggleRequested() }
    function clipboard(): void { bus.clipboardToggleRequested() }
    function emoji(): void { bus.emojiToggleRequested() }
    function power(): void { bus.powerToggleRequested() }
    function lock(): void { bus.lockRequested() }
  }
}
