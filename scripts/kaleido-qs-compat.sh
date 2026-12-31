#!/bin/sh
# Jalankan `qs --private-check-compat` hanya saat versi Qt berubah.
set -eu
QTVER=""
if command -v qtpaths6 >/dev/null 2>&1; then
  QTVER=$(qtpaths6 --qt-version 2>/dev/null || true)
elif [ -x /usr/sbin/qmake6 ]; then
  QTVER=$(/usr/sbin/qmake6 -query QT_VERSION 2>/dev/null || true)
fi
[ -n "$QTVER" ] || exit 0

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
VERSION_FILE="$STATE_DIR/last-qt-version"
LOG_FILE="$STATE_DIR/qs-compat-check.log"
mkdir -p "$STATE_DIR"
PREV=$(cat "$VERSION_FILE" 2>/dev/null || true)
if [ "$QTVER" != "$PREV" ]; then
  OUT=$(/usr/sbin/qs --private-check-compat 2>&1 || true)
  printf '%s\n' "$OUT" > "$LOG_FILE"
  printf '%s\n' "$QTVER" > "$VERSION_FILE"
  if [ -n "$OUT" ] && command -v notify-send >/dev/null 2>&1; then
    notify-send -a "Kaleido" "Cek kompatibilitas Quickshell (Qt $QTVER)" "$OUT" 2>/dev/null || true
  fi
fi
