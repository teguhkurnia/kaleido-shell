import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import "../services"
import "../components"

// Panel Sistem: audio, jaringan (jika ada), bluetooth (jika ada), profil daya, baterai (jika ada), ringkasan
Item {
  id: panel
  property var pal: Theme.resolvePalette(parent)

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
  readonly property var defaultSourceAudio: Pipewire.defaultAudioSource?.audio ?? null
  readonly property string defaultSourceName: audioName(Pipewire.defaultAudioSource)
  property var selectedProc: null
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

  // Ringkasan sistem
  property string uptimeText: "-"
  property string loadText: "-"
  property string diskText: ""
  property var temps: []
  property var topProcs: []
  property int ramPercent: 0
  property int diskPercent: 0

  function powerLabel(value) {
    if (value === "performance") return "Performa"
    if (value === "balanced") return "Seimbang"
    if (value === "power-saver") return "Hemat"
    return value
  }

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
        if (panel.selectedProc && !out.some(p => p.pid === panel.selectedProc.pid))
          panel.selectedProc = null
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) panel.topProcs = []
    }
  }

  Process {
    id: killProc
    onExited: (exitCode, exitStatus) => {
      panel.selectedProc = null
      if (!psProc.running) psProc.running = true
    }
  }

  function killProcess(proc, force) {
    if (!proc || killProc.running) return
    const sig = force ? "KILL" : "TERM"
    killProc.exec(["sh", "-c", 'kill -' + sig + ' "$1" 2>/dev/null || true', "sh", String(proc.pid)])
  }

  function reniceProcess(proc) {
    if (!proc || killProc.running) return
    killProc.exec(["renice", "5", "-p", String(proc.pid)])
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

      SectionCard {
        visible: panel.audioSinks.length > 0
        title: "Perangkat output"

        Flow {
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.audioSinks
            PanelChip {
              required property var modelData
              readonly property bool selected: Pipewire.defaultAudioSink?.id === modelData?.id
              icon: selected ? "radio_button_checked" : "radio_button_unchecked"
              text: panel.audioName(modelData)
              active: selected
              tooltip: selected
                ? "Output audio aktif: " + panel.audioName(modelData)
                : "Jadikan output audio default: " + panel.audioName(modelData)
              onClicked: panel.setSink(modelData)
            }
          }
        }
      }

      SectionCard {
        visible: panel.audioSources.length > 0
        title: "Perangkat input"

        Flow {
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.audioSources
            PanelChip {
              required property var modelData
              readonly property bool selected: Pipewire.defaultAudioSource?.id === modelData?.id
              icon: selected ? "radio_button_checked" : "radio_button_unchecked"
              text: panel.audioName(modelData)
              active: selected
              tooltip: selected
                ? "Input audio aktif: " + panel.audioName(modelData)
                : "Jadikan input audio default: " + panel.audioName(modelData)
              onClicked: panel.setSource(modelData)
            }
          }
        }
      }

      SectionCard {
        visible: panel.defaultSourceAudio !== null
        title: "Volume input"

        Row {
          width: parent.width
          spacing: 8

          Text {
            width: parent.width - 34
            anchors.verticalCenter: parent.verticalCenter
            text: panel.defaultSourceName !== "" ? panel.defaultSourceName : "Input default"
            color: pal.fg
            font.pixelSize: 11
            elide: Text.ElideRight
          }

          IconChip {
            icon: panel.defaultSourceAudio?.muted ? "mic_off" : "mic"
            active: !!panel.defaultSourceAudio?.muted
            tooltip: panel.defaultSourceAudio?.muted ? "Bunyikan mikrofon" : "Bisukan mikrofon"
            buttonSize: 24
            onClicked: {
              if (panel.defaultSourceAudio)
                panel.defaultSourceAudio.muted = !panel.defaultSourceAudio.muted
            }
          }
        }

        Item {
          id: micSlider
          width: parent.width
          height: 16

          Rectangle {
            id: micTrack
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 6
            radius: 3
            color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)

            Rectangle {
              width: parent.width * Math.max(0, Math.min(1, (panel.defaultSourceAudio?.volume ?? 0) / 1.5))
              height: parent.height
              radius: 3
              color: pal.accent
            }
          }

          Rectangle {
            width: 12; height: 12; radius: 6
            color: pal.accent
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(micTrack.width - width,
              micTrack.width * Math.max(0, Math.min(1, (panel.defaultSourceAudio?.volume ?? 0) / 1.5)) - width / 2))
          }

          MouseArea {
            anchors.fill: parent
            enabled: panel.defaultSourceAudio !== null
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
              if (panel.defaultSourceAudio && micTrack.width > 0)
                panel.defaultSourceAudio.volume = Math.max(0, Math.min(1.5, mouse.x / micTrack.width * 1.5))
            }
            onPositionChanged: mouse => {
              if (pressed && panel.defaultSourceAudio && micTrack.width > 0)
                panel.defaultSourceAudio.volume = Math.max(0, Math.min(1.5, mouse.x / micTrack.width * 1.5))
            }
          }
        }
      }

      // Jaringan & Bluetooth: hanya tampil jika perangkat/adaptor tersedia
      SectionCard {
        visible: panel.hasWifi || panel.hasBluetooth
        title: "Jaringan dan Bluetooth"

        Column {
          width: parent.width
          spacing: 8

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

      SectionCard {
        visible: panel.powerProfiles.length > 1
        title: "Profil daya"

        Flow {
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.powerProfiles
            PanelChip {
              required property string modelData
              text: panel.powerLabel(modelData)
              active: panel.currentProfile === modelData
              onClicked: panel.setPowerProfile(modelData)
            }
          }
        }
      }

      SectionCard {
        visible: NightLight.available
        title: "Night light"

        Flow {
          width: parent.width
          spacing: 6

          PanelChip {
            icon: "nightlight"
            active: NightLight.active
            tooltip: "Night light (hyprsunset): " + (NightLight.active ? "Aktif" : "Mati")
            onClicked: Settings.setNightLight(!Settings.nightLightEnabled, undefined, undefined)
          }

          PanelChip {
            icon: "schedule"
            active: Settings.nightLightSchedule
            tooltip: "Jadwal night light "
              + (Settings.nightLightStart < 10 ? "0" : "") + Settings.nightLightStart + ":00–"
              + (Settings.nightLightEnd < 10 ? "0" : "") + Settings.nightLightEnd + ":00"
            onClicked: Settings.setNightLight(undefined, !Settings.nightLightSchedule, undefined)
          }
        }
      }

      SectionCard {
        visible: panel.appStreams.length > 0
        title: "Volume per aplikasi"

        Repeater {
          model: panel.appStreams

          Column {
            id: streamRow
            required property var modelData
            width: parent.width
            spacing: 4

            Row {
              width: parent.width
              spacing: 8

              Text {
                width: parent.width - 30
                text: panel.streamName(streamRow.modelData)
                color: pal.fg
                font.pixelSize: 11
                elide: Text.ElideRight
              }

              IconChip {
                icon: streamRow.modelData?.audio?.muted ? "volume_off" : "volume_up"
                active: !!streamRow.modelData?.audio?.muted
                tooltip: "Bisukan " + panel.streamName(streamRow.modelData)
                buttonSize: 24
                onClicked: {
                  if (streamRow.modelData?.audio)
                    streamRow.modelData.audio.muted = !streamRow.modelData.audio.muted
                }
              }
            }

            Item {
              id: streamSlider
              width: parent.width
              height: 16

              Rectangle {
                id: streamTrack
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                height: 6
                radius: 3
                color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.10)

                Rectangle {
                  width: parent.width * Math.max(0, Math.min(1, streamRow.modelData?.audio?.volume ?? 0))
                  height: parent.height
                  radius: 3
                  color: pal.accent
                }
              }

              Rectangle {
                width: 12; height: 12; radius: 6
                color: pal.accent
                x: Math.max(0, Math.min(streamTrack.width - width,
                  streamTrack.width * Math.max(0, Math.min(1, streamRow.modelData?.audio?.volume ?? 0)) - width / 2))
                anchors.verticalCenter: parent.verticalCenter
              }

              MouseArea {
                anchors.fill: parent
                enabled: !!streamRow.modelData?.audio
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: mouse => {
                  if (streamRow.modelData?.audio && streamTrack.width > 0)
                    streamRow.modelData.audio.volume = Math.max(0, Math.min(1, mouse.x / streamTrack.width))
                }
                onPositionChanged: mouse => {
                  if (pressed && streamRow.modelData?.audio && streamTrack.width > 0)
                    streamRow.modelData.audio.volume = Math.max(0, Math.min(1, mouse.x / streamTrack.width))
                }
              }
            }
          }
        }
      }

      SectionCard {
        visible: Recorder.available
        title: "Rekam layar"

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
            + (Recorder.currentFile !== "" ? " • " + Recorder.currentFile : "")
          color: pal.dim
          font.pixelSize: 10
          elide: Text.ElideMiddle
        }
      }

      SectionCard {
        title: "Ringkasan"

        Text {
          width: parent.width
          text: "Uptime " + panel.uptimeText + " • Load " + panel.loadText
            + (panel.temps.length > 0 ? " • Suhu " + Math.round(panel.temps[0].value) + " °C" : "")
          color: pal.fg
          font.pixelSize: 10
          elide: Text.ElideRight
        }

        MeterBar { label: "RAM"; value: panel.ramPercent / 100 }
        MeterBar { visible: panel.diskPercent > 0; label: "Disk"; value: panel.diskPercent / 100 }
        MeterBar {
          visible: panel.hasBattery
          label: "Baterai"
          value: panel.battery?.percentage ?? 0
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

      SectionCard {
        visible: panel.topProcs.length > 0
        title: "Proses teratas"

        Repeater {
          model: panel.topProcs

          Item {
            required property var modelData
            width: parent.width
            height: 28

            Rectangle {
              anchors.fill: parent
              radius: 8
              color: panel.selectedProc && panel.selectedProc.pid === modelData.pid
                ? Qt.rgba(pal.accent.r, pal.accent.g, pal.accent.b, 0.18)
                : "transparent"
            }

            MeterBar {
              anchors.fill: parent
              label: modelData.name + " (" + modelData.pid + ")"
              labelWidth: 124
              value: Math.max(0, Math.min(1, modelData.cpu / 100))
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (panel.selectedProc && panel.selectedProc.pid === modelData.pid)
                  panel.selectedProc = null
                else
                  panel.selectedProc = modelData
              }
            }
          }
        }

        Rectangle {
          visible: panel.selectedProc !== null
          width: parent.width
          height: processConfirm.implicitHeight + 16
          radius: 10
          color: Qt.rgba(pal.bg.r, pal.bg.g, pal.bg.b, 0.45)
          border.width: 1
          border.color: Qt.rgba(pal.fg.r, pal.fg.g, pal.fg.b, 0.08)

          Column {
            id: processConfirm
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
            spacing: 6

            Text {
              width: parent.width
              text: panel.selectedProc
                ? panel.selectedProc.name + " (PID " + panel.selectedProc.pid + ") • CPU " + panel.selectedProc.cpu + "%"
                : ""
              color: pal.fg
              font.pixelSize: 10
              elide: Text.ElideRight
            }

            Row {
              spacing: 6
              PanelChip {
                text: "Terminasi"
                icon: "cancel"
                onClicked: panel.killProcess(panel.selectedProc, false)
              }
              PanelChip {
                text: "Paksa"
                icon: "dangerous"
                onClicked: panel.killProcess(panel.selectedProc, true)
              }
              PanelChip {
                text: "Renice +5"
                icon: "speed"
                tooltip: "Naikkan nice value (prioritas lebih rendah)"
                onClicked: panel.reniceProcess(panel.selectedProc)
              }
              PanelChip {
                text: "Batal"
                onClicked: panel.selectedProc = null
              }
            }
          }
        }
      }

      SectionCard {
        title: "Pengaturan"

        Column {
          width: parent.width
          spacing: 4

          Text { text: "Idle (menit)"; color: pal.dim; font.pixelSize: 10 }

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
}
