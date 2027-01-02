import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "../services"

QtObject {
  id: lock

  property bool active: false
  property string wallpaper: ""
  property string notice: ""
  property bool checking: false
  property int failSignal: 0
  property bool coolingDown: false
  property int cooldownRemaining: 0
  property int failCount: 0
  property string cooldownMessage: ""
  property bool fingerprintAvailable: false
  property bool fingerprintScanning: false
  property string fingerprintNotice: ""

  readonly property string userName: Quickshell.env("USER") ?? ""
  readonly property var player: {
    const list = Mpris.players?.values ?? []
    return list.find(p => p.isPlaying) ?? list.find(p => p.trackTitle) ?? list[0] ?? null
  }
  readonly property bool hasMedia: player !== null && (String(player?.trackTitle ?? "") !== "" || !!player?.isPlaying)
  readonly property real trackLength: player !== null ? Number(player.length ?? 0) : 0
  readonly property real trackPosition: player !== null ? Number(player.position ?? 0) : 0
  readonly property real progress: trackLength > 0 ? Math.max(0, Math.min(1, trackPosition / trackLength)) : 0
  readonly property string artSource: {
    const u = String(player?.trackArtUrl ?? "")
    if (u === "") return ""
    if (u.startsWith("file:") || u.startsWith("http://") || u.startsWith("https://") || u.startsWith("image:")) return u
    if (u.startsWith("/")) return "file://" + u
    return u
  }

  function seekRatio(ratio) {
    const p = lock.player
    if (!p || !p.canSeek || !p.positionSupported || !p.lengthSupported) return
    if (lock.trackLength <= 0) return
    p.position = Math.max(0, Math.min(1, ratio)) * lock.trackLength
    p.positionChanged()
  }

  function formatTime(seconds) {
    const s = Math.max(0, Math.floor(Number(seconds) || 0))
    const h = Math.floor(s / 3600)
    const m = Math.floor((s % 3600) / 60)
    const sec = s % 60
    const mm = (h > 0 && m < 10 ? "0" : "") + m
    const ss = (sec < 10 ? "0" : "") + sec
    return h > 0 ? h + ":" + mm + ":" + ss : m + ":" + ss
  }

  property Timer mediaTimer: Timer {
    interval: 1000
    repeat: true
    running: lock.active && lock.player !== null && !!lock.player?.isPlaying && !!lock.player?.positionSupported
    onTriggered: if (lock.player) lock.player.positionChanged()
  }
  readonly property bool hasBattery: !!UPower.displayDevice?.isLaptopBattery
  readonly property int batteryPercent: Math.round((UPower.displayDevice?.percentage ?? 0) * 100)
  readonly property int notificationCount: (Notifier.history?.length ?? 0) + (Notifier.persistedOnly?.length ?? 0)

  property SystemClock clock: SystemClock { id: clk; precision: SystemClock.Minutes }
  function isoDate(d) {
    const mm = String(d.getMonth() + 1).padStart(2, "0")
    const dd = String(d.getDate()).padStart(2, "0")
    return d.getFullYear() + "-" + mm + "-" + dd
  }
  readonly property string todayIso: lock.isoDate(clk.date)
  readonly property var todayEvents: CalendarSync.eventsForDate(lock.todayIso)

  property Connections ipcLink: Connections {
    target: Ipc
    function onLockRequested() { lock.begin() }
  }

  // PAM: /etc/pam.d/login (sama dengan stack yang dipakai hyprlock)
  property PamContext pamContext: PamContext {
    id: pam
    config: "login"
    onCompleted: (result) => lock.handleCompleted(result)
    onError: (error) => { lock.notice = "PAM error: " + PamError.toString(error) }
  }

  property Process wallProcess: Process {
    id: wallProc
    command: ["awww", "query", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          const data = JSON.parse(text)
          for (const ns of Object.keys(data)) {
            const outs = data[ns]
            if (Array.isArray(outs) && outs.length > 0 && outs[0]?.displaying?.image) {
              lock.wallpaper = outs[0].displaying.image
              break
            }
          }
        } catch (e) {}
      }
    }
  }

  // Cooldown setelah percobaan sandi gagal (meningkat 2s..10s)
  property Timer cooldownTimer: Timer {
    id: cooldownTick
    interval: 1000
    repeat: true
    onTriggered: {
      if (!lock.active || !lock.coolingDown) {
        lock.cooldownTimer.stop()
        lock.coolingDown = false
        lock.cooldownRemaining = 0
        return
      }
      lock.cooldownRemaining = Math.max(0, lock.cooldownRemaining - 1)
      if (lock.cooldownRemaining > 0) {
        lock.notice = lock.cooldownMessage + " — retry in " + lock.cooldownRemaining + "s"
      } else {
        lock.coolingDown = false
        lock.notice = ""
        lock.cooldownMessage = ""
        lock.cooldownTimer.stop()
        lock.failSignal += 1
        lock.startPam()
      }
    }
  }

  // Deteksi opsional fingerprint (fprintd + sidik jari terdaftar)
  property Process fingerprintProbe: Process {
    id: fpProbe
    command: [
      "sh", "-c",
      'if command -v fprintd-verify >/dev/null 2>&1 && command -v fprintd-list >/dev/null 2>&1 && fprintd-list "$1" 2>/dev/null | grep -qi finger; then echo yes; else echo no; fi',
      "sh", lock.userName
    ]
    stdout: StdioCollector {
      id: fpProbeOut
      waitForEnd: true
    }
    onExited: function(exitCode) {
      lock.fingerprintAvailable = exitCode === 0 && String(fpProbeOut.text || "").trim() === "yes"
      if (lock.active && lock.fingerprintAvailable)
        lock.startFingerprint()
    }
  }

  property Process fingerprintProcess: Process {
    id: fpProc
    command: ["fprintd-verify", lock.userName]
    stdout: StdioCollector { id: fpOut; waitForEnd: true }
    stderr: StdioCollector { id: fpErr; waitForEnd: true }
    onExited: function(exitCode) { lock.handleFingerprint(exitCode) }
  }

  property Timer fingerprintRetry: Timer {
    interval: 1800
    repeat: false
    onTriggered: if (lock.active) lock.startFingerprint()
  }

  function startFingerprint() {
    if (!lock.active || !lock.fingerprintAvailable || lock.fingerprintScanning || lock.checking)
      return
    lock.fingerprintScanning = true
    lock.fingerprintNotice = ""
    if (!fpProc.running) fpProc.running = true
  }

  function handleFingerprint(exitCode) {
    lock.fingerprintScanning = false
    if (!lock.active) return
    if (exitCode === 0) {
      lock.finish()
      return
    }
    if (lock.fingerprintAvailable) {
      lock.fingerprintNotice = "Fingerprint not recognized — use password"
      fingerprintRetry.restart()
    }
  }

  function begin() {
    if (lock.active) return
    lock.notice = ""
    lock.checking = false
    lock.failSignal = 0
    lock.failCount = 0
    lock.coolingDown = false
    lock.cooldownRemaining = 0
    lock.cooldownMessage = ""
    lock.fingerprintScanning = false
    lock.fingerprintNotice = ""
    cooldownTimer.stop()
    fingerprintRetry.stop()
    lock.active = true
    lock.startPam()
    if (lock.fingerprintAvailable) lock.startFingerprint()
    else if (!fpProbe.running) fpProbe.running = true
    if (lock.player) lock.player.positionChanged()
    if (!wallProc.running) wallProc.running = true
  }

  function finish() {
    if (!lock.active) return
    pam.abort()
    cooldownTimer.stop()
    fingerprintRetry.stop()
    if (fpProc.running) fpProc.running = false
    lock.active = false
    lock.notice = ""
    lock.checking = false
    lock.coolingDown = false
    lock.cooldownRemaining = 0
    lock.failCount = 0
    lock.cooldownMessage = ""
    lock.fingerprintScanning = false
    lock.fingerprintNotice = ""
  }

  function startPam() {
    lock.checking = false
    if (!pam.start()) lock.notice = "PAM unavailable"
  }

  // Kembalikan true jika respons terkirim ke PAM
  function submit(password) {
    if (lock.checking || lock.coolingDown || !pam.responseRequired) return false
    lock.checking = true
    lock.notice = ""
    pam.respond(password)
    return true
  }

  function handleCompleted(result) {
    if (result === PamResult.Success) {
      lock.finish()
      return
    }
    lock.checking = false
    lock.failSignal += 1
    lock.failCount += 1
    let base = "Wrong password"
    if (result === PamResult.MaxTries) base = "Too many attempts"
    else if (result === PamResult.Error) base = "Failed to process authentication"
    const secs = Math.min(10, Math.max(2, lock.failCount * 2))
    lock.cooldownMessage = base
    lock.cooldownRemaining = secs
    lock.coolingDown = true
    lock.notice = base + " — retry in " + secs + "s"
    cooldownTimer.restart()
  }

  Component.onCompleted: if (!fpProbe.running) fpProbe.running = true

  // Satu surface lock dibuat per layar saat active = true
  property WlSessionLock sessionLock: WlSessionLock {
    id: sessionLock
    locked: lock.active

    WlSessionLockSurface {
      id: lockSurface
      color: "#000000"

      Rectangle {
        anchors.fill: parent
        color: Theme.bg

        // Latar wallpaper blur + lapisan gelap
        Image {
          id: lockBg
          anchors.fill: parent
          source: lock.wallpaper !== "" ? "file://" + lock.wallpaper : ""
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          visible: status === Image.Ready
          layer.enabled: true
          layer.smooth: true
        }
        MultiEffect {
          anchors.fill: parent
          visible: lockBg.status === Image.Ready
          source: lockBg
          blurEnabled: true
          blur: 0.85
          blurMax: 32
          saturation: -0.12
          brightness: -0.08
          autoPaddingEnabled: false
        }
        Rectangle {
          anchors.fill: parent
          color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.58)
        }

        // Status baterai & ringkasan notifikasi
        Row {
          anchors { right: parent.right; top: parent.top; rightMargin: 28; topMargin: 24 }
          spacing: 14

          Row {
            visible: lock.hasBattery
            spacing: 4
            Text {
              text: lock.batteryPercent <= 15 ? "battery_alert" : "battery_full"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 18
              color: lock.batteryPercent <= 15 ? Theme.accent : Theme.fg
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: lock.batteryPercent + "%"
              color: Theme.fg
              font.pixelSize: 12
            }
          }

          Row {
            visible: lock.notificationCount > 0
            spacing: 4
            Text {
              text: "notifications"
              font.family: "Material Symbols Rounded"
              font.pixelSize: 18
              color: Theme.fg
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: String(lock.notificationCount)
              color: Theme.fg
              font.pixelSize: 12
            }
          }
        }

        // Jam dan tanggal
        Column {
          anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(parent.height * 0.16) }
          spacing: 4

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clk.date, "HH:mm")
            color: Theme.fg
            font.pixelSize: 96
            font.weight: Font.DemiBold
          }
          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clk.date, "dddd, dd MMMM yyyy")
            color: Theme.fg
            font.pixelSize: 16
          }

          Repeater {
            model: lock.todayEvents.slice(0, 2)

            Row {
              required property var modelData
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 8

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.allDay ? "All day" : String(modelData.startTime ?? "")
                color: Theme.accent
                font.pixelSize: 12
                font.weight: Font.Medium
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(360, implicitWidth)
                text: String(modelData.title ?? "")
                color: Theme.fg
                font.pixelSize: 12
                elide: Text.ElideRight
              }
            }
          }
        }

        // Kontrol media
        Rectangle {
          visible: lock.hasMedia
          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
          width: Math.min(480, parent.width - 80)
          height: 112
          radius: 20
          color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.86)
          border.width: 1
          border.color: Theme.card

          MouseArea {
            anchors.fill: parent
            onPressed: mouse.accepted = true
          }

          Row {
            id: mediaRow
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
            spacing: 12

            Rectangle {
              id: lockArt
              width: 76
              height: 76
              radius: 14
              color: Theme.card
              anchors.verticalCenter: parent.verticalCenter

              Image {
                id: lockArtImage
                anchors.centerIn: parent
                width: 68
                height: 68
                source: lock.hasMedia ? lock.artSource : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
              }
              Text {
                anchors.centerIn: parent
                visible: !lockArtImage.visible
                text: "music_note"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 30
                color: Theme.accent
              }
            }

            Column {
              width: parent.width - lockArt.width - lockControls.width - mediaRow.spacing * 2
              anchors.verticalCenter: parent.verticalCenter
              spacing: 3

              Text {
                width: parent.width
                text: lock.player?.trackTitle || "Media"
                color: Theme.fg
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
              }
              Text {
                width: parent.width
                text: (lock.player?.trackArtist || "") + (String(lock.player?.trackAlbum ?? "") !== "" ? " • " + lock.player.trackAlbum : "")
                color: Theme.dim
                font.pixelSize: 10
                elide: Text.ElideRight
              }

              Row {
                width: parent.width
                spacing: 6

                Text {
                  id: lockPosText
                  anchors.verticalCenter: parent.verticalCenter
                  text: lock.formatTime(lock.trackPosition)
                  color: Theme.dim
                  font.pixelSize: 9
                }

                Item {
                  width: parent.width - lockPosText.width - lockLenText.width - 12
                  height: 16
                  anchors.verticalCenter: parent.verticalCenter

                  Rectangle {
                    id: lockTrack
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)

                    Rectangle {
                      width: parent.width * lock.progress
                      height: parent.height
                      radius: 3
                      color: Theme.accent
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    enabled: !!lock.player?.canSeek && !!lock.player?.positionSupported && !!lock.player?.lengthSupported
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: mouse => {
                      if (enabled) lock.seekRatio(mouse.x / Math.max(1, lockTrack.width))
                    }
                    onPositionChanged: mouse => {
                      if (pressed && enabled) lock.seekRatio(mouse.x / Math.max(1, lockTrack.width))
                    }
                  }
                }

                Text {
                  id: lockLenText
                  anchors.verticalCenter: parent.verticalCenter
                  text: lock.formatTime(lock.trackLength)
                  color: Theme.dim
                  font.pixelSize: 9
                }
              }
            }

            Row {
              id: lockControls
              spacing: 8
              anchors.verticalCenter: parent.verticalCenter

              Rectangle {
                width: 32; height: 32; radius: 16
                color: Theme.card
                opacity: lock.player?.canGoPrevious ? 1 : 0.4
                Text {
                  anchors.centerIn: parent
                  text: "skip_previous"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: Theme.accent
                }
                MouseArea {
                  anchors.fill: parent
                  enabled: lock.player?.canGoPrevious ?? false
                  onClicked: lock.player.previous()
                }
              }

              Rectangle {
                width: 38; height: 38; radius: 19
                color: Theme.accent
                Text {
                  anchors.centerIn: parent
                  text: lock.player?.isPlaying ? "pause" : "play_arrow"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 22
                  color: Theme.bg
                }
                MouseArea {
                  anchors.fill: parent
                  onClicked: if (lock.player) lock.player.togglePlaying()
                }
              }

              Rectangle {
                width: 32; height: 32; radius: 16
                color: Theme.card
                opacity: lock.player?.canGoNext ? 1 : 0.4
                Text {
                  anchors.centerIn: parent
                  text: "skip_next"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: Theme.accent
                }
                MouseArea {
                  anchors.fill: parent
                  enabled: lock.player?.canGoNext ?? false
                  onClicked: lock.player.next()
                }
              }
            }
          }
        }

        // Kartu login
        Rectangle {
          anchors.centerIn: parent
          width: Math.min(420, parent.width - 80)
          height: 184
          radius: 20
          color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.86)
          border.width: 1
          border.color: Theme.card

          Column {
            anchors.centerIn: parent
            width: parent.width - 40
            spacing: 10

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: 10

              Rectangle {
                width: 34; height: 34; radius: 17
                color: Theme.card
                Text {
                  anchors.centerIn: parent
                  text: "person"
                  font.family: "Material Symbols Rounded"
                  font.pixelSize: 18
                  color: Theme.accent
                }
              }
              Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text {
                  text: lock.userName
                  color: Theme.fg
                  font.pixelSize: 15
                  font.weight: Font.DemiBold
                }
                Text {
                  text: "Session locked"
                  color: Theme.dim
                  font.pixelSize: 10
                }
              }
            }

            Rectangle {
              width: parent.width; height: 40; radius: 12
              color: Theme.card
              border.width: 1
              border.color: passInput.activeFocus ? Theme.accent : "transparent"

              TextInput {
                id: passInput
                anchors.fill: parent
                anchors { leftMargin: 12; rightMargin: 40 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                font.pixelSize: 14
                echoMode: TextInput.Password
                passwordCharacter: "●"
                readOnly: lock.coolingDown || lock.checking
                selectionColor: Theme.accent
                selectedTextColor: Theme.bg
                clip: true
                focus: true
                onAccepted: {
                  const pwd = passInput.text
                  if (lock.submit(pwd)) passInput.text = ""
                }
                Keys.onEscapePressed: passInput.text = ""
              }
              Text {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                visible: passInput.text.length === 0 && !lock.checking
                text: "Enter password"
                color: Theme.dim
                font.pixelSize: 13
              }

              // Spinner saat PAM memeriksa sandi
              Text {
                id: spinner
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                visible: lock.checking
                text: "progress_activity"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                color: Theme.accent

                RotationAnimator {
                  target: spinner
                  from: 0; to: 360
                  duration: 900
                  loops: Animation.Infinite
                  running: lock.checking
                }
              }
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              visible: KeyboardState.capsLock
              spacing: 5

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "keyboard_capslock"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 14
                color: Theme.accent
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Caps Lock ON"
                color: Theme.accent
                font.pixelSize: 10
                font.weight: Font.DemiBold
              }
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              visible: lock.fingerprintAvailable
              spacing: 5

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "fingerprint"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 15
                color: Theme.accent
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: lock.fingerprintNotice !== ""
                  ? lock.fingerprintNotice
                  : (lock.fingerprintScanning ? "Scanning fingerprint..." : "Touch fingerprint sensor")
                color: lock.fingerprintNotice !== "" ? Theme.accent : Theme.dim
                font.pixelSize: 10
              }
            }

            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              text: lock.notice !== ""
                ? lock.notice
                : (lock.checking ? "Checking password..." : "Enter to unlock • Esc to clear")
              color: lock.notice !== "" ? Theme.accent : Theme.dim
              font.pixelSize: 11
            }
          }
        }
      }

      Component.onCompleted: passInput.forceActiveFocus()

      Timer {
        interval: 120
        running: true
        onTriggered: passInput.forceActiveFocus()
      }

      Connections {
        target: lock
        function onFailSignalChanged() { passInput.forceActiveFocus() }
      }
    }
  }
}
