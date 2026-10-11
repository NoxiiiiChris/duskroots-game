#!/usr/bin/env python3
"""Repair the tone slot masters by hand, as a new version.

Reads the masters of one version, clears single stray pixels, sorts the
outline anew and then applies the edits written down per icon in
repairs/VERSION.json; the result is masters/VERSION. The hand's work is data,
so a version can be rebuilt and read. A version the user approved carries the
file APPROVED and is never written again: a later change is the next version
(Documentation/plan/ability-icons.md §7).

repairs/VERSION.json:
    {"from": "v0", "icons": {"<id>": {"keep": [[x, y], ...], "edits": [EDIT, ...]}}}
An icon without an entry is only cleared of strays. `keep` protects single
pixels the picture needs. An EDIT is one of
    ["set", SLOT, [x, y], ...]          single pixels
    ["line", SLOT, x0, y0, x1, y1]      a straight run of pixels
    ["rect", SLOT, x0, y0, x1, y1]      a filled box, corners included
    ["fill", SLOT, x, y]                the patch of one slot around a pixel

Usage:
    python3 tools/ability_icons/repair.py VERSION [--only ID,ID]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from tone_slots import MASTERS, NEIGHBOURS, OWN, SLOTS, family, load_icons, load_master, load_ramps, mark_outline, master_of

ROOT = Path(__file__).resolve().parent
REPAIRS = ROOT / "repairs"
APPROVED = "APPROVED"       # marker file of a version the user approved
AROUND = NEIGHBOURS + ((1, 1), (1, -1), (-1, 1), (-1, -1))
# A stray: no pixel around it shares its slot, and this many of the eight share another one.
STRAY_FIELD = 6

Slots = list[list[int]]


def clear_strays(slots: Slots, keep: set[tuple[int, int]]) -> int:
    """Give every stray pixel the slot of the field it lies in; the count of them."""
    size = len(slots)
    found: list[tuple[int, int, int]] = []
    for y in range(size):
        for x in range(size):
            if (x, y) in keep: continue
            around = [slots[y + dy][x + dx] for dx, dy in AROUND if 0 <= x + dx < size and 0 <= y + dy < size]
            field = max(set(around), key=around.count)
            if slots[y][x] not in around and around.count(field) >= STRAY_FIELD * len(around) / len(AROUND):
                found.append((x, y, field))
    for x, y, field in found: slots[y][x] = field
    return len(found)


def slot_named(name: str) -> int:
    if name not in SLOTS:
        raise SystemExit(f"unknown slot {name!r}")
    return SLOTS.index(name)


def apply_edit(slots: Slots, edit: list) -> None:
    kind, slot = edit[0], slot_named(edit[1])
    if kind == "set":
        for x, y in edit[2:]: slots[y][x] = slot
    elif kind == "line":
        x0, y0, x1, y1 = edit[2:]
        steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        for step in range(steps + 1):
            slots[round(y0 + (y1 - y0) * step / steps)][round(x0 + (x1 - x0) * step / steps)] = slot
    elif kind == "rect":
        x0, y0, x1, y1 = edit[2:]
        for y in range(min(y0, y1), max(y0, y1) + 1):
            for x in range(min(x0, x1), max(x0, x1) + 1): slots[y][x] = slot
    elif kind == "fill":
        x, y = edit[2:]
        old, reach = slots[y][x], [(x, y)]
        if old == slot: return
        while reach:
            x, y = reach.pop()
            if not (0 <= x < len(slots) and 0 <= y < len(slots)) or slots[y][x] != old: continue
            slots[y][x] = slot
            reach += [(x + dx, y + dy) for dx, dy in NEIGHBOURS]
    else:
        raise SystemExit(f"unknown edit {kind!r}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("version", help="the version to write, with its repairs/VERSION.json")
    parser.add_argument("--only", default="", help="comma-separated icon ids; all without it")
    args = parser.parse_args()

    target = MASTERS / args.version
    if (target / APPROVED).exists():
        raise SystemExit(f"{target} is approved: write the next version instead")
    repairs = json.loads((REPAIRS / f"{args.version}.json").read_text())
    icons, ramps = load_icons(), load_ramps()
    known = {icon["id"] for icon in icons["icons"]}
    if set(repairs["icons"]) - known:
        raise SystemExit(f"repairs for unknown icons: {sorted(set(repairs['icons']) - known)}")
    only = set(filter(None, args.only.split(",")))
    target.mkdir(parents=True, exist_ok=True)
    for icon in icons["icons"]:
        if only and icon["id"] not in only: continue
        master = load_master(MASTERS / repairs["from"] / f"{icon['id']}.png", icons["art"])
        pixels = master.load()
        slots = [[pixels[x, y] for x in range(master.width)] for y in range(master.height)]
        repair = repairs["icons"].get(icon["id"], {})
        strays = clear_strays(slots, {(x, y) for x, y in repair.get("keep", [])})
        if icon["colour"] == OWN:
            # A picture in its own colours has no slots: only its strays are cleared.
            own = master.getpalette()
            master_of(slots, [tuple(own[k * 3:k * 3 + 3]) for k in range(len(own) // 3)]).save(target / f"{icon['id']}.png")
            print(f"{icon['id']}: {strays} strays cleared (own colours)")
            continue
        mark_outline(slots)
        for edit in repair.get("edits", []): apply_edit(slots, edit)
        master_of(slots, ramps[family(icon)]).save(target / f"{icon['id']}.png")
        print(f"{icon['id']}: {strays} strays cleared, {len(repair.get('edits', []))} edits")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
