#!/bin/sh
# Launch this non-Git project at the one canonical skill root from any CWD.
set -eu
project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec "${CODEX_BIN:-codex}" -C "$project_root" "$@"
