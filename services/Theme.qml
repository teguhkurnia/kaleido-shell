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

  // Palet per monitor: nama layar -> { bg, card, accent, fg, dim } (warna hex)
  property var monitorPalettes: ({})
  property var monitorKeys: ({})
  property var paletteQueue: []
  property var activeJob: null
  property string globalMonitor: ""
  property string paletteOutput: ""

  signal paletteReloaded()

  readonly property int barHeight: 40
  readonly property int corner: 18
  readonly property int minimalTabHeight: 40
  readonly property int minimalTopBezel: 8
  readonly property int minimalFlareWidth: 18
  readonly property int minimalFlareHeight: 16
  readonly property int minimalBottomRadius: 16
  readonly property int minimalSidePadding: 20
  readonly property int minimalLeftWidth: 180
  readonly property int minimalCenterWidth: 340
  readonly property int minimalRightWidth: 180

  // Motion tokens gaya Caelestia/Material 3 Expressive
  readonly property var motionDurations: ({
    small: 200,
    normal: 400,
    large: 600,
    extraLarge: 1000,
    fastSpatial: 350,
    defaultSpatial: 500,
    slowSpatial: 650,
    fastEffects: 150,
    defaultEffects: 200,
    slowEffects: 300
  })
  readonly property var motionCurves: ({
    emphasized: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1],
    emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1],
    emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1],
    standard: [0.2, 0, 0, 1, 1, 1],
    standardAccel: [0.3, 0, 1, 1, 1, 1],
    standardDecel: [0, 0, 0, 1, 1, 1],
    fastSpatial: [0.42, 1.67, 0.21, 0.9, 1, 1],
    defaultSpatial: [0.38, 1.21, 0.22, 1, 1, 1],
    slowSpatial: [0.39, 1.29, 0.35, 0.98, 1, 1],
    fastEffects: [0.31, 0.94, 0.34, 1, 1, 1],
    defaultEffects: [0.34, 0.8, 0.34, 1, 1, 1],
    slowEffects: [0.34, 0.88, 0.34, 1, 1, 1]
  })

  function motionDuration(name) {
    return theme.motionDurations[String(name)] ?? theme.motionDurations.normal
  }

  function motionCurve(name) {
    return theme.motionCurves[String(name)] ?? theme.motionCurves.standard
  }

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

  function paletteFromJson(jsonText, fallback) {
    const base = fallback ?? {
      bg: String(theme.bg),
      card: String(theme.card),
      accent: String(theme.accent),
      fg: String(theme.fg),
      dim: String(theme.dim)
    }
    try {
      const data = JSON.parse(jsonText)
      const c = data?.colors
      if (!c) return base
      const surface = pickColor(c, "surface", pickColor(c, "background", base.bg))
      const card = pickColor(c, "surface_container_high", base.card)
      const accent = pickColor(c, "primary", base.accent)
      const fg = pickColor(c, "on_surface", base.fg)
      const dim = pickColor(c, "outline", base.dim)
      const src = pickColor(c, "source_color", accent)
      // Permukaan M3 hampir netral; campur dengan warna sumber agar nuansa wallpaper terlihat
      return {
        bg: mixColor(surface, src, 0.20),
        card: mixColor(card, src, 0.22),
        accent: accent,
        fg: mixColor(fg, src, 0.08),
        dim: mixColor(dim, src, 0.16)
      }
    } catch (e) {
      // Abaikan output tidak valid agar warna sebelumnya tetap aman
      return base
    }
  }

  function applyPalette(jsonText) {
    const pal = theme.paletteFromJson(jsonText, null)
    theme.applyPaletteObject(pal)
  }

  function applyPaletteObject(pal) {
    if (!pal) return
    theme.bg = pal.bg
    theme.card = pal.card
    theme.accent = pal.accent
    theme.fg = pal.fg
    theme.dim = pal.dim
  }

  function setMonitorPalette(name, pal) {
    if (!name || !pal) return
    const next = Object.assign({}, theme.monitorPalettes ?? {})
    next[String(name)] = pal
    theme.monitorPalettes = next
  }

  function paletteFor(screenName) {
    const map = theme.monitorPalettes ?? {}
    if (screenName && map[screenName]) return map[screenName]
    return null
  }

  // Cari palet dari komponen induk terdekat (fallback ke palet global Theme)
  function resolvePalette(item) {
    let p = item
    let guard = 0
    while (p && guard < 100) {
      const candidate = p.pal
      if (candidate && candidate.bg !== undefined && candidate.fg !== undefined) return candidate
      p = p.parent
      guard += 1
    }
    return theme
  }

  function sourceFromDisplaying(displaying) {
    if (displaying?.image) {
      return { kind: "image", value: String(displaying.image), key: "image:" + String(displaying.image) }
    }
    if (displaying?.color) {
      const raw = String(displaying.color).replace(/^#/, "").slice(0, 6)
      if (!/^[0-9a-fA-F]{6}$/.test(raw)) return null
      const hex = "#" + raw
      return { kind: "color", value: hex, key: "color:" + hex }
    }
    return null
  }

  function startNextPaletteJob() {
    if (paletteProc.running) return
    const queue = (theme.paletteQueue ?? []).slice()
    if (queue.length === 0) {
      theme.activeJob = null
      return
    }
    const job = queue.shift()
    theme.paletteQueue = queue
    theme.activeJob = job
    theme.paletteOutput = ""
    const args = job.kind === "image"
      ? ["matugen", "image", job.value, "-j", "hex"]
      : ["matugen", "color", "hex", job.value, "-j", "hex"]
    args.push("-m", theme.matugenMode, "-t", theme.matugenType, "--source-color-index", "0")
    // Hanya palet monitor utama yang menulis template global; monitor lain dry-run.
    if (!job.global) args.push("--dry-run")
    paletteProc.exec(args)
  }

  function handlePaletteOutput(text) {
    const job = theme.activeJob
    if (!job || String(text ?? "").trim() === "") return
    const keys = theme.monitorKeys ?? {}
    if (String(keys[job.name] ?? "") !== job.key) return
    const current = (theme.monitorPalettes ?? {})[job.name] ?? null
    const pal = theme.paletteFromJson(text, current)
    if (job.global) {
      theme.applyPaletteObject(pal)
      theme.lastSourceKey = job.key
    }
    theme.setMonitorPalette(job.name, pal)
  }

  function refreshPalette() {
    theme.lastSourceKey = ""
    theme.monitorKeys = ({})
    theme.paletteQueue = []
    if (!awwwQuery.running && !paletteProc.running) awwwQuery.running = true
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
      const outputs = []
      for (const ns of Object.keys(data)) {
        const list = data[ns]
        if (!Array.isArray(list)) continue
        for (const o of list) {
          if (o?.name && o?.displaying) outputs.push(o)
        }
      }
      if (outputs.length === 0) return

      const primaryName = String(Quickshell.screens?.[0]?.name ?? "")
      const globalOutput = outputs.find(o => o.name === primaryName) ?? outputs[0]
      const globalName = String(globalOutput.name)
      const globalChanged = theme.globalMonitor !== globalName
      theme.globalMonitor = globalName

      const keys = Object.assign({}, theme.monitorKeys ?? {})
      const jobs = []
      for (const o of outputs) {
        const src = theme.sourceFromDisplaying(o.displaying)
        if (!src) continue
        const name = String(o.name)
        const isGlobal = name === globalName
        const changed = String(keys[name] ?? "") !== src.key
        if (!changed && !(isGlobal && globalChanged)) continue
        keys[name] = src.key
        jobs.push({
          name: name,
          key: src.key,
          kind: src.kind,
          value: src.value,
          global: isGlobal
        })
      }
      theme.monitorKeys = keys
      if (jobs.length === 0) return
      theme.paletteQueue = (theme.paletteQueue ?? []).concat(jobs)
      theme.startNextPaletteJob()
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
    id: paletteProc
    stdout: StdioCollector {
      onStreamFinished: theme.paletteOutput = text
    }
    onExited: (exitCode, exitStatus) => {
      const job = theme.activeJob
      if (job) theme.handlePaletteOutput(theme.paletteOutput)
      // Terapkan lagi warna border Hyprland hasil template matugen untuk monitor utama
      if (job?.global && exitCode === 0) {
        Quickshell.execDetached(["hyprctl", "reload"])
        theme.paletteReloaded()
      }
      theme.activeJob = null
      theme.paletteOutput = ""
      theme.startNextPaletteJob()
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
      if (!awwwQuery.running && !paletteProc.running) {
        awwwQuery.running = true
      }
    }
  }
}
