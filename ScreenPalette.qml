import QtQuick

// Palet per layar; fallback ke Theme global sampai palet monitor siap
QtObject {
  id: pal

  property string screenName: ""
  readonly property var colors: (Theme.monitorPalettes ?? {})[pal.screenName] ?? null

  property color bg: colors?.bg ?? Theme.bg
  property color card: colors?.card ?? Theme.card
  property color accent: colors?.accent ?? Theme.accent
  property color fg: colors?.fg ?? Theme.fg
  property color dim: colors?.dim ?? Theme.dim

  readonly property int barHeight: Theme.barHeight
  readonly property int corner: Theme.corner
  readonly property bool luaConfig: Theme.luaConfig
  readonly property bool autoThemeSchedule: Theme.autoThemeSchedule
  readonly property string matugenMode: Theme.matugenMode
  readonly property string matugenType: Theme.matugenType
  readonly property bool autoWallpaperPalette: Theme.autoWallpaperPalette

  function refreshPalette() { Theme.refreshPalette() }
  function setAutoThemeSchedule(enabled) { Theme.setAutoThemeSchedule(enabled) }

  Behavior on bg { ColorAnimation { duration: 250 } }
  Behavior on card { ColorAnimation { duration: 250 } }
  Behavior on accent { ColorAnimation { duration: 250 } }
  Behavior on fg { ColorAnimation { duration: 250 } }
  Behavior on dim { ColorAnimation { duration: 250 } }
}
