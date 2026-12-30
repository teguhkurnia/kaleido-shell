# Kaleido-Shell

Konfigurasi [Quickshell](https://quickshell.org) pribadi untuk Arch Linux + Hyprland (Wayland): topbar, panel kontrol serba-guna, notifikasi, launcher, lock screen, OSD, dan palet warna yang mengikuti wallpaper.

![Tampilan desktop bersih](screenshot.png)

## Fitur

- **Topbar (per layar)** — tombol pusat kontrol (`auto_awesome`), judul jendela aktif, 10 pill workspace dengan ikon aplikasi (klik untuk fokus), pill jam (klik membuka kalender), pill status, dan tombol daya.
- **Pill status** — kecepatan internet, media, CPU/RAM (klik membuka btop), volume & mikrofon (mute/scroll, klik kanan pavucontrol), kecerahan (scroll), indikator LAN, dan baterai.
- **System tray** — ikon StatusNotifierItem (Discord, Steam, Warp, udiskie, dll.) di kanan bar monitor utama (disembunyikan di monitor sekunder): hover menampilkan tooltip (judul/deskripsi SNI), klik kiri aktivasi, klik tengah aksi sekunder, scroll diteruskan ke aplikasi, klik kanan membuka menu konteks kustom (checkbox/radio, submenu inline dengan chevron beranimasi saat buka/tutup); `Esc` atau klik di luar menutup menu.
- **Popup media** — klik pill media membuka kartu di bawah pill: artwork, judul/artis/album, progress bar (klik untuk seek bila didukung), kontrol sebelumnya/putar-jeda/berikutnya.
- **Kalender** — klik pill jam membuka kalender bulanan (nama bulan Indonesia, hari ini di-highlight, navigasi bulan dengan tombol atau panah kiri/kanan, `Esc`/klik luar menutup).
- **Pusat Kontrol** — modal kiri selebar 30% layar dengan dua tab:
  - `Utama`: riwayat notifikasi (terbaru di atas), Do Not Disturb, bersihkan; kontrol palet (Gelap/Terang, skema matugen, ikuti wallpaper); aksi cepat (Terminal, Mixer, Kunci).
  - `Wallpaper`: pemilih wallpaper online dengan sumber **Alpha Coders** (butuh API key) atau **Wallhaven** (tanpa key), pencarian, urutan Teratas/Terbaru/Acak, cache hasil 10 menit, dan pemasangan langsung via `awww img`.
- **Palet otomatis & tema aplikasi** — warna diambil dari wallpaper lewat `awww query --json` + `matugen` (2 detik, dideduplikasi), lalu `bg`/`card`/`fg`/`dim` di-tint dengan warna sumber wallpaper; bisa diubah ke mode terang atau skema lain dari Pusat Kontrol. Matugen juga menulis tema **kitty**, **btop**, dan **rofi** lewat template di `~/.config/matugen/config.toml` (warna mengikuti mode terang/gelap).
- **Notifikasi** — server notifikasi Quickshell (`org.freedesktop.Notifications`) menggantikan swaync/dunst: popup kanan atas, riwayat, DND, tombol aksi, timeout critical/normal/low.
- **Launcher & picker** — aplikasi (`DesktopEntries`), clipboard (`cliphist`), dan emoji (data gemoji/oh-my-zsh) dalam satu overlay pencarian dengan keyboard.
- **Pusat daya** — modal konfirmasi untuk Kunci, Logout, Tidur, Restart, Matikan.
- **Kunci layar** — `WlSessionLock` (ext-session-lock-v1) + PAM (`/etc/pam.d/login`), wallpaper + jam + input sandi dengan spinner, menggantikan hyprlock.
- **Volume OSD** dan **Desktop clock** di sudut kanan atas.

## Keybinding (Hyprland)

| Shortcut | Aksi |
|---|---|
| `SUPER + A` | Launcher aplikasi (`qs ipc call ui launcher`) |
| `SUPER + V` | Clipboard picker (`qs ipc call ui clipboard`) |
| `SUPER + code:60` | Emoji picker (`qs ipc call ui emoji`) |
| `SUPER + X` | Menu daya (`qs ipc call ui power`) |
| `SUPER + L` | Kunci layar (`qs ipc call ui lock`) |
| `SUPER + N` | Buka/tutup Pusat Kontrol tab notifikasi (`qs ipc call notif togglePanel`) |

Klik tombol `auto_awesome` di kiri topbar juga membuka Pusat Kontrol.

### IPC

```bash
qs ipc show
qs ipc call ui launcher
qs ipc call ui clipboard
qs ipc call ui emoji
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
- **Alat eksternal**: `awww` (+ `awww-daemon`), `matugen`, `curl`, `cliphist` + `wl-copy`/`wl-paste`, `brightnessctl`, `kitty`, `btop`, `pavucontrol`, `hypridle`, `notify-send` (libnotify), `jq`.
- **Font**: `Material Symbols Rounded` dan font emoji (Noto Color Emoji).
- **Lainnya**: layanan PAM `/etc/pam.d/login`; data emoji dari `/usr/share/oh-my-zsh/plugins/emoji/gemoji_db.json` (fallback CSV rofimoji).

## Pemasangan

1. Letakkan folder ini di `~/.config/quickshell` (konfigurasi `default` Quickshell).
2. Jalankan `qs` di sesi Hyprland. Konfigurasi auto-reload saat file QML disimpan.
3. Daftarkan keybinding/IPC di konfigurasi Hyprland, mis.:
   ```lua
   hl.bind("SUPER + A", hl.dsp.exec_cmd("qs ipc call ui launcher"))
   hl.bind("SUPER + V", hl.dsp.exec_cmd("qs ipc call ui clipboard"))
   hl.bind("SUPER + code:60", hl.dsp.exec_cmd("qs ipc call ui emoji"))
   hl.bind("SUPER + X", hl.dsp.exec_cmd("qs ipc call ui power"))
   hl.bind("SUPER + L", hl.dsp.exec_cmd("qs ipc call ui lock"))
   hl.bind("SUPER + N", hl.dsp.exec_cmd("qs ipc call notif togglePanel"))
   ```
   dan di `hypridle.conf`:
   ```
   lock_cmd = pidof qs >/dev/null && qs ipc call ui lock
   ```
   Autostart Quickshell di `~/.config/hypr/default/autostart.lua` (di dalam `hl.on("hyprland.start", ...)`, setelah import environment UWSM):
   ```lua
   hl.exec_cmd([[${XDG_BIN_HOME:-$HOME/bin}/uwsm-launcher.sh -t service -s s qs -n]])
   ```
   (`-n` mencegah instance ganda bila Quickshell sudah berjalan.)
4. Pastikan tidak ada daemon notifikasi lain yang berjalan (swaync/dunst) karena Quickshell mengambil alih `org.freedesktop.Notifications`.
5. Untuk picker clipboard, jalankan `wl-paste --watch cliphist store` (biasanya di autostart Hyprland).
6. Sinkronisasi tema **kitty**, **btop**, dan **rofi** memakai template matugen: `~/.config/matugen/config.toml` merujuk `~/.config/matugen/templates/{kitty.conf,btop.theme,rofi.rasi}` dan menulis `~/.config/kitty/themes/kaleido.conf`, `~/.config/btop/themes/kaleido.theme`, serta `~/.config/rofi/theme.rasi` setiap palet berubah. Jangan edit file hasil generate; pastikan `~/.config/kitty/kitty.conf` memuat `include ./themes/kaleido.conf` dan `~/.config/btop/btop.conf` memakai `color_theme = "/home/teguh/.config/btop/themes/kaleido.theme"`.

### API key Alpha Coders

Sumber **Alpha Coders** membutuhkan API key personal gratis (daftar di `https://api.alphacoders.com/api/instructions`). Simpan key satu baris di luar repo:

```bash
chmod 600 ~/.config/alphacoders.key
# isi dengan API key Anda (satu baris)
```

Tanpa key, pilih chip sumber **Wallhaven** di tab `Wallpaper` (tidak memerlukan key). Hasil pencarian di-cache 10 menit di memori; tombol refresh memaksa pengambilan baru.

## Struktur File

| File | Peran |
|---|---|
| `shell.qml` | Entry point; `Lock` global + `Variants` per layar (`Bar`, `DesktopClock`, `VolumeOsd`, `NotificationPopups`, `Launcher`) |
| `Theme.qml` | Singleton: palet, dimensi, `luaConfig`, sinkronisasi awww + matugen |
| `Notifier.qml` | Singleton: `NotificationServer`, riwayat, popup, DND, IPC `notif` |
| `Ipc.qml` | Singleton: target IPC `ui` (`launcher`, `clipboard`, `emoji`, `power`, `lock`) |
| `Bar.qml` | Topbar: layout, sudut cekung, tombol pusat kontrol, judul, workspace, jam, status |
| `StatusArea.qml` | Pill status, polling `/proc` & brightness, volume/mic, LAN, baterai; memuat `Tray` |
| `Tray.qml`, `TrayMenu.qml`, `TrayMenuItem.qml`, `TrayTooltip.qml` | Ikon system tray (SNI, monitor utama) + tooltip + popup menu kustom (submenu inline dengan chevron beranimasi, checkbox/radio, `Esc`/klik luar) |
| `ControlCenter.qml` | Tombol `auto_awesome` + modal Pusat Kontrol (notifikasi, palet, wallpaper online) |
| `Launcher.qml` | Overlay launcher aplikasi / clipboard / emoji |
| `ClockPill.qml` | Pill jam + popup kalender |
| `MediaPill.qml` | Pill media + popup artwork & kontrol MPRIS |
| `PowerButton.qml` | Modal pusat daya |
| `Lock.qml` | Kunci layar (ext-session-lock + PAM) |
| `NotificationPopups.qml`, `NotificationCard.qml` | Popup notifikasi dan kartunya |
| `VolumeOsd.qml`, `DesktopClock.qml` | OSD volume dan jam desktop |
| `Workspaces.qml`, `Pill.qml`, `BarIcon.qml`, `BarLabel.qml` | Pill workspace dan komponen kecil bar |

Panduan pengembangan/AI ada di [`AGENTS.md`](AGENTS.md).

## Catatan

- **Jangan edit file QML atau menjalankan `qs kill` saat layar terkunci**: dengan ext-session-lock, klien lock yang mati tanpa `locked = false` membuat sesi tetap terkunci.
- Perubahan palet/notifikasi/lock dapat diverifikasi lewat `qs log -t 50` (auto-reload) dan `qs ipc show`.
- Pemeriksaan statis:
  ```bash
  /usr/lib/qt6/bin/qmllint *.qml
  ```
  (gunakan path Qt6 absolut; `qmllint` di PATH adalah Qt5).
