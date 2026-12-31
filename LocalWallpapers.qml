pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Wallpaper lokal (~/.local/share/wallpapers), favorit, dan slideshow
Singleton {
  id: local

  readonly property string favPath: (Quickshell.env("HOME") ?? "") + "/.local/state/quickshell/wallpaper-favorites.json"
  property var items: []
  property bool loading: false
  property var favorites: []
  readonly property bool slideshowEnabled: Settings.slideshowEnabled
  readonly property int slideshowMinutes: Settings.slideshowMinutes
  property string currentPath: ""
  property bool pendingSlideAfterScan: false
  property string pendingSlide: ""

  function scan() {
    if (scanProc.running) return
    local.loading = true
    scanProc.running = true
  }

  function isFavorite(path) {
    return (local.favorites ?? []).indexOf(String(path)) !== -1
  }

  function toggleFavorite(path) {
    const p = String(path ?? "")
    if (p === "") return
    const list = (local.favorites ?? []).slice()
    const i = list.indexOf(p)
    if (i === -1) list.push(p)
    else list.splice(i, 1)
    local.favorites = list
    saveProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", local.favPath, JSON.stringify(list)
    ])
  }

  function filtered(query) {
    const q = String(query ?? "").trim().toLowerCase()
    const list = local.items ?? []
    if (q === "") return list.slice()
    return list.filter(it => String(it.name).toLowerCase().indexOf(q) !== -1
      || String(it.path).toLowerCase().indexOf(q) !== -1)
  }

  function applyLocal(path) {
    const p = String(path ?? "")
    if (p === "" || applyProc.running) return false
    local.pendingSlide = p
    applyProc.exec([
      "awww", "img", p,
      "--transition-type", "grow",
      "--transition-duration", "0.5",
      "--transition-fps", "60"
    ])
    return true
  }

  function nextSlide() {
    if (local.items.length === 0) {
      local.pendingSlideAfterScan = true
      local.scan()
      return
    }
    const pool = local.items.length > 1
      ? local.items.filter(it => it.path !== local.currentPath)
      : local.items
    if (pool.length === 0) return
    const pick = pool[Math.floor(Math.random() * pool.length)]
    local.applyLocal(pick.path)
  }

  Process {
    id: loadFavProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", local.favPath]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          if (Array.isArray(data)) local.favorites = data.map(String)
        } catch (e) {}
      }
    }
  }

  Component.onCompleted: loadFavProc.running = true

  Process {
    id: scanProc
    command: [
      "sh", "-c",
      'find "$HOME/.local/share/wallpapers" -maxdepth 1 -type f ' +
      '\\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" \\) -print0 2>/dev/null | ' +
      'while IFS= read -r -d "" f; do ' +
      'dim=$(identify -format "%w %h" "$f" 2>/dev/null || echo "0 0"); ' +
      'mt=$(stat -c "%Y" "$f" 2>/dev/null || echo 0); ' +
      'printf "%s|%s|%s\\n" "$mt" "$f" "$dim"; ' +
      'done'
    ]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        for (const raw of text.split("\n")) {
          const s = raw.trim()
          if (s === "") continue
          const p1 = s.indexOf("|")
          if (p1 <= 0) continue
          const p2 = s.indexOf("|", p1 + 1)
          if (p2 <= 0) continue
          const mtime = Number(s.slice(0, p1)) || 0
          const path = s.slice(p1 + 1, p2)
          const dims = s.slice(p2 + 1).trim().split(/\s+/)
          const width = Number(dims[0]) || 0
          const height = Number(dims[1]) || 0
          const file = path.split("/").pop()
          const name = file.replace(/\.[^.]+$/, "")
          out.push({
            id: "local:" + path,
            path: path,
            thumb: "file://" + path,
            name: name,
            width: width,
            height: height,
            orientation: (width > 0 && height > 0) ? (width >= height ? "landscape" : "portrait") : "unknown",
            resolution: (width > 0 && height > 0) ? (width + "x" + height) : "Lokal",
            source: "local",
            mtime: mtime
          })
        }
        local.items = out
        local.loading = false
        if (local.pendingSlideAfterScan) {
          local.pendingSlideAfterScan = false
          local.nextSlide()
        }
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (local.loading) local.loading = false
    }
  }

  Process {
    id: applyProc
    stdout: StdioCollector {
      onStreamFinished: {
        if (local.pendingSlide !== "") {
          local.currentPath = local.pendingSlide
          local.pendingSlide = ""
        }
      }
    }
  }

  Process {
    id: saveProc
    onExited: (exitCode, exitStatus) => {}
  }

  Timer {
    interval: local.slideshowMinutes * 60000
    running: local.slideshowEnabled
    repeat: true
    onTriggered: local.nextSlide()
  }
}
