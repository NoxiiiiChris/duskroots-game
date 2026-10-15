"""Reduces a powermetrics log beside readings of run_play.sh: watts, cores and the GPU per window.

The user starts, before a series and in their own terminal (it needs root):
  sudo powermetrics --samplers cpu_power,gpu_power,thermal -i 5000 -o <file>

Per reading (its log names the day, the start and the length of the walk) and per window of
WINDOW seconds: the mean power of the CPU and of the GPU (W), the cores kept busy in the
performance and in the efficiency cluster (the sum of their cores' active residencies) with the
mean frequency of that active time, the GPU's active residency and frequency, and the thermal
pressure levels seen. Then the same over the whole reading.

A sample holds the interval before its time stamp; it counts for the window its middle falls in.
The power is the whole machine's (every process), the residencies likewise: read them only from
runs on a machine that is otherwise quiet.

Usage: python3 power.py <powermetrics.log> <label.log> [<label.log> ...] [--window=<seconds>]
"""
from __future__ import annotations

import re
import sys
from datetime import datetime, timedelta

WINDOW = 30.0
STAMP = re.compile(r"\*\*\* Sampled system activity \(\w+ (\w+ +\d+ [\d:]+ \d+) [+-]\d+\) \(([\d.]+)ms elapsed\)")
CLUSTER = re.compile(r"^([EP])-Cluster HW active frequency")
CORE_FREQUENCY = re.compile(r"^CPU (\d+) frequency: (\d+) MHz")
CORE_ACTIVE = re.compile(r"^CPU (\d+) active residency: +([\d.]+)%")
POWER = re.compile(r"^(CPU|GPU) Power: (\d+) mW")
PRESSURE = re.compile(r"^Current pressure level: (\w+)")
GPU_FREQUENCY = re.compile(r"^GPU HW active frequency: (\d+) MHz")
GPU_ACTIVE = re.compile(r"^GPU HW active residency: +([\d.]+)%")
RUN_DAY = re.compile(r"^STATE before (\d{4}-\d\d-\d\d)")
RUN_START = re.compile(r"^PLAY run: .*?([\d.]+) s from (\d\d:\d\d:\d\d)")
# The pressure levels in the order macOS raises them.
LEVELS = ("Nominal", "Moderate", "Heavy", "Trapping", "Sleeping")


def samples_of(path: str) -> list[dict]:
    """Every sample: its middle, watts, busy cores and their frequency per cluster, the GPU."""
    samples: list[dict] = []
    sample: dict | None = None
    cluster = ""
    frequency: dict[int, float] = {}
    for line in open(path, encoding="utf-8", errors="replace"):
        found = STAMP.search(line)
        if found:
            at = datetime.strptime(found.group(1), "%b %d %H:%M:%S %Y")
            sample = {"at": at - timedelta(milliseconds=float(found.group(2)) / 2.0), "busy": {"E": 0.0, "P": 0.0},
                      "hertz": {"E": 0.0, "P": 0.0}, "cpu": 0.0, "gpu": 0.0, "level": "", "gpu_active": 0.0, "gpu_hertz": 0.0}
            samples.append(sample)
            continue
        if sample is None:
            continue
        if found := CLUSTER.match(line):
            cluster = found.group(1)
        elif found := CORE_FREQUENCY.match(line):
            frequency[int(found.group(1))] = float(found.group(2))
        elif found := CORE_ACTIVE.match(line):
            share = float(found.group(2)) / 100.0
            sample["busy"][cluster] += share
            sample["hertz"][cluster] += share * frequency.get(int(found.group(1)), 0.0)
        elif found := POWER.match(line):
            sample[found.group(1).lower()] = float(found.group(2)) / 1000.0
        elif found := PRESSURE.match(line):
            sample["level"] = found.group(1)
        elif found := GPU_FREQUENCY.match(line):
            sample["gpu_hertz"] = float(found.group(1))
        elif found := GPU_ACTIVE.match(line):
            sample["gpu_active"] = float(found.group(1))
    return samples


def mean(values: list[float]) -> float:
    return sum(values) / len(values) if values else 0.0


def row(inside: list[dict]) -> str:
    """The means of some samples in one line."""
    parts = ["cpu %4.1f W gpu %4.1f W" % (mean([s["cpu"] for s in inside]), mean([s["gpu"] for s in inside]))]
    for cluster, name in (("P", "performance"), ("E", "efficiency")):
        busy = sum(s["busy"][cluster] for s in inside)
        parts.append("%s cores busy %.2f at %4.0f MHz" % (name, busy / len(inside), sum(s["hertz"][cluster] for s in inside) / busy if busy > 0.0 else 0.0))
    parts.append("gpu active %3.0f%% at %4.0f MHz" % (mean([s["gpu_active"] for s in inside]), mean([s["gpu_hertz"] for s in inside])))
    levels = sorted({LEVELS.index(s["level"]) for s in inside if s["level"] in LEVELS})
    if levels:
        parts.append("pressure %s" % (LEVELS[levels[0]] if len(levels) == 1 else "%s..%s" % (LEVELS[levels[0]], LEVELS[levels[-1]])))
    return " | ".join(parts)


def reduce(path: str, samples: list[dict], window: float) -> None:
    day = ""
    start = None
    seconds = 0.0
    for line in open(path, encoding="utf-8", errors="replace"):
        if found := RUN_DAY.match(line):
            day = found.group(1)
        elif found := RUN_START.match(line):
            seconds = float(found.group(1))
            start = datetime.strptime("%s %s" % (day, found.group(2)), "%Y-%m-%d %H:%M:%S")
    print(path.rsplit("/", 1)[-1])
    if start is None:
        print("  no reading in this log")
        return
    whole = [s for s in samples if start <= s["at"] < start + timedelta(seconds=seconds)]
    if not whole:
        print("  no power sample between %s and %.0f s later" % (start, seconds))
        return
    previous = 0.0
    while previous < seconds:
        to = min(seconds, previous + window)
        inside = [s for s in whole if start + timedelta(seconds=previous) <= s["at"] < start + timedelta(seconds=to)]
        if inside:
            print("  %3.0f-%3.0f s: %s" % (previous, to, row(inside)))
        previous = to
    print("  whole:     %s" % row(whole))


if __name__ == "__main__":
    names = [argument for argument in sys.argv[1:] if not argument.startswith("--")]
    span = WINDOW
    for argument in sys.argv[1:]:
        if argument.startswith("--window="):
            span = float(argument.split("=", 1)[1])
    if len(names) < 2:
        print(__doc__)
        sys.exit(2)
    taken = samples_of(names[0])
    for name in names[1:]:
        reduce(name, taken, span)
