"""Locomotion review page of a creature that walks by its gaits (user 2026-10-02:
old beside new, original size, eight directions, 100 ms playback).

    python3 tools/blender_pixel/gait_review.py <character> [--version vN]
    -> build/gait_review/<character>/index.html (serve the folder over http)

A player character (game/assets/runtime/characters/<id>/<version>/motion.json, godot_export.py)
is played by PlayerStride's rules on its planned ground spots (where its feet stand; the game draws
the figure on the body, which moves on between two poses): see build_character.

Reads the exported runtime (game/assets/runtime/creatures/<id>/<version>/: frames,
library.json with timing_ms, travel_m, travel_side_m, feet_m, runtime gait table) and
plays it the way the game does (GaitWalker): out of the rest into a gait, on a foot's
strike a stop, a curve or a gait change, turns on the spot. The body moves by each
pose's travel, so a planted foot must stay on its print (the marks on the ground).
Before a figure's approval its old look is shown beside it as the game played it
(character.json "gait_review": {"old_version": "vN", "old": {gait: {"clip", "rate",
"label"}}}: the old clip gliding at the gait's pace, played `rate` times faster);
without that block, or once the old runtime is gone, the page shows the new clips only.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

from PIL import Image

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]
OUT = REPO / "build" / "gait_review"
# OctantFacing.DIRECTIONS (clockwise) and the screen angle of each (y down).
DIRECTIONS = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
ANGLES = {"east": 0, "south-east": 45, "south": 90, "south-west": 135, "west": 180, "north-west": -135,
          "north": -90, "north-east": -45}
REST_MS = 300  # the stance held before and after a sequence
LOOP_MIN_M = 0.6  # a loop row walks at least this far ...
LOOP_MIN_CYCLES = 2  # ... and this many cycles
HOP_TURNS = (2, 4)  # octants a hop turn is shown with (GaitWalker.HOP_OCTANTS and a reversal)
PLANTED_M = 0.03  # a foot this close to its rest height stands (ActorFeet.PLANTED_M; runtime.foot_planted_m wins)
PLAYER_DECELERATION = 20.0  # player.gd DECELERATION: the way the sprint's skid still makes
ROW_DRIFT_M = 0.02  # a planted foot may move this far between two frames of a page row (about a pixel)


class Sequence:
    """A walk as GaitWalker plays it, written down pose by pose: [clip, pose, octants turned, ms]."""

    def __init__(self, library: dict):
        self.timing = library["timing_ms"]
        self.runtime = library["runtime"]
        self.frames: list[list] = []
        self.octants = 0
        self.gait = ""
        self.pose = 0

    def rest(self, ms: int = REST_MS) -> "Sequence":
        self.frames.append([self.runtime["rest_clip"], 0, self.octants, ms])
        return self

    def clip(self, name: str, hop: int = 0) -> "Sequence":
        for pose, ms in enumerate(self.timing[name]):
            # a hop turns while the feet are in the air (runtime stand_turns.hop_pose)
            if hop and pose == self.runtime["stand_turns"]["hop_pose"]:
                self.octants += hop
            self.frames.append([name, pose, self.octants, ms])
        self.octants += self.runtime["turns"].get(name, 0)
        enters = self.runtime["enters"].get(name)
        self.gait, self.pose = (enters[0], enters[1]) if enters else ("", 0)
        return self

    def start(self, gait: str) -> "Sequence":
        return self.clip(self.runtime["gaits"][gait]["start"])

    def _strikes(self) -> list[int]:
        return sorted(int(pose) for pose in self.runtime["gaits"][self.gait]["exits"])

    def loop(self, poses: int, strike: str = "") -> "Sequence":
        """Walks on for at least `poses` poses, up to a strike ("l" the first, "r" the second, "" any)."""
        entry = self.runtime["gaits"][self.gait]
        count = len(self.timing[entry["loop"]])
        strikes = self._strikes()
        wanted = strikes if not strike else [strikes["lr".index(strike) % len(strikes)]]
        shown = 0
        while shown < poses or self.pose not in wanted:
            if shown > poses + count:
                raise ValueError(f"{self.gait}: no strike pose {wanted} in its loop")
            self.frames.append([entry["loop"], self.pose, self.octants, self.timing[entry["loop"]][self.pose]])
            self.pose = (self.pose + 1) % count
            shown += 1
        return self

    def leave(self, kind: str, to: str = "") -> "Sequence":
        """Leaves the loop on the strike reached: "stop", "left", "right" or "to" another gait."""
        exits = self.runtime["gaits"][self.gait]["exits"][str(self.pose)]
        return self.clip(exits["to"][to] if kind == "to" else exits[kind])

    def cycle(self) -> int:
        return len(self.timing[self.runtime["gaits"][self.gait]["loop"]])


def _travel(library: dict) -> dict:
    """Per clip and pose the body's (forward, right) metres."""
    side = library.get("travel_side_m", {})
    return {clip: [[forward, side.get(clip, [0.0] * len(metres))[pose]] for pose, forward in enumerate(metres)]
            for clip, metres in library["travel_m"].items()}


def _sheet(root: Path, clip: str, poses: int, size: list[int], out: Path) -> None:
    """One sheet per clip: a row per direction (DIRECTIONS order), a column per pose."""
    sheet = Image.new("RGBA", (size[0] * poses, size[1] * len(DIRECTIONS)))
    for row, direction in enumerate(DIRECTIONS):
        for pose in range(poses):
            sheet.paste(Image.open(root / clip / direction / f"frame_{pose:02d}.png"), (pose * size[0], row * size[1]))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)


def _sections(library: dict, old: dict) -> list[dict]:
    runtime = library["runtime"]
    travel = library["travel_m"]
    sections = []
    for gait, entry in runtime["gaits"].items():
        speed = entry["speed_mps"]
        count = len(library["timing_ms"][entry["loop"]])
        cycle_m = sum(travel[entry["loop"]])
        cycles = max(LOOP_MIN_CYCLES, math.ceil(LOOP_MIN_M / cycle_m))
        looped = Sequence(library).start(gait)
        first = len(looped.frames)
        looped.loop(cycles * count)
        loop_ms = sum(frame[3] for frame in looped.frames[first:])
        rows = []
        if gait in old:
            rows.append({"kind": "old", "label": old[gait]["label"], "clip": old[gait]["clip"],
                         "speed": speed, "rate": old[gait]["rate"], "ms": loop_ms})
        rows.append({"kind": "new", "label": f"Neu · Schleife ({count} Posen, {count * 100} ms)", "frames": looped.frames[first:]})
        for strike, side in (("l", "linken"), ("r", "rechten")):
            walk = Sequence(library).rest().start(gait).loop(count, strike).leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"Neu · Start, Schleife, Stopp nach dem {side} Schritt", "frames": walk.frames})
        for kind, name in (("left", "links"), ("right", "rechts")):
            walk = Sequence(library).rest().start(gait).loop(count, "l").leave(kind).loop(count, "r").leave(kind)
            walk.loop(count, "l").leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"Neu · Kurve nach {name} (je 45°, erst auf dem linken, dann auf dem rechten Schritt)",
                         "frames": walk.frames})
        sections.append({"id": gait, "title": f"{gait} · {speed:g} m/s".replace(".", ","), "rows": rows})
    rows = []
    done = set()
    for gait, entry in runtime["gaits"].items():
        for other in next(iter(entry["exits"].values()))["to"]:
            if (other, gait) in done or gait not in next(iter(runtime["gaits"][other]["exits"].values()))["to"]:
                continue
            done.add((gait, other))
            walk = Sequence(library).rest().start(gait)
            walk.loop(walk.cycle(), "l").leave("to", other)
            walk.loop(walk.cycle(), "r").leave("to", gait)
            walk.loop(walk.cycle(), "l").leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"{gait} → {other} → {gait}", "frames": walk.frames})
    if rows:
        sections.append({"id": "changes", "title": "Gangwechsel", "rows": rows})
    turns = runtime.get("stand_turns", {})
    rows = []
    for kind, name in (("left", "links"), ("right", "rechts")):
        if kind in turns:
            turn = Sequence(library).rest()
            for _ in DIRECTIONS:
                turn.clip(turns[kind]).rest(REST_MS // 3)
            rows.append({"kind": "new", "label": f"Drehen im Stand nach {name} (8 × 45°)", "frames": turn.frames})
    if "hop" in turns:
        for octants in HOP_TURNS:
            turn = Sequence(library).rest().clip(turns["hop"], octants).rest().clip(turns["hop"], -octants).rest()
            rows.append({"kind": "new", "label": f"Hüpf-Drehung {octants * 45}° und zurück", "frames": turn.frames})
    if rows:
        sections.append({"id": "turns", "title": "Drehen im Stand", "rows": rows})
    return sections


class Stride:
    """A walk as PlayerStride plays it, written down pose by pose: [clip, pose, octants turned, ms, travel]
    (travel only where it differs from the pose's own: the pose a one-shot comes out of is shown until the
    body has covered the one-shot's lead)."""

    def __init__(self, motion: dict):
        self.motion = motion
        self.timing = motion["timing_ms"]
        self.runtime = motion["runtime"]
        self.frames: list[list] = []
        self.octants = 0
        self.gait = ""
        self.pose = 0

    def rest(self, ms: int = REST_MS) -> "Stride":
        self.frames.append([self.runtime["rest_clip"], 0, self.octants, ms, [0.0, 0.0]])
        return self

    def _lead(self, name: str) -> list[float]:
        return self.motion["lead_m"].get(name, [0.0, 0.0])

    def _own(self, name: str, pose: int) -> list[float]:
        side = self.motion.get("travel_side_m", {}).get(name)
        return [self.motion["travel_m"].get(name, [0.0] * (pose + 1))[pose], side[pose] if side else 0.0]

    def clip(self, name: str, hop: int = 0, with_lead: bool = False) -> "Stride":
        for pose, ms in enumerate(self.timing[name]):
            if hop and pose == self.runtime["stand_turns"]["hop_pose"]:
                self.octants += hop
            frame = [name, pose, self.octants, ms]
            if with_lead and pose == 0:
                frame.append([a + b for a, b in zip(self._own(name, 0), self._lead(name))])
            self.frames.append(frame)
        self.octants += self.runtime["turns"].get(name, 0)
        enters = self.runtime["enters"].get(name)
        self.gait, self.pose = (enters[0], enters[1]) if enters else ("", 0)
        return self

    def start(self, gait: str) -> "Stride":
        """Out of the stance: the start's first pose shows the body its lead ahead of where it stood (the
        figure answers the key at once; PlayerStride sets it there)."""
        name = self.runtime["gaits"][gait]["start"]
        if self.frames:
            self.frames[-1][4] = self._lead(name)
        return self.clip(name, with_lead=not self.frames)

    def _loop_frame(self, travel: list[float] | None = None) -> None:
        loop = self.runtime["gaits"][self.gait]["loop"]
        frame = [loop, self.pose, self.octants, self.timing[loop][self.pose]]
        self.frames.append(frame + [travel] if travel else frame)
        self.pose = (self.pose + 1) % len(self.timing[loop])

    def loop(self, poses: int, until: int | None = None) -> "Stride":
        """Walks on for at least `poses` poses, up to (not showing) the loop pose `until`."""
        shown = 0
        while shown < poses or (until is not None and self.pose != until):
            self._loop_frame()
            shown += 1
        return self

    def leave(self, kind: str, to: str = "") -> "Sequence":
        """Leaves the loop on the strike reached: "stop", "left", "right" or "to" another gait."""
        exits = self.runtime["gaits"][self.gait]["exits"][str(self.pose)]
        return self.clip(exits["to"][to] if kind == "to" else exits[kind])

    def cycle(self) -> int:
        return len(self.timing[self.runtime["gaits"][self.gait]["loop"]])


def _travel(library: dict) -> dict:
    """Per clip and pose the body's (forward, right) metres."""
    side = library.get("travel_side_m", {})
    return {clip: [[forward, side.get(clip, [0.0] * len(metres))[pose]] for pose, forward in enumerate(metres)]
            for clip, metres in library["travel_m"].items()}


def _sheet(root: Path, clip: str, poses: int, size: list[int], out: Path) -> None:
    """One sheet per clip: a row per direction (DIRECTIONS order), a column per pose."""
    sheet = Image.new("RGBA", (size[0] * poses, size[1] * len(DIRECTIONS)))
    for row, direction in enumerate(DIRECTIONS):
        for pose in range(poses):
            sheet.paste(Image.open(root / clip / direction / f"frame_{pose:02d}.png"), (pose * size[0], row * size[1]))
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)


def _sections(library: dict, old: dict) -> list[dict]:
    runtime = library["runtime"]
    travel = library["travel_m"]
    sections = []
    for gait, entry in runtime["gaits"].items():
        speed = entry["speed_mps"]
        count = len(library["timing_ms"][entry["loop"]])
        cycle_m = sum(travel[entry["loop"]])
        cycles = max(LOOP_MIN_CYCLES, math.ceil(LOOP_MIN_M / cycle_m))
        looped = Sequence(library).start(gait)
        first = len(looped.frames)
        looped.loop(cycles * count)
        loop_ms = sum(frame[3] for frame in looped.frames[first:])
        rows = []
        if gait in old:
            rows.append({"kind": "old", "label": old[gait]["label"], "clip": old[gait]["clip"],
                         "speed": speed, "rate": old[gait]["rate"], "ms": loop_ms})
        rows.append({"kind": "new", "label": f"Neu · Schleife ({count} Posen, {count * 100} ms)", "frames": looped.frames[first:]})
        for strike, side in (("l", "linken"), ("r", "rechten")):
            walk = Sequence(library).rest().start(gait).loop(count, strike).leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"Neu · Start, Schleife, Stopp nach dem {side} Schritt", "frames": walk.frames})
        for kind, name in (("left", "links"), ("right", "rechts")):
            walk = Sequence(library).rest().start(gait).loop(count, "l").leave(kind).loop(count, "r").leave(kind)
            walk.loop(count, "l").leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"Neu · Kurve nach {name} (je 45°, erst auf dem linken, dann auf dem rechten Schritt)",
                         "frames": walk.frames})
        sections.append({"id": gait, "title": f"{gait} · {speed:g} m/s".replace(".", ","), "rows": rows})
    rows = []
    done = set()
    for gait, entry in runtime["gaits"].items():
        for other in next(iter(entry["exits"].values()))["to"]:
            if (other, gait) in done or gait not in next(iter(runtime["gaits"][other]["exits"].values()))["to"]:
                continue
            done.add((gait, other))
            walk = Sequence(library).rest().start(gait)
            walk.loop(walk.cycle(), "l").leave("to", other)
            walk.loop(walk.cycle(), "r").leave("to", gait)
            walk.loop(walk.cycle(), "l").leave("stop").rest(2 * REST_MS)
            rows.append({"kind": "new", "label": f"{gait} → {other} → {gait}", "frames": walk.frames})
    if rows:
        sections.append({"id": "changes", "title": "Gangwechsel", "rows": rows})
    turns = runtime.get("stand_turns", {})
    rows = []
    for kind, name in (("left", "links"), ("right", "rechts")):
        if kind in turns:
            turn = Sequence(library).rest()
            for _ in DIRECTIONS:
                turn.clip(turns[kind]).rest(REST_MS // 3)
            rows.append({"kind": "new", "label": f"Drehen im Stand nach {name} (8 × 45°)", "frames": turn.frames})
    if "hop" in turns:
        for octants in HOP_TURNS:
            turn = Sequence(library).rest().clip(turns["hop"], octants).rest().clip(turns["hop"], -octants).rest()
            rows.append({"kind": "new", "label": f"Hüpf-Drehung {octants * 45}° und zurück", "frames": turn.frames})
    if rows:
        sections.append({"id": "turns", "title": "Drehen im Stand", "rows": rows})
    return sections


class Stride:
    """A walk as PlayerStride plays it, written down pose by pose: [clip, pose, octants turned, ms, travel]
    (travel only where it differs from the pose's own: the pose a one-shot comes out of is shown until the
    body has covered the one-shot's lead)."""

    def __init__(self, motion: dict):
        self.motion = motion
        self.timing = motion["timing_ms"]
        self.runtime = motion["runtime"]
        self.frames: list[list] = []
        self.octants = 0
        self.gait = ""
        self.pose = 0

    def rest(self, ms: int = REST_MS) -> "Stride":
        self.frames.append([self.runtime["rest_clip"], 0, self.octants, ms, [0.0, 0.0]])
        return self

    def _lead(self, name: str) -> list[float]:
        return self.motion["lead_m"].get(name, [0.0, 0.0])

    def _own(self, name: str, pose: int) -> list[float]:
        side = self.motion.get("travel_side_m", {}).get(name)
        return [self.motion["travel_m"].get(name, [0.0] * (pose + 1))[pose], side[pose] if side else 0.0]

    def clip(self, name: str, hop: int = 0, with_lead: bool = False) -> "Stride":
        for pose, ms in enumerate(self.timing[name]):
            if hop and pose == self.runtime["stand_turns"]["hop_pose"]:
                self.octants += hop
            frame = [name, pose, self.octants, ms]
            if with_lead and pose == 0:
                frame.append([a + b for a, b in zip(self._own(name, 0), self._lead(name))])
            self.frames.append(frame)
        self.octants += self.runtime["turns"].get(name, 0)
        enters = self.runtime["enters"].get(name)
        self.gait, self.pose = (enters[0], enters[1]) if enters else ("", 0)
        return self

    def start(self, gait: str) -> "Stride":
        """Out of the stance: the start's first pose shows the body its lead ahead of where it stood (the
        figure answers the key at once; PlayerStride sets it there)."""
        name = self.runtime["gaits"][gait]["start"]
        if self.frames:
            self.frames[-1][4] = self._lead(name)
        return self.clip(name, with_lead=not self.frames)

    def _loop_frame(self, travel: list[float] | None = None) -> None:
        loop = self.runtime["gaits"][self.gait]["loop"]
        frame = [loop, self.pose, self.octants, self.timing[loop][self.pose]]
        self.frames.append(frame + [travel] if travel else frame)
        self.pose = (self.pose + 1) % len(self.timing[loop])

    def loop(self, poses: int, until: int | None = None) -> "Stride":
        """Walks on for at least `poses` poses, up to (not showing) the loop pose `until`."""
        shown = 0
        while shown < poses or (until is not None and self.pose != until):
            self._loop_frame()
            shown += 1
        return self

    def strike(self, foot: int) -> int:
        return self.runtime["gaits"][self.gait]["strikes"][foot]

    def leave(self, kind: str, to: str = "") -> "Stride":
        """Leaves the loop out of the pose reached ("stop", "left", "right" or "to" another gait): it is shown
        until the one-shot's lead is covered."""
        exits = self.runtime["gaits"][self.gait]["exits"][str(self.pose)]
        name = exits["to"][to] if kind == "to" else exits[kind]
        self._loop_frame(self._lead(name))
        return self.clip(name)

    def turn(self, octants: int) -> "Stride":
        """An octant out of the loop pose reached: its turn clip where a foot stands into the next pose, else
        the pose shows on and the next one in the new facing (no foot stands in both)."""
        if "left" in self.runtime["gaits"][self.gait]["exits"].get(str(self.pose), {}):
            return self.leave("left" if octants < 0 else "right")
        self._loop_frame()
        self.octants += octants
        return self

    def skid(self, char: dict, travel: float) -> "Stride":
        """The sprint's keyed stop: the body brakes over `travel` while its first pose is shown."""
        name = self.runtime["gaits"][self.gait]["skid"]
        for pose, ms in enumerate(char["animations"][name]["frame_durations_ms"]):
            self.frames.append([name, pose, self.octants, ms, [travel if pose == 0 else 0.0, 0.0]])
        self.gait = ""
        return self


def _character_sections(motion: dict, char: dict, old: dict, gain: float) -> list[dict]:
    runtime = motion["runtime"]
    sections = []
    for gait, entry in runtime["gaits"].items():
        count = len(motion["timing_ms"][entry["loop"]])
        cycle_m = sum(motion["travel_m"][entry["loop"]])
        cycles = max(LOOP_MIN_CYCLES, math.ceil(LOOP_MIN_M / cycle_m))
        looped = Stride(motion).start(gait)
        first = len(looped.frames)
        looped.loop(cycles * count)
        loop_ms = sum(frame[3] for frame in looped.frames[first:])
        rows = []
        if gait in old:
            rows.append({"kind": "old", "label": old[gait]["label"], "clip": old[gait]["clip"],
                         "speed": cycle_m / (count * 0.1), "rate": old[gait]["rate"], "ms": loop_ms})
        rows.append({"kind": "new", "label": f"Neu · Schleife ({count} Posen)", "frames": looped.frames[first:]})
        if "skid" in entry:
            walk = Stride(motion).rest().start(gait).loop(count, entry["strikes"][1])
            walk.skid(char, entry["speed_mps"] ** 2 / (2.0 * PLAYER_DECELERATION) / gain).rest(2 * REST_MS)
            rows.append({"kind": "new", "label": "Start, Schleife, dann der abgenommene Bremsrutscher (unverändert)",
                         "frames": walk.frames})
        else:
            for pose in range(count):
                walk = Stride(motion).rest().start(gait).loop(count, pose).leave("stop").rest(2 * REST_MS)
                rows.append({"kind": "new", "label": f"Start, Schleife, Stopp aus Pose {pose}", "frames": walk.frames})
        for octants, name in ((-1, "links"), (1, "rechts")):
            # a full circle in octants, each turn out of the next pose the walk reaches
            walk = Stride(motion).rest().start(gait).loop(count)
            for _ in DIRECTIONS:
                walk.turn(octants).loop(1)
            walk.loop(count, entry["strikes"][0]).rest(2 * REST_MS) if "skid" in entry else walk.loop(1).leave("stop")
            rows.append({"kind": "new", "label": f"8 × 45° nach {name}, jede Wende aus der nächsten Pose",
                         "frames": walk.frames})
        sections.append({"id": gait, "title": f"{gait} · {entry['speed_mps']:g} m/s".replace(".", ","), "rows": rows})
    rows = []
    for a, entry in runtime["gaits"].items():
        for b in entry["exits"][str(entry["strikes"][0])].get("to", {}):
            walk = Stride(motion).rest().start(a)
            walk.loop(len(motion["timing_ms"][a]), entry["strikes"][0]).leave("to", b)
            other = runtime["gaits"][b]
            walk.loop(len(motion["timing_ms"][b]), other["strikes"][0]).leave("to", a)
            walk.loop(len(motion["timing_ms"][a]))
            rows.append({"kind": "new", "label": f"{a} → {b} → {a} (je ein Wechsel-Clip auf dem Auftritt)",
                         "frames": walk.frames})
    sections.append({"id": "changes", "title": "Gangwechsel", "rows": rows})
    turns = runtime["stand_turns"]
    rows = []
    for kind, name in (("left", "links"), ("right", "rechts")):
        turn = Stride(motion).rest()
        for _ in DIRECTIONS:
            turn.clip(turns[kind]).rest(REST_MS // 3)
        rows.append({"kind": "new", "label": f"Schrittdrehung nach {name} (8 × 45°, je zwei Posen)", "frames": turn.frames})
    for octants in HOP_TURNS:
        turn = Stride(motion).rest().clip(turns["hop"], octants).rest().clip(turns["hop"], -octants).rest()
        rows.append({"kind": "new", "label": f"Wendehüpfer {octants * 45}° und zurück", "frames": turn.frames})
    sections.append({"id": "turns", "title": "Drehen im Stand", "rows": rows})
    return sections


def _row_drift(frames: list[list], motion: dict) -> float:
    """The farthest a foot that stands in two frames in a row moves on the ground as the page plays them
    (stride metres): what a row may show of a slide."""
    planted = motion["runtime"]["foot_planted_m"]
    rest = {motion["runtime"]["rest_clip"]: [motion["runtime"]["rest_feet_m"]]}
    at, before, worst = (0.0, 0.0), None, 0.0
    for clip, pose, octants, _ms, *override in frames:
        a = math.radians(ANGLES[DIRECTIONS[octants % len(DIRECTIONS)]])
        ahead, right = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        place = lambda forward, side: (at[0] + ahead[0] * forward + right[0] * side, at[1] + ahead[1] * forward + right[1] * side)
        poses = motion["feet_m"].get(clip) or rest.get(clip)
        now = [(place(foot[1], -foot[0]), abs(foot[2]) <= planted) for foot in poses[min(pose, len(poses) - 1)]] if poses else None
        if now and before:
            worst = max([worst, *(math.dist(a_[0], b_[0]) for a_, b_ in zip(before, now) if a_[1] and b_[1])])
        before = now
        side = motion.get("travel_side_m", {}).get(clip)
        travel = override[0] if override else [motion["travel_m"].get(clip, [0.0] * (pose + 1))[pose], side[pose] if side else 0.0]
        at = place(travel[0], travel[1])
    return worst


def build_character(character: str, version: str | None, root: Path) -> Path:
    """The page of a player character: its planned gaits (motion.json) played the way PlayerStride does, at
    the planned beat: out of the stance into a gait, a stop out of every loop pose, a curve on either
    strike, the gait changes on a strike, the turns on the spot. Before the approval the clips of the
    version before run beside it as the game played them (character.json "gait_review": {"old_version",
    "old": {role: {"clip", "rate", "label"}}})."""
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    version = version or max((p.name for p in root.iterdir() if (p / "motion.json").exists()),
                             key=lambda name: int(name.lstrip("v")))
    motion = json.loads((root / version / "motion.json").read_text())
    out = OUT / character
    review = char.get("gait_review", {})
    old_root = root / review.get("old_version", "") / "animations"
    old_rows = review.get("old", {}) if review.get("old_version") and old_root.exists() else {}
    elevation = math.radians(motion["camera_elevation_deg"])
    # the stride metres of a world metre on a diagonal (GaitMotion.gain): the beat the gaits are planned for
    gain = math.hypot(math.sqrt(0.5), math.sqrt(0.5) * math.sin(elevation) * math.sqrt(3.0))
    sections = _character_sections(motion, char, old_rows, gain)
    slides = {f"{section['id']}: {row['label']}": drift for section in sections for row in section["rows"]
              if row["kind"] == "new" and (drift := _row_drift(row["frames"], motion)) > ROW_DRIFT_M}
    if slides:
        raise SystemExit("a planted foot slides in these rows:\n" + "\n".join(f"  {name}: {drift * 1000:.0f} mm"
                                                                                 for name, drift in slides.items()))
    size = motion["frame_size"]
    clips = {frame[0] for section in sections for row in section["rows"] for frame in row.get("frames", [])}
    for clip in sorted(clips):
        count = len(list((root / version / "animations" / clip / DIRECTIONS[0]).glob("frame_*.png")))
        _sheet(root / version / "animations", clip, count, size, out / "new" / f"{clip}.png")
    old = {}
    if old_rows:
        timing = {row["clip"]: char["gait_review"]["old_timing_ms"][row["clip"]] for row in old_rows.values()}
        old = {"version": review["old_version"], "pivot": {d: motion["pivot"] for d in DIRECTIONS}, "timing": timing}
        for clip, durations in timing.items():
            _sheet(old_root, clip, len(durations), size, out / "old" / f"{clip}.png")
    data = {"title": f"{character.capitalize()} · Fortbewegung", "version": version,
            "frame": size, "pixel_size": motion["pixel_size"], "elevation": motion["camera_elevation_deg"],
            "directions": DIRECTIONS, "angles": [ANGLES[d] for d in DIRECTIONS],
            "pivot": motion["pivot"], "anchor": motion["ground_anchor"],
            "planted": motion["runtime"]["foot_planted_m"],
            "travel": {clip: metres for clip, metres in _travel(motion).items() if clip in clips},
            "feet": {clip: feet for clip, feet in motion["feet_m"].items() if clip in clips},
            "height": {}, "old": old, "sections": sections}
    page = out / "index.html"
    page.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", data["title"]))
    return page


def build(character: str, version: str | None) -> Path:
    characters = REPO / "game" / "assets" / "runtime" / "characters" / character
    if characters.exists():
        return build_character(character, version, characters)
    char = json.loads((TOOLS / "characters" / character / "character.json").read_text())
    creatures = REPO / "game" / "assets" / "runtime" / "creatures" / character
    version = version or max((p.name for p in creatures.iterdir() if (p / "library.json").exists()),
                             key=lambda name: int(name.lstrip("v")))
    library = json.loads((creatures / version / "library.json").read_text())
    if "feet_m" not in library or "gaits" not in library.get("runtime", {}):
        raise SystemExit(f"{character} {version} has no planned locomotion (library.json feet_m, runtime.gaits)")
    out = OUT / character
    review = char.get("gait_review", {})
    old_root = creatures / review.get("old_version", "")
    old_rows = review.get("old", {}) if review.get("old_version") and old_root.exists() else {}
    sections = _sections(library, old_rows)
    size = library["frame_size"]
    clips = {frame[0] for section in sections for row in section["rows"] for frame in row.get("frames", [])}
    for clip in sorted(clips):
        _sheet(creatures / version, clip, len(library["timing_ms"][clip]), size, out / "new" / f"{clip}.png")
    old = {}
    if old_rows:
        old_library = json.loads((old_root / "library.json").read_text())
        old_pivots = old_library.get("pivot_by_direction", {d: old_library["pivot"] for d in DIRECTIONS})
        old = {"version": review["old_version"], "pivot": old_pivots, "timing": old_library["timing_ms"]}
        for clip in sorted({row["clip"] for row in old_rows.values()}):
            _sheet(old_root, clip, len(old_library["timing_ms"][clip]), old_library["frame_size"], out / "old" / f"{clip}.png")
    data = {"title": f"{char.get('compare', {}).get('title', character.capitalize())} · Fortbewegung", "version": version,
            "frame": size, "pixel_size": library["pixel_size"], "elevation": library["camera_elevation_deg"],
            "directions": DIRECTIONS, "angles": [ANGLES[d] for d in DIRECTIONS],
            "pivot": library["pivot"], "anchor": library["ground_anchor"],
            "planted": library["runtime"].get("foot_planted_m", PLANTED_M),
            "travel": {clip: metres for clip, metres in _travel(library).items() if clip in clips},
            "feet": {clip: feet for clip, feet in library["feet_m"].items() if clip in clips},
            "height": {clip: px for clip, px in library.get("height_px", {}).items() if clip in clips},
            "old": old, "sections": sections}
    page = out / "index.html"
    page.write_text(PAGE.replace("__DATA__", json.dumps(data)).replace("__TITLE__", data["title"]))
    return page


PAGE = r"""<!doctype html><html lang="de"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>__TITLE__</title>
<style>
:root{--bg:#1d241d;--panel:#273027;--text:#e4e8df;--muted:#9aa596;--accent:#c9f06b}
body{margin:0;background:var(--bg);color:var(--text);font:13px/1.4 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:var(--panel);padding:8px 12px;display:flex;flex-wrap:wrap;gap:6px 14px;align-items:center;border-bottom:1px solid #394439}
header h1{font-size:14px;margin:0 6px 0 0}
.grp{display:flex;gap:4px;align-items:center;flex-wrap:wrap}
label{color:var(--muted)} select,button{background:#1a201a;color:var(--text);border:1px solid #465246;border-radius:6px;padding:3px 7px;font:inherit}
button{cursor:pointer} button.on{border-color:var(--accent);color:var(--accent)}
section{margin:10px;background:var(--panel);border-radius:10px;padding:8px 10px}
section h2{font-size:14px;margin:0 0 4px} section h3{font-size:12px;margin:8px 0 3px;color:var(--muted);font-weight:600}
.note{margin:10px;color:var(--muted);max-width:980px}
.row{display:flex;flex-wrap:wrap;gap:6px}
figure{margin:0} figcaption{color:var(--muted);font-size:11px;text-align:center}
canvas{display:block;image-rendering:pixelated;border-radius:6px}
</style></head><body>
<header>
 <h1>__TITLE__</h1>
 <span class="grp"><label>Abschnitt</label><select id="section"><option value="">alle</option></select></span>
 <span class="grp"><label>Richtung</label><select id="dir"><option value="">alle 8</option></select></span>
 <span class="grp"><button id="play" class="on">Pause</button><button id="step">Pose +1</button>
  <label>Tempo</label><select id="speed"><option value="1">1×</option><option value="0.5">½×</option><option value="0.25">¼×</option></select></span>
 <span class="grp"><label>Zoom</label><select id="zoom"><option value="1">1 (Originalgröße)</option><option value="2" selected>2</option><option value="3">3</option><option value="4">4</option></select></span>
 <span class="grp"><button id="prints" class="on" title="Wo ein Fuß laut Bewegungsdaten auf dem Boden steht">Fußpunkte</button>
  <button id="place" title="Ohne Weg: die Pose auf der Stelle">auf der Stelle</button></span>
</header>
<p class="note">Jede Zeile spielt denselben Ablauf in allen acht Richtungen, im 100-ms-Takt wie im Spiel. Der Körper rückt mit jeder Pose um ihren exportierten Weg vor; die hellen Punkte markieren, wo ein Fuß laut Bewegungsdaten steht. Bleibt der Fuß im Bild auf seinem Punkt, rutscht er nicht. Das helle Raster liegt alle 25 cm fest auf dem Boden.</p>
<div id="rows"></div>
<script>
const D=__DATA__;
const $=id=>document.getElementById(id);
const SIN=Math.sin(D.elevation*Math.PI/180),PX=D.pixel_size,[FW,FH]=D.frame;
const GRID_M=0.25,MARGIN=8,RETRY_MS=400,RETRIES=20;
// The sprite's ground line in a cell: the lowest pivot row shown (the old look has one per direction).
const PIVOT_Y=Math.max(D.pivot[1],...Object.values((D.old||{}).pivot||{}).map(p=>p[1]));
const imgs={};
// A sheet the small review server dropped under the page's burst of requests is asked for again.
function img(src){if(!imgs[src]){const i=new Image();i.onload=()=>draw(true);let left=RETRIES;i.onerror=()=>{if(left-->0)setTimeout(()=>{i.src=src+"?retry="+Date.now()},RETRY_MS)};i.src=src;imgs[src]=i}return imgs[src]}
for(const s of D.sections){const o=document.createElement("option");o.value=s.id;o.textContent=s.title;$("section").append(o)}
D.directions.forEach((d,i)=>{const o=document.createElement("option");o.value=i;o.textContent=d;$("dir").append(o)});
// A point `right` m beside and `forward` m ahead of the figure, facing octant `f`, in sprite pixels (GaitMotion.ground_offset).
function ground(f,right,forward){const a=D.angles[f]*Math.PI/180,x=Math.cos(a),y=Math.sin(a);
 return[(x*forward-y*right)/PX,(y*forward+x*right)*SIN/PX]}
const mod=(a,n)=>((a%n)+n)%n;
// The path of a row in direction `b`: per frame the body's place and facing, the prints of its planted feet, the end.
function path(row,b){
 if(row.kind==="old"){const e=ground(b,0,row.speed*row.ms/1000);return{at:[[0,0]],face:[b],prints:[],end:e,ms:row.ms}}
 let p=[0,0],ms=0;const at=[],face=[],prints=new Map();
 for(const fr of row.frames){const [clip,pose,oct]=fr,f=mod(b+oct,8);at.push(p);face.push(f);
  for(const [left,forward,up] of (D.feet[clip]||[])[pose]||[]){if(Math.abs(up)>D.planted)continue;
   // feet_m is measured from the ground centre (anchor row), the sprite stands on its pivot row
   const g=ground(f,-left,forward),q=[Math.round(p[0]+g[0]),Math.round(p[1]+g[1]-(D.pivot[1]-D.anchor[1]))];prints.set(q.join(","),q)}
  const t=fr[4]||(D.travel[clip]||[])[pose]||[0,0],g=ground(f,t[1],t[0]);p=[p[0]+g[0],p[1]+g[1]]}
 for(const frame of row.frames)ms+=frame[3];
 return{at,face,prints:[...prints.values()],end:p,ms}}
let cells=[],playing=true,clock=0,last=performance.now(),prints=true,inPlace=false;
$("prints").onclick=()=>{prints=!prints;$("prints").classList.toggle("on",prints);draw(true)};
$("place").onclick=()=>{inPlace=!inPlace;$("place").classList.toggle("on",inPlace);build()};
$("play").onclick=()=>{playing=!playing;$("play").textContent=playing?"Pause":"Play";$("play").classList.toggle("on",playing)};
$("step").onclick=()=>{clock=(Math.floor(clock/100)+1)*100;draw(true)};
for(const id of ["section","dir","zoom"])$(id).onchange=build;
function build(){
 $("rows").replaceChildren();cells=[];
 const only=$("section").value,dsel=$("dir").value,dirs=dsel===""?D.directions.map((_,i)=>i):[+dsel];
 // South first, like the other review pages.
 const order=dirs.slice().sort((a,b)=>mod(4-a,8)-mod(4-b,8));
 for(const s of D.sections){if(only&&s.id!==only)continue;
  const sec=document.createElement("section"),title=document.createElement("h2");title.textContent=s.title;sec.append(title);$("rows").append(sec);
  for(const row of s.rows){
   const paths=order.map(b=>path(row,b));
   const h=document.createElement("h3");h.textContent=row.label;sec.append(h);
   const line=document.createElement("div");line.className="row";sec.append(line);
   order.forEach((b,i)=>{const f=document.createElement("figure"),c=document.createElement("canvas");f.append(c);
    const cap=document.createElement("figcaption");cap.textContent=D.directions[b];f.append(cap);line.append(f);
    // The cell covers the ground this direction walks over, plus the sprite round its pivot.
    const p=paths[i],spots=inPlace?[[0,0]]:p.at.concat([p.end]),xs=spots.map(q=>q[0]),ys=spots.map(q=>q[1]);
    const x0=Math.floor(Math.min(...xs)),y0=Math.floor(Math.min(...ys));
    const size=[Math.ceil(Math.max(...xs))-x0+FW+2*MARGIN,Math.ceil(Math.max(...ys))-y0+FH+2*MARGIN];
    const origin=[MARGIN+FW/2-x0,MARGIN+PIVOT_Y-y0];
    cells.push({c,row,b,p,size,origin,key:""})})}}
 draw(true)}
function state(k){
 const row=k.row,t=clock%k.p.ms;
 if(row.kind==="old"){const n=D.old.timing[row.clip].length,cycle=D.old.timing[row.clip].reduce((a,b)=>a+b,0)/row.rate;
  const pose=Math.floor(mod(clock,cycle)/cycle*n),g=ground(k.b,0,row.speed*t/1000);
  return{src:"old/"+row.clip+".png",pose,face:k.b,at:g,pivot:D.old.pivot[D.directions[k.b]],up:0}}
 let i=0,left=t;while(left>=row.frames[i][3]){left-=row.frames[i][3];i++}
 const [clip,pose]=row.frames[i];
 return{src:"new/"+clip+".png",pose,face:k.p.face[i],at:k.p.at[i],pivot:D.pivot,up:(D.height[clip]||[])[pose]||0}}
function draw(force){
 const z=+$("zoom").value;
 for(const k of cells){const s=state(k),at=inPlace?[0,0]:[Math.round(s.at[0]),Math.round(s.at[1])];
  const key=[s.src,s.pose,s.face,at,z,prints].join("|");if(!force&&key===k.key)continue;k.key=key;
  const c=k.c,[w,h]=k.size,[ox,oy]=k.origin;c.width=w*z;c.height=h*z;
  const x=c.getContext("2d");x.imageSmoothingEnabled=false;x.fillStyle="#586c58";x.fillRect(0,0,c.width,c.height);
  if(!inPlace){x.fillStyle="rgba(255,255,255,.16)";const gx=GRID_M/PX,gy=GRID_M*SIN/PX;
   for(let yy=mod(oy,gy)-gy;yy<h;yy+=gy)for(let xx=mod(ox,gx)-gx;xx<w;xx+=gx)x.fillRect(Math.round(xx)*z,Math.round(yy)*z,z,z)}
  const i=img(s.src);if(i.complete&&i.naturalWidth)x.drawImage(i,s.pose*FW,s.face*FH,FW,FH,(ox+at[0]-s.pivot[0])*z,(oy+at[1]-s.pivot[1]-s.up)*z,FW*z,FH*z);
  // over the sprite: a foot standing on its print must still show it
  if(prints&&!inPlace){x.fillStyle="rgba(255,236,150,.9)";for(const q of k.p.prints)x.fillRect((ox+q[0])*z,(oy+q[1])*z,z,z)}}}
function tick(t){const dt=t-last;last=t;if(playing){clock+=dt*(+$("speed").value);draw()}requestAnimationFrame(tick)}
build();requestAnimationFrame(tick);
</script></body></html>"""


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("character")
    parser.add_argument("--version", help="runtime version (default: the newest)")
    args = parser.parse_args()
    print(build(args.character, args.version))


if __name__ == "__main__":
    main()
