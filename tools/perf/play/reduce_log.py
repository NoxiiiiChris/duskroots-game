"""Reduces logs of run_play.sh: a reading's windows with the machine's state beside them.

Per window of measure_play.gd's output: the frame rate, the frame's median, p99 and maximum,
the shares of late frames, the phases' medians and the yardstick; from the samples taken every
5 s the thermal pressure level, the GPU's utilisation and the cores the main thread, the worker
pool and the whole process kept busy; and, for the sampler build, the share of the main
thread's frames that began on an efficiency core. Then the reading's summary lines.

Usage: python3 reduce_log.py <label.log> [<label.log> ...]
"""
from __future__ import annotations

import re
import sys
from datetime import datetime, timedelta

SUMMARY = ("RUN", "COOL", "STATE", "REJECTED", "PLAY CHECK FAILED", "PLAY engine", "PLAY window:", "PLAY run", "PLAY total", "PLAY fps",
           "PLAY frame ms", "PLAY busy", "PLAY phases", "PLAY world", "PLAY streaming", "PLAY yardstick", "PLAY memory", "PLAY:", "SCRIPT ERROR")
LINE_LIMIT = 460


def clock(text: str) -> datetime:
    return datetime.strptime(text, "%H:%M:%S")


def field(line: str, name: str) -> float:
    found = re.search(r"(?:^|[\s|])%s=([\d.]+)" % re.escape(name), line)
    return float(found.group(1)) if found else 0.0


def reduce(path: str) -> None:
    lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
    samples: list[dict] = []          # {at, thermal, gpu, main, workers, all}
    cores: list[tuple[int, int]] = []  # the walk's seconds in order: frames begun on efficiency / performance cores
    windows: list[str] = []
    start = None
    walking = False
    for line in lines:
        if line.startswith("SAMPLE "):
            samples.append({"at": clock(line.split()[1]), "thermal": field(line, "thermal"), "gpu": field(line, "gpu"),
                            "main": field(line, "cpu_main"), "workers": field(line, "cpu_workers"), "all": field(line, "cpu_all")})
        elif line.startswith("THERMAL "):
            _, stamp, level = line.split()
            samples.append({"at": clock(stamp), "thermal": float(level)})
        elif line.startswith("DUSKCPU ") and walking:
            # One a second on the game's own output: after the walk's first line they are its seconds.
            found = re.match(r"DUSKCPU e=(\d+) p=(\d+)", line)
            cores.append((int(found.group(1)), int(found.group(2))))
        elif line.startswith("PLAY run:"):
            start = clock(re.search(r"from (\d\d:\d\d:\d\d)", line).group(1))
            walking = True
        elif line.startswith("PLAY window to"):
            windows.append(line)
    print(path.rsplit("/", 1)[-1])
    previous = 0.0
    for line in windows:
        to = float(re.search(r"window to (\d+) s", line).group(1))
        frames = line.split("| step")[0]
        row = "  %3.0f-%3.0f s: fps %5.1f median %5.2f p99 %5.1f max %6.1f over16.7 %5.1f%% over33.3 %4.1f%% | physics %4.2f process %4.2f render %5.2f idle %5.2f | yard %.3f" % (
            previous, to, field(frames, "fps"), field(frames, "median"), field(frames, "p99"), field(frames, "max"),
            field(frames, "over16.7"), field(frames, "over33.3"), field(frames, "physics"), field(frames, "process"),
            field(frames, "render"), field(frames, "idle"), field(line, "yard"))
        if start is not None:
            low = start + timedelta(seconds=previous)
            high = start + timedelta(seconds=to)
            inside = [sample for sample in samples if low <= sample["at"] < high]
            if inside:
                row += " | thermal %d..%d" % (min(sample["thermal"] for sample in inside), max(sample["thermal"] for sample in inside))
            measured = [sample for sample in inside if "all" in sample]
            if len(measured) >= 2:
                seconds = (measured[-1]["at"] - measured[0]["at"]).total_seconds()
                row += " | gpu %3.0f%% | cores busy: main %.2f workers %.2f all %.2f" % (
                    sum(sample["gpu"] for sample in measured) / len(measured),
                    (measured[-1]["main"] - measured[0]["main"]) / seconds,
                    (measured[-1]["workers"] - measured[0]["workers"]) / seconds,
                    (measured[-1]["all"] - measured[0]["all"]) / seconds)
            begun = cores[int(previous):int(to)]
            if begun:
                efficiency = sum(pair[0] for pair in begun)
                row += " | on efficiency cores %4.1f%%" % (100.0 * efficiency / max(1, efficiency + sum(pair[1] for pair in begun)))
        print(row)
        previous = to
    for line in lines:
        if line.startswith(SUMMARY):
            print("  " + line[:LINE_LIMIT])


if __name__ == "__main__":
    for name in sys.argv[1:]:
        reduce(name)
