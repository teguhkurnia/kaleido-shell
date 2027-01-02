# Kaleido-Shell

Konfigurasi [Quickshell](https://quickshell.org) pribadi untuk Arch Linux + Hyprland (Wayland): topbar, panel kontrol serba-guna, notifikasi, launcher, lock screen, OSD, polkit dialog, idle management, dan palet warna yang mengikuti wallpaper.

![Tampilan desktop bersih](assets/screenshot.png)

## Fitur

- **Topbar (per layar)** — tombol pusat kontrol (`auto_awesome`), judul jendela aktif, 10 pill workspace dengan ikon aplikasi (klik untuk fokus), pill jam (klik membuka kalender + cuaca + pengingat + timer), pill status, indikator privasi (mikrofon/kamera/berbagi layar), indikator rekam layar, indikator Tetap Terjaga, dan tombol daya.
- **Pill status** — kecepatan internet, media, CPU/RAM (klik membuka btop), volume & mikrofon (mute/scroll, klik kanan pavucontrol), kecerahan (scroll + OSD; hanya jika backlight ada), indikator LAN, dan baterai (hanya laptop; peringatan baterai lemah).
- **System tray** — ikon StatusNotifierItem (Discord, Steam, Warp, udiskie, dll.) di kanan bar monitor utama (disembunyikan di monitor sekunder): hover menampilkan tooltip, klik kiri aktivasi, klik tengah aksi sekunder, scroll diteruskan ke aplikasi, klik kanan membuka menu konteks kustom (checkbox/radio, submenu inline dengan chevron beranimasi); `Esc` atau klik di luar menutup menu.
- **Popup media** — klik pill media membuka kartu di bawah pill: artwork, judul/artis/album, progress bar (klik untuk seek bila didukung), kontrol sebelumnya/putar-jeda/berikutnya.
- **Kalender, cuaca, pengingat & timer** — klik pill jam membuka kalender bulanan dengan pemilihan tanggal, cuaca ringkas + prakiraan 3 hari dari `wttr.in` (cache 30 menit), **Agenda** dari kalender eksternal tersinkron (ICS URL/file, dot penanda event di tanggal, tombol sync), pengingat per tanggal/jam dengan opsi ulangi Sekali/Harian/Mingguan (notifikasi `notify-send` saat jatuh tempo, tersimpan di settings), impor file `.ics` (zenity/yad), dan timer 5/15/30 menit dengan hitung mundur + notifikasi; `Esc`/klik luar menutup. Lockscreen menampilkan hingga 2 agenda hari ini.
- **Sinkronisasi kalender** — edit `~/.config/kaleido-calendars.json`:
  ```json
  {"intervalMinutes": 30, "calendars": [
    {"name": "Google", "url": "https://calendar.google.com/calendar/ical/.../basic.ics"},
    {"name": "Local", "url": "/path/to/calendar.ics"}
  ]}
  ```
  Didukung `http(s)`, `webcal://`, `file://`, dan path lokal; sync otomatis tiap `intervalMinutes`, saat kalender dibuka, tombol sync, atau `qs ipc call ui calendar`. Event berulang (`RRULE` daily/weekly/monthly/yearly, interval, until, BYDAY), all-day/multi-day, dan cache offline `~/.local/state/quickshell/calendar-cache.json`. Bisa juga dikelola lewat **Settings → Calendar**: tambah/hapus subscription, `Sync now`, interval 15m/30m/1h/2h, status sync, dan lokasi config/cache.
- **OSD keyboard** — OSD keyboard muncul di monitor fokus saat layout/Caps/submap berubah (polling `hyprctl devices -j` + `hyprctl submap`); tidak ada indikator keyboard di topbar.
- **Layout shell** — dua layout persisten di `settings.json` (`appearance.layout`): `classic` (default: topbar penuh + Pusat Kontrol kiri) dan `minimal` (wallpaper penuh + bar convex mengacu pada layout Convex minflair `https://github.com/t4lentles5/minflair`: bridge atas tipis + notch kiri/center/kanan dengan flare melengkung; bingkai/bezel gelap padding kiri/kanan/bawah 8 px dengan lubang desktop rounded `ConvexFrameBezel`; kiri workspace + sparkle ControlCenter, tengah jam + indikator media + judul/artis, kanan Settings/DND/brightness/Power, plus jendela **SETTINGS** tengah dengan sidebar dan halaman Appearance/Desktop Bar). Ganti layout lewat Wallpaper → Tampilan → Layout atau halaman Desktop Bar; buka jendela Settings lewat ikon `tune` di bar minimal atau `qs ipc call ui settings`. Saat layout minimal aktif, `LayoutPadding` otomatis menaikkan padding Hyprland (`general:gaps_in` 4, `general:gaps_out` = baseline + 8 px, mis. 3/5 → 4/13) lewat `hyprctl eval`; saat kembali ke classic, nilai baseline dari `hyprland-gui.lua`/`appearance.lua` dipulihkan, dan diterapkan ulang setelah `paletteReloaded` (Theme `hyprctl reload`).
- **Animasi (Caelestia/Material 3 Expressive)** — token motion di `Theme.qml`: durasi (`motionDuration`: small/normal/large/extraLarge, fast/default/slow spatial & effects) dan kurva cubic-bezier (`motionCurve`: emphasized, standard, expressive spatial/effects). Dipakai di transisi modal Control Center (slide + fade), buka jendela Settings, buka Launcher, toggle SettingsToggle, tile/chip/tab hover-press (scale spring `fastSpatial`), dan entrance kartu notifikasi; perubahan warna memakai easing expressive effects.
- **Lazy loading komponen** — `Loader` dipakai untuk bagian berat: `SettingsWindow` baru dibuat saat pertama dibuka (`settingsOpen` di `Bar`), `Launcher` baru dibuat saat pertama dibuka (`launcherOpen`/`launcherMode` di `Bar`; IPC `launcher/clipboard/emoji/windows` di-route dari `Bar`), modal `ControlCenter` baru dibuat saat pertama dibuka (`modalLoaded`; state `hub` tetap di ControlCenter, `queryText` dijadikan state), `MinimalBackdrop`/`MinimalFrame` hanya aktif saat layout `minimal`, `StatusArea` hanya dibuat di layout `classic`, dan `SystemPanel` hanya di-load saat tab `Sistem` dibuka di ControlCenter. Listener IPC tetap di `Bar` agar window/launcher bisa dibuka walau komponen belum di-load.
- **Jendela Settings (`SettingsWindow.qml`)** — modal tengah `PanelWindow` Overlay: sidebar `Appearance`, `Wallpaper`, `Desktop Bar`, `Visual Effects`, `Windows & Display`, `Mouse & Touchpad`, `Keyboard & Clipboard`, `Integrations & Apps`, `Calendar`, `Audio`, `System`; halaman Appearance berisi toggle Dynamic Colors, dropdown Static Theme (aktif saat dynamic off), toggle Dark Mode, dropdown System Font (persisten `appearance.fontFamily`; diterapkan ke GTK 3/4 `settings.ini`, gsettings, qt6ct, fontconfig `conf.d`, dan Shell), dan stepper Global Font Scale (persisten `appearance.fontScale`; diskalakan ke ukuran font GTK/Qt/gsettings). Perubahan font diterapkan setelah jendela Settings ditutup dengan restart Shell sekali; pilihan `System Default` memulihkan baseline asli dari `~/.local/state/quickshell/font-baseline`. **Wallpaper** (`panels/WallpaperPanel.qml`, lazy via Loader) berisi sumber/query/monitor/orientasi/sort/masonry/favorit/slideshow/Tampilan; **Audio** (`panels/AudioPanel.qml`, lazy) berisi Output/Input device, slider volume & mute, serta volume per aplikasi; **System** (`SystemPanel.qml`, lazy) berisi profil daya/metrik/proses/Idle/Jadwal/Cadangan (audio dipindah ke menu Audio). Item sidebar lain mengarah ke fitur yang ada: Windows → window switcher, Mouse → halaman System, Keyboard → clipboard picker, Integrations → launcher, Visual Effects → Appearance.
- **Pusat Kontrol** — modal kiri yang muncul dengan animasi slide dari kiri ke kanan (plus fade backdrop), lebar panel tetap 30% layar, desain kartu bertumpuk; **hanya tab `Utama`** (tab bar dihapus; Wallpaper & Sistem dipindah ke SettingsWindow):
  - `Utama`: kartu **jam & cuaca** (jam `HH:mm` + tanggal singkat `Kam, 31 Des` di kiri; lokasi • suhu dan kondisi • terasa di kanan; `Weather.refresh()` saat panel dibuka), label **Mode** dengan 5 tile (`Senyap`, `Mik mati`, `Malam`, `Terjaga`, `Seimbang` dinamis sesuai profil), label **Aksi** dengan 5 tile (`Tangkap`, `Rekam`, `Warna`, `Klip`, `Acak`), kartu audio gabungan berisi slider volume speaker + mikrofon (`AudioLevel`, ikon mute bulat, persen), lalu kartu **Notifikasi** dengan header `Notifikasi` + chip `DND otomatis 22–07` + tombol hapus, kolom `Cari notifikasi...`, filter/group per aplikasi, mute per aplikasi, riwayat live + tersimpan, dan empty state ikon lonceng + `Tidak ada notifikasi`; kartu Wi-Fi/Bluetooth tetap kondisional, Brightness hanya bila backlight ada. `Esc` menutup. Aksi memakai `Notifier`, `IdleManager`, `NightLight`, `Recorder`, `QuickShell-Shot`, `hyprpicker`, `powerprofilesctl`, `LocalWallpapers`, dan `Quickshell.execDetached`.
  - Bagian **Wallpaper** dan **Sistem** sudah dipindah ke jendela **Settings** (halaman `Wallpaper` dan `System`); Pusat Kontrol kini hanya menampilkan `Utama` (tanpa tab bar).
- **Pengaturan persisten** — `Settings.qml` menyimpan `~/.config/quickshell/settings.json`: jadwal tema, DND otomatis, konfigurasi wallpaper (sumber, urutan, slideshow, monitor, orientasi, wallpaper per-monitor), night light, idle, jadwal pengingat, timer, dan riwayat warna. Perubahan dari UI langsung tersimpan.
- **Idle & kunci otomatis** — `IdleManager.qml` memakai `IdleMonitor`: redup layar (overlay click-through) → kunci via IPC → tidur (`systemctl suspend`), menghormati inhibitor; tombol kopi / `IdleInhibitor` bar menyalakan "Tetap Terjaga".
- **Night light (opsional)** — `NightLight.qml` memakai `hyprsunset` dengan suhu 4000K dan jadwal dari Settings; seluruh kartu disembunyikan jika `hyprsunset` tidak terpasang.
- **Rekam layar & indikator privasi (opsional)** — `Recorder.qml` merekam layar penuh atau area (`slurp`) via `wf-recorder` ke `~/Videos/kaleido-rec-*.mp4`; tombol hanya tampil jika `wf-recorder` ada. `PrivacyIndicator.qml` menampilkan ikon mic/kamera/berbagi layar dengan `PwObjectTracker` untuk stream aktif.
- **Dialog polkit** — `PolkitDialog.qml` menjadi agen autentikasi polkit bergaya Kaleido-Shell (Overlay, `WlrKeyboardFocus.Exclusive`, `Enter` kirim, `Esc`/klik luar batal).
- **Palet otomatis per monitor & tema aplikasi** — `awww query --json` melaporkan wallpaper tiap monitor; `Theme.qml` menjalankan `matugen` per monitor sehingga bar, OSD, notifikasi, launcher, dan Pusat Kontrol di tiap layar memakai palet dari wallpaper monitor itu sendiri (`ScreenPalette.qml`). Monitor utama menulis template tema aplikasi (**kitty**, **btop**, **rofi**, **Hyprland**, **starship**) dan menjalankan `hyprctl reload`; monitor lain memakai `matugen --dry-run` agar tidak menimpa tema global. `bg`/`card`/`fg`/`dim` di-tint dengan warna sumber; mode terang/skema bisa diubah dari Pusat Kontrol.
- **Notifikasi** — server notifikasi Quickshell (`org.freedesktop.Notifications`) menggantikan swaync/dunst: popup kanan atas, riwayat persisten (`~/.local/state/quickshell/notifier-state.json`), DND + jadwal otomatis, mute per aplikasi, tombol aksi, timeout critical/normal/low; notifikasi yang di-emit ulang saat reload tidak terduplikasi di riwayat.
- **Launcher & picker** — aplikasi (`DesktopEntries`) dengan riwayat aplikasi sering dipakai, pencarian file (`/nama` atau `file:nama`, dibatasi `$HOME` maxdepth 4), fallback pencarian web (`xdg-open`), clipboard (`cliphist`, ikon gambar untuk item gambar, `Del` menghapus item), emoji (data gemoji/oh-my-zsh), kalkulator/konversi (`=` atau ekspresi matematika via `qalc`), dan window switcher (`SUPER + Tab`) dalam satu overlay pencarian dengan keyboard.
- **Pusat daya** — modal konfirmasi untuk Kunci, Logout, Tidur, Restart, Matikan.
- **Kunci layar** — `WlSessionLock` (ext-session-lock-v1) + PAM (`/etc/pam.d/login`), wallpaper blur (`MultiEffect`) + jam + input sandi dengan spinner, indikator **Caps Lock ON**, cooldown bertingkat 2–10 detik setelah sandi salah, indikator fingerprint opsional (hanya bila `fprintd` + sidik jari terdaftar), indikator baterai & ringkasan jumlah notifikasi, serta kartu media MPRIS (artwork, judul/artis/album, progress + seek, sebelumnya/putar-jeda/berikutnya), menggantikan hyprlock.
- **Keybindings cheat sheet** — overlay `KeybindingsOverlay.qml` (IPC `qs ipc call ui keybindings`, keybind `SUPER + /`) membaca `hyprctl binds -j`, menampilkan daftar shortcut + deskripsi + submap dengan pencarian; `Esc`/klik luar menutup.
- **Login boot (opsional, greetd)** — `greeter/Greeter.qml` adalah greeter Quickshell berbasis `Quickshell.Services.Greetd` (dijalankan greetd di dalam `cage`, bukan SDDM); pemasangan lewat wizard `~/.local/bin/setup-kaleido-greetd.sh` (butuh sudo).
- **Volume OSD** dan **Desktop clock** di sudut kanan atas.
- **Cek kompatibilitas Qt** — wrapper startup `~/.local/bin/kaleido-quickshell.sh` menjalankan `qs --private-check-compat` hanya saat versi Qt berubah, menulis `~/.local/state/quickshell/qs-compat-check.log`, dan memberi notifikasi peringatan bila Quickshell perlu di-rebuild.

## Keybinding (Hyprland)

| Shortcut | Aksi |
|---|---|
| `SUPER + A` | Launcher aplikasi (`qs ipc call ui launcher`) |
| `SUPER + V` | Clipboard picker (`qs ipc call ui clipboard`) |
| `SUPER + code:60` | Emoji picker (`qs ipc call ui emoji`) |
| `SUPER + Tab` | Window switcher (`qs ipc call ui windows`) |
| `SUPER + X` | Menu daya (`qs ipc call ui power`) |
| `SUPER + L` | Kunci layar (`qs ipc call ui lock`) |
| `SUPER + N` | Buka/tutup Pusat Kontrol tab notifikasi (`qs ipc call notif togglePanel`) |
| `SUPER + S` | Screenshot region dengan QuickShell-Shot (`quickshell-shot/quickshell-shot-open.sh region`) |
| `SUPER + Print` | Screenshot layar penuh dengan QuickShell-Shot (`quickshell-shot/quickshell-shot-open.sh screen`) |
| `SUPER + /` | Buka overlay Keybindings cheat sheet (`qs ipc call ui keybindings`) |
| `qs ipc call ui settings` | Buka/tutup jendela Settings tengah |

Klik tombol `auto_awesome` di kiri topbar juga membuka Pusat Kontrol. Saat QuickShell-Shot terpasang, tile `shot` pada tab `Utama` membuka screenshot area.

### IPC

```bash
qs ipc show
qs ipc call ui launcher
qs ipc call ui clipboard
qs ipc call ui emoji
qs ipc call ui windows
qs ipc call ui power
qs ipc call ui lock
qs ipc call notif togglePanel
qs ipc call notif toggleDnd
qs ipc call notif getDnd
qs ipc call notif setDnd true
qs ipc call notif clear
```

## Kebutuhan

- **Runtime**: Quickshell 0.3.2+, Qt 6 QML, Hyprland pada Wayland, `lua` config Hyprland (`hl.dsp.focus` dipakai untuk pill workspace).
- **Lokasi cuaca (di luar repo)**: buat `~/.config/kaleido-weather.json` berisi `{"name":"<nama lokasi>","query":"<lat>,<lon>"}`; jika tidak ada, `wttr.in` memakai deteksi otomatis. Koordinat tidak disimpan di repo.
- **Alat eksternal wajib**: `awww` (+ `awww-daemon`), `matugen`, `curl`, `cliphist` + `wl-copy`/`wl-paste`, `brightnessctl`, `kitty`, `btop`, `pavucontrol`, `notify-send` (libnotify), `jq`, ImageMagick (`identify` untuk dimensi wallpaper lokal), `lua`? (tidak; config), `wl-copy`.
- **Opsional sesuai fitur/perangkat**: `qalc` (kalkulator), `sensors` (suhu), `powerprofilesctl` (profil daya), `hyprpicker` (ambil warna), `hyprsunset` (night light), `wf-recorder` (+ `slurp` untuk area, `fuser` untuk deteksi kamera), `tesseract` + `tesseract-data-eng` (OCR QuickShell-Shot; tanpa ini OCR menampilkan toast unavailable), `fprintd` (fingerprint lockscreen; tanpa ini indikator fingerprint disembunyikan), `polkit` agent, **QuickShell-Shot** (repo asli/upstream: [`un11on/QuickShell-Shot`](https://github.com/un11on/QuickShell-Shot); salinan terintegrasi dan dipatch di `quickshell-shot/`: `shell.qml`, `shot/`, `bin/qsua-shot`, helper `quickshell-shot-open.sh`; tombol kamera hanya tampil bila terpasang). Wi-Fi/Bluetooth/baterai otomatis disembunyikan bila tidak ada perangkat/adapter.
- **Font**: `Material Symbols Rounded` dan font emoji (Noto Color Emoji).
- **Greeter boot (opsional)**: `greetd` + `cage`; sesi Hyprland dijalankan via `uwsm start -e -D Hyprland hyprland.desktop`.
- **Lainnya**: layanan PAM `/etc/pam.d/login`; data emoji dari `/usr/share/oh-my-zsh/plugins/emoji/gemoji_db.json` (fallback CSV rofimoji).

## Pemasangan

### Instal cepat

```bash
git clone git@github.com:teguhkurnia/kaleido-shell.git
cd kaleido-shell
./install.sh
# atau sekaligus pasang dependensi wajib Arch:
./install.sh --install-deps
```

`install.sh` menyalin repo ke `~/.config/quickshell` (config lama di-backup; `settings.json` yang ada dipertahankan), memasang `kaleido-qs-compat.sh`, `kaleido-quickshell.sh`, dan `setup-kaleido-greetd.sh` ke `~/.local/bin`, serta membuat symlink kompatibilitas QuickShell-Shot. Jika repo sudah berada di `~/.config/quickshell`, penyalinan dilewati.

### Manual

1. Letakkan folder ini di `~/.config/quickshell` (konfigurasi `default` Quickshell).
2. Jalankan shell lewat wrapper agar cek kompatibilitas Qt berjalan:
   ```bash
   ~/.local/bin/kaleido-quickshell.sh -n
   ```
   Skrip ini memanggil `qs --private-check-compat` hanya ketika versi Qt berubah, lalu menjalankan `qs`. Konfigurasi auto-reload saat file QML disimpan.
3. Daftarkan keybinding/IPC di konfigurasi Hyprland, mis.:
   ```lua
   hl.bind("SUPER + A", hl.dsp.exec_cmd("qs ipc call ui launcher"))
   hl.bind("SUPER + V", hl.dsp.exec_cmd("qs ipc call ui clipboard"))
   hl.bind("SUPER + code:60", hl.dsp.exec_cmd("qs ipc call ui emoji"))
   hl.bind("SUPER + Tab", hl.dsp.exec_cmd("qs ipc call ui windows"))
   hl.bind("SUPER + X", hl.dsp.exec_cmd("qs ipc call ui power"))
   hl.bind("SUPER + L", hl.dsp.exec_cmd("qs ipc call ui lock"))
   hl.bind("SUPER + N", hl.dsp.exec_cmd("qs ipc call notif togglePanel"))
   ```
   Autostart Quickshell di `~/.config/hypr/default/autostart.lua` (di dalam `hl.on("hyprland.start", ...)`, setelah import environment UWSM):
   ```lua
   hl.exec_cmd([[${XDG_BIN_HOME:-$HOME/bin}/uwsm-launcher.sh -t service -s s ${XDG_BIN_HOME:-$HOME/bin}/kaleido-quickshell.sh -n]])
   ```
   (`-n` mencegah instance ganda bila Quickshell sudah berjalan.)
4. Pastikan tidak ada daemon notifikasi lain yang berjalan (swaync/dunst) karena Quickshell mengambil alih `org.freedesktop.Notifications`.
5. Untuk picker clipboard, jalankan `wl-paste --watch cliphist store` (biasanya di autostart Hyprland).
6. Sinkronisasi tema **kitty**, **btop**, **rofi**, **Hyprland**, dan **starship** memakai template matugen: `~/.config/matugen/config.toml` merujuk `~/.config/matugen/templates/{kitty.conf,btop.theme,rofi.rasi,hypr-colors.lua,starship.toml}` dan menulis `~/.config/kitty/themes/kaleido.conf`, `~/.config/btop/themes/kaleido.theme`, `~/.config/rofi/theme.rasi`, `~/.config/hypr/default/kaleido-colors.lua`, serta `~/.config/starship.toml` setiap palet berubah; `~/.config/hypr/hyprland.lua` harus memuat `require("default/kaleido-colors")` setelah `appearance`. Jangan edit file hasil generate; pastikan `~/.config/kitty/kitty.conf` memuat `include ./themes/kaleido.conf` dan `~/.config/btop/btop.conf` memakai `color_theme = "/home/teguh/.config/btop/themes/kaleido.theme"` (path absolut; sesuaikan user).
7. State persisten:
   - `~/.config/quickshell/settings.json` — pengaturan UI (tema, DND, wallpaper, night light, idle, pengingat, timer, riwayat warna). File ini dibuat otomatis; jangan dianggap sumber kebenaran manual saat shell berjalan.
   - `~/.local/state/quickshell/{notifier-state.json,wallpaper-favorites.json,last-qt-version,qs-compat-check.log}` — riwayat notifikasi/mute, favorit wallpaper, versi Qt terakhir, log cek kompatibilitas.
8. Untuk memakai **greetd + greeter Quickshell** sebagai layar login boot (menggantikan SDDM), jalankan di terminal:
   ```bash
   ~/.local/bin/setup-kaleido-greetd.sh
   ```
   Wizard memasang `greetd` + `cage`, menyalin `greeter/Greeter.qml` ke `/usr/local/share/kaleido-greeter/shell.qml`, menulis `/etc/greetd/config.toml`, lalu menukar `display-manager.service` dari SDDM ke greetd. Sesi yang sedang berjalan tidak dihentikan; reboot manual setelah selesai.
   Rollback bila login greetd bermasalah (dari TTY `Ctrl+Alt+F2`): `sudo systemctl disable greetd.service`, `sudo systemctl enable sddm.service`, lalu `sudo reboot`.
9. Jika `kaleido-quickshell.sh` melaporkan peringatan kompatibilitas Qt (mis. Quickshell dibangun untuk Qt 6.12.0 tetapi sistem 6.12.1), rebuild paket Quickshell dari AUR setelah pembaruan Qt; log detail ada di `~/.local/state/quickshell/qs-compat-check.log`.

### API key Alpha Coders

Sumber **Alpha Coders** membutuhkan API key personal gratis (daftar di `https://api.alphacoders.com/api/instructions`). Simpan key satu baris di luar repo:

```bash
chmod 600 ~/.config/alphacoders.key
# isi dengan API key Anda (satu baris)
```

Tanpa key, pilih chip sumber **Wallhaven** di tab `Wallpaper` (tidak memerlukan key). Filter orientasi **Portrait** pada Alpha Coders memakai koleksi mobile (`content_type=mobile_wallpaper`, 1080×1920), sedangkan Lanskap/Semua memakai wallpaper desktop. Hasil pencarian di-cache 10 menit di memori; tombol refresh memaksa pengambilan baru.

## Struktur File

Struktur folder mengikuti domain: `shell.qml` tetap di root sebagai entry config default, komponen kecil di `components/`, widget bar di `bar/`, Pusat Kontrol di `panels/`, jendela mandiri/overlay di `windows/`, singleton/state di `services/` (dengan `services/qmldir` untuk deklarasi singleton), greeter boot terpisah di `greeter/`, dan studio screenshot standalone QuickShell-Shot di `quickshell-shot/` (config Quickshell terpisah dengan `//@ pragma UseQApplication`, binary `bin/qsua-shot`, serta launcher `quickshell-shot-open.sh`; upstream asli: https://github.com/un11on/QuickShell-Shot).

```text
.
├── shell.qml
├── services/        Theme, Settings, ScreenPalette, Notifier, Ipc, Osd, dll + qmldir
├── components/      BarIcon, BarLabel, HoverTip, IconChip, Pill, PanelChip, SectionCard, MeterBar, NotificationCard, SavedNotificationCard, ControlTile, ControlToggleCard, ControlSlider, StepperRow, AudioLevel, AppearanceControls, SettingsToggle
├── bar/             Bar, MinimalBar, Workspaces, ClockPill, StatusArea, MediaPill, Tray*, PrivacyIndicator, RecorderIndicator, PowerButton
├── panels/          ControlCenter, SystemPanel
├── windows/         DesktopClock, VolumeOsd, BrightnessOsd, DimOverlay, NotificationPopups, Launcher, Lock, PolkitDialog, SettingsWindow, MinimalBackdrop
├── greeter/         Greeter.qml (standalone greetd config)
├── quickshell-shot/ shell.qml, shot/, bin/qsua-shot, quickshell-shot-open.sh, docs/, LICENSE, README.md, VERSION
├── scripts/         kaleido-qs-compat.sh, kaleido-quickshell.sh, setup-kaleido-greetd.sh, verify.sh
├── install.sh       installer config + helper + link QuickShell-Shot
├── assets/          screenshot.png
├── README.md, AGENTS.md, .gitignore
└── settings.json    runtime (gitignored)
```

Nama file di tabel mengikuti folder pada struktur di atas (mis. `Theme.qml` → `services/Theme.qml`, `ControlCenter.qml` → `panels/ControlCenter.qml`, `Bar.qml` → `bar/Bar.qml`).

| File | Peran |
|---|---|
| `shell.qml` | Entry point; `Lock`, `PolkitDialog` global + `Variants` per layar (`Bar`, `DesktopClock`, `VolumeOsd`, `BrightnessOsd`, `DimOverlay`, `NotificationPopups`, `Launcher`) |
| `Settings.qml` | Singleton pengaturan persisten (`~/.config/quickshell/settings.json`) untuk semua fitur |
| `Theme.qml` | Singleton: palet global + palet per monitor (`monitorPalettes`), dimensi, `luaConfig`, jadwal tema, sinkronisasi awww + matugen |
| `ScreenPalette.qml` | Objek palet per layar (`bg`/`card`/`accent`/`fg`/`dim`, animasi warna) dari `Theme.monitorPalettes[screenName]` dengan fallback `Theme` |
| `Notifier.qml` | Singleton: `NotificationServer`, riwayat live + persisten, popup, DND + DND terjadwal, mute per aplikasi, IPC `notif` |
| `Ipc.qml` | Singleton: target IPC `ui` (`launcher`, `clipboard`, `emoji`, `windows`, `power`, `lock`, `settings`, `keybindings`, `calendar`) |
| `CalendarSync.qml` | Sinkronisasi kalender ICS (`~/.config/kaleido-calendars.json`) + cache & parser event berulang untuk agenda kalender/lockscreen |
| `CalendarPanel.qml` | Halaman **Settings → Calendar**: daftar/tambah/hapus subscription ICS, `Sync now`, pilihan interval sync, status & path config/cache |
| `Osd.qml`, `BrightnessOsd.qml`, `VolumeOsd.qml` | State OSD global, OSD kecerahan dan volume per layar |
| `Bar.qml` | Topbar: layout, sudut cekung, tombol pusat kontrol, judul, workspace, jam, status, `IdleInhibitor` |
| `StatusArea.qml` | Pill status, polling `/proc` & brightness, volume/mic, LAN, baterai; memuat `Tray`, `MediaPill`, `PowerButton`, indikator privasi/rekam/idle |
| `Tray.qml`, `TrayMenu.qml`, `TrayMenuItem.qml`, `TrayTooltip.qml` | Ikon system tray (SNI, monitor utama) + tooltip + menu kustom |
| `ControlCenter.qml` | Tombol `auto_awesome` + modal Pusat Kontrol (tab `Utama`, `Wallpaper`, `Sistem`); `openTab()` untuk routing dari Settings |
| `MinimalBar.qml`, `MinimalBackdrop.qml`, `MinimalFrame.qml` | Layout minimal convex: `MinimalBackdrop` (Background) menggambar bridge atas + notch/flare `ConvexShape`; `MinimalFrame` (Top) menggambar bezel padding kiri/kanan/bawah 8 px dengan lubang desktop rounded radius 40 (`ConvexFrameBezel`); bar menempatkan workspace + sparkle kiri, jam + indikator media + `MediaPill` center, aksi Settings/DND/brightness/Power kanan |
| `SettingsWindow.qml`, `SettingsToggle.qml` | Jendela Settings tengah (sidebar + Appearance/Desktop Bar; item lain route ke fitur ada); toggle switch custom |
| `SystemPanel.qml`, `PanelChip.qml` | Isi tab `Sistem` layout referensi: Audio (Output/Input selector + slider + mute + Per aplikasi), Profil daya segmented, metrik RAM/Disk/Suhu/Load, Proses teratas + Buka btop + kill ×, Idle/Jadwal tema ringkas dengan panel pengaturan, rekam layar & jaringan kondisional |
| `ControlTile.qml`, `ControlToggleCard.qml`, `ControlSlider.qml` | Tile ikon+label, kartu toggle Wi-Fi/Bluetooth, dan kartu slider Volume/Brightness untuk tab `Utama` |
| `IconChip.qml`, `HoverTip.qml` | Tombol ikon dengan tooltip dan popup tooltip ringan non-fokus |
| `SectionCard.qml`, `MeterBar.qml` | Kartu seksi berjudul dan bar meter label + progres + persentase |
| `LocalWallpapers.qml` | Singleton: scan wallpaper lokal (dimensi via `identify`), favorit persisten, slideshow |
| `Launcher.qml` | Overlay launcher aplikasi / clipboard / emoji / kalkulator-konversi (`qalc`) / window switcher |
| `ClockPill.qml` | Pill jam + popup kalender, cuaca, pengingat, timer |
| `Weather.qml`, `Reminders.qml` | Singleton cuaca (`wttr.in`) dan pengingat/timer (notifikasi `notify-send`) |
| `IdleManager.qml`, `DimOverlay.qml` | Manajemen idle (redup/kunci/tidur) dan overlay redup click-through |
| `NightLight.qml` | Night light via `hyprsunset` (otomatis hilang bila tidak terpasang) |
| `Recorder.qml`, `RecorderIndicator.qml`, `PrivacyIndicator.qml` | Rekam layar opsional (`wf-recorder`), indikator rekam, dan indikator privasi |
| `PolkitDialog.qml` | Dialog autentikasi polkit bergaya Kaleido-Shell |
| `MediaPill.qml` | Pill media + popup artwork & kontrol MPRIS |
| `SavedNotificationCard.qml`, `NotificationPopups.qml`, `NotificationCard.qml` | Riwayat notifikasi tersimpan, popup notifikasi dan kartunya |
| `PowerButton.qml` | Modal pusat daya |
| `Lock.qml` | Kunci layar (ext-session-lock + PAM), wallpaper blur, Caps Lock indicator, cooldown percobaan, fingerprint opsional |
| `KeybindingsOverlay.qml` | Overlay cheat-sheet keybinding Hyprland dari `hyprctl binds -j` dengan pencarian |
| `greeter/Greeter.qml` | Greeter login boot greetd (`FloatingWindow` + `Quickshell.Services.Greetd`); dijalankan di dalam cage, tidak di-instantiate oleh `shell.qml` |
| `quickshell-shot/shell.qml`, `quickshell-shot/shot/*` | QuickShell-Shot standalone (region/window/screen/picker/QR, anotasi, pin, toast, OCR via tombol `OCR`/`Ctrl+T` → crop `magick` → `tesseract` → `wl-copy`; butuh `tesseract` + `tesseract-data-eng`); service sendiri via `qs -p .../quickshell-shot/shell.qml`, tidak dimuat oleh `shell.qml` default |
| `quickshell-shot/bin/qsua-shot` | Binary Rust QuickShell-Shot v1.0.0 (patch `copy_temp`; copy via `wl-copy`, `Ctrl+C` di `ShotOverlay.qml`) |
| `quickshell-shot/quickshell-shot-open.sh` | Launcher `shot open <mode>`; menghidupkan service QuickShell-Shot bila belum berjalan |
| `install.sh` | Installer: salin config ke `~/.config/quickshell`, backup config lama, pasang helper ke `~/.local/bin`, link QuickShell-Shot; `--install-deps` memasang paket wajib Arch |
| `scripts/kaleido-qs-compat.sh`, `scripts/kaleido-quickshell.sh` | Wrapper startup (`qs --private-check-compat` hanya saat versi Qt berubah) dan cek kompatibilitas Qt |
| `scripts/setup-kaleido-greetd.sh` | Wizard opsional greetd + cage + greeter Quickshell (`greeter/Greeter.qml`) |
| `scripts/verify.sh` | Cek sintaks shell + `qmllint` Qt6 seluruh QML default & QuickShell-Shot (tanpa mengubah state) |
| `DesktopClock.qml`, `Workspaces.qml`, `Pill.qml`, `BarIcon.qml`, `BarLabel.qml` | Jam desktop, pill workspace dan komponen kecil bar |

Panduan pengembangan/AI ada di [`AGENTS.md`](AGENTS.md).

## Catatan

- **Jangan edit file QML atau menjalankan `qs kill` saat layar terkunci**: dengan ext-session-lock, klien lock yang mati tanpa `locked = false` membuat sesi tetap terkunci.
- Fitur yang tidak didukung perangkat otomatis disembunyikan: Wi-Fi tanpa perangkat Wi-Fi, Bluetooth tanpa adapter, baterai di desktop, OSD kecerahan tanpa backlight, suhu tanpa `sensors`, profil daya tanpa `powerprofilesctl`, night light tanpa `hyprsunset`, rekam layar tanpa `wf-recorder`, ambil warna tanpa `hyprpicker`.
- `settings.json` adalah state runtime yang ditulis shell; jangan edit saat shell berjalan (perubahan akan ditimpa). Ubah lewat UI atau hentikan shell dulu.
- Perubahan palet/notifikasi/lock dapat diverifikasi lewat `qs log -t 50` (auto-reload) dan `qs ipc show`.
- Pemeriksaan statis:
  ```bash
  /usr/lib/qt6/bin/qmllint shell.qml services/*.qml components/*.qml bar/*.qml panels/*.qml windows/*.qml greeter/*.qml
  ```
  (gunakan path Qt6 absolut; `qmllint` di PATH adalah Qt5). Atau jalankan `./scripts/verify.sh` untuk cek sintaks shell + seluruh QML sekaligus.
