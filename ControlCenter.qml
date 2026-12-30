import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Rectangle {
  id: hub
  required property var barWindow
  property bool open: false
  property string tab: "utama"
  property var results: []
  property string source: "alphacoders"
  property string activeSource: ""
  property bool restartAfterLoad: false
  // Cache hasil pencarian berbasis waktu (10 menit) agar hemat kuota API
  readonly property int cacheTtlMs: 10 * 60 * 1000
  property var cache: ({})
  property string pendingCacheKey: ""
  property string sort: "top"
  property string apiKey: ""
  property bool loading: false
  property string notice: ""
  property string applyingId: ""
  property string appliedId: ""

  // API key Alpha Coders dibaca dari file di luar repo (mode 600)
  FileView {
    id: apiKeyFile
    path: (Quickshell.env("HOME") ?? "") + "/.config/alphacoders.key"
    watchChanges: true
    onLoaded: {
      hub.apiKey = text().trim()
      if (hub.apiKey !== "" && hub.notice === "API key Alpha Coders belum diatur" && hub.tab === "wallpaper")
        hub.search(queryInput.text)
    }
  }

  readonly property var modes: [
    { label: "Gelap", value: "dark" },
    { label: "Terang", value: "light" }
  ]
  readonly property var schemes: [
    { label: "Tonal", value: "scheme-tonal-spot" },
    { label: "Vibrant", value: "scheme-vibrant" },
    { label: "Expressive", value: "scheme-expressive" },
    { label: "Fidelity", value: "scheme-fidelity" },
    { label: "Content", value: "scheme-content" }
  ]
  readonly property var sorts: [
    { label: "Teratas", value: "top" },
    { label: "Terbaru", value: "new" },
    { label: "Acak", value: "random" }
  ]
  readonly property var sources: [
    { label: "Alpha Coders", value: "alphacoders" },
    { label: "Wallhaven", value: "wallhaven" },
    { label: "Lokal", value: "local" }
  ]
  readonly property var quickActions: [
    { label: "Terminal", icon: "terminal", cmd: ["kitty"] },
    { label: "Mixer", icon: "tune", cmd: ["pavucontrol"] },
    { label: "Kunci", icon: "lock", cmd: ["qs", "ipc", "call", "ui", "lock"] }
  ]
  readonly property string statusText: hub.loading
    ? "Memuat wallpaper..."
    : (hub.notice !== "" ? hub.notice : (hub.results.length > 0 ? hub.results.length + " hasil" : ""))

  function openModal() {
    hub.open = true
    hub.tab = "utama"
    hub.notice = ""
  }

  function openWallpaperTab() {
    hub.tab = "wallpaper"
    hub.notice = ""
    if (hub.source !== "local" && hub.apiKey === "") apiKeyFile.reload()
    if (hub.source === "local") {
      hub.buildLocalResults(queryInput.text)
      if ((LocalWallpapers.items ?? []).length === 0) LocalWallpapers.scan()
    } else if (hub.results.length === 0 && !searchProc.running) {
      hub.search(queryInput.text)
    }
  }

  function closeModal() {
    hub.open = false
  }

  function setSource(src) {
    if (hub.source === src) return
    hub.source = src
    hub.results = []
    hub.notice = ""
    if (searchProc.running) hub.restartAfterLoad = true
    else hub.search(queryInput.text)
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
    const key = hub.source + "|" + hub.sort + "|" + q.toLowerCase()

    if (!force) {
      const hit = hub.cache[key]
      if (hit && (Date.now() - hit.ts) < hub.cacheTtlMs) {
        hub.activeSource = hub.source
        hub.results = hit.results
        hub.notice = hit.notice ?? ""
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
      hub.notice = "API key Alpha Coders belum diatur"
      return
    }
    const params = [
      "auth=" + encodeURIComponent(token),
      "content_type=wallpaper",
      "width=1920", "height=1080", "operator=min",
      "min_ratio=1.6", "max_ratio=1.9",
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
    let list = LocalWallpapers.filtered(text)
    if (hub.sort === "top") {
      list.sort((a, b) => (LocalWallpapers.isFavorite(b.path) ? 1 : 0) - (LocalWallpapers.isFavorite(a.path) ? 1 : 0)
        || String(a.name).localeCompare(String(b.name)))
    } else if (hub.sort === "new") {
      list.sort((a, b) => (b.mtime ?? 0) - (a.mtime ?? 0))
    } else {
      list = list.slice().sort(() => Math.random() - 0.5)
    }
    hub.results = list
    if (list.length === 0 && !LocalWallpapers.loading) hub.notice = "Tidak ada wallpaper lokal"
  }

  function toggleThemeSchedule() {
    Theme.setAutoThemeSchedule(!Theme.autoThemeSchedule)
  }

  Connections {
    target: LocalWallpapers
    function onItemsChanged() {
      if (hub.source === "local" && hub.tab === "wallpaper") hub.buildLocalResults(queryInput.text)
    }
    function onFavoritesChanged() {
      if (hub.source === "local" && hub.tab === "wallpaper") hub.buildLocalResults(queryInput.text)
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
        hub.results = items.map(it => ({
          id: String(it.id),
          path: it.path,
          thumb: it.thumbs?.large ?? it.thumbs?.original ?? it.thumbs?.small ?? "",
          resolution: it.resolution ?? "",
          source: "wallhaven"
        }))
        if (hub.results.length === 0) hub.notice = "Tidak ada hasil"
        hub.storeCache(hub.pendingCacheKey, hub.notice)
      } else {
        if (!data?.success) {
          hub.results = []
          const err = data?.error
          if (err === "invalid_auth") hub.notice = "API key Alpha Coders tidak valid"
          else if (err === "rate_limit") hub.notice = "Batas API Alpha Coders tercapai"
          else hub.notice = "Gagal memuat wallpaper"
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
        hub.results = usable.map(it => ({
          id: String(it.content_id),
          path: it.src,
          thumb: it.thumb_350 ?? it.thumb_800 ?? it.thumb ?? it.thumb_1920 ?? "",
          resolution: (it.width ?? "?") + "x" + (it.height ?? "?"),
          source: "alphacoders"
        }))
        if (hub.results.length === 0) hub.notice = "Tidak ada hasil"
        hub.storeCache(hub.pendingCacheKey, hub.notice)
      }
    } catch (e) {
      hub.results = []
      hub.notice = "Gagal memuat wallpaper"
    }
    hub.loading = false
  }

  function applyWallpaper(item) {
    if (applyProc.running || hub.applyingId !== "") return
    hub.notice = ""
    hub.applyingId = item.id
    if (item.source === "local") {
      LocalWallpapers.currentPath = item.path
      applyProc.exec([
        "awww", "img", item.path,
        "--transition-type", "grow",
        "--transition-duration", "0.5",
        "--transition-fps", "60"
      ])
      return
    }
    const ext = String(item.path).split(".").pop().toLowerCase() || "jpg"
    const prefix = item.source === "wallhaven" ? "wallhaven" : "alphacoders"
    const base = prefix + "-" + String(item.id) + "." + ext
    applyProc.exec([
      "sh", "-c",
      'dir="$HOME/.local/share/wallpapers/online"; mkdir -p "$dir" && ' +
      'curl -fsSL --max-time 90 -o "$dir/$1" "$2" && ' +
      'awww img "$dir/$1" --transition-type grow --transition-duration 0.5 --transition-fps 60',
      "sh", base, item.path
    ])
  }

  function setMode(mode) {
    if (Theme.matugenMode === mode) return
    Theme.matugenMode = mode
    Theme.refreshPalette()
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

  function runQuick(cmd) {
    hub.closeModal()
    Quickshell.execDetached(cmd)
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
        hub.notice = "Gagal memuat wallpaper"
      }
      if (hub.restartAfterLoad) {
        hub.restartAfterLoad = false
        searchProc.running = false
        hub.search(queryInput.text)
      }
    }
  }

  Process {
    id: applyProc
    onExited: (exitCode, exitStatus) => {
      if (hub.applyingId === "") return
      if (exitCode === 0) {
        hub.appliedId = hub.applyingId
        hub.notice = "Wallpaper diterapkan"
      } else {
        hub.notice = "Gagal menerapkan wallpaper"
      }
      hub.applyingId = ""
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
  color: hub.open || btnMouse.containsMouse ? Theme.accent : Theme.card

  BarIcon {
    anchors.centerIn: parent
    text: "auto_awesome"
    color: hub.open || btnMouse.containsMouse ? Theme.bg : Theme.accent
  }

  MouseArea {
    id: btnMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: hub.open ? hub.closeModal() : hub.openModal()
  }

  // Modal samping 30% lebar layar, tinggi penuh di bawah topbar pada layer Overlay
  PanelWindow {
    id: modal
    screen: hub.barWindow.screen
    visible: hub.open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: hub.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusiveZone: -1
    anchors { top: true; bottom: true; left: true; right: true }
    margins { top: Theme.barHeight }
    color: "transparent"

    onVisibleChanged: {
      if (visible) backdrop.forceActiveFocus()
    }

    Rectangle {
      id: backdrop
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.45)
      focus: true
      Keys.onEscapePressed: hub.closeModal()

      // Klik area luar panel untuk menutup
      MouseArea {
        anchors.fill: parent
        onClicked: hub.closeModal()
      }

      // Sudut cekung kiri dan kanan bar digambar ulang di atas backdrop agar tidak ikut menggelap
      Repeater {
        model: 2

        Canvas {
          required property int index
          readonly property color fillColor: Theme.bg
          onFillColorChanged: requestPaint()
          x: index === 0 ? 0 : parent.width - width
          y: 0
          width: Theme.corner; height: Theme.corner
          onPaint: {
            const c = getContext("2d")
            const r = width
            c.reset()
            if (index === 1) { c.translate(r, 0); c.scale(-1, 1) }
            c.fillStyle = Theme.bg
            c.beginPath()
            c.moveTo(0, 0)
            c.lineTo(r, 0)
            c.arc(r, r, r, 1.5 * Math.PI, Math.PI, true)
            c.closePath()
            c.fill()
          }
        }
      }

      // Panel di kiri dengan margin dan sudut membulat
      Rectangle {
        id: panel
        anchors {
          top: parent.top; bottom: parent.bottom; left: parent.left
          topMargin: 10; bottomMargin: 12; leftMargin: 12
        }
        width: parent.width * 0.30
        radius: 20
        color: Theme.bg
        border.width: 1
        border.color: Theme.card

        // Cegah klik pada panel menutup modal
        MouseArea { anchors.fill: parent }

        Text {
          id: headerIcon
          anchors { top: parent.top; left: parent.left; topMargin: 18; leftMargin: 18 }
          text: "auto_awesome"
          font.family: "Material Symbols Rounded"
          font.pixelSize: 22
          color: Theme.accent
        }

        Text {
          id: headerTitle
          anchors { top: parent.top; left: headerIcon.right; topMargin: 16; leftMargin: 8 }
          text: "Pusat Kontrol"
          color: Theme.fg
          font.pixelSize: 16
          font.weight: Font.DemiBold
        }

        Text {
          id: headerHint
          anchors { top: headerTitle.bottom; left: headerTitle.left; topMargin: 1 }
          text: "Klik di luar atau tekan Esc untuk menutup"
          color: Theme.dim
          font.pixelSize: 10
        }

        Rectangle {
          anchors { top: parent.top; right: parent.right; topMargin: 16; rightMargin: 16 }
          width: 28; height: 28; radius: 14
          color: closeMouse.containsMouse ? Theme.accent : Theme.card

          Text {
            anchors.centerIn: parent
            text: "close"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            color: closeMouse.containsMouse ? Theme.bg : Theme.accent
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hub.closeModal()
          }
        }

        // Tab: Utama (notifikasi) dan Wallpaper
        Row {
          id: tabRow
          anchors { top: headerHint.bottom; left: parent.left; topMargin: 12; leftMargin: 18 }
          spacing: 6

          Rectangle {
            width: tabHomeLabel.implicitWidth + 24
            height: 28
            radius: 14
            color: hub.tab === "utama"
              ? Theme.accent
              : (tabHomeMouse.containsMouse ? Theme.dim : Theme.card)

            Text {
              id: tabHomeLabel
              anchors.centerIn: parent
              text: Notifier.tracked.length > 0 ? "Utama (" + Notifier.tracked.length + ")" : "Utama"
              font.pixelSize: 12
              color: hub.tab === "utama" ? Theme.bg : Theme.fg
            }

            MouseArea {
              id: tabHomeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: hub.tab = "utama"
            }
          }

          Rectangle {
            width: tabWallLabel.implicitWidth + 24
            height: 28
            radius: 14
            color: hub.tab === "wallpaper"
              ? Theme.accent
              : (tabWallMouse.containsMouse ? Theme.dim : Theme.card)

            Text {
              id: tabWallLabel
              anchors.centerIn: parent
              text: "Wallpaper"
              font.pixelSize: 12
              color: hub.tab === "wallpaper" ? Theme.bg : Theme.fg
            }

            MouseArea {
              id: tabWallMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: hub.openWallpaperTab()
            }
          }

          Rectangle {
            width: tabSystemLabel.implicitWidth + 24
            height: 28
            radius: 14
            color: hub.tab === "sistem"
              ? Theme.accent
              : (tabSystemMouse.containsMouse ? Theme.dim : Theme.card)

            Text {
              id: tabSystemLabel
              anchors.centerIn: parent
              text: "Sistem"
              font.pixelSize: 12
              color: hub.tab === "sistem" ? Theme.bg : Theme.fg
            }

            MouseArea {
              id: tabSystemMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                hub.notice = ""
                hub.tab = "sistem"
              }
            }
          }

        }

        Item {
          id: contentArea
          anchors {
            top: tabRow.bottom; left: parent.left; right: parent.right; bottom: parent.bottom
            topMargin: 12; leftMargin: 18; rightMargin: 18; bottomMargin: 16
          }

          // Tab Utama: notifikasi (menu utama), palet, dan aksi cepat
          Item {
            id: homeTab
            visible: hub.tab === "utama"
            anchors.fill: parent

            Text {
              id: notifTitle
              anchors { top: parent.top; left: parent.left }
              text: "Notifikasi"
              color: Theme.fg
              font.pixelSize: 13
              font.weight: Font.DemiBold
            }

            Flow {
              id: notifControls
              anchors { top: notifTitle.bottom; left: parent.left; right: parent.right; topMargin: 8 }
              spacing: 6

              Rectangle {
                width: dndLabel.implicitWidth + 20
                height: 26
                radius: 13
                color: Notifier.dnd
                  ? Theme.accent
                  : (dndMouse.containsMouse ? Theme.dim : Theme.card)

                Text {
                  id: dndLabel
                  anchors.centerIn: parent
                  text: Notifier.dnd ? "Do Not Disturb: Ya" : "Do Not Disturb: Tidak"
                  font.pixelSize: 11
                  color: Notifier.dnd ? Theme.bg : Theme.fg
                }

                MouseArea {
                  id: dndMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: Notifier.toggleDnd()
                }
              }

              Rectangle {
                width: clearLabel.implicitWidth + 20
                height: 26
                radius: 13
                color: clearMouse.containsMouse ? Theme.dim : Theme.card

                Text {
                  id: clearLabel
                  anchors.centerIn: parent
                  text: "Bersihkan"
                  font.pixelSize: 11
                  color: Theme.fg
                }

                MouseArea {
                  id: clearMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: Notifier.clearAll()
                }
              }

              PanelChip {
                text: Notifier.dndSchedule ? "DND otomatis (22–07): Ya" : "DND otomatis (22–07): Tidak"
                active: Notifier.dndSchedule
                onClicked: Notifier.setDndSchedule(!Notifier.dndSchedule)
              }

              Repeater {
                model: Notifier.mutedApps
                PanelChip {
                  required property string modelData
                  text: "Bisu: " + modelData
                  active: true
                  onClicked: Notifier.toggleAppMute(modelData)
                }
              }
            }

            // Riwayat notifikasi (terbaru di atas)
            Flickable {
              id: notifFlick
              anchors {
                top: notifControls.bottom; left: parent.left; right: parent.right; bottom: paletteSection.top
                topMargin: 10; bottomMargin: 14
              }
              contentWidth: width
              contentHeight: notifCol.implicitHeight
              clip: true
              boundsBehavior: Flickable.StopAtBounds

              Column {
                id: notifCol
                width: notifFlick.width
                spacing: 8

                Text {
                  visible: Notifier.history.length === 0 && Notifier.persistedOnly.length === 0
                  text: "Tidak ada notifikasi"
                  color: Theme.dim
                  font.pixelSize: 11
                }

                Repeater {
                  model: Notifier.history

                  NotificationCard {
                    required property var modelData
                    notification: modelData
                    width: notifCol.width
                  }
                }

                Repeater {
                  model: Notifier.persistedOnly

                  SavedNotificationCard {
                    required property var modelData
                    record: modelData
                    width: notifCol.width
                  }
                }
              }
            }

              // Palet: mode, skema matugen, dan ikuti wallpaper
              Column {
                id: paletteSection
                anchors { left: parent.left; right: parent.right; bottom: quickSection.top; bottomMargin: 14 }
                spacing: 8

                Text {
                  text: "Palet"
                  color: Theme.fg
                  font.pixelSize: 13
                  font.weight: Font.DemiBold
                }

                Flow {
                  width: parent.width
                  spacing: 6

                  Repeater {
                    model: hub.modes

                    Rectangle {
                      id: modeChip
                      required property var modelData
                      width: modeLabel.implicitWidth + 20
                      height: 26
                      radius: 13
                      color: Theme.matugenMode === modeChip.modelData.value
                        ? Theme.accent
                        : (modeMouse.containsMouse ? Theme.dim : Theme.card)

                      Text {
                        id: modeLabel
                        anchors.centerIn: parent
                        text: modeChip.modelData.label
                        font.pixelSize: 11
                        color: Theme.matugenMode === modeChip.modelData.value ? Theme.bg : Theme.fg
                      }

                      MouseArea {
                        id: modeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.setMode(modeChip.modelData.value)
                      }
                    }
                  }

                  Rectangle {
                    width: autoLabel.implicitWidth + 20
                    height: 26
                    radius: 13
                    color: Theme.autoWallpaperPalette
                      ? Theme.accent
                      : (autoMouse.containsMouse ? Theme.dim : Theme.card)

                    Text {
                      id: autoLabel
                      anchors.centerIn: parent
                      text: Theme.autoWallpaperPalette ? "Ikuti wallpaper: Ya" : "Ikuti wallpaper: Tidak"
                      font.pixelSize: 11
                      color: Theme.autoWallpaperPalette ? Theme.bg : Theme.fg
                    }

                    MouseArea {
                      id: autoMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: hub.toggleAuto()
                    }
                  }

                  PanelChip {
                    text: Theme.autoThemeSchedule ? "Jadwal tema: Ya" : "Jadwal tema: Tidak"
                    active: Theme.autoThemeSchedule
                    onClicked: hub.toggleThemeSchedule()
                  }
                }

                Flow {
                  width: parent.width
                  spacing: 6

                  Repeater {
                    model: hub.schemes

                    Rectangle {
                      id: schemeChip
                      required property var modelData
                      width: schemeLabel.implicitWidth + 20
                      height: 26
                      radius: 13
                      color: Theme.matugenType === schemeChip.modelData.value
                        ? Theme.accent
                        : (schemeMouse.containsMouse ? Theme.dim : Theme.card)

                      Text {
                        id: schemeLabel
                        anchors.centerIn: parent
                        text: schemeChip.modelData.label
                        font.pixelSize: 11
                        color: Theme.matugenType === schemeChip.modelData.value ? Theme.bg : Theme.fg
                      }

                      MouseArea {
                        id: schemeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.setScheme(schemeChip.modelData.value)
                      }
                    }
                  }
                }
              }

              // Aksi cepat: buka aplikasi atau kunci layar
              Column {
                id: quickSection
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                spacing: 8

                Text {
                  text: "Aksi Cepat"
                  color: Theme.fg
                  font.pixelSize: 13
                  font.weight: Font.DemiBold
                }

                Row {
                  spacing: 8

                  Repeater {
                    model: hub.quickActions

                    Rectangle {
                      id: quickTile
                      required property var modelData
                      width: 84; height: 54; radius: 12
                      color: quickMouse.containsMouse ? Theme.accent : Theme.card

                      Column {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                          anchors.horizontalCenter: parent.horizontalCenter
                          text: quickTile.modelData.icon
                          font.family: "Material Symbols Rounded"
                          font.pixelSize: 20
                          color: quickMouse.containsMouse ? Theme.bg : Theme.accent
                        }
                        Text {
                          anchors.horizontalCenter: parent.horizontalCenter
                          text: quickTile.modelData.label
                          font.pixelSize: 11
                          color: quickMouse.containsMouse ? Theme.bg : Theme.fg
                        }
                      }

                      MouseArea {
                        id: quickMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hub.runQuick(quickTile.modelData.cmd)
                      }
                    }
                  }
                }
              }
          }

          // Tab Sistem: audio, jaringan, bluetooth, profil daya, baterai, ringkasan
          SystemPanel {
            visible: hub.tab === "sistem"
            anchors.fill: parent
          }

          // Tab Wallpaper Online (daftar baru dimuat saat tab ini dibuka)
          Item {
            id: wallpaperTab
            visible: hub.tab === "wallpaper"
            anchors.fill: parent

            Rectangle {
              id: refreshBtn
              anchors { top: parent.top; right: parent.right }
              width: 28; height: 28; radius: 14
              color: refreshMouse.containsMouse ? Theme.accent : Theme.card

              Text {
                anchors.centerIn: parent
                text: "refresh"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                color: refreshMouse.containsMouse ? Theme.bg : Theme.accent
              }

              MouseArea {
                id: refreshMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  if (hub.source === "local") {
                    LocalWallpapers.scan()
                    hub.buildLocalResults(queryInput.text)
                  } else {
                    hub.search(queryInput.text, true)
                  }
                }
              }
            }

            Text {
              id: wallpaperTitle
              anchors { left: parent.left; verticalCenter: refreshBtn.verticalCenter }
              text: hub.source === "local" ? "Wallpaper Lokal" : "Wallpaper Online"
              color: Theme.fg
              font.pixelSize: 13
              font.weight: Font.DemiBold
            }

            Flow {
              id: sourceFlow
              anchors { top: refreshBtn.bottom; left: parent.left; right: parent.right; topMargin: 8 }
              spacing: 6

              Repeater {
                model: hub.sources

                Rectangle {
                  id: sourceChip
                  required property var modelData
                  width: sourceLabel.implicitWidth + 20
                  height: 26
                  radius: 13
                  color: hub.source === sourceChip.modelData.value
                    ? Theme.accent
                    : (sourceMouse.containsMouse ? Theme.dim : Theme.card)

                  Text {
                    id: sourceLabel
                    anchors.centerIn: parent
                    text: sourceChip.modelData.label
                    font.pixelSize: 11
                    color: hub.source === sourceChip.modelData.value ? Theme.bg : Theme.fg
                  }

                  MouseArea {
                    id: sourceMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: hub.setSource(sourceChip.modelData.value)
                  }
                }
              }
            }

            Row {
              id: searchRow
              anchors { top: sourceFlow.bottom; left: parent.left; right: parent.right; topMargin: 8 }
              height: 34
              spacing: 8

              Rectangle {
                width: parent.width - 42
                height: 34
                radius: 12
                color: Theme.card
                border.width: 1
                border.color: queryInput.activeFocus ? Theme.accent : "transparent"

                TextInput {
                  id: queryInput
                  anchors.fill: parent
                  anchors { leftMargin: 12; rightMargin: 12 }
                  verticalAlignment: TextInput.AlignVCenter
                  color: Theme.fg
                  font.pixelSize: 12
                  selectionColor: Theme.accent
                  selectedTextColor: Theme.bg
                  clip: true
                  onAccepted: hub.search(queryInput.text)
                  Keys.onEscapePressed: hub.closeModal()
                }

                // Placeholder pencarian (TextInput tidak punya placeholderTextColor)
                Text {
                  anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                  visible: queryInput.text.length === 0
                  text: "Cari wallpaper (mis. anime, nature)..."
                  color: Theme.dim
                  font.pixelSize: 12
                }
              }

              Rectangle {
                width: 34; height: 34; radius: 17
                color: searchMouse.containsMouse ? Theme.accent : Theme.card

                Text {
                  anchors.centerIn: parent
                  text: "search"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: searchMouse.containsMouse ? Theme.bg : Theme.accent
                }

                MouseArea {
                  id: searchMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: hub.search(queryInput.text)
                }
              }
            }

            Flow {
              id: sortFlow
              anchors { top: searchRow.bottom; left: parent.left; right: parent.right; topMargin: 8 }
              spacing: 6

              Repeater {
                model: hub.sorts

                Rectangle {
                  id: sortChip
                  required property var modelData
                  width: sortLabel.implicitWidth + 20
                  height: 26
                  radius: 13
                  color: hub.sort === sortChip.modelData.value
                    ? Theme.accent
                    : (sortMouse.containsMouse ? Theme.dim : Theme.card)

                  Text {
                    id: sortLabel
                    anchors.centerIn: parent
                    text: sortChip.modelData.label
                    font.pixelSize: 11
                    color: hub.sort === sortChip.modelData.value ? Theme.bg : Theme.fg
                  }

                  MouseArea {
                    id: sortMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      hub.sort = sortChip.modelData.value
                      hub.search(queryInput.text)
                    }
                  }
                }
              }
            }

            Flow {
              id: slideFlow
              anchors { top: sortFlow.bottom; left: parent.left; right: parent.right; topMargin: 8 }
              spacing: 6

              PanelChip {
                text: LocalWallpapers.slideshowEnabled ? "Slideshow: Ya" : "Slideshow: Tidak"
                active: LocalWallpapers.slideshowEnabled
                onClicked: LocalWallpapers.slideshowEnabled = !LocalWallpapers.slideshowEnabled
              }

              PanelChip {
                text: "Interval: " + LocalWallpapers.slideshowMinutes + "m"
                onClicked: {
                  const opts = [5, 15, 60]
                  const i = opts.indexOf(LocalWallpapers.slideshowMinutes)
                  LocalWallpapers.slideshowMinutes = opts[(i + 1) % opts.length]
                }
              }
            }

            Text {
              id: statusText
              anchors { top: slideFlow.bottom; left: parent.left; right: parent.right; topMargin: 6 }
              height: 14
              text: hub.statusText
              color: Theme.dim
              font.pixelSize: 10
              elide: Text.ElideRight
            }

            GridView {
              id: wallpaperGrid
              readonly property real gap: 10
              readonly property int cols: width < 460 ? 1 : 2

              anchors { top: statusText.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; topMargin: 6 }
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              cellWidth: width / cols
              cellHeight: (cellWidth - gap) * 0.5625 + 36
              model: hub.results

              delegate: Rectangle {
                id: tile
                required property var modelData
                width: wallpaperGrid.cellWidth - wallpaperGrid.gap
                height: wallpaperGrid.cellHeight - wallpaperGrid.gap
                radius: 12
                color: Theme.card
                border.width: hub.appliedId === tile.modelData.id ? 2 : 1
                border.color: hub.appliedId === tile.modelData.id ? Theme.accent : Theme.card

                Image {
                  anchors {
                    top: parent.top; left: parent.left; right: parent.right
                    topMargin: 6; leftMargin: 6; rightMargin: 6
                  }
                  height: parent.height - 28
                  source: tile.modelData.thumb
                  fillMode: Image.PreserveAspectCrop
                  asynchronous: true
                  sourceSize { width: 480; height: 270 }
                }

                Text {
                  anchors { left: parent.left; bottom: parent.bottom; leftMargin: 8; bottomMargin: 5; right: parent.right; rightMargin: 34 }
                  text: tile.modelData.source === "local"
                    ? (tile.modelData.name ?? "Lokal")
                    : tile.modelData.resolution
                  color: Theme.dim
                  font.pixelSize: 10
                  elide: Text.ElideRight
                }

                // Overlay status saat wallpaper sedang diterapkan
                Rectangle {
                  visible: hub.applyingId === tile.modelData.id
                  anchors.fill: parent
                  radius: 12
                  color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.7)

                  Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                      text: "progress_activity"
                      font.family: "Material Symbols Rounded"
                      font.pixelSize: 16
                      color: Theme.accent
                    }
                    Text {
                      text: "Menerapkan..."
                      color: Theme.fg
                      font.pixelSize: 11
                    }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: hub.applyWallpaper(tile.modelData)
                }

                // Favorit khusus wallpaper lokal
                Rectangle {
                  visible: tile.modelData.source === "local"
                  anchors { top: parent.top; right: parent.right; topMargin: 10; rightMargin: 10 }
                  width: 24; height: 24; radius: 12
                  color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.75)

                  Text {
                    anchors.centerIn: parent
                    readonly property bool fav: (LocalWallpapers.favorites ?? []).indexOf(tile.modelData.path) !== -1
                    text: fav ? "favorite" : "favorite_border"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    color: fav ? Theme.accent : Theme.fg
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: LocalWallpapers.toggleFavorite(tile.modelData.path)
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
