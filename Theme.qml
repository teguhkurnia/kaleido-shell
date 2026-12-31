pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
  id: theme

  // true kalau memakai hyprland.lua, false kalau hyprland.conf
  readonly property bool luaConfig: true

  // Sinkronisasi warna otomatis dari wallpaper (awww + matugen)
  // matugen juga menulis tema kitty/btop/rofi/hyprland/starship lewat ~/.config/matugen/config.toml
  property bool autoWallpaperPalette: true
  readonly property bool autoThemeSchedule: Settings.themeAutoSchedule
  property string matugenMode: "dark"
  property string matugenType: "scheme-tonal-spot"
  property string lastSourceKey: ""

  // Warna default (dipakai sebelum matugen selesai / jika awww tidak aktif)
  property color bg: "#17131c"
  property color card: "#282230"
  property color accent: "#c9b6f2"
  property color fg: "#ebe6f0"
  property color dim: "#6f6678"

  Behavior on bg { ColorAnimation { duration: 250 } }
  Behavior on card { ColorAnimation { duration: 250 } }
  Behavior on accent { ColorAnimation { duration: 250 } }
  Behavior on fg { ColorAnimation { duration: 250 } }
  Behavior on dim { ColorAnimation { duration: 250 } }

  readonly property int barHeight: 40
  readonly property int corner: 18

  function pickColor(colors, token, fallback) {
    const entry = colors?.[token]
    const modeObj = entry?.[theme.matugenMode] ?? entry?.default
    return modeObj?.color ?? fallback
  }

  function hexToRgb(value) {
    const s = String(value).replace(/^#/, "")
    const rgb = s.slice(-6)
    const n = parseInt(rgb, 16)
    if (rgb.length !== 6 || isNaN(n)) return null
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255]
  }

  function channelHex(v) {
    const h = v.toString(16)
    return h.length < 2 ? "0" + h : h
  }

  function mixColor(a, b, weight) {
    const ca = hexToRgb(a)
    const cb = hexToRgb(b)
    if (!ca || !cb) return a
    let out = "#"
    for (let i = 0; i < 3; i++) {
      out += channelHex(Math.round(ca[i] + (cb[i] - ca[i]) * weight))
    }
    return out
  }

  function applyPalette(jsonText) {
    try {
      const data = JSON.parse(jsonText)
      const c = data?.colors
      if (!c) return
      const surface = pickColor(c, "surface", pickColor(c, "background", theme.bg))
      const card = pickColor(c, "surface_container_high", theme.card)
      const accent = pickColor(c, "primary", theme.accent)
      const fg = pickColor(c, "on_surface", theme.fg)
      const dim = pickColor(c, "outline", theme.dim)
      const src = pickColor(c, "source_color", accent)
      // Permukaan M3 hampir netral; campur dengan warna sumber agar nuansa wallpaper terlihat
      theme.bg = mixColor(surface, src, 0.20)
      theme.card = mixColor(card, src, 0.22)
      theme.accent = accent
      theme.fg = mixColor(fg, src, 0.08)
      theme.dim = mixColor(dim, src, 0.16)
    } catch (e) {
      // Abaikan output tidak valid agar warna sebelumnya tetap aman
    }
  }

  function refreshPalette() {
    theme.lastSourceKey = ""
    if (!awwwQuery.running && !matugenProc.running) awwwQuery.running = true
  }

  // Jadwal tema: terang 06:00-17:59, gelap 18:00-05:59
  function applyScheduledTheme() {
    if (!theme.autoThemeSchedule) return
    const hour = new Date().getHours()
    const lightStart = Settings.themeLightStart
    const darkStart = Settings.themeDarkStart
    const day = lightStart <= darkStart
      ? (hour >= lightStart && hour < darkStart)
      : (hour >= lightStart || hour < darkStart)
    const target = day ? "light" : "dark"
    if (theme.matugenMode === target) return
    theme.matugenMode = target
    theme.refreshPalette()
  }

  function setAutoThemeSchedule(enabled) {
    Settings.setThemeSchedule(enabled)
    if (enabled) theme.applyScheduledTheme()
  }

  function updateFromAwww(jsonText) {
    try {
      const data = JSON.parse(jsonText)
      let displaying = null
      for (const ns of Object.keys(data)) {
        const outputs = data[ns]
        if (Array.isArray(outputs) && outputs.length > 0 && outputs[0]?.displaying) {
          displaying = outputs[0].displaying
          break
        }
      }
      if (!displaying) return

      if (displaying.image) {
        const key = "image:" + displaying.image
        if (key === theme.lastSourceKey) return
        theme.lastSourceKey = key
        matugenProc.exec([
          "matugen", "image", displaying.image,
          "-j", "hex",
          "-m", theme.matugenMode,
          "-t", theme.matugenType,
          "--source-color-index", "0"
        ])
      } else if (displaying.color) {
        const raw = String(displaying.color).replace(/^#/, "").slice(0, 6)
        if (!/^[0-9a-fA-F]{6}$/.test(raw)) return
        const hex = "#" + raw
        const key = "color:" + hex
        if (key === theme.lastSourceKey) return
        theme.lastSourceKey = key
        matugenProc.exec([
          "matugen", "color", "hex", hex,
          "-j", "hex",
          "-m", theme.matugenMode,
          "-t", theme.matugenType,
          "--source-color-index", "0"
        ])
      }
    } catch (e) {
      // Abaikan jika awww-daemon belum berjalan
    }
  }

  Process {
    id: awwwQuery
    command: ["awww", "query", "--json"]
    stdout: StdioCollector {
      onStreamFinished: theme.updateFromAwww(text.trim())
    }
  }

  Process {
    id: matugenProc
    stdout: StdioCollector {
      onStreamFinished: theme.applyPalette(text.trim())
    }
    onExited: (exitCode, exitStatus) => {
      // Terapkan lagi warna border Hyprland hasil template matugen
      if (exitCode === 0) Quickshell.execDetached(["hyprctl", "reload"])
    }
  }

  Timer {
    interval: 60000
    running: theme.autoThemeSchedule
    repeat: true
    triggeredOnStart: true
    onTriggered: theme.applyScheduledTheme()
  }

  Timer {
    interval: 2000
    running: theme.autoWallpaperPalette
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!awwwQuery.running && !matugenProc.running) {
        awwwQuery.running = true
      }
    }
  }
}
