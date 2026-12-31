import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../services"

PanelWindow {
  id: launcher
  property var pal: Theme
  property bool open: false
  property string mode: "apps"
  property string query: ""
  property int selected: 0
  property var clipItems: []
  property bool clipLoading: false
  property var emojiItems: []
  property bool emojiLoading: false
  property string calcExpr: ""
  property string calcResult: ""
  property string calcFor: ""
  property bool calcRunning: false
  property bool calcPending: false
  property var recentApps: []
  property var fileResults: []
  property bool fileLoading: false
  property string fileTerm: ""
  readonly property string recentPath: (Quickshell.env("HOME") ?? "") + "/.local/state/quickshell/launcher-recents.json"

  readonly property var apps: DesktopEntries.applications.values ?? []
  readonly property var toplevels: ToplevelManager.toplevels.values ?? []
  readonly property var results: launcher.buildResults()

  function calcInputFor(q) {
    const t = String(q ?? "").trim()
    if (t === "") return ""
    if (t.startsWith("=")) return t.slice(1).trim()
    if (/^[0-9+\-*/().,%^!\s]+$/.test(t) && /[0-9]/.test(t) && /[+\-*/^%!()]/.test(t)) return t
    return ""
  }

  function isFileQuery(q) {
    const t = String(q ?? "").trim()
    return t.startsWith("/") || t.startsWith("file:")
  }

  function requestFileSearch() {
    if (!launcher.isFileQuery(launcher.query)) {
      fileTimer.stop()
      launcher.fileResults = []
      launcher.fileTerm = ""
      launcher.fileLoading = false
      return
    }
    fileTimer.restart()
  }

  function runFileSearch() {
    const raw = String(launcher.query ?? "").trim()
    const term = raw.startsWith("file:") ? raw.slice(5).trim() : raw
    if (term === "") {
      launcher.fileResults = []
      launcher.fileLoading = false
      return
    }
    launcher.fileTerm = term
    launcher.fileLoading = true
    fileProc.exec([
      "sh", "-c",
      'term="$1"; find "$HOME" -maxdepth 4 -iname "*$term*" ' +
      '-not -path "*/.git/*" -not -path "*/node_modules/*" -not -path "*/.cache/*" ' +
      '-not -path "*/.local/share/Trash/*" -print 2>/dev/null | head -20',
      "sh", term
    ])
  }

  function recordRecent(id) {
    const key = String(id ?? "")
    if (key === "") return
    const list = (launcher.recentApps ?? []).filter(x => x !== key)
    list.unshift(key)
    launcher.recentApps = list.slice(0, 8)
    recentsSaveProc.exec([
      "sh", "-c",
      'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
      "sh", launcher.recentPath, JSON.stringify(launcher.recentApps)
    ])
  }

  function requestCalc() {
    const expr = launcher.calcInputFor(launcher.query)
    if (expr === "") {
      calcTimer.stop()
      launcher.calcExpr = ""
      launcher.calcResult = ""
      launcher.calcRunning = false
      launcher.calcPending = false
      return
    }
    launcher.calcExpr = expr
    launcher.calcResult = ""
    if (calcProc.running) launcher.calcPending = true
    else calcTimer.restart()
  }

  function runCalc() {
    const expr = launcher.calcExpr
    if (expr === "") return
    if (calcProc.running) {
      launcher.calcPending = true
      return
    }
    launcher.calcFor = expr
    launcher.calcRunning = true
    calcProc.exec(["qalc", "-t", expr])
  }

  function isFocused() {
    const focused = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? ""
    return (launcher.screen?.name ?? "") === focused
  }

  function buildResults() {
    const q = String(launcher.query ?? "").trim().toLowerCase()
    if (launcher.mode === "windows") {
      const list = (launcher.toplevels ?? []).filter(t => t && (t.title || t.appId))
      const scored = []
      for (const t of list) {
        const title = String(t.title || t.appId || "")
        const appId = String(t.appId || "")
        const hay = (title + " " + appId).toLowerCase()
        if (q !== "" && hay.indexOf(q) === -1) continue
        let rank = 2
        if (q !== "") {
          if (title.toLowerCase().indexOf(q) === 0) rank = 0
          else if (title.toLowerCase().indexOf(q) !== -1) rank = 1
        }
        scored.push({
          type: "window",
          id: "window:" + appId + ":" + title,
          name: title,
          comment: appId,
          icon: DesktopEntries.heuristicLookup(appId)?.icon ?? appId,
          window: t,
          rank: rank,
          active: !!t.activated
        })
      }
      scored.sort((a, b) => (b.active ? 1 : 0) - (a.active ? 1 : 0) || a.rank - b.rank || a.name.localeCompare(b.name))
      return scored
    }
    if (launcher.mode === "apps") {
      if (launcher.isFileQuery(launcher.query)) {
        if (launcher.fileLoading && (launcher.fileResults ?? []).length === 0)
          return [{ type: "info", id: "file-loading", name: "Mencari file...", comment: launcher.fileTerm, icon: "search" }]
        return launcher.fileResults ?? []
      }
      const expr = launcher.calcInputFor(launcher.query)
      if (expr !== "" && expr === launcher.calcExpr) {
        if (launcher.calcRunning || launcher.calcPending)
          return [{ type: "calc", id: "calc", name: "Menghitung...", comment: expr, icon: "calculate" }]
        if (launcher.calcResult !== "")
          return [{
            type: "calc",
            id: "calc",
            name: launcher.calcResult,
            comment: "Salin hasil: " + expr,
            icon: "calculate",
            calcValue: launcher.calcResult
          }]
        return []
      }
    }
    if (launcher.mode === "clipboard") {
      const items = launcher.clipItems ?? []
      if (q === "") return items
      return items.filter(it => String(it.preview).toLowerCase().indexOf(q) !== -1)
    }
    if (launcher.mode === "emoji") {
      const items = launcher.emojiItems ?? []
      if (q === "") return items
      const tokensE = q.split(/\s+/)
      return items.filter(it => {
        const hay = String(it.keywords ?? "")
        for (const t of tokensE) {
          if (hay.indexOf(t) === -1) return false
        }
        return true
      })
    }
    const tokens = q === "" ? [] : q.split(/\s+/)
    const scored = []
    for (const entry of launcher.apps) {
      if (!entry || entry.noDisplay || !entry.name) continue
      const name = String(entry.name).toLowerCase()
      const hay = (name + " " + (entry.genericName ?? "") + " " + (entry.comment ?? "") + " "
        + (entry.keywords ?? "") + " " + (entry.id ?? "")).toLowerCase()
      let ok = true
      for (const t of tokens) {
        if (hay.indexOf(t) === -1) { ok = false; break }
      }
      if (!ok) continue
      let rank = 2
      if (tokens.length > 0) {
        if (name.indexOf(q) === 0) rank = 0
        else if (name.indexOf(tokens[0]) === 0) rank = 1
        else if (name.indexOf(tokens[0]) !== -1) rank = 1
      }
      const recentIdx = (launcher.recentApps ?? []).indexOf(String(entry.id ?? ""))
      if (tokens.length === 0 && recentIdx !== -1) rank = -100 + recentIdx
      else if (recentIdx !== -1) rank -= 0.5
      scored.push({ entry: entry, rank: rank, name: name })
    }
    scored.sort((a, b) => a.rank - b.rank || a.name.localeCompare(b.name))
    const mapped = scored.map(s => s.entry)
    if (mapped.length === 0 && q !== "" && launcher.calcInputFor(launcher.query) === "") {
      return [{
        type: "web",
        id: "web:" + q,
        name: "Cari di web: " + launcher.query,
        comment: "Buka pencarian web",
        icon: "search",
        url: "https://www.google.com/search?q=" + encodeURIComponent(launcher.query)
      }]
    }
    return mapped
  }

  function openApps() {
    launcher.mode = "apps"
    launcher.query = ""
    launcher.selected = 0
    launcher.calcExpr = ""
    launcher.calcResult = ""
    launcher.open = true
    queryInput.text = ""
    queryInput.forceActiveFocus()
  }

  function openWindows() {
    launcher.mode = "windows"
    launcher.query = ""
    launcher.selected = 0
    launcher.calcExpr = ""
    launcher.calcResult = ""
    launcher.open = true
    queryInput.text = ""
    queryInput.forceActiveFocus()
  }

  function openClipboard() {
    launcher.mode = "clipboard"
    launcher.query = ""
    launcher.selected = 0
    launcher.clipItems = []
    launcher.clipLoading = true
    launcher.open = true
    queryInput.text = ""
    queryInput.forceActiveFocus()
    if (!clipProc.running) clipProc.running = true
  }

  function openEmoji() {
    launcher.mode = "emoji"
    launcher.query = ""
    launcher.selected = 0
    launcher.emojiLoading = launcher.emojiItems.length === 0
    launcher.open = true
    queryInput.text = ""
    queryInput.forceActiveFocus()
    if (launcher.emojiItems.length === 0 && !emojiProc.running) emojiProc.running = true
  }

  function close() {
    launcher.open = false
  }

  function moveSelection(delta) {
    const n = launcher.results.length
    if (n === 0) return
    launcher.selected = (launcher.selected + delta + n) % n
    resultList.positionViewAtIndex(launcher.selected, ListView.Contain)
  }

  function activateSelected() {
    const items = launcher.results
    if (items.length === 0) return
    const item = items[Math.min(launcher.selected, items.length - 1)]
    if (launcher.mode === "clipboard") launcher.copyClip(item)
    else if (launcher.mode === "emoji") launcher.copyEmoji(item)
    else if (launcher.mode === "windows") launcher.focusWindow(item)
    else if (item.type === "calc") launcher.copyCalc(item)
    else if (item.type === "file") launcher.runFile(item)
    else if (item.type === "web") launcher.openWeb(item)
    else if (item.type === "info") return
    else launcher.runEntry(item)
  }

  function runFile(item) {
    launcher.close()
    if (item?.path) Quickshell.execDetached(["xdg-open", String(item.path)])
  }

  function openWeb(item) {
    launcher.close()
    if (item?.url) Quickshell.execDetached(["xdg-open", String(item.url)])
  }

  function deleteSelectedClip() {
    if (launcher.mode !== "clipboard") return
    const items = launcher.results
    const item = items[Math.min(launcher.selected, Math.max(0, items.length - 1))]
    if (!item) return
    clipDeleteProc.exec([
      "sh", "-c",
      "cliphist list | awk -v id=\"$1\" -F \"\\t\" '$1 == id' | cliphist delete",
      "sh", String(item.id)
    ])
  }

  function focusWindow(item) {
    launcher.close()
    if (item?.window) item.window.activate()
  }

  function copyCalc(item) {
    launcher.close()
    if (item?.calcValue) copyProc.exec(["wl-copy", String(item.calcValue)])
  }

  function runEntry(entry) {
    launcher.close()
    launcher.recordRecent(entry?.id)
    entry.execute()
  }

  function copyClip(item) {
    launcher.close()
    copyProc.exec(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", String(item.id)])
  }

  function copyEmoji(item) {
    launcher.close()
    copyProc.exec(["wl-copy", String(item.char)])
  }

  Connections {
    target: Ipc
    function onLauncherToggleRequested() {
      if (!launcher.isFocused()) return
      if (launcher.open && launcher.mode === "apps") launcher.close()
      else launcher.openApps()
    }
    function onClipboardToggleRequested() {
      if (!launcher.isFocused()) return
      if (launcher.open && launcher.mode === "clipboard") launcher.close()
      else launcher.openClipboard()
    }
    function onEmojiToggleRequested() {
      if (!launcher.isFocused()) return
      if (launcher.open && launcher.mode === "emoji") launcher.close()
      else launcher.openEmoji()
    }
    function onWindowsToggleRequested() {
      if (!launcher.isFocused()) return
      if (launcher.open && launcher.mode === "windows") launcher.close()
      else launcher.openWindows()
    }
  }

  Timer {
    id: calcTimer
    interval: 220
    repeat: false
    onTriggered: launcher.runCalc()
  }

  Process {
    id: calcProc
    stdout: StdioCollector {
      onStreamFinished: {
        launcher.calcRunning = false
        const out = (text.trim().split(/\r?\n/)[0] ?? "").trim()
        if (launcher.calcFor === launcher.calcExpr)
          launcher.calcResult = out.toLowerCase().startsWith("error") ? "" : out
        if (launcher.calcPending) {
          launcher.calcPending = false
          launcher.runCalc()
        }
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0 && launcher.calcFor === launcher.calcExpr)
        launcher.calcResult = ""
      launcher.calcRunning = false
    }
  }

  Process {
    id: clipProc
    command: ["cliphist", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        for (const line of text.split("\n")) {
          if (line === "") continue
          const tab = line.indexOf("\t")
          if (tab <= 0) continue
          const preview = line.slice(tab + 1).replace(/\s+/g, " ").trim()
          out.push({
            id: line.slice(0, tab),
            preview: preview,
            isImage: /^\[\[ binary data .*\b(png|jpe?g|webp)\b/.test(preview)
          })
        }
        launcher.clipItems = out
        launcher.clipLoading = false
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (launcher.clipLoading) launcher.clipLoading = false
    }
  }

  Process {
    id: clipDeleteProc
    onExited: (exitCode, exitStatus) => {
      if (launcher.mode === "clipboard" && !clipProc.running) clipProc.running = true
      launcher.selected = Math.max(0, Math.min(launcher.selected, Math.max(0, launcher.results.length - 1)))
    }
  }

  Process {
    id: fileProc
    onExited: (exitCode, exitStatus) => {
      launcher.fileLoading = false
    }
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        for (const raw of text.split("\n")) {
          const p = raw.trim()
          if (p === "") continue
          const file = p.split("/").pop()
          out.push({
            type: "file",
            id: "file:" + p,
            name: file,
            comment: p,
            path: p,
            icon: "text-x-generic"
          })
        }
        launcher.fileResults = out
        launcher.fileLoading = false
      }
    }
  }

  Process {
    id: recentsLoadProc
    command: ["sh", "-c", 'cat "$1" 2>/dev/null || true', "sh", launcher.recentPath]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          if (Array.isArray(data)) launcher.recentApps = data.map(String).slice(0, 8)
        } catch (e) {}
      }
    }
  }

  Process {
    id: recentsSaveProc
    onExited: (exitCode, exitStatus) => {}
  }

  Component.onCompleted: recentsLoadProc.running = true

  Timer {
    id: fileTimer
    interval: 260
    repeat: false
    onTriggered: launcher.runFileSearch()
  }

  // Data emoji: utamakan gemoji (oh-my-zsh), fallback CSV rofimoji
  Process {
    id: emojiProc
    command: ["sh", "-c", 'cat /usr/share/oh-my-zsh/plugins/emoji/gemoji_db.json 2>/dev/null || cat /usr/lib/python3*/site-packages/picker/data/emojis_*.csv']
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        const t = text.trim()
        if (t.startsWith("[")) {
          try {
            for (const e of JSON.parse(t)) {
              if (!e || !e.emoji) continue
              const keys = [e.description ?? ""].concat(
                e.aliases ?? [], e.tags ?? [], [e.category ?? ""]).join(" ").toLowerCase()
              out.push({ char: e.emoji, label: e.description ?? "", keywords: keys })
            }
          } catch (e) {}
        } else {
          for (const line of t.split("\n")) {
            const s = line.trim()
            if (s === "") continue
            const sp = s.indexOf(" ")
            if (sp <= 0) continue
            const ch = s.slice(0, sp)
            const rest = s.slice(sp + 1)
            out.push({ char: ch, label: rest.split(" <small>")[0].trim(), keywords: rest.toLowerCase() })
          }
        }
        launcher.emojiItems = out
        launcher.emojiLoading = false
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (launcher.emojiLoading) launcher.emojiLoading = false
    }
  }

  Process {
    id: copyProc
    onExited: (exitCode, exitStatus) => {}
  }

  onVisibleChanged: {
    if (visible) queryInput.forceActiveFocus()
  }
  onResultsChanged: {
    if (launcher.selected >= launcher.results.length) {
      launcher.selected = Math.max(0, launcher.results.length - 1)
    }
  }

  WlrLayershell.namespace: "launcher"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  exclusiveZone: -1
  anchors { top: true; bottom: true; left: true; right: true }
  visible: open
  color: "transparent"

  Rectangle {
    id: backdrop
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.45)
    focus: true
    Keys.onEscapePressed: launcher.close()

    // Klik area luar kartu untuk menutup
    MouseArea {
      anchors.fill: parent
      onClicked: launcher.close()
    }

    Rectangle {
      id: card
      anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: Math.max(80, Math.round(parent.height * 0.12)) }
      width: Math.min(700, parent.width - 80)
      height: Math.min(460, parent.height - 200)
      radius: 18
      color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.94)
      border.width: 1
      border.color: pal.card

      // Cegah klik pada kartu menutup launcher
      MouseArea { anchors.fill: parent }

      Row {
        id: searchRow
        anchors {
          top: parent.top; left: parent.left; right: parent.right
          topMargin: 12; leftMargin: 14; rightMargin: 14
        }
        height: 34
        spacing: 10

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: launcher.mode === "clipboard"
            ? "content_paste"
            : (launcher.mode === "emoji" ? "emoji_emotions" : "search")
          font.family: "Material Symbols Rounded"
          font.pixelSize: 20
          color: pal.accent
        }

        Item {
          width: parent.width - 34
          height: 34

          TextInput {
            id: queryInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: pal.fg
            font.pixelSize: 14
            selectionColor: pal.accent
            selectedTextColor: pal.bg
            clip: true
            onTextChanged: {
              launcher.query = queryInput.text
              launcher.selected = 0
              if (launcher.mode === "apps") {
                launcher.requestCalc()
                launcher.requestFileSearch()
              }
            }
            onAccepted: launcher.activateSelected()
            Keys.onUpPressed: launcher.moveSelection(-1)
            Keys.onDownPressed: launcher.moveSelection(1)
            Keys.onDeletePressed: launcher.deleteSelectedClip()
            Keys.onEscapePressed: launcher.close()
          }

          Text {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            visible: queryInput.text.length === 0
            text: launcher.mode === "clipboard"
              ? "Cari clipboard..."
              : (launcher.mode === "emoji"
                ? "Cari emoji..."
                : (launcher.mode === "windows"
                  ? "Cari jendela..."
                  : "Cari aplikasi, =ekspresi, /file atau file:nama..."))
            color: pal.dim
            font.pixelSize: 14
          }
        }
      }

      Rectangle {
        id: divider
        anchors { top: searchRow.bottom; left: parent.left; right: parent.right; topMargin: 10 }
        height: 1
        color: pal.card
      }

      ListView {
        id: resultList
        anchors {
          top: divider.bottom; left: parent.left; right: parent.right; bottom: hintRow.top
          topMargin: 6; leftMargin: 8; rightMargin: 8; bottomMargin: 4
        }
        clip: true
        spacing: 2
        model: launcher.results
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: launcher.selected

        delegate: Rectangle {
          id: row
          required property var modelData
          required property int index
          readonly property bool isClip: launcher.mode === "clipboard"
          readonly property bool isEmoji: launcher.mode === "emoji"
          readonly property bool isCalc: row.modelData?.type === "calc"
          readonly property bool isWindow: row.modelData?.type === "window"

          width: resultList.width
          height: 44
          radius: 10
          color: row.index === launcher.selected
            ? pal.accent
            : (rowMouse.containsMouse ? pal.card : "transparent")

          Row {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
            spacing: 10

            Item {
              width: 24; height: 24
              anchors.verticalCenter: parent.verticalCenter

              IconImage {
                anchors.fill: parent
                visible: !row.isClip && !row.isEmoji && !row.isCalc
                source: (row.isClip || row.isEmoji || row.isCalc) ? "" : Quickshell.iconPath(row.modelData.icon || row.modelData.id, "application-x-executable")
              }
              Text {
                anchors.centerIn: parent
                visible: row.isClip && !row.modelData?.isImage
                text: "content_paste"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: row.index === launcher.selected ? pal.bg : pal.accent
              }
              Text {
                anchors.centerIn: parent
                visible: row.isClip && !!row.modelData?.isImage
                text: "image"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: row.index === launcher.selected ? pal.bg : pal.accent
              }
              Text {
                anchors.centerIn: parent
                visible: row.isCalc
                text: "calculate"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 19
                color: row.index === launcher.selected ? pal.bg : pal.accent
              }
              Text {
                anchors.centerIn: parent
                visible: row.isEmoji
                text: row.isEmoji ? row.modelData.char : ""
                font.pixelSize: 20
                color: row.index === launcher.selected ? pal.bg : pal.fg
              }
            }

            Column {
              width: parent.width - 24 - 10
              anchors.verticalCenter: parent.verticalCenter
              spacing: 1

              Text {
                width: parent.width
                text: row.isClip
                  ? row.modelData.preview
                  : (row.isEmoji ? row.modelData.label : (row.modelData.name ?? ""))
                color: row.index === launcher.selected ? pal.bg : pal.fg
                font.pixelSize: 13
                font.weight: (row.isClip || row.isEmoji) ? Font.Normal : Font.DemiBold
                elide: Text.ElideRight
                textFormat: Text.PlainText
              }
              Text {
                width: parent.width
                visible: !row.isClip && !row.isEmoji && text !== ""
                text: (row.isClip || row.isEmoji) ? "" : (row.modelData.comment ?? "")
                color: row.index === launcher.selected ? pal.bg : pal.dim
                font.pixelSize: 10
                elide: Text.ElideRight
              }
            }
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: launcher.selected = row.index
            onClicked: {
              launcher.selected = row.index
              launcher.activateSelected()
            }
          }
        }
      }

      Text {
        anchors.centerIn: resultList
        visible: !launcher.clipLoading && !launcher.emojiLoading && launcher.results.length === 0
        text: launcher.mode === "clipboard"
          ? "Clipboard kosong"
          : (launcher.mode === "emoji"
            ? "Tidak ada emoji"
            : (launcher.mode === "windows" ? "Tidak ada jendela" : "Tidak ada aplikasi"))
        color: pal.dim
        font.pixelSize: 12
      }

      Text {
        anchors.centerIn: resultList
        visible: launcher.clipLoading || launcher.emojiLoading
        text: launcher.clipLoading ? "Memuat clipboard..." : "Memuat emoji..."
        color: pal.dim
        font.pixelSize: 12
      }

      Text {
        id: hintRow
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 10 }
        height: 16
        text: launcher.mode === "apps"
          ? "↑↓ pilih • Enter jalankan • =hitung • / atau file: cari file • ketik bebas cari web • Esc"
          : (launcher.mode === "windows"
            ? "↑↓ pilih • Enter fokus • Esc tutup"
            : (launcher.mode === "clipboard"
              ? "↑↓ pilih • Enter salin • Del hapus item • Esc tutup"
              : "↑↓ pilih • Enter salin • Esc tutup"))
        color: pal.dim
        font.pixelSize: 10
      }
    }
  }
}
