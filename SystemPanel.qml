import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// Panel Sistem: audio, jaringan (jika ada), bluetooth (jika ada), profil daya, baterai (jika ada), ringkasan
Item {
  id: panel

  // Audio
  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
  readonly property var audioSinks: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.ready && n.isSink && !n.isStream && ((n.type & PwNodeType.AudioSink) !== 0))
  readonly property var audioSources: (Pipewire.nodes.values ?? []).filter(n =>
    n && n.ready && !n.isSink && !n.isStream && ((n.type & PwNodeType.AudioSource) !== 0))
  readonly property bool hasAudio: audioSinks.length > 0 || audioSources.length > 0

  function audioName(node) {
    if (!node) return ""
    return String(node.description || node.nickname || node.name || ("#" + node.id))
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

  function powerIcon(value) {
    if (value === "performance") return "speed"
    if (value === "power-saver") return "energy_savings_leaf"
    return "balance"
  }

  function setPowerProfile(value) {
    if (powerSetProc.running) return
    powerSetProc.exec(["powerprofilesctl", "set", value])
  }

  // Ringkasan sistem
  property string uptimeText: "-"
  property string loadText: "-"
  property string diskText: ""
  property var temps: []
  property var topProcs: []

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
        if (p.length >= 3) panel.diskText = p[1] + " / " + p[0] + " (" + p[2] + ")"
        else panel.diskText = ""
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) panel.diskText = ""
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
    command: ["sh", "-c", "LC_ALL=C ps -eo comm,%cpu --sort=-%cpu --no-headers 2>/dev/null | head -5"]
    stdout: StdioCollector {
      onStreamFinished: {
        const out = []
        for (const raw of text.split("\n")) {
          const line = raw.trim()
          if (line === "") continue
          const sp = line.lastIndexOf(" ")
          if (sp <= 0) continue
          const name = line.slice(0, sp).trim()
          const cpu = Number(line.slice(sp + 1))
          if (!name || isNaN(cpu)) continue
          out.push({ name: name, cpu: cpu })
        }
        panel.topProcs = out
      }
    }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) panel.topProcs = []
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
      spacing: 14

      // Audio
      Column {
        visible: panel.hasAudio
        width: parent.width
        spacing: 6

        Text { text: "Audio"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

        Text { visible: panel.audioSinks.length > 0; text: "Output"; color: Theme.dim; font.pixelSize: 10 }

        Flow {
          visible: panel.audioSinks.length > 0
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.audioSinks
            PanelChip {
              required property var modelData
              icon: "speaker"
              active: Pipewire.defaultAudioSink?.id === modelData?.id
              tooltip: "Output audio: " + panel.audioName(modelData)
                + " (klik untuk memilih)"
              onClicked: panel.setSink(modelData)
            }
          }
        }

        Text { visible: panel.audioSources.length > 0; text: "Input"; color: Theme.dim; font.pixelSize: 10 }

        Flow {
          visible: panel.audioSources.length > 0
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.audioSources
            PanelChip {
              required property var modelData
              icon: "mic"
              active: Pipewire.defaultAudioSource?.id === modelData?.id
              tooltip: "Input audio: " + panel.audioName(modelData)
                + " (klik untuk memilih)"
              onClicked: panel.setSource(modelData)
            }
          }
        }
      }

      // Wi-Fi (disembunyikan bila tidak ada perangkat Wi-Fi)
      Column {
        visible: panel.hasWifi
        width: parent.width
        spacing: 6

        Text { text: "Wi-Fi"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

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
          spacing: 6

          Rectangle {
            width: 190
            height: 28
            radius: 12
            color: Theme.card
            border.width: 1
            border.color: wifiPassInput.activeFocus ? Theme.accent : "transparent"

            TextInput {
              id: wifiPassInput
              anchors.fill: parent
              anchors { leftMargin: 10; rightMargin: 10 }
              verticalAlignment: TextInput.AlignVCenter
              color: Theme.fg
              font.pixelSize: 12
              echoMode: TextInput.Password
              selectionColor: Theme.accent
              selectedTextColor: Theme.bg
              onTextChanged: panel.wifiPassword = text
              onAccepted: panel.submitWifiPassword()
              Keys.onEscapePressed: { panel.wifiSelected = null; panel.wifiPassword = "" }
            }

            Text {
              anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
              visible: wifiPassInput.text.length === 0
              text: "Sandi Wi-Fi: " + String(panel.wifiSelected?.name ?? "")
              color: Theme.dim
              font.pixelSize: 11
              elide: Text.ElideRight
              width: parent.width - 20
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

      // Bluetooth (disembunyikan bila tidak ada adapter)
      Column {
        visible: panel.hasBluetooth
        width: parent.width
        spacing: 6

        Text { text: "Bluetooth"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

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

      // Profil daya
      Column {
        visible: panel.powerProfiles.length > 1
        width: parent.width
        spacing: 6

        Text { text: "Profil Daya"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

        Flow {
          width: parent.width
          spacing: 6

          Repeater {
            model: panel.powerProfiles
            PanelChip {
              required property string modelData
              icon: panel.powerIcon(modelData)
              active: panel.currentProfile === modelData
              tooltip: "Profil daya: " + modelData
                + (panel.currentProfile === modelData ? " (aktif)" : "")
              onClicked: panel.setPowerProfile(modelData)
            }
          }
        }
      }

      // Baterai (hanya laptop)
      Column {
        visible: panel.hasBattery
        width: parent.width
        spacing: 6

        Text { text: "Baterai"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

        Text {
          text: Math.round((panel.battery?.percentage ?? 0) * 100) + "%"
            + (panel.batteryState !== "" ? " • " + panel.batteryState : "")
            + (panel.battery?.healthSupported ? " • Kesehatan " + Math.round(panel.battery.healthPercentage) + "%" : "")
          color: Theme.fg
          font.pixelSize: 11
        }
      }

      // Ringkasan sistem
      Column {
        width: parent.width
        spacing: 6

        Text { text: "Ringkasan Sistem"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

        Text {
          text: "Uptime: " + panel.uptimeText + "  •  Load: " + panel.loadText
          color: Theme.dim
          font.pixelSize: 11
        }

        Text {
          visible: panel.diskText !== ""
          text: "Disk /: " + panel.diskText
          color: Theme.dim
          font.pixelSize: 11
        }

        Text {
          visible: panel.temps.length > 0
          text: "Suhu: " + panel.temps.map(t => t.label + " " + t.value + "°C").join("  •  ")
          color: Theme.dim
          font.pixelSize: 11
          wrapMode: Text.Wrap
          width: parent.width
        }
      }

      // Proses teratas
      Column {
        visible: panel.topProcs.length > 0
        width: parent.width
        spacing: 4

        Text { text: "Proses Teratas (CPU)"; color: Theme.fg; font.pixelSize: 13; font.weight: Font.DemiBold }

        Repeater {
          model: panel.topProcs
          Row {
            required property var modelData
            width: parent.width
            spacing: 8

            Text {
              width: parent.width - 50
              text: modelData.name
              color: Theme.fg
              font.pixelSize: 11
              elide: Text.ElideRight
            }
            Text {
              text: modelData.cpu.toFixed(1) + "%"
              color: Theme.accent
              font.pixelSize: 11
            }
          }
        }
      }
    }
  }
}
