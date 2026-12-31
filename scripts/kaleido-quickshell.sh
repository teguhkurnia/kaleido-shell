#!/bin/sh
SCRIPT_DIR="$(cd -- "$(dirname -- "$(readlink -f "$0")")" && pwd)"
"$SCRIPT_DIR/kaleido-qs-compat.sh" >/dev/null 2>&1 || true
exec /usr/sbin/qs "$@"
