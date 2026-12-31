#!/usr/bin/env bash
# Verifikasi sintaks shell & QML Kaleido-Shell (tanpa mengubah state runtime).
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
QMLLINT="${QMLLINT:-/usr/lib/qt6/bin/qmllint}"

echo "[verify] shell syntax"
bash -n "$ROOT/install.sh" "$ROOT"/scripts/*.sh "$ROOT/quickshell-shot/quickshell-shot-open.sh"

if [[ ! -x "$QMLLINT" ]]; then
  echo "[verify] qmllint Qt6 tidak ditemukan: $QMLLINT" >&2
  exit 1
fi

echo "[verify] qmllint"
OUT="$("$QMLLINT" \
  "$ROOT/shell.qml" \
  "$ROOT"/services/*.qml \
  "$ROOT"/components/*.qml \
  "$ROOT"/bar/*.qml \
  "$ROOT"/panels/*.qml \
  "$ROOT"/windows/*.qml \
  "$ROOT"/greeter/*.qml \
  "$ROOT/quickshell-shot/shell.qml" \
  "$ROOT"/quickshell-shot/shot/*.qml 2>&1 || true)"

if printf '%s\n' "$OUT" | grep -qE '^Error|syntax error|Cannot assign|ReferenceError|TypeError'; then
  printf '%s\n' "$OUT" | grep -E '^Error|syntax error|Cannot assign|ReferenceError|TypeError' >&2
  exit 1
fi

echo "[verify] OK"
