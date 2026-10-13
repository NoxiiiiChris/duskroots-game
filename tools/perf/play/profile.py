"""Reduces the engine's script profile of a reading: whose GDScript functions take the time.

measure_play.gd --profile=<seconds> (the engine started with `-d`, run_play.sh: DUSK_ENGINE_ARGS)
closes a window of the engine's own script profiler every <seconds> and prints the mark
"PLAY profile to <n> s over <frames> frames and <ticks> ticks"; the engine then prints the
window's block: "ACCUMULATED: total: <s>" and, per function, "<n>:<signature>" and a line with
its total and own seconds and its calls. A signature is "<script>::<line>::<function>".

Per window: the functions' own time, in ms a frame, summed; then the functions that took the
most own time over the whole reading with their value in every window (ms a frame; where the
time is spent), the same for the scripts (a script's functions summed), and the entry points
(_physics_process, _process and what the engine calls otherwise) by their total time, which
holds what they call (whose turn it is). A profiled run is slower than a plain one: read the
shares and the growth from it, the frame's times from a plain run.

Usage: python3 profile.py <label.log> [--top=<n>]
"""
from __future__ import annotations

import re
import sys

TOP = 25
NAME_LIMIT = 70
MARK = re.compile(r"^PLAY profile to ([\d.]+) s over (\d+) frames and (\d+) ticks")
BLOCK = re.compile(r"^ACCUMULATED: total: ([\d.]+)")
SIGNATURE = re.compile(r"^(\d+):(.+)$")
TIMES = re.compile(r"^\s*total: ([\d.eE+-]+)/.*?self: ([\d.eE+-]+)/.*?tcalls: (\d+)")
ENTRIES = ("_physics_process", "_process", "_input", "_unhandled_input", "_draw", "_notification")
# A function that ran on a worker while a window was closed can read a time far beyond the
# window (its start was cleared under it): such a value is dropped. Seconds of one function
# a second of the window, at most (the worker pool's threads and the main thread).
MOST_AT_ONCE = 16.0


def windows_of(path: str) -> list[dict]:
    """Every window: its end, frames, ticks and {signature: (total s, own s, calls)}."""
    windows: list[dict] = []
    pending: dict | None = None
    window: dict | None = None
    signature = ""
    for line in open(path, encoding="utf-8", errors="replace"):
        line = line.rstrip("\n")
        if found := MARK.match(line):
            pending = {"to": float(found.group(1)), "frames": int(found.group(2)), "ticks": int(found.group(3)), "functions": {}}
            window = None
        elif BLOCK.match(line) and pending is not None:
            window = pending
            window["span"] = window["to"] - (windows[-1]["to"] if windows else 0.0)
            windows.append(window)
            pending = None
        elif window is not None:
            if found := SIGNATURE.match(line):
                signature = found.group(2)
            elif (found := TIMES.match(line)) and signature:
                total, own = float(found.group(1)), float(found.group(2))
                if int(found.group(3)) > 0 and max(total, own) <= window["span"] * MOST_AT_ONCE:
                    window["functions"][signature] = (total, own, int(found.group(3)))
                elif int(found.group(3)) > 0:
                    window["dropped"] = window.get("dropped", 0) + 1
                signature = ""
            elif line.startswith(("PLAY", "FRAME:")):
                window = None
    return windows


def short(signature: str) -> str:
    parts = signature.split("::")
    name = "%s %s" % (parts[0].rsplit("/", 1)[-1], parts[-1]) if len(parts) >= 3 else signature
    return name[:NAME_LIMIT]


def table(title: str, windows: list[dict], values: list[dict[str, float]], top: int) -> None:
    """The `top` keys by their sum over the windows, a column a window (ms a frame)."""
    sums: dict[str, float] = {}
    for column in values:
        for key, value in column.items():
            sums[key] = sums.get(key, 0.0) + value
    print(title)
    print("  %-*s %s" % (NAME_LIMIT, "to (s)", " ".join("%7.0f" % window["to"] for window in windows)))
    for key, _total in sorted(sums.items(), key=lambda pair: -pair[1])[:top]:
        print("  %-*s %s" % (NAME_LIMIT, key, " ".join("%7.3f" % column.get(key, 0.0) for column in values)))


def reduce(path: str, top: int) -> None:
    windows = windows_of(path)
    print(path.rsplit("/", 1)[-1])
    if not windows:
        print("  no profile window in this log")
        return
    own: list[dict[str, float]] = []
    scripts: list[dict[str, float]] = []
    entries: list[dict[str, float]] = []
    for window in windows:
        frames = max(1, window["frames"])
        by_function: dict[str, float] = {}
        by_script: dict[str, float] = {}
        by_entry: dict[str, float] = {}
        for signature, (total, self_time, _calls) in window["functions"].items():
            parts = signature.split("::")
            by_function[short(signature)] = by_function.get(short(signature), 0.0) + 1000.0 * self_time / frames
            script = parts[0].rsplit("/", 1)[-1] if len(parts) >= 3 else "(engine calls)"
            by_script[script] = by_script.get(script, 0.0) + 1000.0 * self_time / frames
            if len(parts) >= 3 and parts[-1].rsplit(".", 1)[-1] in ENTRIES:
                by_entry[short(signature)] = by_entry.get(short(signature), 0.0) + 1000.0 * total / frames
        own.append(by_function)
        scripts.append(by_script)
        entries.append(by_entry)
        print("  to %3.0f s: %5d frames, %5d ticks, the scripts' own time %.2f ms a frame%s" % (
            window["to"], window["frames"], window["ticks"], sum(by_function.values()),
            ", %d functions dropped (a time beyond the window)" % window["dropped"] if window.get("dropped") else ""))
    table("  functions by their own time (ms a frame):", windows, own, top)
    table("  scripts by their functions' own time (ms a frame):", windows, scripts, top)
    table("  entry points by their total time with what they call (ms a frame):", windows, entries, top)


if __name__ == "__main__":
    names = [argument for argument in sys.argv[1:] if not argument.startswith("--")]
    count = TOP
    for argument in sys.argv[1:]:
        if argument.startswith("--top="):
            count = int(argument.split("=", 1)[1])
    if not names:
        print(__doc__)
        sys.exit(2)
    for name in names:
        reduce(name, count)
