import Quickshell
import Quickshell.Io
import QtQuick
import "../services"
import "../components"

// Panel Wallpaper (dipindah dari ControlCenter ke SettingsWindow)
Item {
  id: panel
  anchors.fill: parent
  property var pal: Theme
  property var results: []
  property string source: Settings.wallpaperSource
  property string activeSource: ""
  property bool restartAfterLoad: false
  readonly property int cacheTtlMs: 10 * 60 * 1000
  property var cache: ({})
  property string pendingCacheKey: ""
  property string sort: Settings.wallpaperSort
  property string monitor: Settings.wallpaperMonitor
  property string orientation: Settings.wallpaperOrientation
  property string queryText: ""
  property string wallpaperMenu: ""
  property bool showMoreMenu: false
  property bool loading: false
  property string notice: ""
  property string applyingId: ""
  property string appliedId: ""
  property string apiKey: ""

  readonly property var orientationOptions: [
    { label: "Semua", value: "all" },
    { label: "Lanskap", value: "landscape" },
    { label: "Portrait", value: "portrait" }
  ]
  readonly property var slideshowOptions: [
    { label: "Mati", value: "off", minutes: 0 },
    { label: "5 menit", value: "5", minutes: 5 },
    { label: "15 menit", value: "15", minutes: 15 },
    { label: "60 menit", value: "60", minutes: 60 }
  ]
  readonly property var sorts: [
    { label: "Teratas", value: "top" },
    { label: "Terbaru", value: "new" },
    { label: "Acak", value: "random" }
  ]
  readonly property var sources: [
    { label: "Lokal", value: "local" },
    { label: "Wallhaven", value: "wallhaven" },
    { label: "Alpha Coders", value: "alphacoders" }
  ]
  readonly property var monitorChoices: ["all"].concat((Quickshell.screens ?? []).map(s => s.name))
  readonly property string orientationLabel: panel.orientation === "all" ? "Semua" : (panel.orientation === "landscape" ? "Lanskap" : "Portrait")
  readonly property string slideshowLabel: !LocalWallpapers.slideshowEnabled ? "Mati" : (LocalWallpapers.slideshowMinutes + " menit")
  readonly property string statusText: panel.loading
    ? "Memuat wallpaper..."
    : (panel.notice !== "" ? panel.notice : (panel.results.length > 0 ? panel.results.length + " hasil • klik gambar untuk memasang" : ""))

  function orientationMatches(item) {
    if (panel.orientation === "all") return true
    let w = Number(item?.width ?? 0)
    let h = Number(item?.height ?? 0)
    if ((!w || !h) && item?.resolution) {
      const m = String(item.resolution).match(/(\d+)\s*[x×]\s*(\d+)/i)
      if (m) { w = Number(m[1]); h = Number(m[2]) }
    }
    if (!w || !h) return true
    return panel.orientation === "landscape" ? w >= h : h > w
  }

  function isAppliedItem(item) {
    if (!item) return false
    if (panel.appliedId === item.id) return true
    const walls = Settings.monitorWallpapers ?? {}
    const vals = panel.monitor === "all" ? Object.values(walls) : [walls[panel.monitor]]
    return vals.some(v => v && (v === item.path || String(v).indexOf(String(item.id)) !== -1))
  }

  function setSource(src) {
    if (panel.source === src) return
    panel.source = src
    Settings.setWallpaperSource(src)
    panel.results = []
    panel.notice = ""
    if (searchProc.running) panel.restartAfterLoad = true
    else panel.search(panel.queryText)
  }

  function setSort(value) {
    if (panel.sort === value) return
    panel.sort = value
    Settings.setWallpaperSort(value)
  }

  function setMonitor(value) {
    panel.monitor = String(value)
    Settings.setWallpaperMonitor(panel.monitor)
  }

  function setOrientation(value) {
    if (panel.orientation === value) return
    panel.orientation = String(value)
    Settings.setWallpaperOrientation(panel.orientation)
    panel.search(panel.queryText)
  }

  function storeCache(key, notice) {
    if (!key) return
    const c = panel.cache
    c[key] = { ts: Date.now(), results: panel.results, notice: notice ?? "" }
    const now = Date.now()
    for (const k of Object.keys(c)) if (now - c[k].ts >= panel.cacheTtlMs) delete c[k]
    panel.cache = c
  }

  function buildLocalResults(text) {
    panel.notice = ""
    let list = LocalWallpapers.filtered(text).filter(it => panel.orientationMatches(it))
    if (panel.sort === "top") {
      list.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0)
        || String(a.name).localeCompare(String(b.name)))
    } else if (panel.sort === "new") {
      list.sort((a, b) => (b.mtime ?? 0) - (a.mtime ?? 0))
    } else {
      list = list.slice().sort(() => Math.random() - 0.5)
    }
    panel.results = list
    if (list.length === 0 && !LocalWallpapers.loading) panel.notice = "Tidak ada wallpaper lokal"
  }

  function search(text, force) {
    if (panel.source === "local") {
      panel.activeSource = "local"
      panel.loading = false
      panel.pendingCacheKey = ""
      if ((LocalWallpapers.items ?? []).length === 0) LocalWallpapers.scan()
      panel.buildLocalResults(text)
      return
    }
    if (searchProc.running) return
    panel.notice = ""
    panel.restartAfterLoad = false
    const q = String(text ?? "").trim()
    const key = panel.source + "|" + panel.sort + "|" + panel.orientation + "|" + q.toLowerCase()
    if (!force) {
      const hit = panel.cache[key]
      if (hit && (Date.now() - hit.ts) < panel.cacheTtlMs) {
        panel.activeSource = panel.source
        panel.results = hit.results
        panel.notice = hit.notice ?? ""
        if (panel.source !== "local") LocalWallpapers.setOnlinePool(hit.results)
        panel.loading = false
        return
      }
    }
    panel.activeSource = panel.source
    panel.pendingCacheKey = key
    panel.loading = true
    if (panel.source === "wallhaven") {
      const sortW = panel.sort === "top" ? "toplist" : (panel.sort === "new" ? "date_added" : "random")
      const url = "https://wallhaven.cc/api/v1/search?categories=111&purity=100"
        + "&atleast=1920x1080&ratios=16x9&page=1&sorting=" + sortW
        + (q !== "" ? "&q=" + encodeURIComponent(q) : "")
      searchProc.exec(["curl", "-fsSL", "--max-time", "15", url])
      return
    }
    const token = String(panel.apiKey ?? "").trim()
    if (token === "") {
      panel.results = []
      panel.loading = false
      panel.notice = "API key Alpha Coders belum diatur"
      return
    }
    const portrait = panel.orientation === "portrait"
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
    const sortA = panel.sort === "top" ? "highest_rated" : (panel.sort === "new" ? "newest" : "random")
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

  function handleSearch(text) {
    if (panel.activeSource !== panel.source) { panel.loading = false; return }
    try {
      const data = JSON.parse(text)
      if (panel.activeSource === "wallhaven") {
        const items = Array.isArray(data?.data) ? data.data : []
        panel.results = items.map(it => ({
          id: String(it.id),
          path: it.path,
          thumb: it.thumbs?.large ?? it.thumbs?.original ?? it.thumbs?.small ?? "",
          resolution: it.resolution ?? "",
          width: Number(String(it.resolution ?? "").split("x")[0]) || 0,
          height: Number(String(it.resolution ?? "").split("x")[1]) || 0,
          source: "wallhaven"
        })).filter(it => panel.orientationMatches(it))
        if (panel.sort === "top") panel.results.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0))
        LocalWallpapers.setOnlinePool(panel.results)
        if (panel.results.length === 0) panel.notice = "Tidak ada hasil"
        panel.storeCache(panel.pendingCacheKey, panel.notice)
      } else {
        if (!data?.success) {
          panel.results = []
          const err = data?.error
          panel.notice = err === "invalid_auth" ? "API key Alpha Coders tidak valid"
            : (err === "rate_limit" ? "Batas API Alpha Coders tercapai" : "Gagal memuat wallpaper")
          panel.loading = false
          return
        }
        const items = Array.isArray(data?.contents) ? data.contents : []
        const usable = items.filter(it => {
          const ft = String(it.file_type ?? "").toLowerCase()
          if (ft === "webp" || ft === "mp4" || ft === "gif") return false
          const t = String(it.thumb_350 ?? it.thumb_800 ?? it.thumb ?? it.thumb_1920 ?? "").toLowerCase()
          return !t.endsWith(".webp") && !t.endsWith(".mp4")
        })
        panel.results = usable.map(it => ({
          id: String(it.content_id),
          path: it.src,
          thumb: it.thumb_350 ?? it.thumb_800 ?? it.thumb ?? it.thumb_1920 ?? "",
          resolution: (it.width ?? "?") + "x" + (it.height ?? "?"),
          width: Number(it.width) || 0,
          height: Number(it.height) || 0,
          source: "alphacoders"
        })).filter(it => panel.orientationMatches(it))
        if (panel.sort === "top") panel.results.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0))
        LocalWallpapers.setOnlinePool(panel.results)
        if (panel.results.length === 0) panel.notice = "Tidak ada hasil"
        panel.storeCache(panel.pendingCacheKey, panel.notice)
      }
    } catch (e) {
      panel.results = []
      panel.notice = "Gagal memuat wallpaper"
    }
    panel.loading = false
  }

  function applyWallpaper(item) {
    if (applyProc.running || panel.applyingId !== "") return
    panel.notice = ""
    panel.applyingId = item.id
    if (item.source === "local") {
      LocalWallpapers.currentPath = item.path
      Settings.setMonitorWallpaper(panel.monitor, item.path)
      const args = ["awww", "img"]
      if (panel.monitor !== "all") args.push("-o", panel.monitor)
      args.push(item.path, "--transition-type", "grow", "--transition-duration", "0.5", "--transition-fps", "60")
      applyProc.exec(args)
      return
    }
    const ext = String(item.path).split(".").pop().toLowerCase() || "jpg"
    const prefix = item.source === "wallhaven" ? "wallhaven" : "alphacoders"
    const base = prefix + "-" + String(item.id) + "." + ext
    Settings.setMonitorWallpaper(panel.monitor, item.path)
    applyProc.exec([
      "sh", "-c",
      'dir="$HOME/.local/share/wallpapers/online"; mkdir -p "$dir" && ' +
      'curl -fsSL --max-time 90 -o "$dir/$1" "$2" && ' +
      'if [ "$3" = "all" ]; then awww img "$dir/$1" --transition-type grow --transition-duration 0.5 --transition-fps 60; ' +
      'else awww img -o "$3" "$dir/$1" --transition-type grow --transition-duration 0.5 --transition-fps 60; fi',
      "sh", base, item.path, panel.monitor
    ])
  }

  function clearCache() {
    panel.cache = {}
    panel.results = []
    panel.notice = "Cache dibersihkan"
    LocalWallpapers.setOnlinePool([])
    cacheClearProc.exec(["sh", "-c", 'rm -rf "$HOME/.local/share/wallpapers/online"/* 2>/dev/null || true'])
  }

  function refresh() {
    if (panel.source === "local") {
      if ((LocalWallpapers.items ?? []).length === 0) LocalWallpapers.scan()
      panel.buildLocalResults(panel.queryText)
    } else {
      panel.search(panel.queryText)
    }
  }

  Component.onCompleted: refresh()

  FileView {
    id: apiKeyFile
    path: (Quickshell.env("HOME") ?? "") + "/.config/alphacoders.key"
    watchChanges: true
    onLoaded: {
      panel.apiKey = text().trim()
      if (panel.apiKey !== "" && panel.notice === "API key Alpha Coders belum diatur" && panel.source === "alphacoders")
        panel.search(panel.queryText)
    }
  }

  Connections {
    target: LocalWallpapers
    function onItemsChanged() {
      if (panel.source === "local") panel.buildLocalResults(panel.queryText)
    }
    function onFavoritesChanged() {
      if (panel.source === "local") panel.buildLocalResults(panel.queryText)
    }
  }

  Process {
    id: searchProc
    stdout: StdioCollector { onStreamFinished: panel.handleSearch(text) }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0 && panel.loading) {
        panel.loading = false
        panel.results = []
        panel.notice = "Gagal memuat wallpaper"
      }
      if (panel.restartAfterLoad) {
        panel.restartAfterLoad = false
        searchProc.running = false
        panel.search(panel.queryText)
      }
    }
  }

  Process {
    id: applyProc
    onExited: (exitCode, exitStatus) => {
      if (panel.applyingId === "") return
      if (exitCode === 0) {
        panel.appliedId = panel.applyingId
        panel.notice = "Wallpaper diterapkan"
      } else {
        panel.notice = "Gagal menerapkan wallpaper"
      }
      panel.applyingId = ""
    }
  }

  Process {
    id: cacheClearProc
    onExited: (exitCode, exitStatus) => {}
  }

  Column {
    id: rootCol
    width: parent.width
    height: parent.height
    spacing: 10

    Rectangle {
      width: parent.width
      height: 40
      radius: 20
      color: panel.pal.card
      border.width: 1
      border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)

      Row {
        anchors.fill: parent
        Repeater {
          model: panel.sources
          Rectangle {
            required property var modelData
            width: parent.width / panel.sources.length
            height: parent.height
            radius: 20
            color: panel.source === modelData.value ? panel.pal.accent : "transparent"
            Text {
              anchors.centerIn: parent
              text: modelData.label
              color: panel.source === modelData.value ? panel.pal.bg : panel.pal.fg
              font.pixelSize: 12
              font.weight: Font.Medium
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: panel.setSource(modelData.value)
            }
          }
        }
      }
    }

    Rectangle {
      width: parent.width
      height: 40
      radius: 20
      color: Qt.rgba(panel.pal.bg.r, panel.pal.bg.g, panel.pal.bg.b, 0.45)
      border.width: 1
      border.color: queryInput.activeFocus ? panel.pal.accent : Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)
      TextInput {
        id: queryInput
        anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        color: panel.pal.fg
        font.pixelSize: 12
        selectionColor: panel.pal.accent
        selectedTextColor: panel.pal.bg
        clip: true
        onTextChanged: panel.queryText = text
        onAccepted: panel.search(text)
        Keys.onEscapePressed: panel.search("")
      }
      Text {
        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
        visible: queryInput.text.length === 0
        text: "Cari wallpaper..."
        color: panel.pal.dim
        font.pixelSize: 12
      }
    }

    Row {
      width: parent.width
      height: 40
      spacing: 8
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "Pasang di"
        color: panel.pal.fg
        font.pixelSize: 11
      }
      Rectangle {
        width: parent.width - 62
        height: 40
        radius: 20
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)
        Row {
          anchors.fill: parent
          Repeater {
            model: panel.monitorChoices
            Rectangle {
              required property string modelData
              width: parent.width / panel.monitorChoices.length
              height: parent.height
              radius: 20
              color: panel.monitor === modelData ? panel.pal.accent : "transparent"
              Text {
                anchors.centerIn: parent
                text: modelData === "all" ? "Semua" : modelData
                color: panel.monitor === modelData ? panel.pal.bg : panel.pal.fg
                font.pixelSize: 11
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.setMonitor(modelData)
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
          model: panel.sorts
          PanelChip {
            required property var modelData
            text: modelData.label
            active: panel.sort === modelData.value
            onClicked: { panel.setSort(modelData.value); panel.search(panel.queryText) }
          }
        }
      }
      Rectangle {
        id: orientBtn
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: orientRow.implicitWidth + 26
        height: 32
        radius: 16
        color: panel.pal.card
        border.width: 1
        border.color: panel.wallpaperMenu === "orientation" ? panel.pal.accent : Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.06)
        Row {
          id: orientRow
          anchors.centerIn: parent
          spacing: 4
          Text { text: "Orientasi: " + panel.orientationLabel; color: panel.pal.fg; font.pixelSize: 11 }
          Text { text: panel.wallpaperMenu === "orientation" ? "expand_less" : "expand_more"; font.family: "Material Symbols Rounded"; font.pixelSize: 16; color: panel.pal.dim }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: panel.wallpaperMenu = panel.wallpaperMenu === "orientation" ? "" : "orientation"
        }
      }
      Rectangle {
        visible: panel.wallpaperMenu === "orientation"
        anchors { right: parent.right; top: parent.bottom; topMargin: 6 }
        width: orientBtn.width
        height: orientMenu.implicitHeight + 12
        radius: 12
        color: panel.pal.card
        border.width: 1
        border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.14)
        z: 20
        Column {
          id: orientMenu
          x: 6; y: 6
          width: parent.width - 12
          spacing: 2
          Repeater {
            model: panel.orientationOptions
            PanelChip {
              required property var modelData
              width: parent.width
              text: modelData.label
              active: panel.orientation === modelData.value
              onClicked: { panel.setOrientation(modelData.value); panel.wallpaperMenu = "" }
            }
          }
        }
      }
    }

    Text {
      width: parent.width
      height: 16
      text: panel.statusText
      color: panel.pal.dim
      font.pixelSize: 10
      elide: Text.ElideRight
    }

    Flickable {
      width: parent.width
      height: Math.max(120, rootCol.height - 256)
      contentWidth: width
      contentHeight: grid.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      Grid {
        id: grid
        width: parent.width
        columns: 2
        spacing: 10
        Repeater {
          model: panel.results
          Rectangle {
            id: tile
            required property var modelData
            readonly property bool activeTile: panel.isAppliedItem(modelData)
            readonly property bool fav: (LocalWallpapers.favorites ?? []).indexOf(modelData.path) !== -1
            readonly property real ratio: {
              const w = Number(modelData.width) || 0
              const h = Number(modelData.height) || 0
              return Math.max(0.5, Math.min(2.4, (w > 0 && h > 0) ? h / w : 0.5625))
            }
            width: (grid.width - grid.spacing) / 2
            height: Math.max(110, Math.round(width * ratio))
            radius: 14
            color: panel.pal.card
            clip: true
            border.width: activeTile ? 2 : 1
            border.color: activeTile ? panel.pal.accent : Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.08)
            Image {
              anchors.fill: parent
              source: modelData.thumb ?? ""
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              sourceSize.width: 480
            }
            Rectangle {
              visible: tile.activeTile
              anchors { left: parent.left; top: parent.top; margins: 8 }
              width: activeRow.implicitWidth + 18
              height: 24
              radius: 12
              color: panel.pal.accent
              Row {
                id: activeRow
                anchors.centerIn: parent
                spacing: 4
                Text { text: "check"; font.family: "Material Symbols Rounded"; font.pixelSize: 13; color: panel.pal.bg }
                Text { text: "Aktif"; color: panel.pal.bg; font.pixelSize: 10; font.weight: Font.DemiBold }
              }
            }
            Rectangle {
              anchors { right: parent.right; top: parent.top; margins: 8 }
              width: 32; height: 32; radius: 16
              color: Qt.rgba(panel.pal.bg.r, panel.pal.bg.g, panel.pal.bg.b, 0.72)
              Text {
                anchors.centerIn: parent
                text: tile.fav ? "star" : "star_border"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: tile.fav ? panel.pal.accent : panel.pal.fg
              }
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: LocalWallpapers.toggleFavorite(tile.modelData.path)
              }
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: panel.applyWallpaper(tile.modelData)
            }
          }
        }
      }
    }

    Row {
      id: footer
      width: parent.width
      height: 28
      spacing: 8
      PanelChip {
        text: "Slideshow: " + panel.slideshowLabel
        icon: "slideshow"
        onClicked: panel.wallpaperMenu = panel.wallpaperMenu === "slideshow" ? "" : "slideshow"
      }
      PanelChip {
        text: Theme.matugenType.replace("scheme-", "") + " • " + (Theme.matugenMode === "dark" ? "Gelap" : "Terang")
        icon: "palette"
        onClicked: panel.wallpaperMenu = panel.wallpaperMenu === "appearance" ? "" : "appearance"
      }
      PanelChip {
        text: "Muat ulang"
        icon: "refresh"
        onClicked: panel.search(panel.queryText, true)
      }
      PanelChip {
        text: "Bersihkan cache"
        icon: "delete_sweep"
        onClicked: panel.clearCache()
      }
    }
  }

  Rectangle {
    visible: panel.wallpaperMenu === "slideshow"
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 36 }
    height: slideMenu.implicitHeight + 24
    radius: 14
    color: panel.pal.card
    border.width: 1
    border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.14)
    z: 30
    Column {
      id: slideMenu
      x: 12; y: 12
      width: parent.width - 24
      spacing: 6
      Repeater {
        model: panel.slideshowOptions
        PanelChip {
          required property var modelData
          text: modelData.label
          active: modelData.value === "off" ? !LocalWallpapers.slideshowEnabled
            : (LocalWallpapers.slideshowEnabled && LocalWallpapers.slideshowMinutes === modelData.minutes)
          onClicked: {
            const minutes = modelData.minutes > 0 ? modelData.minutes : LocalWallpapers.slideshowMinutes
            Settings.setSlideshow(modelData.minutes > 0, minutes)
            panel.wallpaperMenu = ""
          }
        }
      }
      PanelChip {
        text: "Hanya favorit"
        active: Settings.slideshowFavoritesOnly
        onClicked: Settings.setSlideshowFavoritesOnly(!Settings.slideshowFavoritesOnly)
      }
    }
  }

  Rectangle {
    visible: panel.wallpaperMenu === "appearance"
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 36 }
    height: appearanceCol.implicitHeight + 24
    radius: 14
    color: panel.pal.card
    border.width: 1
    border.color: Qt.rgba(panel.pal.fg.r, panel.pal.fg.g, panel.pal.fg.b, 0.14)
    z: 30
    AppearanceControls {
      id: appearanceCol
      x: 12; y: 12
      width: parent.width - 24
      pal: panel.pal
    }
  }
}
