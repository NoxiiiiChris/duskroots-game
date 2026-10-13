#!/bin/sh
# One reading of game/tests/measure_play.gd (Documentation/plan/performance.md, package 7) with
# the machine's state before and after it, and every 5 s while it runs: the thermal pressure
# level, the GPU's utilisation and the CPU time the game's main thread, its worker pool and the
# whole process have used so far (all readable without privileges on macOS).
#
# Usage: run_play.sh <label> <engine: tools|exp|release> [options of measure_play.gd ...]
# Writes <label>.log and <label>.csv into the readings folder and prints the summary.
#
# A reading is taken only with the display awake, the session unlocked and no other Godot
# running (exit 3 otherwise). It starts once the thermal pressure level is 0 (waiting at most
# COOL_LIMIT s) and after COOL_REST s more: level 0 is not a cold machine, so compare runs
# only in alternation.
#
# Environment:
#   DUSK_GODOT          the repository's engine (default: the main checkout's .tools build)
#   DUSK_GODOT_EXP      the sampler build that prints "DUSKCPU e=<n> p=<n>" once a second
#   DUSK_GODOT_RELEASE  a release template built with disable_path_overrides=no
#   DUSK_READINGS       the folder of the logs (default: ~/godot-build/readings/<date>)
#   DUSK_ENGINE_ARGS    engine arguments before --path (-d for measure_play.gd's --profile)
#   COOL_LIMIT, COOL_REST  seconds, see above (420, 40)
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
MAIN="$(dirname "$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir)")"
LABEL="$1"
ENGINE="$2"
shift 2
COOL_LIMIT="${COOL_LIMIT:-420}"
COOL_REST="${COOL_REST:-40}"
OUT="${DUSK_READINGS:-$HOME/godot-build/readings/$(date '+%Y-%m-%d')}"
case "$ENGINE" in
  tools) BIN="${DUSK_GODOT:-$MAIN/.tools/Godot.app/Contents/MacOS/Godot}" ;;
  exp) BIN="${DUSK_GODOT_EXP:-$HOME/godot-build/godot.exp}" ;;
  release) BIN="${DUSK_GODOT_RELEASE:-$HOME/godot-build/godot.release_paths}" ;;
  *) echo "unknown engine $ENGINE"; exit 2 ;;
esac
mkdir -p "$OUT"
LOG="$OUT/$LABEL.log"

asleep() { system_profiler SPDisplaysDataType | grep -c "Display Asleep"; }
locked() { ioreg -n Root -d1 | grep -c '"IOConsoleLocked" = Yes'; }
others() { ps -Ao pid=,comm= | grep -i -E "godot" | grep -v grep | tr '\n' ';'; }
thermal() { notifyutil -g com.apple.system.thermalpressurelevel | sed 's/.* //'; }
gpu() { ioreg -r -d 1 -w 0 -c AGXAccelerator | grep -o '"Device Utilization %"=[0-9]*' | head -1 | sed 's/.*=//'; }

# The CPU seconds used so far by the game's first thread (taken as the main thread), by its
# threads of the worker pool's priority (37T: "user initiated") and by all its threads.
# Not validated yet (2026-10-12): the priority was seen in one windowed run and reads 31T for
# every thread in a headless one, and the pool's threads do more than generate chunks. Check
# both against `sample <pid>` before using the split; "all" needs neither.
threads() {
  pid="$(ps -Ao pid=,comm= | grep -i -E "godot" | grep -v grep | head -1 | awk '{print $1}')"
  if [ -z "$pid" ]; then
    echo "cpu_main=0 cpu_workers=0 cpu_all=0"
    return
  fi
  ps -M -p "$pid" | awk '
    function seconds(text,  parts, count) {
      count = split(text, parts, ":")
      return count == 2 ? parts[1] * 60 + parts[2] : parts[1] * 3600 + parts[2] * 60 + parts[3]
    }
    NR == 1 { next }
    NR == 2 { main = seconds($7) + seconds($8); all = main; next }
    { used = seconds($5) + seconds($6); all += used; if ($4 == "37T") workers += used }
    END { printf "cpu_main=%.2f cpu_workers=%.2f cpu_all=%.2f\n", main, workers, all }'
}

state() {
  echo "STATE $1 $(date '+%Y-%m-%d %H:%M:%S'): displays asleep $(asleep), console locked $(locked), hid idle ns $(ioreg -c IOHIDSystem | grep HIDIdleTime | head -1 | sed 's/.*= //'), thermal $(thermal), $(pmset -g batt | head -1), other godot [$(others)]"
}

sampler() {
  while true; do
    echo "SAMPLE $(date '+%H:%M:%S') thermal=$(thermal) gpu=$(gpu) $(threads)"
    sleep 5
  done
}

if [ "$(asleep)" != "0" ] || [ "$(locked)" != "0" ] || [ -n "$(others)" ]; then
  echo "REJECTED $LABEL: displays asleep $(asleep), console locked $(locked), other godot [$(others)]"
  exit 3
fi
waited=0
while [ "$(thermal)" != "0" ] && [ "$waited" -lt "$COOL_LIMIT" ]; do
  sleep 5
  waited=$((waited + 5))
done
cooled="$(thermal)"
sleep "$COOL_REST"
{
  echo "RUN $LABEL engine=$ENGINE ($BIN) options: $*"
  echo "COOL waited ${waited} s for thermal level 0 (reached ${cooled}), then ${COOL_REST} s"
  state before
  sampler &
  SAMPLER=$!
  # The arguments are split on purpose; a local debugger must find no terminal to wait on.
  "$BIN" $DUSK_ENGINE_ARGS --path "$ROOT/game" --script res://tests/measure_play.gd -- "--out=$OUT/$LABEL.csv" "$@" 2>&1 < /dev/null | grep -v -E '^$'
  kill "$SAMPLER" 2>/dev/null
  state after
} > "$LOG" 2>&1
python3 "$HERE/reduce_log.py" "$LOG"
