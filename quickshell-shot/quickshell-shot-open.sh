#!/bin/bash
# Buka QuickShell-Shot pada mode tertentu; hidupkan service bila belum berjalan.
set -u

MODE="${1:-region}"
SCRIPT_DIR="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
SHELL_PATH="${QUICKSHELL_SHOT_SHELL:-$SCRIPT_DIR/shell.qml}"
QS="/usr/sbin/qs"

if "$QS" ipc -p "$SHELL_PATH" call shot open "$MODE" >/dev/null 2>&1; then
  exit 0
fi

QT_QPA_PLATFORM=wayland MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072 \
  "$QS" -n -d -p "$SHELL_PATH" >/dev/null 2>&1 || true

for _ in $(seq 1 20); do
  sleep 0.1
  if "$QS" ipc -p "$SHELL_PATH" call shot open "$MODE" >/dev/null 2>&1; then
    exit 0
  fi
done

exit 1
