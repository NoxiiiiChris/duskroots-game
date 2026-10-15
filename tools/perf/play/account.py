"""Frame-time accounting of measure_play.gd's rows (the CSV of `--out=`).

Per window: the mean frame and the mean of every phase. The phases follow one another and
cover the frame, so their means add up to the mean frame; medians do not. The render phase is
the main thread's time from the draw's begin to its end, the buffer swap included: submitting
the frame and, when the GPU is behind, waiting for it; it is not the GPU's own time.

Beside it what tells a slower core from more work: the physics ticks a frame, the physics
scripts a tick, the yardstick (a fixed loop on the main thread) against the first window's,
and both script costs divided by that factor ("at first speed").

Usage: python3 account.py [--window=<seconds>] <label.csv> [<label.csv> ...]
"""
from __future__ import annotations

import csv
import statistics
import sys

PHASES = ["physics_scripts", "physics_server", "process_scripts", "flush", "render", "idle"]
TICK_MS = 1000.0 / 60.0
WINDOW_ARGUMENT = "--window="
DEFAULT_WINDOW_SECONDS = 30.0
# A last window with fewer frames than this is left out.
FEWEST_FRAMES = 30
HEAD = ("   window     n   fps | mean frame = physics scripts + physics server + process scripts + flush + render + idle (sum)"
        " | ticks a frame, physics scripts a tick | yardstick, its factor | at first speed: physics scripts a tick, process scripts a frame"
        " | streaming step mean, generation tasks in flight (mean), creatures, resident chunks")


def account(path: str, window_ms: float) -> None:
    rows = list(csv.DictReader(open(path, encoding="utf-8")))
    print(path.rsplit("/", 1)[-1])
    print(HEAD)
    first_yard = 0.0
    low = 0.0
    while True:
        inside = [row for row in rows if low <= float(row["at_ms"]) < low + window_ms]
        if len(inside) < FEWEST_FRAMES:
            break
        count = len(inside)
        frame = statistics.fmean(float(row["frame_ms"]) for row in inside)
        means = {name: statistics.fmean(float(row[name]) for row in inside) for name in PHASES}
        yards = [float(row["yard_ms"]) for row in inside if float(row["yard_ms"]) > 0.0]
        yard = statistics.median(yards) if yards else 0.0
        if first_yard == 0.0:
            first_yard = yard
        slower = yard / first_yard if first_yard > 0.0 and yard > 0.0 else 1.0
        # Rows of older readings carry no tick count: 60 ticks a second then.
        ticks = sum(int(row["ticks"]) for row in inside) if "ticks" in inside[0] else count * frame / TICK_MS
        per_tick = means["physics_scripts"] * count / max(ticks, 1.0)
        in_flight = statistics.fmean(float(row["in_flight"]) for row in inside) if "in_flight" in inside[0] else 0.0
        print("  %3.0f-%3.0f %5d %5.1f | %6.2f = %5.2f + %4.2f + %5.2f + %4.2f + %5.2f + %5.2f (%6.2f) | %4.2f %5.2f | %.3f %4.2f | %5.2f %5.2f | %4.2f %4.2f %4d %3d" % (
            low / 1000.0, (low + window_ms) / 1000.0, count, 1000.0 / frame, frame,
            means["physics_scripts"], means["physics_server"], means["process_scripts"], means["flush"], means["render"], means["idle"], sum(means.values()),
            ticks / count, per_tick, yard, slower, per_tick / slower, means["process_scripts"] / slower,
            statistics.fmean(float(row["step_ms"]) for row in inside), in_flight, int(inside[-1]["creatures"]), int(inside[-1]["residents"])))
        low += window_ms


if __name__ == "__main__":
    seconds = DEFAULT_WINDOW_SECONDS
    for argument in sys.argv[1:]:
        if argument.startswith(WINDOW_ARGUMENT):
            seconds = float(argument[len(WINDOW_ARGUMENT):])
    for argument in sys.argv[1:]:
        if not argument.startswith(WINDOW_ARGUMENT):
            account(argument, seconds * 1000.0)
