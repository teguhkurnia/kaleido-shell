import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// ============================================================================
// ShotToast — тост (4 с) після знімка, збереження, піпетки або QR-копіювання.
// Показує мініатюру, читабельний шлях (~/) і кнопки «Відкрити папку» / «Копіювати» / «Закріпити».
// ============================================================================
PanelWindow {
    id: toastWin

    property ShotTheme theme: ShotTheme {}
    property ShotI18n i18n: ShotI18n {}
    property ShotBackend backend: ShotBackend {}

    signal pinRequested(string imagePath, int logicalW, int logicalH)
    signal saveRequested(string sourcePath)

    property bool shown: false
    property string mode: "shot" // "shot" | "color" | "message"
    property string titleText: ""
    property string subtitleText: ""
    property string thumbPath: ""
    property string savedPath: ""
    property string pinPath: ""
    property int logicalW: 0
    property int logicalH: 0
    property string colorHex: ""
    property string iconGlyph: "󰄀"

    visible: toastWin.shown
    color: "transparent"

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    anchors {
        top: true
        right: true
    }

    margins {
        top: 16
        right: 16
    }

    implicitWidth: 420
    implicitHeight: Math.max(58, mainCol.implicitHeight + 20)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "qsua-shot-toast"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function _shortPath(p) {
        var s = String(p || "")
        if (s.length === 0) return ""
        var home = Quickshell.env("HOME") || ""
        if (home.length > 0 && s.indexOf(home + "/") === 0)
            return "~" + s.substring(home.length)
        return s
    }

    function showShot(info) {
        if (!info) return
        if (info.action === "error") {
            var failedOp = String(info.op || info.failedAction || "").trim().toLowerCase()
            var copyFailed = failedOp === "copy" || failedOp === "copy_and_save"
            var errTitle = copyFailed
                ? toastWin.i18n.t("shot.toast_error_copy")
                : toastWin.i18n.t("shot.toast_error_save")
            toastWin.showMessage("󰅚", errTitle, String(info.error || ""))
            return
        }
        toastWin.mode = "shot"
        var action = String(info.action || "copy")
        var dims = (info.physW && info.physH) ? (info.physW + "×" + info.physH) : ""
        var saved = String(info.savedPath || "")

        if (action === "save")
            toastWin.titleText = toastWin.i18n.t("shot.toast_saved")
        else if (action === "copy_and_save")
            toastWin.titleText = toastWin.i18n.t("shot.toast_copied_saved")
        else if (action === "pin")
            toastWin.titleText = toastWin.i18n.t("shot.toast_pinned")
        else
            toastWin.titleText = toastWin.i18n.t("shot.toast_copied")

        toastWin.savedPath = saved
        toastWin.pinPath = String(info.pinPath || "")
        toastWin.thumbPath = String(info.thumbPath || saved || info.pinPath || "")
        toastWin.subtitleText = saved.length > 0 ? toastWin._shortPath(saved) : dims
        toastWin.logicalW = Number(info.logicalW || 320)
        toastWin.logicalH = Number(info.logicalH || 200)
        toastWin.colorHex = ""
        toastWin.shown = true
        hideTimer.restart()
    }

    function showColor(hex, formattedValue) {
        toastWin.mode = "color"
        toastWin.colorHex = String(hex || "#89B4FA")
        toastWin.titleText = String(formattedValue || hex)
        toastWin.subtitleText = toastWin.i18n.t("shot.toast_color_copied")
        toastWin.thumbPath = ""
        toastWin.savedPath = ""
        toastWin.pinPath = ""
        toastWin.shown = true
        hideTimer.restart()
    }

    function showMessage(icon, title, subtitle) {
        toastWin.mode = "message"
        toastWin.iconGlyph = String(icon || "󰄀")
        toastWin.titleText = String(title || "")
        toastWin.subtitleText = String(subtitle || "")
        toastWin.thumbPath = ""
        toastWin.savedPath = ""
        toastWin.pinPath = ""
        toastWin.colorHex = ""
        toastWin.shown = true
        hideTimer.restart()
    }

    function hide() {
        hideTimer.stop()
        toastWin.shown = false
        toastWin.thumbPath = ""
    }

    Timer {
        id: hideTimer
        interval: 4200
        repeat: false
        onTriggered: {
            if (!toastHover.hovered)
                toastWin.hide()
            else
                restart()
        }
    }

    Rectangle {
        id: toastCard
        anchors.fill: parent
        radius: toastWin.theme.radiusMd
        color: toastWin.theme.glassPopupSolid
        border.width: 1
        border.color: toastWin.theme.glassBorder

        HoverHandler {
            id: toastHover
            onHoveredChanged: {
                if (hovered) hideTimer.stop()
                else hideTimer.restart()
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: toastWin.hide()
        }

        ColumnLayout {
            id: mainCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Мініатюра знімка
                Rectangle {
                    visible: toastWin.mode === "shot" && toastWin.thumbPath.length > 0
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 38
                    radius: 6
                    color: toastWin.theme.bgSurface
                    border.width: 1
                    border.color: toastWin.theme.softBorder
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: toastWin.shown && toastWin.thumbPath.length > 0
                            ? ("file://" + toastWin.thumbPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        sourceSize.width: 112
                        sourceSize.height: 76
                    }
                }

                // Кольоровий кружок піпетки
                Rectangle {
                    visible: toastWin.mode === "color"
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: toastWin.colorHex.length > 0 ? toastWin.colorHex : toastWin.theme.accent
                    border.width: 2
                    border.color: toastWin.theme.glassBorder
                }

                // Іконка повідомлення
                Text {
                    visible: toastWin.mode === "message"
                    text: toastWin.iconGlyph
                    color: toastWin.theme.accent
                    font.family: toastWin.theme.fontMono
                    font.pixelSize: 18
                    Layout.alignment: Qt.AlignVCenter
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        Layout.minimumWidth: 0
                        text: toastWin.titleText
                        color: toastWin.theme.text
                        font.family: toastWin.mode === "color" ? toastWin.theme.fontMono : toastWin.theme.fontUi
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    Text {
                        id: subtitleTxt
                        visible: toastWin.subtitleText.length > 0
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        Layout.minimumWidth: 0
                        text: toastWin.subtitleText
                        color: toastWin.theme.textSub
                        font.family: toastWin.savedPath.length > 0 ? toastWin.theme.fontMono : toastWin.theme.fontUi
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        clip: true
                    }
                }
            }

            // Кнопки дій для збереженого/знятого скріншота
            RowLayout {
                visible: toastWin.mode === "shot" && (toastWin.savedPath.length > 0 || toastWin.thumbPath.length > 0)
                Layout.fillWidth: true
                spacing: 6

                // Відкрити папку (FileManager1.ShowItems через search.reveal)
                Rectangle {
                    visible: toastWin.savedPath.length > 0
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: openFolderTxt.implicitWidth + 14
                    radius: 6
                    color: openFolderMa.containsMouse
                        ? Qt.rgba(toastWin.theme.accent.r, toastWin.theme.accent.g, toastWin.theme.accent.b, 0.24)
                        : Qt.rgba(toastWin.theme.bgSurface.r, toastWin.theme.bgSurface.g, toastWin.theme.bgSurface.b, 0.75)
                    border.width: 1
                    border.color: openFolderMa.containsMouse ? toastWin.theme.accent : toastWin.theme.softBorder

                    Text {
                        id: openFolderTxt
                        anchors.centerIn: parent
                        text: "󰉋 " + toastWin.i18n.t("shot.action_open_folder")
                        color: toastWin.theme.text
                        font.family: toastWin.theme.fontUi
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: openFolderMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (toastWin.backend)
                                toastWin.backend.reveal(toastWin.savedPath)
                            toastWin.hide()
                        }
                    }
                }

                // Копіювати
                Rectangle {
                    visible: toastWin.savedPath.length > 0 || toastWin.thumbPath.length > 0
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: copyBtnTxt.implicitWidth + 14
                    radius: 6
                    color: copyBtnMa.containsMouse
                        ? Qt.rgba(toastWin.theme.accent.r, toastWin.theme.accent.g, toastWin.theme.accent.b, 0.22)
                        : Qt.rgba(toastWin.theme.bgSurface.r, toastWin.theme.bgSurface.g, toastWin.theme.bgSurface.b, 0.75)
                    border.width: 1
                    border.color: copyBtnMa.containsMouse ? toastWin.theme.accent : toastWin.theme.softBorder

                    Text {
                        id: copyBtnTxt
                        anchors.centerIn: parent
                        text: "󰆏 " + toastWin.i18n.t("shot.action_copy")
                        color: toastWin.theme.text
                        font.family: toastWin.theme.fontUi
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: copyBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var p = toastWin.savedPath || toastWin.thumbPath
                            if (p.length > 0 && toastWin.backend)
                                toastWin.backend.copyImage(p)
                            toastWin.hide()
                        }
                    }
                }

                // Закріпити
                Rectangle {
                    visible: toastWin.pinPath === "" && toastWin.thumbPath.length > 0
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: pinBtnTxt.implicitWidth + 14
                    radius: 6
                    color: pinBtnMa.containsMouse
                        ? Qt.rgba(toastWin.theme.accent.r, toastWin.theme.accent.g, toastWin.theme.accent.b, 0.22)
                        : Qt.rgba(toastWin.theme.bgSurface.r, toastWin.theme.bgSurface.g, toastWin.theme.bgSurface.b, 0.75)
                    border.width: 1
                    border.color: pinBtnMa.containsMouse ? toastWin.theme.accent : toastWin.theme.softBorder

                    Text {
                        id: pinBtnTxt
                        anchors.centerIn: parent
                        text: toastWin.i18n.t("shot.action_pin")
                        color: toastWin.theme.text
                        font.family: toastWin.theme.fontUi
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: pinBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var p = toastWin.savedPath || toastWin.thumbPath
                            if (p.length > 0)
                                toastWin.pinRequested(p, toastWin.logicalW, toastWin.logicalH)
                            toastWin.hide()
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
