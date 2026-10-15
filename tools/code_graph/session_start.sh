#!/bin/sh
# SessionStart hook (.claude/settings.json): refresh the code graph of this
# checkout, so every session and fresh worktree starts with a current one.
# Never fails the session: a missing uv or graphify only means no refresh.
PATH="$HOME/.local/bin:$PATH"
# Not during a play reading (tools/perf/play/run_play.sh): the build keeps one
# to two cores busy for minutes, and a compaction starts this hook as well.
pgrep -f "tests/measure_play.gd" >/dev/null 2>&1 && exit 0
cd "$(dirname "$0")/../.." || exit 0
uv run tools/code_graph/build.py >/dev/null 2>&1 || true
