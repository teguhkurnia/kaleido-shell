# QuickShell-Shot

[![CI](https://github.com/un11on/QuickShell-Shot/actions/workflows/ci.yml/badge.svg)](https://github.com/un11on/QuickShell-Shot/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/un11on/QuickShell-Shot)](https://github.com/un11on/QuickShell-Shot/releases/latest)
[![Rust](https://img.shields.io/badge/rust-2021-orange.svg)](https://www.rust-lang.org/)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)

A fully autonomous screenshot studio for **QuickShell** on **Hyprland/Wayland**: region / window / full-screen capture, annotations, color picker with 8× loupe, QR scanner, clipboard copy, collision-safe saving, and click-through pinned screenshots.

The QML module has **no dependency** on any host shell singletons — it ships its own theme (`ShotTheme`), English/Ukrainian strings (`ShotI18n`), and backend bridge (`ShotBackend`). The native helper `qsua-shot` is a standalone Rust binary.

## Features

| Area | Capability |
| :--- | :--- |
| **Capture** | Region, hovered window, full screen, and selection-scoped export via `wlr-screencopy` + Hyprland window IPC. |
| **Annotations** | Arrow, rectangle, freehand brush, highlighter, text, blur and pixelate; undo / clear; rendered natively into the exported PNG. |
| **Color Picker** | 8× loupe grid, HEX / RGB / OKLCH formats (`Tab` cycles), copies the value and shows a toast swatch. |
| **QR Scanner** | Detects QR codes in the whole frame or the selected region, classifies URLs/Wi-Fi, copies payloads. |
| **Saving** | Always `$XDG_PICTURES_DIR/Screenshots/shot-YYYY-MM-DD_HH-MM-SS.png` with collision suffixes (`-1`, `-2`, …). A `ShotToast` with an **Open folder** button confirms every save. |
| **Pins** | Up to 4 pinned screenshots hosted on static fullscreen `WlrLayer.Top` / `WlrLayer.Bottom` layer surfaces with a `mask: Region` limited to pin cards (click-through outside pins). |
| **Pin controls** | Drag to move, wheel to scale, `Ctrl`+wheel for opacity, hover actions (copy / save / layer / close), middle-click close, right-click context menu. Closing removes the pin from the UI first, then asynchronously deletes its temp PNG. |
| **Clipboard** | Built-in Wayland clipboard owner (`wlr-data-control` / `ext-data-control`) for both text and images — no `wl-copy` required. |
| **Reveal** | `org.freedesktop.FileManager1.ShowItems` via D-Bus with `xdg-open` fallback on the parent folder. |
| **Privacy** | Optional Hyprland `no_screen_share` layer rules so the studio, pins and toasts stay out of screen sharing/OBS. |

## Repository Layout

```
.
├── README.md
├── LICENSE                  # GPL-3.0
├── VERSION                  # 1.0.0
├── shell.qml                # standalone ShellRoot (IpcHandler + GlobalShortcuts)
├── install.sh               # module + binary installer (checksum-verified / cargo fallback)
├── shot/
│   ├── qmldir
│   ├── ShotStudio.qml       # public facade: open(), toggle(), closeAllPins(), theme/i18n/backend
│   ├── ShotOverlay.qml      # capture / annotation / picker / QR overlay
│   ├── ShotPinOverlay.qml   # pin manager (max 4)
│   ├── ShotPinLayerHost.qml # static Top/Bottom layer host + mask: Region
│   ├── ShotToast.qml        # post-shot / color / message toast
│   ├── ShotTheme.qml        # autonomous palette with derived tokens
│   ├── ShotBackend.qml      # Process bridge to qsua-shot
│   └── ShotI18n.qml         # built-in en / uk strings
├── native/                  # Rust crate `qsua-shot`
│   ├── Cargo.toml
│   ├── Cargo.lock
│   └── src/                 # main, capture, render, color, qr, clipboard, reveal, temp, hypr
├── docs/
│   ├── hyprland-lua.lua     # Hyprland 0.57+ Lua module (binds, layer rules, showcase privacy)
│   └── hyprland-legacy.conf # legacy hyprland.conf snippets
└── .github/workflows/
    ├── ci.yml
    └── release.yml
```

## Requirements

- **Hyprland** (Wayland compositor with `wlr-screencopy-manager-v1` and Hyprland IPC)
- **Quickshell** (Qt 6; tested with Quickshell supporting `WlrLayershell`, `mask: Region`, `GlobalShortcut`)
- Linux with a Wayland session and `$XDG_RUNTIME_DIR`
- Prebuilt binary targets `x86_64-linux-gnu`; other architectures can build from source with a Rust toolchain

## Installation

### Quick Install (prebuilt binary + module)

```bash
curl -fsSL https://raw.githubusercontent.com/un11on/QuickShell-Shot/main/install.sh | bash
```

The installer:

1. Installs the QML module into `${XDG_CONFIG_HOME:-$HOME/.config}/quickshell-shot` (`shell.qml`, `shot/`, `docs/`, `VERSION`, `LICENSE`).
2. Downloads `qsua-shot-x86_64-linux-gnu` and `SHA256SUMS.txt` from the latest GitHub release, verifies SHA-256, and installs the binary to `~/.local/bin/qsua-shot`.
3. Symlinks `<module>/bin/qsua-shot` to the installed binary so `ShotBackend` finds it automatically.
4. Falls back to `cargo build --release --locked` if no matching release binary/checksum is available.

Options:

```bash
# Custom binary directory
install.sh --prefix /usr/local/bin

# Custom module directory
install.sh --module-dir ~/.config/quickshell/quickshell-shot

# Force building from source
install.sh --build-from-source

# Uninstall binary + module
install.sh --uninstall
```

### Build from Source

```bash
git clone https://github.com/un11on/QuickShell-Shot.git
cd QuickShell-Shot
cargo build --release --locked --manifest-path native/Cargo.toml
install -Dm755 native/target/release/qsua-shot ~/.local/bin/qsua-shot
mkdir -p ~/.config/quickshell/quickshell-shot/bin
cp shell.qml ~/.config/quickshell/quickshell-shot/
cp -r shot docs VERSION LICENSE ~/.config/quickshell/quickshell-shot/
ln -sfn ~/.local/bin/qsua-shot ~/.config/quickshell/quickshell-shot/bin/qsua-shot
```

## Usage

### Standalone shell

```bash
quickshell -p ~/.config/quickshell/quickshell-shot/shell.qml
```

IPC control:

```bash
QS="quickshell ipc -p $HOME/.config/quickshell-shot/shell.qml call shot"
$QS open region      # region | window | screen | picker | qr
$QS region
$QS window
$QS screen
$QS picker
$QS qr
$QS close
$QS closeAllPins
$QS status
```

### Drop-in inside another QuickShell config

Copy or symlink the `shot/` directory into your shell, then:

```qml
import "./shot"

ShotStudio {
    id: shot

    // Optional overrides (Catppuccin Mocha defaults shown)
    theme.accent: "#89b4fa"
    theme.surface: "#313244"
    theme.background: "#1e1e2e"
    theme.text: "#cdd6f4"
    theme.border: "#45475a"
    theme.radius: 12

    // "en" (default) or "uk"
    i18n.language: "en"
}
```

Call `shot.open("region")`, `shot.openWindow()`, `shot.openFull()`, `shot.openPicker()`, `shot.openQr()`, `shot.close()`, `shot.toggle()`, or `shot.closeAllPins()` from your own IPC handler or keybinds.

The backend bridge looks for `qsua-shot` in this order:

1. `<shellDir>/bin/qsua-shot`
2. `$PWD/bin/qsua-shot`
3. `./bin/qsua-shot`
4. `~/.local/bin/qsua-shot`
5. `$XDG_CONFIG_HOME/quickshell-shot/bin/qsua-shot`
6. `qsua-shot` on `$PATH`

### Keyboard & Mouse

| Input | Action |
| :--- | :--- |
| `Enter` or `Ctrl` + `C` | Copy selection to clipboard |
| `Ctrl` + `S` | Save selection to `Screenshots/shot-YYYY-MM-DD_HH-MM-SS.png` |
| `P` | Pin selection on screen |
| `Ctrl` + `Z` | Undo last annotation / text item |
| `1` / `2` / `3` | Region / Window / Screen mode |
| `4` or plain `C` | Color picker mode (`Tab` cycles HEX / RGB / OKLCH) |
| `5` or `Q` | QR scanner mode |
| `B` | Freehand brush tool |
| `Esc` | Leave tool → clear selection → close overlay |
| Pin: drag / wheel / `Ctrl`+wheel | Move / scale / change opacity |
| Pin: middle click | Close pin immediately |
| Pin: right click | Context menu (copy, save, toggle layer, close, close all) |

## Native CLI (`qsua-shot`)

```text
qsua-shot --version | --help
qsua-shot session [--output <name>]          # NDJSON session over stdio (used by QML)
qsua-shot export --input <png> --out <png> [--rect x,y,w,h]
                 [--annotations <json|@file>] [--text-layer <png>]
qsua-shot save-file <source_path>            # -> {"ok":true,"savedPath":"..."}
qsua-shot reveal <path>                      # FileManager1, fallback xdg-open
qsua-shot remove-temp <path>                 # strict: only qsua temp PNGs in runtime/tmp
qsua-shot copy --text <text>
qsua-shot copy --image <path>
qsua-shot capture [--output <name>] --out <path>
qsua-shot qr-file <image_path>
qsua-shot prelock [--deadline-ms N]
qsua-shot prelock-cleanup [<gen>]
```

All machine-facing commands print a single JSON line on stdout and exit non-zero on failure.
`remove-temp` refuses symlinks, path traversal, non-regular files, and anything outside `$XDG_RUNTIME_DIR` / `$TMPDIR` or not matching `qsua-pin-*.png` / `qsua-shot-*.png`.

## Saving, Toast & Temp Files

- **Save** writes to `${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots/shot-YYYY-MM-DD_HH-MM-SS.png`.
- If that name exists, `-1`, `-2`, … are appended atomically (`create_new`), so two saves inside the same second never overwrite each other.
- Every successful save (from the overlay or from a pin) emits `ShotToast` with the shortened `~/…` path and an **Open folder** button backed by `FileManager1.ShowItems`.
- Pins and copy exports use temporary PNGs inside `$XDG_RUNTIME_DIR`; pin close removes the row from the UI model first and launches `qsua-shot remove-temp` asynchronously afterwards.

## Hyprland Integration

### Lua module (Hyprland 0.57+)

Use [`docs/hyprland-lua.lua`](docs/hyprland-lua.lua) as a source or copy it into your Hyprland Lua config:

```lua
local shot = dofile(os.getenv("HOME") .. "/.config/quickshell-shot/docs/hyprland-lua.lua")
-- or require it after placing on package.path
```

It registers:

- `hl.dsp.global("quickshell:shot-region")`, `shot-screen`, `shot-picker`, `shot-qr` with IPC fallbacks
- `hl.layer_rule` entries for `qsua-shot`, `qsua-shot-toast` and `qsua-shot-pin*`
- `_G.qsua_shot_video_showcase(enabled)` to toggle `no_screen_share` rules live (pass `true` while recording an OBS showcase where the studio should be visible; `false` restores privacy)

### Legacy `hyprland.conf`

See [`docs/hyprland-legacy.conf`](docs/hyprland-legacy.conf) for `exec-once`, `bind` and `layerrule` lines.

### OBS / Screen Sharing Privacy

`no_screen_share = true` (Lua) / `noscreenshare` (legacy) keeps the studio, pins and toasts out of screencast captures. Toggle it at runtime with `_G.qsua_shot_video_showcase(true|false)` in the Lua module.

## Development & Verification

```bash
# Unit tests
cargo test --locked --manifest-path native/Cargo.toml

# Lints (warnings are errors)
cargo clippy --locked --manifest-path native/Cargo.toml -- -D warnings

# Release build + smoke test
cargo build --release --locked --manifest-path native/Cargo.toml
./native/target/release/qsua-shot --version
./native/target/release/qsua-shot --help

# QML lint (0 errors)
/usr/lib/qt6/bin/qmllint -E shell.qml shot/*.qml

# Docs & installer syntax
luac -p docs/hyprland-lua.lua
bash -n install.sh
```

## License

GPL-3.0-only — see [LICENSE](LICENSE).
