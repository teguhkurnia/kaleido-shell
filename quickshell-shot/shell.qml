//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./shot"

// ============================================================================
// QuickShell-Shot — standalone shell entry point.
// Run with: quickshell -p ~/.config/quickshell/quickshell-shot/shell.qml
// Control via: quickshell ipc -p ~/.config/quickshell/quickshell-shot/shell.qml call shot open region
// ============================================================================
ShellRoot {
    id: root

    ShotStudio {
        id: studio
    }

    IpcHandler {
        target: "shot"

        function open(mode: string): string {
            studio.open(mode)
            return String(mode || "region")
        }
        function region(): void { studio.openRegion() }
        function window(): void { studio.openWindow() }
        function screen(): void { studio.openFull() }
        function picker(): void { studio.openPicker() }
        function qr(): void { studio.openQr() }
        function close(): void { studio.close() }
        function toggle(): void { studio.toggle() }
        function closeAllPins(): void { studio.closeAllPins() }
        function status(): string {
            return JSON.stringify({
                shown: studio.shown,
                hasBinary: studio.hasBinary,
                binary: studio.backend.binary,
                pinned: studio.pins.pins.length,
                mode: studio.overlay.mode
            })
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "shot-region"
        description: "Screenshot: region"
        onPressed: studio.openRegion()
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "shot-screen"
        description: "Screenshot: full screen"
        onPressed: studio.openFull()
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "shot-picker"
        description: "Screenshot: color picker"
        onPressed: studio.openPicker()
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "shot-qr"
        description: "Screenshot: QR scanner"
        onPressed: studio.openQr()
    }
}
