import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import "../services"
import "../components"

// Panel Sistem: audio, profil daya, metrik, proses, idle, jadwal, jaringan opsional
Item {
  id: panel
  property var pal: Theme.resolvePalette(parent)
  property string settingsPanel: ""

  onVisibleChanged: if (!visible) audioMenu = ""

  // Audio: track semua kandidat sink/source agar pilihan device lengkap dan reaktif
  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
  PwObjectTracker { objects: panel.audioSinkCandidates }
  PwObjectTracker { objects: panel.audioSourceCandidates }
  PwObjectTracker { objects: panel.appStreams }
  readonly property var audioSinkCandidates: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.isSink && !n.isStream && (n.type & PwNodeType.Audio) !== 0)
  readonly property var audioSourceCandidates: (Pipewire.nodes.values ?? []).filter(n =>
    n && !n.isSink && !n.isStream && (n.type & PwNodeType.Audio) !== 0)
  readonly property var audioSinks: audioSinkCandidates.filter(n => n.ready)
  readonly property var audioSources: audioSourceCandidates.filter(n => n.ready)
  readonly property bool hasAudio: audioSinks.length > 0 || audioSources.length > 0
  readonly property var defaultSinkAudio: Pipewire.defaultAudioSink?.audio ?? null
  readonly property var defaultSourceAudio: Pipewire.defaultAudioSource?.audio ?? null
  readonly property int sinkPercent: Math.round((panel.defaultSinkAudio?.volume ?? 0) * 100)
  readonly property int sourcePercent: Math.round((panel.defaultSourceAudio?.volume ?? 0) * 100)
  readonly property string defaultSinkName: panel.shortAudioName(Pipewire.defaultAudioSink)
  readonly property string defaultSourceName: panel.shortAudioName(Pipewire.defaultAudioSource)
  readonly property var appStreams: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.isStream && n.isSink && (n.type & PwNodeType.Audio) !== 0)

  function streamName(node) {
    if (!node) return ""
    const p = node.properties ?? {}
    return String(p["application.name"] || p["media.name"] || node.description || node.nickname || node.name || ("#" + node.id))
  }

  function audioName(node) {
    if (!node) return ""
    return String(node.description || node.nickname || node.properties?.["node.description"] || node.name || ("#" + node.id))
  }

  function shortAudioName(node) {
    const n = panel.audioName(node)
    if (n === "") return "-"
    return n.replace(/\s*Analog Stereo$/i, "")
      .replace(/\s*Digital Stereo.*$/i, "")
      .replace(/\s*\(.*\)$/i, "")
      .trim() || n
  }

  property string audioMenu: ""
  readonly property var audioMenuItems: panel.audioMenu === "output" ? panel.audioSinks : panel.audioSources
  readonly property var currentAudioNode: panel.audioMenu === "output" ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource

  function toggleAudioMenu(kind) {
    panel.audioMenu = panel.audioMenu === kind ? "" : kind
  }

  function chooseAudio(node) {
    if (!node) return
    if (panel.audioMenu === "output") panel.setSink(node)
    else if (panel.audioMenu === "input") panel.setSource(node)
    panel.audioMenu = ""
  }

  function setSink(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSink = node
  }

  function setSource(node) {
    if (!node) return
    Pipewire.preferredDefaultAudioSource = node
  }

  // Wi-Fi: hanya tampil jika perangkat Wi-Fi terdeteksi
  readonly property var wifiDevice: (Networking.devices.values ?? []).find(d => d?.type === DeviceType.Wifi) ?? null
  readonly property bool hasWifi: wifiDevice !== null
  readonly property var wifiNetworks: (wifiDevice?.networks?.values ?? []).slice().sort((a, b) =>
    (b?.connected ? 1 : 0) - (a?.connected ? 1 : 0) || (b?.signalStrength ?? 0) - (a?.signalStrength ?? 0))
  property var wifiSelected: null
  property string wifiPassword: ""

  function toggleWifi() {
    Networking.wifiEnabled = !Networking.wifiEnabled
  }

  function toggleWifiScan() {
    if (!panel.wifiDevice) return
    panel.wifiDevice.scannerEnabled = !panel.wifiDevice.scannerEnabled
  }

  function chooseWifi(net) {
    if (!net) return
    if (net.connected) {
      net.disconnect()
      return
    }
    if (net.known || net.security === WifiSecurityType.Open) {
      net.connect()
    } else {
      panel.wifiPassword = ""
      panel.wifiSelected = net
      wifiPassInput.forceActiveFocus()
    }
  }

  function submitWifiPassword() {
    if (!panel.wifiSelected) return
    panel.wifiSelected.connectWithPsk(panel.wifiPassword)
    panel.wifiSelected = null
    panel.wifiPassword = ""
  }

  // Bluetooth: hanya tampil jika adapter tersedia
  readonly property var btAdapter: Bluetooth.defaultAdapter ?? null
  readonly property bool hasBluetooth: btAdapter !== null
  readonly property var btDevices: {
    const adv = panel.btAdapter
    if (!adv) return []
    const list = (adv.devices?.values ?? []).filter(d => d && (d.paired || d.bonded || d.connected || adv.discovering))
    return list.slice().sort((a, b) => (b.connected ? 1 : 0) - (a.connected ? 1 : 0) || String(a.name ?? "").localeCompare(String(b.name ?? "")))
  }

  function btName(d) {
    if (!d) return ""
    return String(d.name || d.deviceName || d.address || "")
  }

  function toggleBt() {
    if (panel.btAdapter) panel.btAdapter.enabled = !panel.btAdapter.enabled
  }

  function toggleBtScan() {
    if (!panel.btAdapter) return
    panel.btAdapter.discovering = !panel.btAdapter.discovering
  }

  function toggleBtDevice(d) {
    if (!d) return
    if (d.connected) d.disconnect()
    else d.connect()
  }

  // Baterai (hanya laptop)
  readonly property var battery: UPower.displayDevice ?? null
  readonly property bool hasBattery: !!battery && battery.isLaptopBattery
  readonly property string batteryState: {
    if (!panel.battery) return ""
    switch (panel.battery.state) {
      case UPowerDeviceState.Charging: return "Mengisi"
      case UPowerDeviceState.Discharging: return "Mengosongkan"
      case UPowerDeviceState.FullyCharged: return "Penuh"
      case UPowerDeviceState.Empty: return "Kosong"
      case UPowerDeviceState.PendingCharge: return "Menunggu isi"
      case UPowerDeviceState.PendingDischarge: return "Menunggu kosong"
      default: return ""
    }
  }

  readonly property string batteryDetail: {
    if (!panel.battery) return ""
    const parts = []
    const full = Number(panel.battery.energyFull ?? 0)
    const design = Number(panel.battery.energyFullDesign ?? 0)
    if (full > 0 && design > 0) parts.push("Kesehatan " + Math.round(100 * full / design) + "%")
    if (panel.battery.chargeCycles !== undefined && panel.battery.chargeCycles !== null && Number(panel.battery.chargeCycles) > 0)
      parts.push("Siklus " + panel.battery.chargeCycles)
    if (Number(panel.battery.energyRate ?? 0) > 0)
      parts.push((Number(panel.battery.energyRate) / 1000).toFixed(1) + " W")
    const toEmpty = Number(panel.battery.timeToEmpty ?? 0)
    if (toEmpty > 0) parts.push("Sisa " + panel.formatDuration(toEmpty))
    const toFull = Number(panel.battery.timeToFull ?? 0)
    if (toFull > 0) parts.push("Penuh " + panel.formatDuration(toFull))
    if (panel.batteryState !== "") parts.unshift(panel.batteryState)
    return parts.join(" • ")
  }

  function formatDuration(sec) {
    const total = Math.max(0, Math.floor(Number(sec) || 0))
    const h = Math.floor(total / 3600)
    const m = Math.floor((total % 3600) / 60)
    if (h > 0) return h + "j " + m + "m"
    return m + "m"
  }

  // Profil daya (hanya jika power-profiles-daemon tersedia)
  property var powerProfiles: []
  property string currentProfile: ""

  function refreshPowerProfiles() {
    if (!powerListProc.running) powerListProc.running = true
  }

  function setPowerProfile(value) {
    if (powerSetProc.running) return
    powerSetProc.exec(["powerprofilesctl", "set", value])
  }

  readonly property var powerOptions: {
    const order = ["power-saver", "balanced", "performance"]
    const list = order.filter(p => (panel.powerProfiles ?? []).indexOf(p) !== -1)
    for (const p of (panel.powerProfiles ?? [])) if (list.indexOf(p) === -1) list.push(p)
    return list
  }

  function powerLabel(value) {
    if (value === "performance") return "Performa"
    if (value === "balanced") return "Seimbang"
    if (value === "power-saver") return "Hemat"
    return value
  }

  // Ringkasan sistem
  property string uptimeText: "-"
  property string loadText: "-"
  property string diskText: ""
  property var temps: []
  property var topProcs: []
  property int ramPercent: 0
  property int diskPercent: 0

  readonly property string loadShort: {
    const p = String(panel.loadText ?? "").split("/")[0].trim()
    return p === "" || p === "-" ? "-" : p.replace(".", ",")
  }

  readonly property var metricItems: [
    { label: "RAM", value: panel.ramPercent + "%" },
    { label: "Disk", value: panel.diskPercent > 0 ? panel.diskPercent + "%" : "-" },
    { label: "Suhu", value: panel.temps.length > 0 ? Math.round(panel.temps[0].value) + "°" : "-" },
    { label: "Load", value: panel.loadShort }
  ]

  function formatUptime(sec) {
    const s = Math.max(0, Math.floor(sec))
    const d = Math.floor(s / 86400)
    const h = Math.floor((s % 86400) / 3600)
    const m = Math.floor((s % 3600) / 60)
    if (d > 0) return d + "h " + h + "j " + m + "m"
    if (h > 0) return h + "j " + m + "m"
    return m + "m"
  }

  function parseSensors(out) {
    const found = []
    const seen = {}
    let chip = ""
    for (const raw of out.split("\n")) {
      const line = raw
      if (line.trim() === "") continue
      if (!/^\s/.test(line) && line.indexOf(":") === -1) {
        chip = line.trim().toLowerCase()
        continue
      }
      const m = line.match(/^\s*(Tctl|Tdie|edge|Composite|Sensor 1|Package id 0):\s+\+?([0-9.]+)\s*°C/)
      if (!m) continue
      const v = Math.round(Number(m[2]) * 10) / 10
      let label = "Suhu"
      if (chip.indexOf("nvme") !== -1) label = "NVMe"
      else if (chip.indexOf("amdgpu") !== -1 || chip.indexOf("radeon") !== -1) label = "GPU"
      else if (chip.indexOf("k10temp") !== -1 || chip.indexOf("zenpower") !== -1 || chip.indexOf("coretemp") !== -1) label = "CPU"
      else if (chip.indexOf("acpitz") !== -1) label = "ACPI"
      else label = chip.split("-")[0].toUpperCase()
      if (seen[label]) continue
      seen[label] = true
      found.push({ label: label, value: v })
      if (found.length >= 4) break
    }
    panel.temps = found
  }

  function openBtop() {
    Quickshell.execDetached(["kitty", "-e", "btop"])
  }

  FileView {
    id: uptimeFile
    path: "/proc/uptime"
    onLoaded: {
      const s = Number((text().trim().split(/\s+/)[0]) || 0)
      panel.uptimeText = panel.formatUptime(s)
    }
  }

  FileView {
    id: loadFile
    path: "/proc/loadavg"
    onLoaded: {
      const p = text().trim().split(/\s+/)
      if (p.length >= 3) panel.loadText = p[0] + " / " + p[1] + " / " + p[2]
    }
  }

  Process {
    id: diskProc
    command: ["sh", "-c", "LC_ALL=C df -h --output=size,used,pcent / | tail -n 1"]
    stdout: StdioCollector {
      onStreamFinished: {
        const p = text.trim().split(/\s+/)
        if (p.length >= 3) {
          panel.diskText = p[1] + " / " + p[0] + " (" + p[2] + ")"
          panel.diskPercent = parseInt(p[2], 10) || 0
        } else {
          panel.diskText = ""
          panel.diskPercent = 0
        }
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) {
        panel.diskText = ""
        panel.diskPercent = 0
      }
    }
  }

  FileView {
    id: memInfo
    path: "/proc/meminfo"
    onLoaded: {
      const t = text().match(/MemTotal:\s+(\d+)/)
      const a = text().match(/MemAvailable:\s+(\d+)/)
      if (t && a) panel.ramPercent = Math.round(100 - 100 * Number(a[1]) / Number(t[1]))
    }
  }

  Process {
    id: sensorsProc
    command: ["sensors"]
    stdout: StdioCollector {
      onStreamFinished: panel.parseSensors(text)
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) panel.temps = []
    }
  }

  Process {
    id: psProc
    command: ["sh", "-c", "LC_ALL=C ps -eo pid,comm,%cpu --sort=-%cpu --no-headers 2>/dev/null | head -8"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        for (const raw of text.split("\n")) {
          const line = raw.trim()
          if (line === "") continue
          const m = line.match(/^(\d+)\s+(.+?)\s+([\d.,]+)$/)
          if (!m) continue
          const cpu = Number(String(m[3]).replace(",", "."))
          if (isNaN(cpu)) continue
          out.push({ pid: Number(m[1]), name: m[2].trim(), cpu: cpu })
        }
        panel.topProcs = out
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) panel.topProcs = []
    }
  }

  Process {
    id: killProc
    onExited: (exitCode, exitStatus) => {
      if (!psProc.running) psProc.running = true
    }
  }

  function killProcess(proc) {
    if (!proc || killProc.running) return
    killProc.exec(["sh", "-c", 'kill -TERM "$1" 2>/dev/null || true', "sh", String(proc.pid)])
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
        panel.powerProfiles = out
        panel.currentProfile = cur
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) {
        panel.powerProfiles = []
        panel.currentProfile = ""
      }
    }
  }

  Process {
    id: powerSetProc
    onExited: (exitCode, exitStatus) => {
      panel.refreshPowerProfiles()
    }
  }

  Timer {
    interval: 10000
    running: panel.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      uptimeFile.reload()
      loadFile.reload()
      memInfo.reload()
      if (!diskProc.running) diskProc.running = true
    }
  }

  Timer {
    interval: 5000
    running: panel.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!sensorsProc.running) sensorsProc.running = true
      if (!psProc.running) psProc.running = true
    }
  }

  Timer {
    interval: 15000
    running: panel.visible
    repeat: true
    triggeredOnStart: true
    onTriggered: panel.refreshPowerProfiles()
  }

  Flickable {
    id: flick
    anchors.fill: parent
    contentWidth: width
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
      id: col
      width: flick.width
      spacing: 12

      // ================= AUDIO =================
      Rectangle {
        visible: panel.hasAudio
        width: parent.width
        height: audioCol.implicitHeight + 28
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: audioCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 10

          Item {
            width: parent.width
            height: 40

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Output"
              color: pal.fg
              font.pixelSize: 11
            }

            Rectangle {
              id: outputSelector
              anchors { left: parent.left; leftMargin: 58; right: parent.right }
              height: 40
              radius: 20
              color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Row {
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.defaultSinkName
                  color: pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioMenu === "output" ? "expand_less" : "expand_more"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 16
                  color: pal.dim
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.toggleAudioMenu("output")
              }
            }
          }

          AudioLevel {
            width: parent.width
            icon: "volume_up"
            mutedIcon: "volume_off"
            muted: !!panel.defaultSinkAudio?.muted
            enabled: panel.defaultSinkAudio !== null
            value: panel.defaultSinkAudio?.volume ?? 0
            maxValue: 1
            valueText: panel.sinkPercent + "%"
            onSetValue: v => {
              if (panel.defaultSinkAudio)
                panel.defaultSinkAudio.volume = Math.max(0, Math.min(1, v))
            }
            onToggleMute: {
              if (panel.defaultSinkAudio)
                panel.defaultSinkAudio.muted = !panel.defaultSinkAudio.muted
            }
          }

          Item {
            width: parent.width
            height: 40

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Input"
              color: pal.fg
              font.pixelSize: 11
            }

            Rectangle {
              id: inputSelector
              anchors { left: parent.left; leftMargin: 58; right: parent.right }
              height: 40
              radius: 20
              color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Row {
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.defaultSourceName
                  color: pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioMenu === "input" ? "expand_less" : "expand_more"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 16
                  color: pal.dim
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.toggleAudioMenu("input")
              }
            }
          }

          AudioLevel {
            width: parent.width
            icon: "mic"
            mutedIcon: "mic_off"
            muted: !!panel.defaultSourceAudio?.muted
            enabled: panel.defaultSourceAudio !== null
            value: panel.defaultSourceAudio?.volume ?? 0
            maxValue: 1.5
            valueText: panel.sourcePercent + "%"
            onSetValue: v => {
              if (panel.defaultSourceAudio)
                panel.defaultSourceAudio.volume = Math.max(0, Math.min(1.5, v))
            }
            onToggleMute: {
              if (panel.defaultSourceAudio)
                panel.defaultSourceAudio.muted = !panel.defaultSourceAudio.muted
            }
          }

          Text {
            visible: panel.appStreams.length > 0
            text: "Per aplikasi"
            color: pal.dim
            font.pixelSize: 10
          }

          Repeater {
            model: panel.appStreams

            Row {
              required property var modelData
              width: parent.width
              height: 32
              spacing: 6

              Text {
                width: 104
                anchors.verticalCenter: parent.verticalCenter
                text: panel.streamName(modelData).replace(/\.exe$/i, "").replace(/-bin$/i, "")
                color: pal.fg
                font.pixelSize: 11
                elide: Text.ElideRight
              }

              AudioLevel {
                width: parent.width - 110
                anchors.verticalCenter: parent.verticalCenter
                icon: "volume_up"
                mutedIcon: "volume_off"
                muted: !!modelData?.audio?.muted
                enabled: !!modelData?.audio
                value: modelData?.audio?.volume ?? 0
                maxValue: 1
                valueText: Math.round((modelData?.audio?.volume ?? 0) * 100) + "%"
                onSetValue: v => {
                  if (modelData?.audio)
                    modelData.audio.volume = Math.max(0, Math.min(1, v))
                }
                onToggleMute: {
                  if (modelData?.audio)
                    modelData.audio.muted = !modelData.audio.muted
                }
              }
            }
          }
        }
      }

      // ================= PROFIL DAYA =================
      Rectangle {
        visible: panel.powerOptions.length > 1
        width: parent.width
        height: powerCol.implicitHeight + 26
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: powerCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 8

          Text {
            text: "Profil daya"
            color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
            font.pixelSize: 11
            font.weight: Font.Medium
          }

          Row {
            id: powerRow
            width: parent.width
            spacing: 8

            Repeater {
              model: panel.powerOptions

              Rectangle {
                required property string modelData
                width: (powerRow.width - powerRow.spacing * (panel.powerOptions.length - 1)) / Math.max(1, panel.powerOptions.length)
                height: 40
                radius: 20
                color: panel.currentProfile === modelData
                  ? pal.accent
                  : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Text {
                  anchors.centerIn: parent
                  text: panel.powerLabel(modelData)
                  color: panel.currentProfile === modelData ? pal.bg : pal.fg
                  font.pixelSize: 11
                  font.weight: Font.Medium
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: panel.setPowerProfile(modelData)
                }
              }
            }
          }
        }
      }

      // ================= METRIK =================
      Column {
        width: parent.width
        spacing: 8

        Row {
          id: metricRow
          width: parent.width
          spacing: 8

          Repeater {
            model: panel.metricItems

            Rectangle {
              required property var modelData
              width: (metricRow.width - metricRow.spacing * (panel.metricItems.length - 1)) / Math.max(1, panel.metricItems.length)
              height: 64
              radius: 14
              color: pal.card
              border.width: 1
              border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Column {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 12 }
                spacing: 2

                Text {
                  text: modelData.label
                  color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
                  font.pixelSize: 10
                }
                Text {
                  text: modelData.value
                  color: pal.fg
                  font.pixelSize: 20
                  font.weight: Font.DemiBold
                }
              }
            }
          }
        }

        Text {
          visible: panel.hasBattery && panel.batteryDetail !== ""
          width: parent.width
          text: panel.batteryDetail
          color: pal.dim
          font.pixelSize: 10
          wrapMode: Text.WordWrap
        }
      }

      // ================= PROSES TERATAS =================
      Rectangle {
        visible: panel.topProcs.length > 0
        width: parent.width
        height: procCol.implicitHeight + 24
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: procCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 8

          Item {
            width: parent.width
            height: 30

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Proses teratas (CPU)"
              color: pal.fg
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }

            Rectangle {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              width: btopRow.implicitWidth + 22
              height: 30
              radius: 15
              color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

              Row {
                id: btopRow
                anchors.centerIn: parent
                spacing: 4

                Text {
                  text: "Buka btop"
                  color: pal.fg
                  font.pixelSize: 11
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.openBtop()
              }
            }
          }

          Repeater {
            model: panel.topProcs

            Item {
              required property var modelData
              width: parent.width
              height: 32

              Text {
                width: 108
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
                color: pal.fg
                font.pixelSize: 11
                elide: Text.ElideRight
              }

              Item {
                anchors { left: parent.left; leftMargin: 118; right: cpuText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                height: 14

                Rectangle {
                  anchors.verticalCenter: parent.verticalCenter
                  width: parent.width
                  height: 6
                  radius: 3
                  color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.12)

                  Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, modelData.cpu / 100))
                    height: parent.height
                    radius: 3
                    color: pal.accent
                  }
                }
              }

              Text {
                id: cpuText
                anchors { right: killBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 38
                horizontalAlignment: Text.AlignRight
                text: Math.round(modelData.cpu) + "%"
                color: pal.fg
                font.pixelSize: 11
              }

              Rectangle {
                id: killBtn
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 28
                height: 28
                radius: 14
                color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

                Text {
                  anchors.centerIn: parent
                  text: "close"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 16
                  color: pal.fg
                }

                MouseArea {
                  id: killMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: panel.killProcess(modelData)
                }

                HoverTip {
                  anchorItem: killBtn
                  text: "Hentikan " + modelData.name + " (SIGTERM)"
                  visible: killMouse.containsMouse
                }
              }
            }
          }
        }
      }

      // ================= REKAM LAYAR (opsional) =================
      Rectangle {
        visible: Recorder.available
        width: parent.width
        height: recCol.implicitHeight + 26
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: recCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 8

          Text {
            text: "Rekam layar"
            color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
            font.pixelSize: 11
            font.weight: Font.Medium
          }

          Flow {
            width: parent.width
            spacing: 6

            PanelChip {
              text: "Audio"
              icon: Recorder.audioEnabled ? "volume_up" : "volume_off"
              active: Recorder.audioEnabled
              tooltip: "Rekam audio: " + (Recorder.audioEnabled ? "Ya" : "Tidak")
              onClicked: Recorder.audioEnabled = !Recorder.audioEnabled
            }
            PanelChip {
              text: "Penuh"
              icon: "videocam"
              enabled: !Recorder.recording
              tooltip: "Rekam layar penuh"
              onClicked: Recorder.startFull()
            }
            PanelChip {
              visible: Recorder.slurpAvailable
              text: "Area"
              icon: "crop_free"
              enabled: !Recorder.recording
              tooltip: "Rekam area layar"
              onClicked: Recorder.startRegion()
            }
            PanelChip {
              visible: Recorder.recording
              text: Recorder.paused ? "Lanjut" : "Jeda"
              icon: Recorder.paused ? "play_arrow" : "pause"
              active: Recorder.paused
              tooltip: Recorder.paused ? "Lanjutkan rekaman" : "Jeda rekaman"
              onClicked: Recorder.togglePause()
            }
            PanelChip {
              visible: Recorder.recording
              text: "Berhenti"
              icon: "stop_circle"
              active: true
              tooltip: "Hentikan rekaman"
              onClicked: Recorder.stop()
            }
          }

          Text {
            visible: Recorder.recording
            width: parent.width
            text: (Recorder.paused ? "Dijeda" : "Merekam") + " • " + Recorder.formatElapsed(Recorder.elapsed)
            color: pal.dim
            font.pixelSize: 10
            elide: Text.ElideMiddle
          }
        }
      }

      // ================= JARINGAN & BLUETOOTH (kondisional) =================
      Rectangle {
        visible: panel.hasWifi || panel.hasBluetooth
        width: parent.width
        height: netCol.implicitHeight + 26
        radius: 16
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Column {
          id: netCol
          x: 14
          y: 12
          width: parent.width - 28
          spacing: 8

          Text {
            text: "Jaringan dan Bluetooth"
            color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.72)
            font.pixelSize: 11
            font.weight: Font.Medium
          }

          Column {
            visible: panel.hasWifi
            width: parent.width
            spacing: 6

            Flow {
              width: parent.width
              spacing: 6

              PanelChip {
                icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
                active: Networking.wifiEnabled
                tooltip: "Wi-Fi: " + (Networking.wifiEnabled ? "Ya" : "Tidak")
                onClicked: panel.toggleWifi()
              }
              PanelChip {
                icon: "radar"
                active: !!panel.wifiDevice?.scannerEnabled
                tooltip: "Scan Wi-Fi: " + (panel.wifiDevice?.scannerEnabled ? "Ya" : "Tidak")
                onClicked: panel.toggleWifiScan()
              }
            }

            Flow {
              width: parent.width
              spacing: 6

              Repeater {
                model: panel.wifiNetworks
                PanelChip {
                  required property var modelData
                  readonly property int signal: Math.round((modelData?.signalStrength ?? 0) * 100)
                  text: String(modelData?.name ?? "") + (signal > 0 ? " • " + signal + "%" : "")
                  active: !!modelData?.connected
                  tooltip: "Wi-Fi: " + String(modelData?.name ?? "")
                    + (modelData?.connected ? " (tersambung — klik untuk putus)" : " (klik untuk sambung)")
                  onClicked: panel.chooseWifi(modelData)
                }
              }
            }

            Row {
              visible: panel.wifiSelected !== null
              width: parent.width
              spacing: 6

              Rectangle {
                width: parent.width - 70
                height: 30
                radius: 10
                color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.55)
                border.width: 1
                border.color: wifiPassInput.activeFocus ? pal.accent : Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)

                TextInput {
                  id: wifiPassInput
                  anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                  color: pal.fg
                  font.pixelSize: 12
                  echoMode: TextInput.Password
                  selectionColor: pal.accent
                  selectedTextColor: pal.bg
                  onTextChanged: panel.wifiPassword = text
                  onAccepted: panel.submitWifiPassword()
                  Keys.onEscapePressed: { panel.wifiSelected = null; panel.wifiPassword = "" }
                }

                Text {
                  anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                  visible: wifiPassInput.text.length === 0
                  text: "Sandi Wi-Fi"
                  color: pal.dim
                  font.pixelSize: 11
                }
              }

              PanelChip {
                icon: "login"
                active: true
                tooltip: "Hubungkan ke Wi-Fi"
                onClicked: panel.submitWifiPassword()
              }
            }
          }

          Column {
            visible: panel.hasBluetooth
            width: parent.width
            spacing: 6

            Flow {
              width: parent.width
              spacing: 6

              PanelChip {
                icon: panel.btAdapter?.enabled ? "bluetooth" : "bluetooth_disabled"
                active: !!panel.btAdapter?.enabled
                tooltip: "Bluetooth: " + (panel.btAdapter?.enabled ? "Ya" : "Tidak")
                onClicked: panel.toggleBt()
              }
              PanelChip {
                icon: "radar"
                active: !!panel.btAdapter?.discovering
                enabled: !!panel.btAdapter?.enabled
                tooltip: "Scan Bluetooth: " + (panel.btAdapter?.discovering ? "Ya" : "Tidak")
                onClicked: panel.toggleBtScan()
              }
            }

            Flow {
              width: parent.width
              spacing: 6

              Repeater {
                model: panel.btDevices
                PanelChip {
                  required property var modelData
                  text: panel.btName(modelData) + (modelData?.connected ? " (tersambung)" : "")
                  active: !!modelData?.connected
                  tooltip: "Bluetooth: " + panel.btName(modelData)
                    + (modelData?.connected ? " (klik untuk putus)" : " (klik untuk sambung)")
                  onClicked: panel.toggleBtDevice(modelData)
                }
              }
            }
          }
        }
      }

      // ================= IDLE & JADWAL =================
      Rectangle {
        width: parent.width
        height: 50
        radius: 14
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Item {
          anchors { fill: parent; leftMargin: 16; rightMargin: 12 }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Idle"
            color: pal.fg
            font.pixelSize: 12
          }

          Text {
            anchors { right: chevronIdle.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: Settings.idleDimMinutes + " • " + Settings.idleLockMinutes + " • " + Settings.idleSleepMinutes + " mnt"
            color: pal.dim
            font.pixelSize: 11
          }

          Text {
            id: chevronIdle
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "chevron_right"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: pal.dim
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.settingsPanel = "idle"
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 50
        radius: 14
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Item {
          anchors { fill: parent; leftMargin: 16; rightMargin: 12 }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Jadwal tema"
            color: pal.fg
            font.pixelSize: 12
          }

          Text {
            anchors { right: chevronTheme.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: (Settings.themeLightStart < 10 ? "0" : "") + Settings.themeLightStart + ":00–"
              + (Settings.themeDarkStart < 10 ? "0" : "") + Settings.themeDarkStart + ":00"
            color: pal.dim
            font.pixelSize: 11
          }

          Text {
            id: chevronTheme
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "chevron_right"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: pal.dim
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.settingsPanel = "theme"
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 50
        radius: 14
        color: pal.card
        border.width: 1
        border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.06)

        Item {
          anchors { fill: parent; leftMargin: 16; rightMargin: 12 }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Cadangan"
            color: pal.fg
            font.pixelSize: 12
          }

          Text {
            anchors { right: chevronBackup.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: "Backup & pulihkan"
            color: pal.dim
            font.pixelSize: 11
          }

          Text {
            id: chevronBackup
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "chevron_right"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: pal.dim
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.settingsPanel = "backup"
          }
        }
      }
    }
  }

  // ================= PANEL PENGATURAN =================
  Rectangle {
    visible: panel.settingsPanel !== ""
    anchors.fill: parent
    radius: 16
    color: pal.bg
    border.width: 1
    border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)
    z: 60

    Flickable {
      anchors.fill: parent
      contentWidth: width
      contentHeight: settingsCol.implicitHeight + 24
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: settingsCol
        x: 14
        y: 12
        width: parent.width - 28
        spacing: 8

        Row {
          width: parent.width
          height: 30
          spacing: 8

          Rectangle {
            width: 28
            height: 28
            radius: 14
            color: backMouse.containsMouse ? pal.accent : pal.card
            anchors.verticalCenter: parent.verticalCenter

            Text {
              anchors.centerIn: parent
              text: "arrow_back"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 16
              color: backMouse.containsMouse ? pal.bg : pal.fg
            }

            MouseArea {
              id: backMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: panel.settingsPanel = ""
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: panel.settingsPanel === "idle"
              ? "Idle (menit)"
              : (panel.settingsPanel === "backup" ? "Cadangan" : "Jadwal & tampilan")
            color: pal.fg
            font.pixelSize: 14
            font.weight: Font.DemiBold
          }
        }

        Column {
          visible: panel.settingsPanel === "idle"
          width: parent.width
          spacing: 5

          StepperRow {
            label: "Redup"
            suffix: "m"
            minimum: 1; maximum: 60; step: 1
            value: Settings.idleDimMinutes
            onChanged: v => Settings.setIdleMinutes(v, Settings.idleLockMinutes, Settings.idleSleepMinutes)
          }
          StepperRow {
            label: "Kunci"
            suffix: "m"
            minimum: 1; maximum: 120; step: 1
            value: Settings.idleLockMinutes
            onChanged: v => Settings.setIdleMinutes(Settings.idleDimMinutes, v, Settings.idleSleepMinutes)
          }
          StepperRow {
            label: "Tidur"
            suffix: "m"
            minimum: 1; maximum: 240; step: 1
            value: Settings.idleSleepMinutes
            onChanged: v => Settings.setIdleMinutes(Settings.idleDimMinutes, Settings.idleLockMinutes, v)
          }
        }

        Column {
          visible: panel.settingsPanel === "theme"
          width: parent.width
          spacing: 5

          Text { text: "Jadwal tema"; color: pal.dim; font.pixelSize: 10 }
          StepperRow {
            label: "Terang mulai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.themeLightStart
            onChanged: v => Settings.setThemeHours(v, Settings.themeDarkStart)
          }
          StepperRow {
            label: "Gelap mulai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.themeDarkStart
            onChanged: v => Settings.setThemeHours(Settings.themeLightStart, v)
          }

          Text { text: "DND otomatis"; color: pal.dim; font.pixelSize: 10 }
          StepperRow {
            label: "Mulai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.dndStartHour
            onChanged: v => Settings.setDndHours(v, Settings.dndEndHour)
          }
          StepperRow {
            label: "Selesai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.dndEndHour
            onChanged: v => Settings.setDndHours(Settings.dndStartHour, v)
          }

          Text { text: "Night light"; color: pal.dim; font.pixelSize: 10 }
          StepperRow {
            label: "Suhu"
            suffix: "K"
            minimum: 2500; maximum: 6500; step: 250
            value: Settings.nightLightTemperature
            onChanged: v => Settings.setNightLight(undefined, undefined, v)
          }
          StepperRow {
            label: "Mulai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.nightLightStart
            onChanged: v => Settings.setNightLight(undefined, undefined, undefined, v, Settings.nightLightEnd)
          }
          StepperRow {
            label: "Selesai"
            suffix: ":00"
            minimum: 0; maximum: 23; step: 1
            value: Settings.nightLightEnd
            onChanged: v => Settings.setNightLight(undefined, undefined, undefined, Settings.nightLightStart, v)
          }
        }

        Column {
          visible: panel.settingsPanel === "backup"
          width: parent.width
          spacing: 10

          Text {
            width: parent.width
            text: "Simpan pengaturan saat ini ke settings.json.bak atau pulihkan dari cadangan terakhir."
            color: pal.dim
            font.pixelSize: 11
            wrapMode: Text.Wrap
          }

          Row {
            width: parent.width
            spacing: 6

            PanelChip {
              text: "Backup pengaturan"
              icon: "save"
              tooltip: "Simpan cadangan ke settings.json.bak"
              onClicked: Settings.backupState()
            }
            PanelChip {
              text: "Pulihkan"
              icon: "restore"
              tooltip: "Pulihkan pengaturan dari settings.json.bak"
              onClicked: Settings.restoreState()
            }
          }
        }
      }
    }
  }

  // Dropdown pemilihan perangkat audio
  Item {
    id: audioMenuLayer
    anchors.fill: parent
    visible: panel.audioMenu !== ""
    z: 200

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton
      onPressed: panel.audioMenu = ""
    }

    Rectangle {
      id: audioMenuCard
      readonly property Item sourceItem: panel.audioMenu === "input" ? inputSelector : outputSelector
      readonly property point sourcePos: {
        const it = sourceItem
        if (!it) return Qt.point(0, 0)
        let p = it
        while (p && p !== panel) {
          p.x
          p.y
          p = p.parent
        }
        flick.contentY
        return it.mapToItem(panel, 0, 0)
      }
      width: sourceItem ? Math.min(panel.width - sourcePos.x, sourceItem.width) : 220
      height: Math.min(280, menuCol.implicitHeight + 16)
      x: sourcePos.x
      y: Math.max(8, Math.min(panel.height - height - 8, sourcePos.y + (sourceItem ? sourceItem.height : 40) + 6))
      radius: 14
      color: pal.card
      border.width: 1
      border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.14)

      MouseArea {
        anchors.fill: parent
        onPressed: mouse.accepted = true
      }

      Flickable {
        id: menuFlick
        anchors.fill: parent
        anchors.margins: 6
        contentWidth: width
        contentHeight: menuCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: menuCol
          width: menuFlick.width
          spacing: 2

          Repeater {
            model: panel.audioMenuItems

            Rectangle {
              id: menuRow
              required property var modelData
              readonly property bool selected: panel.currentAudioNode?.id === modelData.id
              width: parent.width
              height: 36
              radius: 9
              color: menuRowMouse.containsMouse || menuRowMouse.pressed
                ? Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.1)
                : (selected ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.16) : "transparent")

              Row {
                anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                spacing: 8

                Text {
                  width: parent.width - 24
                  anchors.verticalCenter: parent.verticalCenter
                  text: panel.audioName(modelData)
                  color: menuRow.selected ? pal.accent : pal.fg
                  font.pixelSize: 11
                  elide: Text.ElideRight
                }
                Text {
                  visible: menuRow.selected
                  anchors.verticalCenter: parent.verticalCenter
                  text: "check"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 15
                  color: pal.accent
                }
              }

              MouseArea {
                id: menuRowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.chooseAudio(modelData)
              }
            }
          }
        }
      }
    }
  }
}
