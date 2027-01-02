import QtQuick
import Quickshell

// ============================================================================
// ShotStudio — public facade that wires the screenshot overlay, pin manager
// and toast together. Drop-in usage:
//
//   import "./shot"
//   ShotStudio { id: shot; theme.accent: "#ff79c6"; i18n.language: "uk" }
//   shot.open("region") // region | window | screen | picker | qr
// ============================================================================
Item {
    id: studio

    property ShotTheme theme: ShotTheme {}
    property ShotI18n i18n: ShotI18n {}
    property ShotBackend backend: ShotBackend {}

    readonly property alias overlay: shotOverlay
    readonly property alias pins: pinOverlay
    readonly property alias toast: toastWin
    readonly property bool shown: shotOverlay.shown
    readonly property bool hasBinary: backend.binary.length > 0
    readonly property bool pinned: pinOverlay.pins.length > 0

    visible: false
    width: 0
    height: 0

    function open(mode) { shotOverlay.open(mode) }
    function openRegion() { shotOverlay.open("region") }
    function openWindow() { shotOverlay.open("window") }
    function openFull() { shotOverlay.open("screen") }
    function openPicker() { shotOverlay.open("picker") }
    function openQr() { shotOverlay.open("qr") }
    function close() { shotOverlay.close() }
    function toggle() {
        if (shotOverlay.shown)
            shotOverlay.close()
        else
            shotOverlay.open("region")
    }
    function closeAllPins() { pinOverlay.clearPins() }
    function addPin(imagePath, logicalW, logicalH, x, y) {
        pinOverlay.addPin(imagePath, logicalW, logicalH, x, y)
    }

    ShotOverlay {
        id: shotOverlay
        theme: studio.theme
        i18n: studio.i18n
        backend: studio.backend

        onExported: function(info) {
            if (!info)
                return
            if (info.action === "pin" && String(info.pinPath || "").length > 0)
                pinOverlay.addPin(info.pinPath, info.logicalW, info.logicalH, info.selX, info.selY)
            toastWin.showShot(info)
        }
        onColorPicked: function(hex, formatted) {
            toastWin.showColor(hex, formatted)
        }
        onQrCopied: function(payload) {
            toastWin.showMessage("󰐲", studio.i18n.t("shot.qr_copied"), String(payload || ""))
        }
        onOcrFinished: function(ok, text, error) {
            if (ok) {
                const preview = text.length > 90 ? text.slice(0, 90) + "…" : text
                toastWin.showMessage("󰈭", studio.i18n.t("shot.toast_ocr_copied"), preview)
            } else {
                toastWin.showMessage("󰅚", studio.i18n.t("shot.toast_ocr_error"), String(error || ""))
            }
        }
    }

    ShotPinOverlay {
        id: pinOverlay
        theme: studio.theme
        i18n: studio.i18n
        backend: studio.backend
        suspended: shotOverlay.shown

        onToastRequested: function(icon, title, subtitle) {
            toastWin.showMessage(icon, title, subtitle)
        }
        onShotSaved: function(info) {
            toastWin.showShot(info)
        }
    }

    ShotToast {
        id: toastWin
        theme: studio.theme
        i18n: studio.i18n
        backend: studio.backend

        onPinRequested: function(imagePath, logicalW, logicalH) {
            pinOverlay.addPin(imagePath, logicalW, logicalH, -1, -1)
        }
    }
}
