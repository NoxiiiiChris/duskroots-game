#!/bin/sh
set -eu
TASK_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ENGINE=${GODOT_BIN:-"$TASK_ROOT/.tools/Godot.app/Contents/MacOS/Godot"}
if [ ! -x "$ENGINE" ]; then
  echo 'Godot executable missing. Set GODOT_BIN to a Godot 4.5.2 executable; see README.md.' >&2
  exit 1
fi
exec "$ENGINE" --path "$TASK_ROOT/game" "$@"
