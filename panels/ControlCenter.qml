import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "../services"
import "../components"

Rectangle {
  id: hub
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow
  property bool open: false
  property string tab: "utama"
  property var results: []
  property string source: Settings.wallpaperSource
  property string activeSource: ""
  property bool restartAfterLoad: false
  // Cache hasil pencarian berbasis waktu (10 menit) agar hemat kuota API
  readonly property int cacheTtlMs: 10 * 60 * 1000
  property var cache: ({})
  property string pendingCacheKey: ""
  property string sort: Settings.wallpaperSort
  property string monitor: Settings.wallpaperMonitor
  property string orientation: Settings.wallpaperOrientation
  property string wallpaperMenu: ""
  property bool showMoreMenu: false
  readonly property var orientationOptions: [
    { label: "All", value: "all" },
    { label: "Landscape", value: "landscape" },
    { label: "Portrait", value: "portrait" }
  ]
  readonly property var slideshowOptions: [
    { label: "Off", value: "off", minutes: 0 },
    { label: "5 minutes", value: "5", minutes: 5 },
    { label: "15 minutes", value: "15", minutes: 15 },
    { label: "60 minutes", value: "60", minutes: 60 }
  ]
  readonly property string orientationLabel: hub.orientation === "all" ? "All" : (hub.orientation === "landscape" ? "Landscape" : "Portrait")
  readonly property string slideshowLabel: !LocalWallpapers.slideshowEnabled ? "Off" : (LocalWallpapers.slideshowMinutes + " minutes")
  readonly property string appearanceLabel: hub.schemeLabel(pal.matugenType) + " • " + (pal.matugenMode === "dark" ? "Dark" : "Light")
  property bool colorPickerAvailable: false
  property bool shotAvailable: false
  property var powerProfiles: []
  property string powerProfile: ""
  property int brightnessPercent: 0
  property bool brightnessAvailable: false
  readonly property bool micMuted: !!(Pipewire.defaultAudioSource?.audio?.muted)
  readonly property var wifiDevice: (Networking.devices.values ?? []).find(d => d?.type === DeviceType.Wifi) ?? null
  readonly property bool hasWifi: hub.wifiDevice !== null
  readonly property var wifiCurrent: (hub.wifiDevice?.networks?.values ?? []).find(n => n?.connected) ?? null
  readonly property string wifiSubtitle: !hub.hasWifi
    ? "Unavailable"
    : (!Networking.wifiEnabled ? "Off" : String(hub.wifiCurrent?.name ?? "Not connected"))
  readonly property var btAdapter: Bluetooth.defaultAdapter ?? null
  readonly property bool hasBluetooth: hub.btAdapter !== null
  readonly property string btSubtitle: !hub.hasBluetooth
    ? "Unavailable"
    : (hub.btAdapter.enabled ? "On" : "Off")
  readonly property var quickTiles: [
    { id: "silent", label: "Silent", icon: "notifications" },
    { id: "muted", label: "Mic off", icon: "mic" },
    { id: "night", label: "Night", icon: "dark_mode" },
    { id: "awake", label: "Keep awake", icon: "coffee" },
    { id: "power", label: "Balanced", icon: "balance" },
    { id: "shot", label: "Capture", icon: "photo_camera" },
    { id: "record", label: "Record", icon: "radio_button_checked" },
    { id: "color", label: "Color", icon: "edit" },
    { id: "clips", label: "Clip", icon: "content_paste" },
    { id: "shuffle", label: "Shuffle", icon: "shuffle" }
  ]
  readonly property var modeTiles: quickTiles.slice(0, 5)
  readonly property var actionTiles: quickTiles.slice(5)
  readonly property bool compactTiles: !!hub.barWindow.portrait && !hub.notchOpen
  readonly property int tileColumns: hub.compactTiles ? 3 : 5
  readonly property var monitorChoices: ["all"].concat((Quickshell.screens ?? []).map(s => s.name))
  property string apiKey: ""
  property string notifSearch: ""
  property string notifApp: ""
  readonly property var notifApps: {
    const set = {}
    for (const r of (Notifier.history ?? []).concat(Notifier.persistedOnly ?? [])) {
      const a = String(r?.appName ?? "").trim()
      if (a !== "") set[a] = (set[a] ?? 0) + 1
    }
    return Object.keys(set).sort().map(name => ({ name: name, count: set[name] }))
  }
  function notifMatches(r) {
    const app = String(r?.appName ?? "")
    if (hub.notifApp !== "" && app !== hub.notifApp) return false
    const q = hub.notifSearch.trim().toLowerCase()
    if (q === "") return true
    return (app + " " + String(r?.summary ?? "") + " " + String(r?.body ?? "")).toLowerCase().indexOf(q) !== -1
  }
  readonly property var notifHistoryFiltered: (Notifier.history ?? []).filter(r => hub.notifMatches(r))
  readonly property var notifPersistedFiltered: (Notifier.persistedOnly ?? []).filter(r => hub.notifMatches(r))
  property bool loading: false
  property bool modalLoaded: false
  property bool notchOpen: false
  property bool notchHovering: false
  property bool notchPanelHovered: false
  property string queryText: ""
  property string notice: ""
  property string applyingId: ""
  property string appliedId: ""

  onOpenChanged: {
    if (open) modalLoaded = true
    if (!open) return
    if (!brightnessReadProc.running) brightnessReadProc.running = true
    if (!powerGetProc.running) powerGetProc.running = true
    if (!powerListProc.running) powerListProc.running = true
    Weather.refresh()
  }

  // API key Alpha Coders dibaca dari file di luar repo (mode 600)
  FileView {
    id: apiKeyFile
    path: (Quickshell.env("HOME") ?? "") + "/.config/alphacoders.key"
    watchChanges: true
    onLoaded: {
      hub.apiKey = text().trim()
      if (hub.apiKey !== "" && hub.notice === "Alpha Coders API key not set" && hub.tab === "wallpaper")
        hub.search(hub.queryText)
    }
  }

  readonly property var modes: [
    { label: "Dark", value: "dark", icon: "dark_mode" },
    { label: "Light", value: "light", icon: "light_mode" }
  ]
  readonly property var schemes: [
    { label: "Tonal Spot", value: "scheme-tonal-spot" },
    { label: "Content", value: "scheme-content" },
    { label: "Expressive", value: "scheme-expressive" },
    { label: "Fidelity", value: "scheme-fidelity" },
    { label: "Fruit Salad", value: "scheme-fruit-salad" },
    { label: "Monochrome", value: "scheme-monochrome" },
    { label: "Neutral", value: "scheme-neutral" },
    { label: "Rainbow", value: "scheme-rainbow" }
  ]
  readonly property var sorts: [
    { label: "Top", value: "top" },
    { label: "Newest", value: "new" },
    { label: "Random", value: "random" }
  ]
  readonly property var sources: [
    { label: "Local", value: "local" },
    { label: "Wallhaven", value: "wallhaven" },
    { label: "Alpha Coders", value: "alphacoders" }
  ]
  readonly property var tabs: [
    { label: "Home", value: "utama", icon: "home", tip: "Home — quick controls & notifications" }
  ]
  readonly property string tabTitle: "Home"
  readonly property var sinkAudio: Pipewire.defaultAudioSink?.audio ?? null
  readonly property var sourceAudio: Pipewire.defaultAudioSource?.audio ?? null
  readonly property int volumePercent: Math.round((hub.sinkAudio?.volume ?? 0) * 100)
  readonly property int sourcePercent: Math.round((hub.sourceAudio?.volume ?? 0) * 100)
  readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
  readonly property int batteryPercent: Math.round((UPower.displayDevice.percentage ?? 0) * 100)
  readonly property int toggleCount: (hub.hasWifi ? 1 : 0) + (hub.hasBluetooth ? 1 : 0)
  readonly property var weekdayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  readonly property string clockDateText: {
    const d = ccClock.date
    return hub.weekdayNames[d.getDay()] + ", " + d.getDate() + " " + hub.monthNames[d.getMonth()] + " " + d.getFullYear()
  }
  readonly property string clockDateShort: {
    const d = ccClock.date
    return hub.weekdayNames[d.getDay()] + ", " + d.getDate() + " " + hub.monthNames[d.getMonth()]
  }
  readonly property var weatherLines: {
    const raw = String(Weather.text ?? "").trim()
    const m = raw.match(/^(.*?):\s*(.*?)\s*(-?\d+)°C\s*\(feels\s*(-?\d+)°C\)$/i)
    if (m) {
      const cond = m[2].replace(/\s+shower$/i, "").replace(/^Light rain$/i, "Light rain")
        .replace(/^Light rain shower$/i, "Light rain").replace(/^Moderate rain$/i, "Moderate rain")
        .replace(/^Heavy rain$/i, "Heavy rain").replace(/^Overcast$/i, "Overcast")
        .replace(/^Partly cloudy$/i, "Partly cloudy").replace(/^Cloudy$/i, "Cloudy")
        .replace(/^Sunny$/i, "Sunny").replace(/^Clear$/i, "Clear")
      return {
        locationTemp: m[1] + " • " + m[3] + "°",
        condition: cond + ", feels " + m[4] + "°"
      }
    }
    return {
      locationTemp: raw !== "" ? raw : (Weather.loading ? "Loading weather..." : "Weather unavailable"),
      condition: ""
    }
  }
  readonly property string statusText: hub.loading
    ? "Loading wallpapers..."
    : (hub.notice !== "" ? hub.notice : (hub.results.length > 0 ? hub.results.length + " results • click an image to apply" : ""))

  SystemClock { id: ccClock; precision: SystemClock.Minutes }

  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

  function syncMonitors() {
    Settings.ensureMonitors((Quickshell.screens ?? []).map(s => s.name))
  }

  Connections {
    target: Settings
    function onLoadedChanged() { if (Settings.loaded) hub.syncMonitors() }
  }

  Component.onCompleted: {
    if (hub.open) hub.modalLoaded = true
    if (Settings.loaded) hub.syncMonitors()
    colorProbeProc.running = true
    shotProbeProc.running = true
    powerGetProc.running = true
    powerListProc.running = true
    brightnessReadProc.running = true
  }

  function pickColor() {
    if (!hub.colorPickerAvailable || colorProc.running) return
    hub.notice = ""
    colorProc.running = true
  }

  function copyColor(hex) {
    if (!hex) return
    Quickshell.execDetached(["wl-copy", String(hex)])
    hub.notice = "Color copied: " + hex
  }

  function setMonitor(value) {
    hub.monitor = String(value)
    Settings.setWallpaperMonitor(hub.monitor)
  }

  function setOrientation(value) {
    if (hub.orientation === value) return
    hub.orientation = String(value)
    Settings.setWallpaperOrientation(hub.orientation)
    hub.search(hub.queryText)
  }

  function schemeLabel(value) {
    const map = {
      "tonal-spot": "Tonal Spot",
      "content": "Content",
      "expressive": "Expressive",
      "fidelity": "Fidelity",
      "fruit-salad": "Fruit Salad",
      "monochrome": "Monochrome",
      "neutral": "Neutral",
      "rainbow": "Rainbow"
    }
    const key = String(value ?? "").replace("scheme-", "")
    return map[key] ?? (key !== "" ? key : "-")
  }

  function monitorIcon(name) {
    if (name === "all") return ""
    const s = (Quickshell.screens ?? []).find(x => x.name === name)
    if (!s) return "desktop_windows"
    return s.height > s.width ? "smartphone" : "desktop_windows"
  }

  function isAppliedItem(item) {
    if (!item) return false
    if (hub.appliedId === item.id) return true
    const walls = Settings.monitorWallpapers ?? {}
    const vals = hub.monitor === "all" ? Object.values(walls) : [walls[hub.monitor]]
    return vals.some(v => v && (v === item.path || String(v).indexOf(String(item.id)) !== -1))
  }

  function orientationMatches(item) {
    if (hub.orientation === "all") return true
    let w = Number(item?.width ?? 0)
    let h = Number(item?.height ?? 0)
    if ((!w || !h) && item?.resolution) {
      const m = String(item.resolution).match(/(\d+)\s*[x×]\s*(\d+)/i)
      if (m) { w = Number(m[1]); h = Number(m[2]) }
    }
    if (!w || !h) return true
    return hub.orientation === "landscape" ? w >= h : h > w
  }

  function selectTab(value) {
    hub.wallpaperMenu = ""
    hub.showMoreMenu = false
    hub.notice = ""
    hub.tab = "utama"
  }

  function cycleTab(delta) {}

  function setVolumeFromX(x, width) {
    if (!hub.sinkAudio || width <= 0) return
    hub.sinkAudio.volume = Math.max(0, Math.min(1, x / width))
  }

  Timer {
    id: notchCloseTimer
    interval: 280
    repeat: false
    onTriggered: {
      if (hub.open && hub.notchOpen && !hub.notchHovering && !hub.notchPanelHovered)
        hub.closeModal()
    }
  }

  function openNotchModal() {
    if (hub.open) {
      if (hub.notchOpen) {
        hub.notchHovering = true
        hub.notchPanelHovered = true
        notchCloseTimer.stop()
      }
      return
    }
    hub.notchOpen = true
    hub.notchHovering = true
    hub.notchPanelHovered = true
    notchCloseTimer.stop()
    hub.open = true
    hub.tab = "utama"
    hub.notice = ""
    hub.wallpaperMenu = ""
    hub.showMoreMenu = false
  }

  function setNotchHover(hovered) {
    if (!hub.open || !hub.notchOpen) return
    hub.notchHovering = !!hovered
    if (hub.notchHovering || hub.notchPanelHovered) notchCloseTimer.stop()
    else notchCloseTimer.restart()
  }

  function scheduleNotchClose() {
    if (!hub.open || !hub.notchOpen) return
    if (hub.notchHovering || hub.notchPanelHovered) notchCloseTimer.stop()
    else notchCloseTimer.restart()
  }

  function setNotchPanelHover(hovered) {
    hub.notchPanelHovered = !!hovered
    if (hub.notchPanelHovered) notchCloseTimer.stop()
    else scheduleNotchClose()
  }

  function openModal() {
    hub.notchOpen = false
    hub.notchHovering = false
    hub.notchPanelHovered = false
    notchCloseTimer.stop()
    hub.open = true
    hub.tab = "utama"
    hub.notice = ""
    hub.wallpaperMenu = ""
    hub.showMoreMenu = false
  }

  function openTab(value) {
    hub.notchOpen = false
    hub.notchHovering = false
    hub.notchPanelHovered = false
    notchCloseTimer.stop()
    hub.open = true
    hub.tab = "utama"
    hub.notice = ""
    hub.wallpaperMenu = ""
    hub.showMoreMenu = false
  }

  function openWallpaperTab() {
    hub.tab = "wallpaper"
    hub.notice = ""
    hub.wallpaperMenu = ""
    hub.showMoreMenu = false
    if (hub.source !== "local" && hub.apiKey === "") apiKeyFile.reload()
    if (hub.source === "local") {
      if ((LocalWallpapers.items ?? []).length === 0) LocalWallpapers.scan()
      hub.buildLocalResults(hub.queryText)
    } else if (hub.results.length === 0 && !searchProc.running) {
      hub.search(hub.queryText)
    }
  }

  function closeModal() {
    notchCloseTimer.stop()
    hub.notchHovering = false
    hub.notchPanelHovered = false
    hub.notchOpen = false
    hub.open = false
  }

  function setSource(src) {
    if (hub.source === src) return
    hub.source = src
    Settings.setWallpaperSource(src)
    hub.results = []
    hub.notice = ""
    if (searchProc.running) hub.restartAfterLoad = true
    else hub.search(hub.queryText)
  }

  function storeCache(key, notice) {
    if (!key) return
    const c = hub.cache
    c[key] = { ts: Date.now(), results: hub.results, notice: notice ?? "" }
    const now = Date.now()
    for (const k of Object.keys(c)) {
      if (now - c[k].ts >= hub.cacheTtlMs) delete c[k]
    }
    hub.cache = c
  }

  function search(text, force) {
    if (hub.source === "local") {
      hub.activeSource = "local"
      hub.loading = false
      hub.pendingCacheKey = ""
      if ((LocalWallpapers.items ?? []).length === 0) LocalWallpapers.scan()
      hub.buildLocalResults(text)
      return
    }
    if (searchProc.running) return
    hub.notice = ""
    hub.restartAfterLoad = false
    const q = String(text ?? "").trim()
    const key = hub.source + "|" + hub.sort + "|" + hub.orientation + "|" + q.toLowerCase()

    if (!force) {
      const hit = hub.cache[key]
      if (hit && (Date.now() - hit.ts) < hub.cacheTtlMs) {
        hub.activeSource = hub.source
        hub.results = hit.results
        hub.notice = hit.notice ?? ""
        if (hub.source !== "local") LocalWallpapers.setOnlinePool(hit.results)
        hub.loading = false
        return
      }
    }

    hub.activeSource = hub.source
    hub.pendingCacheKey = key
    hub.loading = true

    if (hub.source === "wallhaven") {
      const sortW = hub.sort === "top" ? "toplist" : (hub.sort === "new" ? "date_added" : "random")
      const url = "https://wallhaven.cc/api/v1/search?categories=111&purity=100"
        + "&atleast=1920x1080&ratios=16x9&page=1&sorting=" + sortW
        + (q !== "" ? "&q=" + encodeURIComponent(q) : "")
      searchProc.exec(["curl", "-fsSL", "--max-time", "15", url])
      return
    }

    const token = String(hub.apiKey ?? "").trim()
    if (token === "") {
      hub.results = []
      hub.loading = false
      hub.notice = "Alpha Coders API key not set"
      return
    }
    const portrait = hub.orientation === "portrait"
    // Wallpaper potret diambil dari mobile.alphacoders (content_type mobile_wallpaper),
    // lanskap/semua tetap dari koleksi wallpaper desktop.
    const params = [
      "auth=" + encodeURIComponent(token),
      portrait ? "content_type=mobile_wallpaper" : "content_type=wallpaper",
      portrait ? "width=1080" : "width=1920",
      portrait ? "height=1920" : "height=1080",
      "operator=min",
      portrait ? "min_ratio=0.45" : "min_ratio=1.6",
      portrait ? "max_ratio=0.7" : "max_ratio=1.9",
      "page=1"
    ].join("&")
    const base = "https://api.alphacoders.com/4.0"
    const sortA = hub.sort === "top" ? "highest_rated" : (hub.sort === "new" ? "newest" : "random")
    let url
    if (q !== "") {
      const sort = sortA === "random" ? "newest" : sortA
      url = base + "/search?" + params + "&term=" + encodeURIComponent(q) + "&sort=" + sort
    } else if (sortA === "random") {
      url = base + "/random?" + params
    } else {
      url = base + "/contents?" + params + "&sort=" + sortA
    }
    searchProc.exec(["curl", "-sSL", "--max-time", "20", url])
  }

  function buildLocalResults(text) {
    hub.notice = ""
    let list = LocalWallpapers.filtered(text).filter(it => hub.orientationMatches(it))
    if (hub.sort === "top") {
      list.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0)
        || String(a.name).localeCompare(String(b.name)))
    } else if (hub.sort === "new") {
      list.sort((a, b) => (b.mtime ?? 0) - (a.mtime ?? 0))
    } else {
      list = list.slice().sort(() => Math.random() - 0.5)
    }
    hub.results = list
    if (list.length === 0 && !LocalWallpapers.loading) hub.notice = "No local wallpapers"
  }

  function toggleThemeSchedule() {
    Theme.setAutoThemeSchedule(!Theme.autoThemeSchedule)
  }

  Connections {
    target: LocalWallpapers
    function onItemsChanged() {
      if (hub.source === "local" && hub.tab === "wallpaper") hub.buildLocalResults(hub.queryText)
    }
    function onFavoritesChanged() {
      if (hub.source === "local" && hub.tab === "wallpaper") hub.buildLocalResults(hub.queryText)
    }
  }

  function handleSearch(text) {
    if (hub.activeSource !== hub.source) {
      hub.loading = false
      return
    }
    try {
      const data = JSON.parse(text)
      if (hub.activeSource === "wallhaven") {
        const items = Array.isArray(data?.data) ? data.data : []
        const mapped = items.map(it => ({
          id: String(it.id),
          path: it.path,
          thumb: it.thumbs?.large ?? it.thumbs?.original ?? it.thumbs?.small ?? "",
          resolution: it.resolution ?? "",
          width: Number(String(it.resolution ?? "").split("x")[0]) || 0,
          height: Number(String(it.resolution ?? "").split("x")[1]) || 0,
          source: "wallhaven"
        }))
        hub.results = mapped.filter(it => hub.orientationMatches(it))
        if (hub.sort === "top") {
          hub.results.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0))
        }
        LocalWallpapers.setOnlinePool(hub.results)
        if (hub.results.length === 0) hub.notice = "No results"
        hub.storeCache(hub.pendingCacheKey, hub.notice)
      } else {
        if (!data?.success) {
          hub.results = []
          const err = data?.error
          if (err === "invalid_auth") hub.notice = "Alpha Coders API key invalid"
          else if (err === "rate_limit") hub.notice = "Alpha Coders API limit reached"
          else hub.notice = "Failed to load wallpapers"
          hub.loading = false
          return
        }
        const items = Array.isArray(data?.contents) ? data.contents : []
        // Qt di mesin ini tidak punya decoder webp/mp4; lewati item yang tidak bisa ditampilkan
        const usable = items.filter(it => {
          const ft = String(it.file_type ?? "").toLowerCase()
          if (ft === "webp" || ft === "mp4" || ft === "gif") return false
          const t = String(it.thumb_350 ?? it.thumb_800 ?? it.thumb ?? it.thumb_1920 ?? "").toLowerCase()
          return !t.endsWith(".webp") && !t.endsWith(".mp4")
        })
        const mappedA = usable.map(it => ({
          id: String(it.content_id),
          path: it.src,
          thumb: it.thumb_350 ?? it.thumb_800 ?? it.thumb ?? it.thumb_1920 ?? "",
          resolution: (it.width ?? "?") + "x" + (it.height ?? "?"),
          width: Number(it.width) || 0,
          height: Number(it.height) || 0,
          source: "alphacoders"
        }))
        hub.results = mappedA.filter(it => hub.orientationMatches(it))
        if (hub.sort === "top") {
          hub.results.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0))
        }
        LocalWallpapers.setOnlinePool(hub.results)
        if (hub.results.length === 0) hub.notice = "No results"
        hub.storeCache(hub.pendingCacheKey, hub.notice)
      }
    } catch (e) {
      hub.results = []
      hub.notice = "Failed to load wallpapers"
    }
    hub.loading = false
  }

  function applyWallpaper(item) {
    if (applyProc.running || hub.applyingId !== "") return
    hub.notice = ""
    hub.applyingId = item.id
    if (item.source === "local") {
      LocalWallpapers.currentPath = item.path
      Settings.setMonitorWallpaper(hub.monitor, item.path)
      const args = ["awww", "img"]
      if (hub.monitor !== "all") args.push("-o", hub.monitor)
      args.push(item.path, "--transition-type", "grow", "--transition-duration", "0.5", "--transition-fps", "60")
      applyProc.exec(args)
      return
    }
    const ext = String(item.path).split(".").pop().toLowerCase() || "jpg"
    const prefix = item.source === "wallhaven" ? "wallhaven" : "alphacoders"
    const base = prefix + "-" + String(item.id) + "." + ext
    Settings.setMonitorWallpaper(hub.monitor, item.path)
    applyProc.exec([
      "sh", "-c",
      'dir="$HOME/.local/share/wallpapers/online"; mkdir -p "$dir" && ' +
      'curl -fsSL --max-time 90 -o "$dir/$1" "$2" && ' +
      'if [ "$3" = "all" ]; then awww img "$dir/$1" --transition-type grow --transition-duration 0.5 --transition-fps 60; ' +
      'else awww img -o "$3" "$dir/$1" --transition-type grow --transition-duration 0.5 --transition-fps 60; fi',
      "sh", base, item.path, hub.monitor
    ])
  }

  function setMode(mode) {
    if (Theme.matugenMode === mode) return
    Theme.matugenMode = mode
    Theme.refreshPalette()
  }

  function setSort(value) {
    if (hub.sort === value) return
    hub.sort = value
    Settings.setWallpaperSort(value)
  }

  function setScheme(type) {
    if (Theme.matugenType === type) return
    Theme.matugenType = type
    Theme.refreshPalette()
  }

  function toggleAuto() {
    Theme.autoWallpaperPalette = !Theme.autoWallpaperPalette
    if (Theme.autoWallpaperPalette) Theme.refreshPalette()
  }

  function clearCache() {
    hub.cache = {}
    hub.results = []
    hub.notice = "Cache cleared"
    LocalWallpapers.setOnlinePool([])
    cacheClearProc.exec(["sh", "-c", 'rm -rf "$HOME/.local/share/wallpapers/online"/* 2>/dev/null || true'])
  }

  function runQuick(cmd) {
    hub.closeModal()
    Quickshell.execDetached(cmd)
  }

  function openShot(mode) {
    hub.closeModal()
    const configHome = Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") ?? "") + "/.config")
    Quickshell.execDetached([
      "sh",
      configHome + "/quickshell/quickshell-shot/quickshell-shot-open.sh",
      String(mode ?? "region")
    ])
  }

  function tileLabel(tile) {
    if (!tile) return ""
    if (tile.id === "power")
      return hub.powerProfile === "performance" ? "Performance"
        : (hub.powerProfile === "power-saver" ? "Power saver" : "Balanced")
    return tile.label
  }

  function tileIcon(tile) {
    if (!tile) return "circle"
    switch (tile.id) {
    case "silent": return Notifier.dnd ? "notifications_off" : "notifications"
    case "muted": return hub.micMuted ? "mic_off" : "mic"
    case "night": return "dark_mode"
    case "power": return hub.powerProfile === "performance" ? "speed"
      : (hub.powerProfile === "power-saver" ? "eco" : "balance")
    case "record": return Recorder.recording ? "stop_circle" : "radio_button_checked"
    default: return tile.icon
    }
  }

  function tileActive(tile) {
    if (!tile) return false
    switch (tile.id) {
    case "silent": return Notifier.dnd
    case "muted": return hub.micMuted
    case "night": return NightLight.active
    case "awake": return IdleManager.inhibited
    case "record": return Recorder.recording
    case "color": return colorProc.running
    default: return false
    }
  }

  function tileEnabled(tile) {
    if (!tile) return false
    switch (tile.id) {
    case "night": return NightLight.available
    case "shot": return hub.shotAvailable
    case "record": return Recorder.available
    case "color": return hub.colorPickerAvailable
    case "power": return hub.powerProfiles.length > 1
    default: return true
    }
  }

  function tileTip(tile) {
    if (!tile) return ""
    const tips = {
      silent: "Silence notifications (Do Not Disturb)",
      muted: "Mute microphone",
      night: "Night light",
      awake: "Keep awake",
      power: "Power profile: " + (hub.powerProfile || "-"),
      shot: "Screenshot (QuickShell-Shot)",
      record: Recorder.recording ? "Stop screen recording" : "Start screen recording",
      color: "Pick color from screen",
      clips: "Clipboard picker",
      shuffle: "Switch to random wallpaper"
    }
    return tips[tile.id] ?? tile.label
  }

  function handleTile(tile) {
    if (!tile) return
    switch (tile.id) {
    case "silent": Notifier.toggleDnd(); break
    case "muted": {
      const a = Pipewire.defaultAudioSource?.audio
      if (a) a.muted = !a.muted
      break
    }
    case "night":
      if (NightLight.available) Settings.setNightLight(!Settings.nightLightEnabled, undefined, undefined)
      break
    case "awake": IdleManager.toggleInhibit(); break
    case "power": hub.cyclePowerProfile(); break
    case "shot": hub.openShot("region"); break
    case "record": if (Recorder.available) Recorder.toggleFull(); break
    case "color": hub.pickColor(); break
    case "clips": hub.runQuick(["qs", "ipc", "call", "ui", "clipboard"]); break
    case "shuffle": hub.closeModal(); LocalWallpapers.nextSlide(); break
    }
  }

  function cyclePowerProfile() {
    if (hub.powerProfiles.length < 2 || powerSetProc.running) return
    const i = hub.powerProfiles.indexOf(hub.powerProfile)
    const next = hub.powerProfiles[(i + 1) % hub.powerProfiles.length]
    powerSetProc.exec(["powerprofilesctl", "set", next])
  }

  function toggleWifi() {
    if (hub.hasWifi) Networking.wifiEnabled = !Networking.wifiEnabled
  }

  function toggleBluetooth() {
    if (hub.btAdapter) hub.btAdapter.enabled = !hub.btAdapter.enabled
  }

  function setBrightness(v) {
    if (!hub.brightnessAvailable) return
    hub.brightnessPercent = Math.round(Math.max(0, Math.min(1, v)) * 100)
    brightnessTimer.restart()
  }

  Process {
    id: searchProc
    stdout: StdioCollector {
      onStreamFinished: hub.handleSearch(text)
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0 && hub.loading) {
        hub.loading = false
        hub.results = []
        hub.notice = "Failed to load wallpapers"
      }
      if (hub.restartAfterLoad) {
        hub.restartAfterLoad = false
        searchProc.running = false
        hub.search(hub.queryText)
      }
    }
  }

  Process {
    id: applyProc
    onExited: (exitCode, exitStatus) => {
      if (hub.applyingId === "") return
      if (exitCode === 0) {
        hub.appliedId = hub.applyingId
        hub.notice = "Wallpaper applied"
      } else {
        hub.notice = "Failed to apply wallpaper"
      }
      hub.applyingId = ""
    }
  }

  Process {
    id: colorProbeProc
    command: ["sh", "-c", "command -v hyprpicker >/dev/null 2>&1 && echo yes || echo no"]
    stdout: StdioCollector {
      onStreamFinished: hub.colorPickerAvailable = text.trim() === "yes"
    }
  }

  Process {
    id: cacheClearProc
    onExited: (exitCode, exitStatus) => {}
  }

  Process {
    id: shotProbeProc
    command: ["sh", "-c", "ROOT=\"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/quickshell-shot\"; test -f \"$ROOT/shell.qml\" && test -f \"$ROOT/quickshell-shot-open.sh\" && test -x \"$ROOT/bin/qsua-shot\""]
    onExited: (exitCode, exitStatus) => {
      hub.shotAvailable = exitCode === 0
    }
  }

  Process {
    id: powerListProc
    command: ["powerprofilesctl", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        let cur = ""
        for (const raw of text.split("\n")) {
          const m = raw.match(/^\s*(\*)?\s*(performance|balanced|power-saver):/)
          if (!m) continue
          if (out.indexOf(m[2]) === -1) out.push(m[2])
          if (m[1]) cur = m[2]
        }
        hub.powerProfiles = out
        if (cur !== "") hub.powerProfile = cur
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) {
        hub.powerProfiles = []
        hub.powerProfile = ""
      }
    }
  }

  Process {
    id: powerGetProc
    command: ["powerprofilesctl", "get"]
    stdout: StdioCollector {
      onStreamFinished: {
        const p = text.trim()
        if (p !== "") hub.powerProfile = p
      }
    }
  }

  Process {
    id: powerSetProc
    onExited: (exitCode, exitStatus) => {
      powerGetProc.running = true
      powerListProc.running = true
    }
  }

  Process {
    id: brightnessReadProc
    command: ["brightnessctl", "-c", "backlight", "-m"]
    stdout: StdioCollector {
      onStreamFinished: {
        const parts = text.trim().split(",")
        if (parts.length >= 4 && parts[1] === "backlight") {
          const pct = parseInt(parts[3], 10)
          if (!isNaN(pct)) {
            hub.brightnessAvailable = true
            hub.brightnessPercent = Math.max(0, Math.min(100, pct))
            return
          }
        }
        hub.brightnessAvailable = false
        hub.brightnessPercent = 0
      }
    }
  }

  Process {
    id: brightnessSetProc
    onExited: (exitCode, exitStatus) => {
      brightnessReadProc.running = true
    }
  }

  Timer {
    id: brightnessTimer
    interval: 70
    repeat: false
    onTriggered: {
      if (hub.brightnessAvailable && !brightnessSetProc.running)
        brightnessSetProc.exec(["brightnessctl", "-c", "backlight", "set", String(hub.brightnessPercent) + "%"])
    }
  }

  Process {
    id: colorProc
    command: ["hyprpicker", "-l"]
    stdout: StdioCollector {
      onStreamFinished: {
        const m = text.trim().match(/#[0-9a-fA-F]{6}/)
        if (m) {
          const hex = m[0].toLowerCase()
          Settings.addColor(hex)
          hub.copyColor(hex)
        }
      }
    }
  }

  // Buka/tutup tab notifikasi dari IPC (keybinding) pada monitor fokus
  Connections {
    target: Notifier
    function onTogglePanelRequested() {
      const focused = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
      if ((hub.barWindow.screen?.name ?? "") !== focused) return
      if (hub.open && hub.tab === "utama") {
        hub.closeModal()
      } else {
        hub.open = true
        hub.notice = ""
        hub.tab = "utama"
      }
    }
  }

  width: 30
  height: 30
  radius: 15
  scale: hub.open ? 1.08 : (btnMouse.containsMouse ? 1.06 : 1)
  color: hub.open || btnMouse.containsMouse ? pal.accent : pal.card
  Behavior on scale { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
  Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }

  BarIcon {
    anchors.centerIn: parent
    text: "auto_awesome"
    color: hub.open || btnMouse.containsMouse ? pal.bg : pal.accent
  }

  MouseArea {
    id: btnMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: hub.open ? hub.closeModal() : hub.openModal()
  }

  // Modal samping 30% lebar layar, tinggi penuh di bawah topbar pada layer Overlay
  Loader {
    id: modalLoader
    active: hub.modalLoaded
    sourceComponent: PanelWindow {
      id: modal
      property bool shown: false
      property bool notchMode: false
      readonly property real notchBaseW: Math.min(Theme.minimalCenterWidth, Math.max(0, (hub.barWindow.width ?? 0) - Theme.minimalLeftWidth - Theme.minimalRightWidth))
      readonly property real notchBaseH: Theme.minimalTabHeight
      readonly property real notchExpandedW: Math.min(516, Math.max(340, (hub.barWindow.screen?.width ?? 0) - 64))
      readonly property real notchExpandedH: Math.min(620, Math.max(120, (hub.barWindow.screen?.height ?? 0) - 80))

      function notchPanelPath(w, h) {
        if (w <= 0 || h <= 0) return ""
        const tb = Theme.minimalTopBezel
        const fw = Theme.minimalFlareWidth
        const fh = Theme.minimalFlareHeight
        const r = Math.max(0, Math.min(22, h - tb - fh))
        const k = r * 0.552285
        const bodyL = Math.min(fw, w / 2)
        const bodyR = w - bodyL
        const bodyTop = Math.min(tb + fh, h)
        let p = `M 0 0 L ${w} 0 L ${w} ${tb} `
        p += `C ${w - fw * 0.55} ${tb}, ${w - fw} ${fh * 0.45 + tb}, ${w - fw} ${bodyTop} `
        p += `L ${bodyR} ${h - r} `
        p += `C ${bodyR} ${h - r + k}, ${bodyR - r + k} ${h}, ${bodyR - r} ${h} `
        p += `L ${bodyL + r} ${h} `
        p += `C ${bodyL + r - k} ${h}, ${bodyL} ${h - r + k}, ${bodyL} ${h - r} `
        p += `L ${bodyL} ${bodyTop} `
        p += `C ${bodyL} ${fh * 0.45 + tb}, ${fw * 0.55} ${tb}, 0 ${tb} `
        p += `Z`
        return p
      }
    screen: hub.barWindow.screen
    visible: shown
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: hub.open && !modal.notchMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1
    anchors { top: true; bottom: true; left: true; right: true }
    margins { top: modal.notchMode ? 0 : pal.barHeight }
    color: "transparent"

    function hiddenX() {
      return -(Math.max(400, Math.max(0, hub.barWindow.width ?? 0) * 0.30) + 24)
    }

    function showAnimated() {
      slideOut.stop()
      fadeOut.stop()
      slideIn.stop()
      fadeIn.stop()
      notchExpandW.stop()
      notchExpandH.stop()
      notchCollapseW.stop()
      notchCollapseH.stop()
      modal.notchMode = hub.notchOpen
      shown = true
      if (modal.notchMode) {
        panel.notchW = modal.notchBaseW
        panel.notchH = modal.notchBaseH
        backdrop.opacity = 1
        notchExpandW.restart()
        notchExpandH.restart()
      } else {
        panel.opacity = 1
        panel.scale = 1
        panel.slideX = hiddenX()
        backdrop.opacity = 0
        slideIn.restart()
        fadeIn.restart()
      }
    }

    function hideAnimated() {
      if (!shown) return
      slideIn.stop()
      fadeIn.stop()
      slideOut.stop()
      notchExpandW.stop()
      notchExpandH.stop()
      if (modal.notchMode) {
        notchCollapseW.restart()
        notchCollapseH.restart()
      } else {
        slideOut.restart()
        fadeOut.restart()
      }
    }

    Connections {
      target: hub
      function onOpenChanged() {
        if (hub.open) modal.showAnimated()
        else modal.hideAnimated()
      }
    }

    Component.onCompleted: if (hub.open) modal.showAnimated()

    onVisibleChanged: {
      if (visible && !modal.notchMode) backdrop.forceActiveFocus()
    }

    NumberAnimation {
      id: slideIn
      target: panel
      property: "slideX"
      from: modal.hiddenX()
      to: 12
      duration: Theme.motionDuration("normal")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("emphasized")
    }

    NumberAnimation {
      id: slideOut
      target: panel
      property: "slideX"
      to: modal.hiddenX()
      duration: Theme.motionDuration("small")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("standard")
      onFinished: if (!hub.open) modal.shown = false
    }

    NumberAnimation {
      id: notchExpandW
      target: panel
      property: "notchW"
      from: modal.notchBaseW
      to: modal.notchExpandedW
      duration: Theme.motionDuration("defaultSpatial")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("emphasized")
    }

    NumberAnimation {
      id: notchExpandH
      target: panel
      property: "notchH"
      from: modal.notchBaseH
      to: modal.notchExpandedH
      duration: Theme.motionDuration("defaultSpatial")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("emphasized")
    }

    NumberAnimation {
      id: notchCollapseW
      target: panel
      property: "notchW"
      to: modal.notchBaseW
      duration: Theme.motionDuration("fastSpatial")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("standard")
    }

    NumberAnimation {
      id: notchCollapseH
      target: panel
      property: "notchH"
      to: modal.notchBaseH
      duration: Theme.motionDuration("fastSpatial")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("standard")
      onFinished: if (!hub.open) modal.shown = false
    }

    NumberAnimation {
      id: fadeIn
      target: backdrop
      property: "opacity"
      to: 1
      duration: Theme.motionDuration("defaultEffects")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("defaultEffects")
    }

    NumberAnimation {
      id: fadeOut
      target: backdrop
      property: "opacity"
      to: 0
      duration: Theme.motionDuration("fastEffects")
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Theme.motionCurve("fastEffects")
    }

    Rectangle {
      id: backdrop
      property var pal: hub.pal
      anchors.fill: parent
      opacity: 0
      color: modal.notchMode ? "transparent" : Qt.rgba(0, 0, 0, 0.45)
      focus: true
      Keys.onEscapePressed: hub.closeModal()
      Keys.onLeftPressed: hub.cycleTab(-1)
      Keys.onRightPressed: hub.cycleTab(1)
      Keys.onTabPressed: hub.cycleTab(1)
      Keys.onBacktabPressed: hub.cycleTab(-1)

      MouseArea {
        anchors.fill: parent
        hoverEnabled: modal.notchMode
        onClicked: hub.closeModal()
        onPositionChanged: if (modal.notchMode) {
          const p = mapToItem(panel, mouse.x, mouse.y)
          hub.setNotchPanelHover(p.x >= 0 && p.y >= 0 && p.x <= panel.width && p.y <= panel.height)
        }
        onExited: if (modal.notchMode) hub.setNotchPanelHover(false)
      }

      // Sudut cekung kiri dan kanan bar digambar ulang di atas backdrop agar tidak ikut menggelap
      Repeater {
        model: modal.notchMode ? 0 : 2

        Canvas {
          required property int index
          readonly property color fillColor: pal.bg
          onFillColorChanged: requestPaint()
          x: index === 0 ? 0 : parent.width - width
          y: 0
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

      // Panel kiri (classic) / notch yang expand dari topbar (minimal)
      Rectangle {
        id: panel
        property real slideX: 12
        property real notchW: modal.notchBaseW
        property real notchH: modal.notchBaseH
        x: modal.notchMode ? Math.round((parent.width - width) / 2) : slideX
        y: modal.notchMode ? 0 : 10
        width: modal.notchMode ? notchW : (hub.barWindow.portrait ? Math.min(400, parent.width - 24) : parent.width * 0.30)
        height: modal.notchMode ? notchH : parent.height - 22
        radius: modal.notchMode ? 0 : 20
        clip: modal.notchMode
        transformOrigin: Item.Top
        color: modal.notchMode ? "transparent" : pal.bg
        border.width: modal.notchMode ? 0 : 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)

        // Bentuk notch expand: lekukan cekung kiri/kanan atas dipertahankan
        Shape {
          visible: modal.notchMode
          anchors.fill: parent
          preferredRendererType: Shape.CurveRenderer
          layer.enabled: false

          ShapePath {
            strokeWidth: 0
            fillColor: pal.bg
            PathSvg {
              path: modal.notchPanelPath(panel.width, panel.height)
            }
          }
        }

        MouseArea { anchors.fill: parent }

        HoverHandler {
          onHoveredChanged: if (modal.notchMode) hub.setNotchPanelHover(hovered)
        }

        // Tab segmented: hanya Utama yang tersisa
        Row {
          id: tabBar
          visible: false
          anchors { top: parent.top; left: parent.left; right: parent.right; topMargin: 14; leftMargin: 14; rightMargin: 14 }
          height: 0
          spacing: 6

          Repeater {
            model: hub.tabs

            Rectangle {
              id: tabBtn
              required property var modelData
              width: (tabBar.width - tabBar.spacing * (hub.tabs.length - 1)) / hub.tabs.length
              height: 36
              radius: 10
              scale: tabMouse.pressed ? 0.96 : (tabMouse.containsMouse ? 1.025 : 1)
              Behavior on scale { NumberAnimation { duration: Theme.motionDuration("fastSpatial"); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.motionCurve("fastSpatial") } }
              Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.31, 0.94, 0.34, 1, 1, 1] } }
              color: hub.tab === modelData.value
                ? pal.accent
                : (tabMouse.containsMouse
                  ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
                  : Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55))
              border.width: hub.tab === modelData.value ? 0 : 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Text {
                anchors.centerIn: parent
                text: tabBtn.modelData.icon
                font.family: "Material Symbols Rounded"
                font.pixelSize: 19
                color: hub.tab === tabBtn.modelData.value ? pal.bg : pal.fg
              }

              MouseArea {
                id: tabMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: hub.selectTab(tabBtn.modelData.value)
              }

              HoverTip {
                anchorItem: tabBtn
                text: tabBtn.modelData.tip
                visible: tabMouse.containsMouse
              }
            }
          }
        }

        Item {
          id: headingRow
          anchors {
            top: parent.top; left: parent.left; right: parent.right
            topMargin: modal.notchMode ? 10 : 14
            leftMargin: modal.notchMode ? Theme.minimalFlareWidth + 10 : 16
            rightMargin: modal.notchMode ? Theme.minimalFlareWidth + 10 : 14
          }
          height: 28

          Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 6

            IconChip {
              icon: "settings"
              tooltip: "Open Settings"
              buttonSize: 26
              onClicked: {
                hub.closeModal()
                hub.barWindow.openSettingsWindow("appearance")
              }
            }

            IconChip {
              icon: "close"
              tooltip: "Close Control Center"
              buttonSize: 26
              onClicked: hub.closeModal()
            }
          }
        }

        Item {
          id: contentArea
          anchors {
            top: headingRow.bottom; left: parent.left; right: parent.right; bottom: parent.bottom
            topMargin: modal.notchMode ? 6 : 10
            leftMargin: modal.notchMode ? Theme.minimalFlareWidth + 10 : 14
            rightMargin: modal.notchMode ? Theme.minimalFlareWidth + 10 : 14
            bottomMargin: 14
          }

          // ================= TAB UTAMA (Mode & Aksi) =================
          Item {
            id: homeTab
            visible: hub.tab === "utama"
            anchors.fill: parent

            Flickable {
              id: homeFlick
              anchors.fill: parent
              contentWidth: width
              contentHeight: homeCol.implicitHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds

              Column {
                id: homeCol
                width: homeFlick.width
                spacing: 12

                Column {
                  visible: hub.tab === "utama"
                  width: parent.width
                  spacing: 10

                  Rectangle {
                    width: parent.width
                    height: 86
                    radius: 16
                    color: pal.card
                    border.width: 1
                    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                    Row {
                      id: clockWeatherRow
                      anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                      spacing: 12

                      Column {
                        id: clockBox
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                          text: Qt.formatDateTime(ccClock.date, "HH:mm")
                          color: pal.fg
                          font.pixelSize: 28
                          font.weight: Font.DemiBold
                        }

                        Text {
                          text: hub.clockDateShort
                          color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.78)
                          font.pixelSize: 11
                        }
                      }

                      Column {
                        width: clockWeatherRow.width - clockBox.width - clockWeatherRow.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                          width: parent.width
                          horizontalAlignment: Text.AlignRight
                          text: hub.weatherLines.locationTemp
                          color: pal.fg
                          font.pixelSize: 12
                          elide: Text.ElideRight
                        }

                        Text {
                          visible: hub.weatherLines.condition !== ""
                          width: parent.width
                          horizontalAlignment: Text.AlignRight
                          text: hub.weatherLines.condition
                          color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.78)
                          font.pixelSize: 11
                          elide: Text.ElideRight
                        }
                      }
                    }
                  }

                  Text {
                    text: "Mode"
                    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
                    font.pixelSize: 12
                    font.weight: Font.Medium
                  }

                  Grid {
                    id: modeGrid
                    width: parent.width
                    columns: hub.tileColumns
                    spacing: 10

                    Repeater {
                      model: hub.modeTiles

                      ControlTile {
                        required property var modelData
                        width: (modeGrid.width - modeGrid.spacing * (hub.tileColumns - 1)) / hub.tileColumns
                        height: Math.min(84, Math.max(52, Math.round(width * 0.78)))
                        icon: hub.tileIcon(modelData)
                        label: hub.tileLabel(modelData)
                        active: hub.tileActive(modelData)
                        enabled: hub.tileEnabled(modelData)
                        tooltip: hub.tileTip(modelData)
                        onClicked: hub.handleTile(modelData)
                      }
                    }
                  }

                  Text {
                    text: "Actions"
                    color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
                    font.pixelSize: 12
                    font.weight: Font.Medium
                  }

                  Grid {
                    id: actionGrid
                    width: parent.width
                    columns: hub.tileColumns
                    spacing: 10

                    Repeater {
                      model: hub.actionTiles

                      ControlTile {
                        required property var modelData
                        width: (actionGrid.width - actionGrid.spacing * (hub.tileColumns - 1)) / hub.tileColumns
                        height: Math.min(84, Math.max(52, Math.round(width * 0.78)))
                        icon: hub.tileIcon(modelData)
                        label: hub.tileLabel(modelData)
                        active: hub.tileActive(modelData)
                        enabled: hub.tileEnabled(modelData)
                        tooltip: hub.tileTip(modelData)
                        onClicked: hub.handleTile(modelData)
                      }
                    }
                  }

                  Row {
                    visible: hub.toggleCount > 0
                    width: parent.width
                    spacing: 10

                    ControlToggleCard {
                      visible: hub.hasWifi
                      width: (parent.width - parent.spacing * (hub.toggleCount - 1)) / Math.max(1, hub.toggleCount)
                      icon: "wifi"
                      title: "Wi-Fi"
                      subtitle: hub.wifiSubtitle
                      active: hub.hasWifi && Networking.wifiEnabled
                      enabled: hub.hasWifi
                      tooltip: "Wi-Fi: " + hub.wifiSubtitle
                      onClicked: hub.toggleWifi()
                    }

                    ControlToggleCard {
                      visible: hub.hasBluetooth
                      width: (parent.width - parent.spacing * (hub.toggleCount - 1)) / Math.max(1, hub.toggleCount)
                      icon: "bluetooth"
                      title: "Bluetooth"
                      subtitle: hub.btSubtitle
                      active: hub.hasBluetooth && hub.btAdapter.enabled
                      enabled: hub.hasBluetooth
                      tooltip: "Bluetooth: " + hub.btSubtitle
                      onClicked: hub.toggleBluetooth()
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: 90
                    radius: 16
                    color: pal.card
                    border.width: 1
                    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                    Column {
                      x: 14
                      y: 10
                      width: parent.width - 28
                      spacing: 6

                      AudioLevel {
                        width: parent.width
                        icon: "volume_up"
                        mutedIcon: "volume_off"
                        muted: !!hub.sinkAudio?.muted
                        enabled: !!hub.sinkAudio
                        value: hub.sinkAudio?.volume ?? 0
                        maxValue: 1
                        valueText: hub.volumePercent + "%"
                        onSetValue: v => {
                          if (hub.sinkAudio) hub.sinkAudio.volume = Math.max(0, Math.min(1, v))
                        }
                        onToggleMute: {
                          if (hub.sinkAudio) hub.sinkAudio.muted = !hub.sinkAudio.muted
                        }
                      }

                      AudioLevel {
                        width: parent.width
                        icon: "mic"
                        mutedIcon: "mic_off"
                        muted: !!hub.sourceAudio?.muted
                        enabled: !!hub.sourceAudio
                        value: hub.sourceAudio?.volume ?? 0
                        maxValue: 1.5
                        valueText: hub.sourcePercent + "%"
                        onSetValue: v => {
                          if (hub.sourceAudio) hub.sourceAudio.volume = Math.max(0, Math.min(1.5, v))
                        }
                        onToggleMute: {
                          if (hub.sourceAudio) hub.sourceAudio.muted = !hub.sourceAudio.muted
                        }
                      }
                    }
                  }

                  ControlSlider {
                    visible: hub.brightnessAvailable
                    width: parent.width
                    leadingIcon: "brightness_6"
                    label: "Brightness"
                    valueText: hub.brightnessPercent + "%"
                    value: hub.brightnessPercent / 100
                    enabled: hub.brightnessAvailable
                    showChevron: true
                    onSetValue: v => hub.setBrightness(v)
                  }
                }

                SectionCard {
                  title: ""

                  Item {
                    width: parent.width
                    height: 32

                    Text {
                      anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                      text: "Notifications"
                      color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
                      font.pixelSize: 12
                      font.weight: Font.Medium
                    }

                    Row {
                      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                      spacing: 6

                      PanelChip {
                        text: "Auto DND 22–07"
                        active: Notifier.dndSchedule
                        tooltip: "Auto DND 22:00–07:00: " + (Notifier.dndSchedule ? "Yes" : "No")
                        onClicked: Notifier.setDndSchedule(!Notifier.dndSchedule)
                      }

                      IconChip {
                        icon: "delete"
                        buttonSize: 32
                        tooltip: "Clear all notifications"
                        onClicked: Notifier.clearAll()
                      }
                    }
                  }

                  Flow {
                    visible: (Notifier.mutedApps ?? []).length > 0
                    width: parent.width
                    spacing: 6

                    Repeater {
                      model: Notifier.mutedApps
                      PanelChip {
                        required property string modelData
                        text: "Muted: " + modelData
                        active: true
                        tooltip: "Muted app: " + modelData + " (click to unmute)"
                        onClicked: Notifier.toggleAppMute(modelData)
                      }
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: 40
                    radius: 14
                    color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)
                    border.width: 1
                    border.color: notifSearchInput.activeFocus ? pal.accent : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                    TextInput {
                      id: notifSearchInput
                      anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                      color: pal.fg
                      font.pixelSize: 12
                      selectionColor: pal.accent
                      selectedTextColor: pal.bg
                      clip: true
                      onTextChanged: hub.notifSearch = text
                      Keys.onEscapePressed: text = ""
                    }

                    Text {
                      anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                      visible: notifSearchInput.text.length === 0
                      text: "Search notifications..."
                      color: pal.dim
                      font.pixelSize: 12
                    }
                  }

                  Flow {
                    visible: hub.notifApps.length > 0
                    width: parent.width
                    spacing: 6

                    PanelChip {
                      text: "All"
                      active: hub.notifApp === ""
                      onClicked: hub.notifApp = ""
                    }

                    Repeater {
                      model: hub.notifApps
                      Row {
                        required property var modelData
                        spacing: 2
                        PanelChip {
                          text: modelData.name + " (" + modelData.count + ")"
                          active: hub.notifApp === modelData.name
                          tooltip: "Filter notifications for app " + modelData.name
                          onClicked: hub.notifApp = hub.notifApp === modelData.name ? "" : modelData.name
                        }
                        IconChip {
                          icon: "delete_sweep"
                          buttonSize: 22
                          tooltip: "Clear all notifications from " + modelData.name
                          onClicked: Notifier.clearApp(modelData.name)
                        }
                      }
                    }
                  }

                  Item {
                    visible: hub.notifHistoryFiltered.length === 0 && hub.notifPersistedFiltered.length === 0
                    width: parent.width
                    height: 540

                    Column {
                      anchors.centerIn: parent
                      spacing: 8

                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "notifications_none"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 24
                        color: pal.dim
                      }

                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No notifications"
                        color: pal.dim
                        font.pixelSize: 11
                      }
                    }
                  }

                  Repeater {
                    model: hub.notifHistoryFiltered

                    NotificationCard {
                      required property var modelData
                      notification: modelData
                      cardColor: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.62)
                      width: parent.width
                    }
                  }

                  Repeater {
                    model: hub.notifPersistedFiltered

                    SavedNotificationCard {
                      required property var modelData
                      record: modelData
                      cardColor: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)
                      width: parent.width
                    }
                  }
                }

              }
            }
          }

          // Tab Wallpaper dipindah ke SettingsWindow (WallpaperPanel); blok lama nonaktif
          Loader {
            id: wallpaperTabLoader
            active: false
            anchors.fill: parent
            sourceComponent: Item {
              id: wallpaperTab
              anchors.fill: parent

            Column {
              id: wpTop
              anchors { top: parent.top; left: parent.left; right: parent.right }
              spacing: 10

              Rectangle {
                width: parent.width
                height: 40
                radius: 20
                color: pal.card
                border.width: 1
                border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Row {
                  anchors.fill: parent

                  Repeater {
                    model: hub.sources

                    Rectangle {
                      required property var modelData
                      width: parent.width / hub.sources.length
                      height: parent.height
                      radius: 20
                      color: hub.source === modelData.value ? pal.accent : "transparent"

                      Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: hub.source === modelData.value ? pal.bg : pal.fg
                        font.pixelSize: 12
                        font.weight: Font.Medium
                      }

                      MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.setSource(modelData.value)
                      }
                    }
                  }
                }
              }

              Rectangle {
                width: parent.width
                height: 40
                radius: 20
                color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)
                border.width: 1
                border.color: queryInput.activeFocus ? pal.accent : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                TextInput {
                  id: queryInput
                  anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                  color: pal.fg
                  font.pixelSize: 12
                  selectionColor: pal.accent
                  selectedTextColor: pal.bg
                  clip: true
                  onTextChanged: hub.queryText = text
                  Component.onCompleted: text = hub.queryText
                  onAccepted: hub.search(text)
                  Keys.onEscapePressed: hub.closeModal()
                }

                Text {
                  anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                  visible: queryInput.text.length === 0
                  text: "Search wallpaper..."
                  color: pal.dim
                  font.pixelSize: 12
                }
              }

              Row {
                width: parent.width
                height: 40
                spacing: 8

                Text {
                  id: pasangLabel
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Apply to"
                  color: pal.fg
                  font.pixelSize: 11
                }

                Rectangle {
                  id: monitorSeg
                  width: parent.width - pasangLabel.width - 8
                  height: 40
                  radius: 20
                  color: pal.card
                  border.width: 1
                  border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                  Row {
                    anchors.fill: parent

                    Repeater {
                      model: hub.monitorChoices

                      Rectangle {
                        required property string modelData
                        width: parent.width / hub.monitorChoices.length
                        height: parent.height
                        radius: 20
                        color: hub.monitor === modelData ? pal.accent : "transparent"

                        Row {
                          anchors.centerIn: parent
                          spacing: 4

                          Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData === "all" ? "All" : modelData
                            color: hub.monitor === modelData ? pal.bg : pal.fg
                            font.pixelSize: 11
                          }

                          Text {
                            visible: modelData !== "all"
                            anchors.verticalCenter: parent.verticalCenter
                            text: hub.monitorIcon(modelData)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                            color: hub.monitor === modelData ? pal.bg : pal.fg
                          }
                        }

                        MouseArea {
                          anchors.fill: parent
                          cursorShape: Qt.PointingHandCursor
                          onClicked: hub.setMonitor(modelData)
                        }
                      }
                    }
                  }
                }
              }

              Item {
                width: parent.width
                height: 32

                Row {
                  anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                  spacing: 6

                  Repeater {
                    model: hub.sorts

                    PanelChip {
                      required property var modelData
                      text: modelData.label
                      active: hub.sort === modelData.value
                      onClicked: {
                        hub.setSort(modelData.value)
                        hub.search(hub.queryText)
                      }
                    }
                  }
                }

                Rectangle {
                  id: orientationBtn
                  anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                  width: orientationRow.implicitWidth + 26
                  height: 32
                  radius: 16
                  color: pal.card
                  border.width: 1
                  border.color: hub.wallpaperMenu === "orientation"
                    ? pal.accent
                    : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                  Row {
                    id: orientationRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      text: "Orientation: " + hub.orientationLabel
                      color: pal.fg
                      font.pixelSize: 11
                    }
                    Text {
                      anchors.verticalCenter: parent.verticalCenter
                      text: hub.wallpaperMenu === "orientation" ? "expand_less" : "expand_more"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 16
                      color: pal.dim
                    }
                  }

                  MouseArea {
                    id: orientMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      hub.showMoreMenu = false
                      hub.wallpaperMenu = hub.wallpaperMenu === "orientation" ? "" : "orientation"
                    }
                  }

                  HoverTip {
                    anchorItem: parent
                    text: "Choose wallpaper orientation"
                    visible: orientMouse.containsMouse
                  }
                }
              }

            }

            Text {
              id: statusText
              anchors { top: wpTop.bottom; left: parent.left; right: parent.right; topMargin: 6 }
              height: 14
              text: hub.statusText
              color: pal.dim
              font.pixelSize: 10
              elide: Text.ElideRight
            }

            Rectangle {
              id: wpFooter
              anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
              height: 38
              color: "transparent"

              Rectangle {
                id: slideshowBtn
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                height: 36
                radius: 18
                width: slideshowRow.implicitWidth + 26
                color: pal.card
                border.width: 1
                border.color: hub.wallpaperMenu === "slideshow"
                  ? pal.accent
                  : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Row {
                  id: slideshowRow
                  anchors.centerIn: parent
                  spacing: 6

                  Text {
                    text: "Slideshow: " + hub.slideshowLabel
                    color: pal.fg
                    font.pixelSize: 11
                  }
                  Text {
                    text: hub.wallpaperMenu === "slideshow" ? "expand_less" : "expand_more"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: pal.dim
                  }
                }

                MouseArea {
                  id: slideshowMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    hub.showMoreMenu = false
                    hub.wallpaperMenu = hub.wallpaperMenu === "slideshow" ? "" : "slideshow"
                  }
                }

                HoverTip {
                  anchorItem: slideshowBtn
                  text: "Choose slideshow interval"
                  visible: slideshowMouse.containsMouse
                }
              }

              Rectangle {
                id: appearanceBtn
                anchors { left: slideshowBtn.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                height: 36
                radius: 18
                width: appearanceRow.implicitWidth + 26
                color: pal.card
                border.width: 1
                border.color: hub.wallpaperMenu === "appearance"
                  ? pal.accent
                  : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Row {
                  id: appearanceRow
                  anchors.centerIn: parent
                  spacing: 4

                  Text {
                    text: hub.appearanceLabel
                    color: pal.fg
                    font.pixelSize: 11
                  }
                  Text {
                    text: hub.wallpaperMenu === "appearance" ? "expand_less" : "expand_more"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    color: pal.dim
                  }
                }

                MouseArea {
                  id: appearanceMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    hub.showMoreMenu = false
                    hub.wallpaperMenu = hub.wallpaperMenu === "appearance" ? "" : "appearance"
                  }
                }

                HoverTip {
                  anchorItem: appearanceBtn
                  text: "Appearance settings"
                  visible: appearanceMouse.containsMouse
                }
              }

              Rectangle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 36
                height: 36
                radius: 18
                color: pal.card
                border.width: 1
                border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Text {
                  anchors.centerIn: parent
                  text: "more_horiz"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: pal.fg
                }

                MouseArea {
                  id: moreMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    hub.wallpaperMenu = ""
                    hub.showMoreMenu = !hub.showMoreMenu
                  }
                }

                HoverTip {
                  anchorItem: parent
                  text: "More options"
                  visible: moreMouse.containsMouse
                }
              }
            }

            Rectangle {
              id: appearancePanel
              visible: hub.wallpaperMenu === "appearance"
              readonly property point sourcePos: {
                let p = appearanceBtn
                while (p && p !== wallpaperTab) {
                  p.x
                  p.y
                  p = p.parent
                }
                return appearanceBtn.mapToItem(wallpaperTab, 0, 0)
              }
              width: Math.min(wallpaperTab.width, Math.max(appearanceBtn.width, 320))
              height: Math.min(340, appearanceCol.implicitHeight + 24)
              x: Math.max(0, Math.min(wallpaperTab.width - width, sourcePos.x + appearanceBtn.width - width))
              y: Math.max(0, sourcePos.y - height - 6)
              radius: 14
              color: pal.card
              border.width: 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)
              z: 95

              MouseArea {
                anchors.fill: parent
                onPressed: mouse.accepted = true
              }

              Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: appearanceCol.implicitHeight + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                AppearanceControls {
                  id: appearanceCol
                  x: 12
                  y: 12
                  width: appearancePanel.width - 24
                  pal: Theme
                }
              }
            }

            Rectangle {
              visible: hub.showMoreMenu
              anchors { right: parent.right; bottom: wpFooter.top; bottomMargin: 8 }
              width: 190
              height: 92
              radius: 14
              color: pal.bg
              border.width: 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.12)
              z: 80

              Column {
                x: 8
                y: 8
                width: parent.width - 16
                spacing: 4

                PanelChip {
                  text: "Reload"
                  icon: "refresh"
                  onClicked: {
                    hub.showMoreMenu = false
                    hub.search(hub.queryText, true)
                  }
                }

                PanelChip {
                  text: "Clear cache"
                  icon: "delete_sweep"
                  onClicked: {
                    hub.showMoreMenu = false
                    hub.clearCache()
                  }
                }
              }
            }

            Flickable {
              id: wallpaperGrid
              readonly property real gap: 10
              readonly property real colWidth: Math.max(80, (width - gap) / 2)
              readonly property var masonry: buildMasonry()

              anchors { top: statusText.bottom; left: parent.left; right: parent.right; bottom: wpFooter.top; topMargin: 4; bottomMargin: 8 }
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              contentWidth: width
              contentHeight: masonry.contentHeight

              // Bagi item ke dua kolom berdasarkan tinggi aktual agar masonry seimbang
              function buildMasonry() {
                const cols = [[], []]
                const heights = [0, 0]
                const items = hub.results ?? []
                for (let i = 0; i < items.length; i++) {
                  const it = items[i]
                  const w = Number(it.width) || 0
                  const h = Number(it.height) || 0
                  let ratio = (w > 0 && h > 0) ? (h / w) : 0.5625
                  ratio = Math.max(0.5, Math.min(2.4, ratio))
                  const tileH = Math.max(96, Math.round(wallpaperGrid.colWidth * ratio))
                  const col = heights[0] <= heights[1] ? 0 : 1
                  cols[col].push({ item: it, height: tileH })
                  heights[col] += tileH + wallpaperGrid.gap
                }
                return { cols: cols, contentHeight: Math.max(heights[0], heights[1]) }
              }

              Row {
                spacing: wallpaperGrid.gap

                Column {
                  width: wallpaperGrid.colWidth
                  spacing: wallpaperGrid.gap

                  Repeater {
                    model: wallpaperGrid.masonry.cols[0]
                    delegate: wallpaperTile
                  }
                }

                Column {
                  width: wallpaperGrid.colWidth
                  spacing: wallpaperGrid.gap

                  Repeater {
                    model: wallpaperGrid.masonry.cols[1]
                    delegate: wallpaperTile
                  }
                }
              }

              Component {
                id: wallpaperTile

                Rectangle {
                  id: tile
                  required property var modelData
                  readonly property var item: modelData.item
                  readonly property bool activeTile: hub.isAppliedItem(tile.item)

                  width: wallpaperGrid.colWidth
                  height: modelData.height ?? 160
                  radius: 16
                  color: pal.card
                  clip: true

                  Image {
                    anchors.fill: parent
                    source: tile.item.thumb
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 480
                    sourceSize.height: Math.max(270, Math.round(480 * tile.height / Math.max(1, tile.width)))
                  }

                  Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "transparent"
                    border.width: tile.activeTile ? 2 : 1
                    border.color: tile.activeTile
                      ? pal.accent
                      : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)
                  }

                  Rectangle {
                    visible: tile.activeTile
                    anchors { top: parent.top; left: parent.left; topMargin: 8; leftMargin: 8 }
                    height: 28
                    width: activeRow.implicitWidth + 18
                    radius: 14
                    color: pal.accent

                    Row {
                      id: activeRow
                      anchors.centerIn: parent
                      spacing: 4

                      Text {
                        text: "check"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        color: pal.bg
                      }
                      Text {
                        text: "Active"
                        color: pal.bg
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                      }
                    }
                  }

                  Rectangle {
                    visible: hub.applyingId === tile.item.id
                    anchors.fill: parent
                    radius: 16
                    color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.7)

                    Row {
                      anchors.centerIn: parent
                      spacing: 6

                      Text {
                        text: "progress_activity"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                        color: pal.accent
                      }
                      Text {
                        text: "Applying..."
                        color: pal.fg
                        font.pixelSize: 11
                      }
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hub.applyWallpaper(tile.item)
                  }

                  Rectangle {
                    id: favBtn
                    anchors { top: parent.top; right: parent.right; topMargin: 8; rightMargin: 8 }
                    width: 32
                    height: 32
                    radius: 16
                    color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.72)
                    border.width: 1
                    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)

                    readonly property bool fav: (LocalWallpapers.favorites ?? []).indexOf(tile.item.path) !== -1

                    Text {
                      anchors.centerIn: parent
                      text: favBtn.fav ? "star" : "star_border"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 18
                      color: favBtn.fav ? pal.accent : pal.fg
                    }

                    MouseArea {
                      id: favMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: LocalWallpapers.toggleFavorite(tile.item.path)
                    }

                    HoverTip {
                      anchorItem: favBtn
                      text: favBtn.fav ? "Remove from favorites" : "Add to favorites"
                      visible: favMouse.containsMouse
                    }
                  }
                }
              }
            }

            Text {
              anchors.centerIn: wallpaperGrid
              visible: hub.loading
              text: "Loading wallpapers..."
              color: pal.dim
              font.pixelSize: 11
            }

            MouseArea {
              visible: hub.wallpaperMenu !== ""
              anchors.fill: parent
              z: 90
              onClicked: hub.wallpaperMenu = ""
            }

            // Dropdown orientasi di bawah trigger
            Rectangle {
              id: orientationMenu
              visible: hub.wallpaperMenu === "orientation"
              readonly property point sourcePos: {
                let p = orientationBtn
                while (p && p !== wallpaperTab) {
                  p.x
                  p.y
                  p = p.parent
                }
                return orientationBtn.mapToItem(wallpaperTab, 0, 0)
              }
              width: orientationBtn.width
              height: orientationCol.implicitHeight + 16
              x: Math.max(0, Math.min(wallpaperTab.width - width, sourcePos.x))
              y: Math.min(wallpaperTab.height - height, sourcePos.y + orientationBtn.height + 6)
              radius: 14
              color: pal.card
              border.width: 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)
              z: 95

              MouseArea {
                anchors.fill: parent
                onPressed: mouse.accepted = true
              }

              Column {
                id: orientationCol
                x: 6
                y: 6
                width: parent.width - 12
                spacing: 2

                Repeater {
                  model: hub.orientationOptions

                  Rectangle {
                    id: orientOption
                    required property var modelData
                    readonly property bool selected: hub.orientation === modelData.value
                    width: parent.width
                    height: 34
                    radius: 9
                    color: optMouse.containsMouse || optMouse.pressed
                      ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.1)
                      : (selected ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.16) : "transparent")

                    Row {
                      anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                      spacing: 8

                      Text {
                        width: parent.width - 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: orientOption.selected ? pal.accent : pal.fg
                        font.pixelSize: 11
                      }
                      Text {
                        visible: orientOption.selected
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: pal.accent
                      }
                    }

                    MouseArea {
                      id: optMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        hub.setOrientation(modelData.value)
                        hub.wallpaperMenu = ""
                      }
                    }
                  }
                }
              }
            }

            // Dropdown slideshow di atas trigger footer
            Rectangle {
              id: slideshowMenu
              visible: hub.wallpaperMenu === "slideshow"
              readonly property point sourcePos: {
                let p = slideshowBtn
                while (p && p !== wallpaperTab) {
                  p.x
                  p.y
                  p = p.parent
                }
                return slideshowBtn.mapToItem(wallpaperTab, 0, 0)
              }
              width: slideshowBtn.width
              height: slideshowCol.implicitHeight + 16
              x: Math.max(0, Math.min(wallpaperTab.width - width, sourcePos.x))
              y: Math.max(0, sourcePos.y - height - 6)
              radius: 14
              color: pal.card
              border.width: 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)
              z: 95

              MouseArea {
                anchors.fill: parent
                onPressed: mouse.accepted = true
              }

              Column {
                id: slideshowCol
                x: 6
                y: 6
                width: parent.width - 12
                spacing: 2

                Repeater {
                  model: hub.slideshowOptions

                  Rectangle {
                    id: slideOption
                    required property var modelData
                    readonly property bool selected: modelData.value === "off"
                      ? !LocalWallpapers.slideshowEnabled
                      : (LocalWallpapers.slideshowEnabled && LocalWallpapers.slideshowMinutes === modelData.minutes)
                    width: parent.width
                    height: 34
                    radius: 9
                    color: slideMouse.containsMouse || slideMouse.pressed
                      ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.1)
                      : (selected ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.16) : "transparent")

                    Row {
                      anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                      spacing: 8

                      Text {
                        width: parent.width - 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: slideOption.selected ? pal.accent : pal.fg
                        font.pixelSize: 11
                      }
                      Text {
                        visible: slideOption.selected
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        color: pal.accent
                      }
                    }

                    MouseArea {
                      id: slideMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        const minutes = modelData.minutes > 0 ? modelData.minutes : LocalWallpapers.slideshowMinutes
                        Settings.setSlideshow(modelData.minutes > 0, minutes)
                        hub.wallpaperMenu = ""
                      }
                    }
                  }
                }

                Rectangle {
                  width: parent.width
                  height: 1
                  color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
                }

                Rectangle {
                  id: slideshowFavRow
                  readonly property bool selected: Settings.slideshowFavoritesOnly
                  width: parent.width
                  height: 34
                  radius: 9
                  color: favSlideMouse.containsMouse || favSlideMouse.pressed
                    ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.1)
                    : (selected ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.16) : "transparent")

                  Row {
                    anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 8

                    Text {
                      width: parent.width - 24
                      anchors.verticalCenter: parent.verticalCenter
                      text: "Favorites only"
                      color: slideshowFavRow.selected ? pal.accent : pal.fg
                      font.pixelSize: 11
                    }
                    Text {
                      visible: slideshowFavRow.selected
                      anchors.verticalCenter: parent.verticalCenter
                      text: "check"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 15
                      color: pal.accent
                    }
                  }

                  MouseArea {
                    id: favSlideMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.setSlideshowFavoritesOnly(!Settings.slideshowFavoritesOnly)
                  }
                }
              }
            }
          }
          }
        }
      }
    }
  }
  }
}
