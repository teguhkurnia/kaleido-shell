#!/usr/bin/env bash
# Pasang Kaleido-Shell ke config Quickshell default + helper di ~/.local/bin.
set -euo pipefail

SRC_DIR="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CONFIG_DIR="$CONFIG_HOME/quickshell"
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"

INSTALL_DEPS=0
REQ_CMDS=(qs awww matugen curl jq identify cliphist wl-copy notify-send brightnessctl kitty btop pavucontrol hyprctl)
REQ_PKGS=(quickshell awww matugen curl jq imagemagick cliphist wl-clipboard libnotify brightnessctl kitty btop pavucontrol hyprland)
MISSING_CMDS=()
MISSING_PKGS=()

info() { printf '[Kaleido] %s\n' "$*"; }
warn() { printf '[Kaleido] PERINGATAN: %s\n' "$*" >&2; }
die() { warn "$*"; exit 1; }

usage() {
  cat <<'EOF'
Pemakaian: ./install.sh [opsi]

Memasang Kaleido-Shell ke ~/.config/quickshell (atau $XDG_CONFIG_HOME/quickshell),
menyalin helper ke ~/.local/bin (atau $XDG_BIN_HOME), dan memasang link
kompatibilitas QuickShell-Shot.

Opsi:
  --install-deps, --deps  Pasang paket Arch yang belum ada untuk dependensi wajib
  -h, --help              Tampilkan bantuan ini
EOF
}

while (($#)); do
  case "$1" in
    --install-deps|--deps) INSTALL_DEPS=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "Opsi tidak dikenal: $1 (lihat --help)" ;;
  esac
  shift
done

check_deps() {
  local -a missing_cmds=() missing_pkgs=()
  local i
  for i in "${!REQ_CMDS[@]}"; do
    if ! command -v "${REQ_CMDS[$i]}" >/dev/null 2>&1; then
      missing_cmds+=("${REQ_CMDS[$i]}")
      if [[ " ${missing_pkgs[*]} " != *" ${REQ_PKGS[$i]} "* ]]; then
        missing_pkgs+=("${REQ_PKGS[$i]}")
      fi
    fi
  done
  MISSING_CMDS=("${missing_cmds[@]}")
  MISSING_PKGS=("${missing_pkgs[@]}")
}

if (( INSTALL_DEPS )); then
  check_deps
  if ((${#MISSING_PKGS[@]})); then
    command -v pacman >/dev/null 2>&1 || die "pacman tidak ditemukan; pasang manual: ${MISSING_PKGS[*]}"
    info "Memasang paket wajib: ${MISSING_PKGS[*]}"
    sudo pacman -S --needed --noconfirm "${MISSING_PKGS[@]}"
    check_deps
  else
    info "Dependensi wajib sudah terpasang."
  fi
fi

# Salin config bila installer dijalankan dari clone di luar ~/.config/quickshell.
if [[ "$SRC_DIR" == "$CONFIG_DIR" ]]; then
  info "Repo sudah berada di config aktif: $CONFIG_DIR"
else
  if [[ -e "$CONFIG_DIR" && ! -d "$CONFIG_DIR" ]]; then
    die "$CONFIG_DIR ada tetapi bukan direktori."
  fi
  if [[ -d "$CONFIG_DIR" && -n "$(ls -A "$CONFIG_DIR" 2>/dev/null || true)" ]]; then
    BACKUP="${CONFIG_DIR}.bak.$(date +%Y%m%d-%H%M%S)"
    info "Backup config lama: $BACKUP"
    cp -a "$CONFIG_DIR" "$BACKUP"
  fi
  mkdir -p "$CONFIG_DIR"
  info "Menyalin konfigurasi ke $CONFIG_DIR"
  tar -C "$SRC_DIR" --exclude='./.git' --exclude='./settings.json' -cf - . | tar -C "$CONFIG_DIR" -xf -
fi

install_helpers() {
  local scripts_src="$CONFIG_DIR/scripts"
  [[ -d "$scripts_src" ]] || die "Direktori scripts tidak ditemukan: $scripts_src"
  mkdir -p "$BIN_DIR"
  local name
  for name in kaleido-qs-compat.sh kaleido-quickshell.sh setup-kaleido-greetd.sh; do
    install -m 755 "$scripts_src/$name" "$BIN_DIR/$name"
  done
  info "Helper terpasang di $BIN_DIR"

  local shot_dir="$CONFIG_DIR/quickshell-shot"
  if [[ -d "$shot_dir" ]]; then
    local shot_link="$CONFIG_HOME/quickshell-shot"
    if [[ -e "$shot_link" && ! -L "$shot_link" ]]; then
      local shot_backup="${shot_link}.bak.$(date +%Y%m%d-%H%M%S)"
      mv "$shot_link" "$shot_backup"
      info "Backup QuickShell-Shot lama: $shot_backup"
    fi
    ln -sfn "$shot_dir" "$shot_link"
    ln -sfn "$shot_dir/bin/qsua-shot" "$BIN_DIR/qsua-shot"
    ln -sfn "$shot_dir/quickshell-shot-open.sh" "$BIN_DIR/quickshell-shot-open.sh"
    chmod 755 "$shot_dir/quickshell-shot-open.sh" "$shot_dir/bin/qsua-shot"
    info "QuickShell-Shot tertaut dari $shot_dir"
  else
    warn "Direktori quickshell-shot tidak ditemukan; link QuickShell-Shot dilewati."
  fi
}
install_helpers

check_deps
if ((${#MISSING_CMDS[@]})); then
  warn "Dependensi wajib belum terpasang: ${MISSING_CMDS[*]}"
  warn "Paket Arch: ${MISSING_PKGS[*]}"
  warn "Jalankan ulang: ./install.sh --install-deps"
else
  info "Dependensi wajib lengkap."
fi

OPTIONAL_MISSING=()
for cmd in qalc sensors powerprofilesctl hyprpicker slurp fuser hyprsunset wf-recorder; do
  command -v "$cmd" >/dev/null 2>&1 || OPTIONAL_MISSING+=("$cmd")
done
if ((${#OPTIONAL_MISSING[@]})); then
  info "Opsional tidak terpasang (fitur terkait disembunyikan): ${OPTIONAL_MISSING[*]}"
fi

cat <<EOF

Kaleido-Shell siap dipasang.

  Config   : $CONFIG_DIR
  Wrapper  : $BIN_DIR/kaleido-quickshell.sh
  Jalankan : $BIN_DIR/kaleido-quickshell.sh -n

Langkah berikutnya:
  - Tambahkan autostart Quickshell di Hyprland:
      hl.exec_cmd([[\${XDG_BIN_HOME:-\$HOME/bin}/uwsm-launcher.sh -t service -s s \${XDG_BIN_HOME:-\$HOME/bin}/kaleido-quickshell.sh -n]])
  - Tambahkan keybinding IPC (lihat README.md bagian Keybinding).
  - Hentikan daemon notifikasi lain (swaync/dunst); Quickshell mengambil alih org.freedesktop.Notifications.
  - API key Alpha Coders (opsional): ~/.config/alphacoders.key (mode 600).
  - Greeter boot (opsional): $BIN_DIR/setup-kaleido-greetd.sh
EOF
