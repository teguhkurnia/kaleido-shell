pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Sinkronisasi pilihan System Font/Scale ke GTK, Qt (qt6ct), fontconfig, gsettings, dan Shell.
// Baseline konfigurasi asli disimpan sekali di ~/.local/state/quickshell/font-baseline.
Singleton {
  id: fontManager

  readonly property string home: Quickshell.env("HOME") ?? ""
  readonly property string baselinePath: home + "/.local/state/quickshell/font-baseline"

  property bool baselineReady: false
  property bool primed: false
  property bool pendingRestart: false
  property bool restartWhenIdle: false
  property bool restartAfterApply: false
  property string appliedKey: ""
  property string appliedFamily: ""
  property string desiredKey: ""
  property string executedKey: ""
  property var baseline: ({
    gtkFamily: "Adwaita Sans",
    gtkSize: 12,
    gsFamily: "Adwaita Sans",
    gsSize: 11,
    qtFamily: "JetBrainsMono Nerd Font",
    qtPoint: 9,
    qtRest: "-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular"
  })

  Component.onCompleted: start()

  function start() {
    if (!captureProc.running && !fontManager.baselineReady)
      captureProc.running = true
  }

  function splitFont(raw, fallbackFamily, fallbackSize) {
    const s = String(raw ?? "").trim()
    const m = s.match(/^(.*?)\s+([0-9]+(?:\.[0-9]+)?)$/)
    if (m && m[1] !== "") return { family: m[1], size: Number(m[2]) }
    return { family: s !== "" ? s : fallbackFamily, size: fallbackSize }
  }

  function splitQt(raw, fallbackFamily) {
    const parts = String(raw ?? "").trim().split(",")
    const family = (parts[0] ?? "").trim() || fallbackFamily
    const point = Number(parts[1] ?? 9) || 9
    const rest = parts.slice(2).join(",") || "-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular"
    return { family: family, point: point, rest: rest }
  }

  function parseBaseline(text) {
    const lines = String(text ?? "").split("\n")
    const gtkRaw = (lines[0] ?? "").trim()
    const gsRaw = (lines[1] ?? "").trim()
    const qtRaw = (lines[3] ?? "").trim()
    const gtk = splitFont(gtkRaw, "Adwaita Sans", 12)
    const gs = splitFont(gsRaw, "Adwaita Sans", 11)
    const qt = splitQt(qtRaw, "JetBrainsMono Nerd Font")
    fontManager.baseline = {
      gtkFamily: gtk.family,
      gtkSize: gtk.size,
      gsFamily: gs.family,
      gsSize: gs.size,
      qtFamily: qt.family,
      qtPoint: qt.point,
      qtRest: qt.rest
    }
  }

  function ensurePrimed() {
    if (fontManager.primed || !fontManager.baselineReady || !Settings.loaded) return
    fontManager.primed = true
    fontManager.apply(Settings.fontFamily, Settings.fontScale, false)
  }

  function scheduleApply() {
    if (!fontManager.baselineReady || !Settings.loaded) return
    ensurePrimed()
    applyTimer.restart()
  }

  function applyFromSettings() {
    if (!fontManager.baselineReady || !Settings.loaded) return
    fontManager.apply(Settings.fontFamily, Settings.fontScale, true)
  }

  function apply(family, scale, userChange) {
    const fam = String(family ?? "")
    const sc = Math.max(0.8, Math.min(1.4, Number(scale) || 1.0))
    const key = fam + "|" + sc.toFixed(2)
    if (key === fontManager.appliedKey) return
    fontManager.appliedKey = key
    fontManager.appliedFamily = fam
    fontManager.desiredKey = key
    if (userChange) fontManager.pendingRestart = true

    if (applyProc.running) return
    runApply()
    if (!userChange && fam !== "" && Qt.application.font.family !== fam) {
      fontManager.pendingRestart = true
      initialRestartTimer.restart()
    }
  }

  function runApply() {
    const fam = Settings.fontFamily
    const sc = Math.max(0.8, Math.min(1.4, Number(Settings.fontScale) || 1.0))
    fontManager.executedKey = String(fam ?? "") + "|" + sc.toFixed(2)
    const b = fontManager.baseline
    applyProc.exec([
      "sh", "-c", applyScript, "sh",
      fam, String(sc),
      String(b.gtkFamily), String(b.gtkSize),
      String(b.gsFamily), String(b.gsSize),
      String(b.qtFamily), String(b.qtPoint), String(b.qtRest)
    ])
  }

  function restartShellIfPending() {
    if (!fontManager.pendingRestart) return
    fontManager.pendingRestart = false
    if (applyProc.running) {
      fontManager.restartAfterApply = true
      return
    }
    runRestart()
  }

  // Dipanggil saat SettingsWindow ditutup: tunggu apply selesai lalu restart Shell sekali.
  function settingsWindowClosed() {
    const key = String(Settings.fontFamily ?? "") + "|" + (Math.round((Number(Settings.fontScale) || 1.0) * 100) / 100).toFixed(2)
    if (applyTimer.running || applyProc.running || key !== fontManager.appliedKey)
      fontManager.restartWhenIdle = true
    restartShellIfPending()
  }

  function runRestart() {
    Quickshell.execDetached([
      "sh", "-c", restartScript, "sh", String(Quickshell.processId)
    ])
  }

  readonly property string captureScript: `
bp="$1"
if [ ! -f "$bp" ]; then
  mkdir -p "$(dirname "$bp")"
  gtk=$(sed -n 's/^gtk-font-name=//p' "$HOME/.config/gtk-3.0/settings.ini" 2>/dev/null | head -n 1)
  [ -z "$gtk" ] && gtk=$(sed -n 's/^gtk-font-name=//p' "$HOME/.config/gtk-4.0/settings.ini" 2>/dev/null | head -n 1)
  gs=$(/usr/sbin/gsettings get org.gnome.desktop.interface font-name 2>/dev/null | tr -d "'")
  gsc=$(/usr/sbin/gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null | tr -d "'")
  qt=$(sed -n 's/^general=//p' "$HOME/.config/qt6ct/qt6ct.conf" 2>/dev/null | head -n 1 | tr -d '"')
  printf '%s\\n%s\\n%s\\n%s\\n' "$gtk" "$gs" "$gsc" "$qt" > "$bp"
fi
cat "$bp"
`

  readonly property string applyScript: `
fam="$1"; scale="$2"
gtkBaseFam="$3"; gtkBaseSize="$4"
gsBaseFam="$5"; gsBaseSize="$6"
qtBaseFam="$7"; qtBasePoint="$8"; qtRest="$9"
if [ -n "$fam" ]; then
  gtkFam="$fam"; gsFam="$fam"; qtFam="$fam"
else
  gtkFam="$gtkBaseFam"; gsFam="$gsBaseFam"; qtFam="$qtBaseFam"
fi
gtkSize=$(awk -v s="$scale" -v b="$gtkBaseSize" 'BEGIN { printf "%d", b*s + 0.5 }')
gsSize=$(awk -v s="$scale" -v b="$gsBaseSize" 'BEGIN { printf "%d", b*s + 0.5 }')
qtPoint=$(awk -v s="$scale" -v b="$qtBasePoint" 'BEGIN { printf "%d", b*s + 0.5 }')
[ "$qtPoint" -lt 6 ] && qtPoint=6
rm -f "$HOME/.config/fontconfig/quickshell-font.conf"
fc="$HOME/.config/fontconfig/conf.d/99-quickshell.conf"
if [ -n "$fam" ]; then
  mkdir -p "$(dirname "$fc")"
  esc=$(printf '%s' "$fam" | sed 's/&/\\&amp;/g; s/</\\&lt;/g; s/>/\\&gt;/g')
  cat > "$fc" <<XML
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>$esc</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>serif</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>$esc</string></edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>system-ui</string></test>
    <edit name="family" mode="prepend" binding="strong"><string>$esc</string></edit>
  </match>
</fontconfig>
XML
else
  rm -f "$fc"
fi
for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
  mkdir -p "$(dirname "$f")"
  tmp=$(mktemp)
  if [ -f "$f" ]; then
    awk -v val="gtk-font-name=$gtkFam $gtkSize" '
      /^\\[Settings\\]/ { print; if (!done) { print val; done=1 }; next }
      /^gtk-font-name=/ { if (!done) { print val; done=1 }; next }
      { print }
      END { if (!done) { print "[Settings]"; print val } }
    ' "$f" > "$tmp"
  else
    printf '[Settings]\\ngtk-font-name=%s %s\\n' "$gtkFam" "$gtkSize" > "$tmp"
  fi
  mv "$tmp" "$f"
done
/usr/sbin/gsettings set org.gnome.desktop.interface font-name "$gsFam $gsSize" >/dev/null 2>&1 || true
qf="$HOME/.config/qt6ct/qt6ct.conf"
if [ -f "$qf" ]; then
  tmp=$(mktemp)
  awk -v val="general=\\"$qtFam,$qtPoint,$qtRest\\"" '/^general=/ { print val; next } { print }' "$qf" > "$tmp"
  mv "$tmp" "$qf"
fi
/usr/sbin/fc-cache -f >/dev/null 2>&1 || true
`

  readonly property string restartScript: `
pid="$1"
sleep 0.45
kill "$pid" 2>/dev/null || true
i=0
while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 50 ]; do
  sleep 0.1
  i=$((i + 1))
done
"$HOME/.local/bin/kaleido-quickshell.sh" -n -d </dev/null >/dev/null 2>&1
`

  Process {
    id: captureProc
    command: ["sh", "-c", fontManager.captureScript, "sh", fontManager.baselinePath]
    stdout: StdioCollector {
      onStreamFinished: {
        fontManager.parseBaseline(text)
        fontManager.baselineReady = true
        fontManager.ensurePrimed()
      }
    }
  }

  Process {
    id: applyProc
    onExited: (exitCode, exitStatus) => {
      if (fontManager.executedKey !== fontManager.desiredKey) {
        runApply()
        return
      }
      if (fontManager.restartAfterApply) {
        fontManager.restartAfterApply = false
        fontManager.restartWhenIdle = false
        fontManager.pendingRestart = false
        runRestart()
        return
      }
      if (fontManager.restartWhenIdle) {
        fontManager.restartWhenIdle = false
        fontManager.pendingRestart = false
        runRestart()
      }
    }
  }

  Timer {
    id: applyTimer
    interval: 180
    repeat: false
    onTriggered: fontManager.applyFromSettings()
  }

  Timer {
    id: initialRestartTimer
    interval: 1200
    repeat: false
    onTriggered: fontManager.restartShellIfPending()
  }

  Connections {
    target: Settings
    function onFontFamilyChanged() { fontManager.scheduleApply() }
    function onFontScaleChanged() { fontManager.scheduleApply() }
    function onLoadedChanged() { fontManager.ensurePrimed() }
  }
}
