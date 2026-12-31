import QtQuick

// ============================================================================
// ShotTheme — autonomous palette for QuickShell-Shot.
// Defaults follow Catppuccin Mocha; every visual token can be overridden
// externally through the ShotStudio `theme` grouped property, e.g.
//   ShotStudio { theme.accent: "#ff79c6"; theme.radius: 10 }
// ============================================================================
QtObject {
    id: root

    // Primary overrides (documented public surface)
    property color accent: "#89b4fa"
    property color surface: "#313244"
    property color background: "#1e1e2e"
    property color text: "#cdd6f4"
    property color border: "#45475a"
    property int radius: 12

    // Secondary tokens with sane defaults
    property color accentRed: "#f38ba8"
    property color textSub: "#a6adc8"
    property color textMuted: "#6c7086"
    property string fontUi: "Open Sans"
    property string fontMono: "JetBrainsMono Nerd Font"

    function _mix(c1, c2, t) {
        var a = Qt.color(c1)
        var b = Qt.color(c2)
        return Qt.rgba(
            a.r + (b.r - a.r) * t,
            a.g + (b.g - a.g) * t,
            a.b + (b.b - a.b) * t,
            1
        )
    }

    function _contrastText(c) {
        var col = Qt.color(c)
        var lum = 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b
        return lum > 0.62 ? "#11111b" : "#ffffff"
    }

    // Derived tokens (react automatically to the primary overrides above)
    readonly property color accentHover: _mix(accent, "#ffffff", 0.35)
    readonly property color bgSurface: surface
    readonly property color mixBgSurfMid: _mix(background, surface, 0.35)
    readonly property color glassPopupSolid: Qt.rgba(mixBgSurfMid.r, mixBgSurfMid.g, mixBgSurfMid.b, 0.94)
    readonly property color glassBorder: Qt.rgba(border.r, border.g, border.b, 0.55)
    readonly property color softBorder: Qt.rgba(border.r, border.g, border.b, 0.25)
    readonly property color textDark: _contrastText(accent)
    readonly property int radiusSm: Math.max(2, radius - 4)
    readonly property int radiusMd: radius
}
