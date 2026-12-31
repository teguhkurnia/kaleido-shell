import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick
import "../services"
import "../components"

Row {
  id: status
  property var pal: Theme.resolvePalette(parent)
  required property var barWindow
  property bool compact: false
  property bool secondary: false
  property int cpu: 0
  property double lastCpuTotal: 0
  property double lastCpuIdle: 0
  property int ram: 0
  property int brightness: 0
  property bool hasBacklight: false
  property int lastBrightness: -1
  property double lastRx: -1
  property double lastTx: -1
  property double lastNetTime: 0
  property double rxSpeed: 0
  property double txSpeed: 0
  readonly property var wiredDevice: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
  readonly property bool lanConnected: wiredDevice?.connected ?? false
  spacing: 8

  function formatSpeed(bytesPerSec) {
    if (bytesPerSec < 1024) return "0 KB/s"
    if (bytesPerSec < 1024 * 1024) {
      const kb = bytesPerSec / 1024
      return (kb < 10 ? kb.toFixed(1) : Math.round(kb)) + " KB/s"
    }
    return (bytesPerSec / (1024 * 1024)).toFixed(1) + " MB/s"
  }

  function openBtop(sortMode) {
    const conf = sortMode === "memory" ? "/tmp/qs-btop-mem.conf" : "/tmp/qs-btop-cpu.conf"
    const script =
      `if [ -f "$HOME/.config/btop/btop.conf" ]; then ` +
      `grep -v '^proc_sorting' "$HOME/.config/btop/btop.conf" > "${conf}"; ` +
      `else : > "${conf}"; fi; ` +
      `printf 'proc_sorting = "%s"\\n' '${sortMode}' >> "${conf}"; ` +
      `exec btop -c "${conf}"`
    Quickshell.execDetached(["kitty", "-e", "sh", "-c", script])
  }

  FileView {
    id: netDev
    path: "/proc/net/dev"
    onLoaded: {
      const lines = text().trim().split("\n").slice(2)
      let rx = 0
      let tx = 0
      for (const line of lines) {
        const parts = line.split(":")
        if (parts.length < 2) continue
        const iface = parts[0].trim()
        if (/^(lo|tailscale|docker|veth|virbr|br-|tun|tap|wg)/.test(iface)) continue
        const cols = parts[1].trim().split(/\s+/)
        if (cols.length < 9) continue
        rx += Number(cols[0]) || 0
        tx += Number(cols[8]) || 0
      }
      const now = Date.now()
      if (status.lastNetTime > 0 && rx >= status.lastRx && tx >= status.lastTx) {
        const dt = (now - status.lastNetTime) / 1000
        if (dt > 0) {
          status.rxSpeed = (rx - status.lastRx) / dt
          status.txSpeed = (tx - status.lastTx) / dt
        }
      }
      status.lastRx = rx
      status.lastTx = tx
      status.lastNetTime = now
    }
  }
  Timer {
    interval: 1000; running: !status.compact; repeat: true; triggeredOnStart: true
    onTriggered: netDev.reload()
  }

  FileView {
    id: cpuStat
    path: "/proc/stat"
    onLoaded: {
      const firstLine = text().split("\n")[0] ?? ""
      const cols = firstLine.trim().split(/\s+/).slice(1)
      if (cols.length < 4) return
      let total = 0
      for (let i = 0; i < Math.min(cols.length, 8); i++) {
        total += Number(cols[i]) || 0
      }
      const idle = (Number(cols[3]) || 0) + (Number(cols[4]) || 0)
      if (status.lastCpuTotal > 0 && total > status.lastCpuTotal) {
        const dt = total - status.lastCpuTotal
        const di = idle - status.lastCpuIdle
        status.cpu = Math.max(0, Math.min(100, Math.round(100 * (1 - di / dt))))
      }
      status.lastCpuTotal = total
      status.lastCpuIdle = idle
    }
  }
  Timer {
    interval: 2000; running: !status.compact; repeat: true; triggeredOnStart: true
    onTriggered: cpuStat.reload()
  }

  FileView { id: mem; path: "/proc/meminfo" }
  Timer {
    interval: 3000; running: !status.compact; repeat: true; triggeredOnStart: true
    onTriggered: {
      mem.reload()
      const t = mem.text().match(/MemTotal:\s+(\d+)/)
      const a = mem.text().match(/MemAvailable:\s+(\d+)/)
      if (t && a) status.ram = Math.round(100 - 100 * a[1] / t[1])
    }
  }

  // Ambil level kecerahan hanya dari perangkat backlight layar
  Process {
    id: brightnessRead
    command: ["brightnessctl", "-c", "backlight", "-m"]
    stdout: StdioCollector {
      onStreamFinished: {
        const line = text.trim()
        const parts = line.split(",")
        if (parts.length >= 4 && parts[1] === "backlight") {
          const pct = parseInt(parts[3], 10)
          if (!isNaN(pct)) {
            const changed = status.lastBrightness >= 0 && status.lastBrightness !== pct
            status.lastBrightness = pct
            status.brightness = pct
            status.hasBacklight = true
            if (changed) Osd.showBrightness(pct)
            return
          }
        }
        status.hasBacklight = false
        status.lastBrightness = -1
      }
    }
  }
  Process {
    id: brightnessSet
    onExited: brightnessRead.running = true
  }
  Timer {
    interval: 2000; running: true; repeat: true; triggeredOnStart: true
    onTriggered: if (!brightnessRead.running) brightnessRead.running = true
  }

  PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

  // Peringatan baterai lemah (hanya laptop; desktop tidak menjalankan apa pun)
  property bool batteryWarned: false
  Timer {
    interval: 60000
    running: UPower.displayDevice.isLaptopBattery
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      const dev = UPower.displayDevice
      if (!dev || !dev.isLaptopBattery) return
      const pct = Math.round((dev.percentage ?? 0) * 100)
      const charging = dev.state === UPowerDeviceState.Charging
        || dev.state === UPowerDeviceState.FullyCharged
        || dev.state === UPowerDeviceState.PendingCharge
      if (pct <= 15 && !charging) {
        if (!status.batteryWarned) {
          status.batteryWarned = true
          Quickshell.execDetached([
            "notify-send", "-a", "Kaleido", "-u", "critical",
            "Baterai lemah", pct + "% tersisa — segera hubungkan charger."
          ])
        }
      } else if (pct > 20 || charging) {
        status.batteryWarned = false
      }
    }
  }

  // Ikon system tray (hanya monitor utama)
  Tray {
    enabled: !status.secondary
    anchors.verticalCenter: parent.verticalCenter
  }

  // Indikator privasi & rekam layar
  PrivacyIndicator {
    anchors.verticalCenter: parent.verticalCenter
  }

  RecorderIndicator {
    anchors.verticalCenter: parent.verticalCenter
  }

  // Pill kecepatan internet (di kiri media, disembunyikan saat compact)
  Pill {
    visible: !status.compact
    anchors.verticalCenter: parent.verticalCenter
    BarIcon { text: "arrow_downward"; font.pixelSize: 16 }
    BarLabel { text: status.formatSpeed(status.rxSpeed) }
    BarIcon { text: "arrow_upward"; font.pixelSize: 16 }
    BarLabel { text: status.formatSpeed(status.txSpeed) }
  }

  MediaPill {
    barWindow: status.barWindow
    visible: !status.compact
    anchors.verticalCenter: parent.verticalCenter
  }

  // Pill kontrol sistem
  Pill {
    anchors.verticalCenter: parent.verticalCenter

    // CPU (disembunyikan saat compact): klik buka btop urut CPU
    Item {
      visible: !status.compact
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: cpuRow.implicitWidth
      implicitHeight: cpuRow.implicitHeight
      Row {
        id: cpuRow
        spacing: 4
        BarIcon { text: "developer_board" }
        BarLabel { text: status.cpu + "%" }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: status.openBtop("cpu lazy")
      }
    }

    // RAM (disembunyikan saat compact): klik buka btop urut RAM
    Item {
      visible: !status.compact
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: ramRow.implicitWidth
      implicitHeight: ramRow.implicitHeight
      Row {
        id: ramRow
        spacing: 4
        BarIcon { text: "memory" }
        BarLabel { text: status.ram + "%" }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: status.openBtop("memory")
      }
    }

    // Volume speaker: klik kiri mute, klik kanan pavucontrol, scroll atur volume
    Item {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: volRow.implicitWidth
      implicitHeight: volRow.implicitHeight
      Row {
        id: volRow
        spacing: 4
        BarIcon {
          text: Pipewire.defaultAudioSink?.audio?.muted ? "volume_off" : "volume_up"
          color: Pipewire.defaultAudioSink?.audio?.muted ? pal.dim : pal.accent
        }
        BarLabel { text: Math.round((Pipewire.defaultAudioSink?.audio?.volume ?? 0) * 100) + "%" }
      }
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) {
            Quickshell.execDetached(["pavucontrol"])
          } else {
            const audio = Pipewire.defaultAudioSink?.audio
            if (audio) audio.muted = !audio.muted
          }
        }
        onWheel: wheel => {
          const audio = Pipewire.defaultAudioSink?.audio
          if (!audio) return
          const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
          audio.volume = Math.max(0, Math.min(1.5, audio.volume + delta))
        }
      }
    }

    // Level mikrofon: klik kiri mute, klik kanan pavucontrol, scroll atur gain
    Item {
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: micRow.implicitWidth
      implicitHeight: micRow.implicitHeight
      Row {
        id: micRow
        spacing: 4
        BarIcon {
          text: Pipewire.defaultAudioSource?.audio?.muted ? "mic_off" : "mic"
          color: Pipewire.defaultAudioSource?.audio?.muted ? pal.dim : pal.accent
        }
        BarLabel { text: Math.round((Pipewire.defaultAudioSource?.audio?.volume ?? 0) * 100) + "%" }
      }
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          if (mouse.button === Qt.RightButton) {
            Quickshell.execDetached(["pavucontrol"])
          } else {
            const audio = Pipewire.defaultAudioSource?.audio
            if (audio) audio.muted = !audio.muted
          }
        }
        onWheel: wheel => {
          const audio = Pipewire.defaultAudioSource?.audio
          if (!audio) return
          const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
          audio.volume = Math.max(0, Math.min(1.5, audio.volume + delta))
        }
      }
    }

    // Brightness: tampil jika ada perangkat backlight, scroll atur kecerahan
    Item {
      visible: status.hasBacklight
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: brRow.implicitWidth
      implicitHeight: brRow.implicitHeight
      Row {
        id: brRow
        spacing: 4
        BarIcon { text: "brightness_6" }
        BarLabel { text: status.brightness + "%" }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onWheel: wheel => {
          const step = wheel.angleDelta.y > 0 ? "+5%" : "5%-"
          brightnessSet.exec(["brightnessctl", "-c", "backlight", "set", step])
        }
      }
    }

    // Indikator Tetap Terjaga
    Item {
      visible: IdleManager.inhibited
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: idleIcon.implicitWidth
      implicitHeight: idleIcon.implicitHeight

      BarIcon {
        id: idleIcon
        text: "coffee"
        color: pal.accent
      }

      MouseArea {
        id: idleMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: IdleManager.toggleInhibit()
      }

      HoverTip {
        anchorItem: idleIcon
        text: "Tetap Terjaga aktif (klik untuk mematikan)"
        visible: idleMouse.containsMouse
      }
    }

    // Indikator LAN (NetworkManager via Quickshell.Networking)
    BarIcon {
      text: "lan"
      color: status.lanConnected ? pal.accent : pal.dim
    }

    // Baterai (laptop)
    BarIcon { visible: UPower.displayDevice.isLaptopBattery; text: "battery_full" }
    BarLabel {
      visible: UPower.displayDevice.isLaptopBattery
      text: Math.round(UPower.displayDevice.percentage * 100) + "%"
    }
  }

  PowerButton {
    barWindow: status.barWindow
    anchors.verticalCenter: parent.verticalCenter
  }
}
