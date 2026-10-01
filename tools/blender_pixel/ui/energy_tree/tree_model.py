"""Energy tree data for the mockups: tree.json expanded into nodes, their states and wheel geometry.

The wheel: the element core in the middle, one 60° sector per verb branch,
rings as tiers, a seam node on every border between two branches. A node's
state follows the root-growth rule: taken, open (a root reaches it: any of
its parents is taken; a seam needs all of them) or dormant.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "dusk_codex"))   # the codex page kit, for every tree module

TREE = json.loads((HERE / "tree.json").read_text())
BRANCHES = TREE["branches"]
SECTOR = 360 / len(BRANCHES)
PROGRESS = TREE["progress"]
CORE = "core"
TAKEN, OPEN, DORMANT = "taken", "open", "dormant"


def _nodes() -> dict:
    """Every node by id: the example branch repeated per branch, then one seam per border
    (grown from the two nodes nearest to that border on the ring below it)."""
    out = {}
    for bi, branch in enumerate(BRANCHES):
        for n in TREE["branch_nodes"]:
            nid = f"{branch['id']}.{n['id']}"
            out[nid] = {**n, "id": nid, "branch": bi, "kind": n.get("kind", "node"), "angle": bi * SECTOR + n["angle"],
                        "from": [p if p == CORE else f"{branch['id']}.{p}" for p in n["from"]]}
    inner = [n for n in TREE["branch_nodes"] if n["ring"] == int(TREE["seam_ring"])]
    last, first = max(inner, key=lambda n: n["angle"]), min(inner, key=lambda n: n["angle"])
    for bi, branch in enumerate(BRANCHES):
        ni = (bi + 1) % len(BRANCHES)
        key = f"{branch['id']}|{BRANCHES[ni]['id']}"
        out[f"seam.{key}"] = {"id": f"seam.{key}", "kind": "seam", "ring": TREE["seam_ring"], "icon": "seam",
                              "angle": bi * SECTOR + SECTOR / 2, "branches": (bi, ni), "ranks": TREE["seam_ranks"],
                              "from": [f"{branch['id']}.{last['id']}", f"{BRANCHES[ni]['id']}.{first['id']}"],
                              "name": TREE["seam_names"].get(key)}
    return out


NODES = _nodes()


def rank(nid: str) -> int:
    """Points in a node; the core always counts as grown (roots start there)."""
    return 1 if nid == CORE else PROGRESS["taken"].get(nid, 0)


def grown(node: dict, parent: str) -> bool:
    """A root runs between two taken nodes."""
    return bool(rank(parent) and rank(node["id"]))


def state(node: dict) -> str:
    if rank(node["id"]):
        return TAKEN
    reached = [bool(rank(p)) for p in node["from"]]
    return OPEN if (all(reached) if node["kind"] == "seam" else any(reached)) else DORMANT


def lens_branches() -> list[int | None]:
    """The branch every lens of the rotating ring points at (None: an empty socket)."""
    return [None if lens is None else (lens + PROGRESS["ring_turn"]) % len(BRANCHES) for lens in TREE["ring_lenses"]]


def polar(centre: tuple, r: float, angle: float) -> tuple[int, int]:
    """Angle in degrees, clockwise from straight up."""
    a = math.radians(angle)
    return round(centre[0] + r * math.sin(a)), round(centre[1] - r * math.cos(a))


def ring_radius(radii: list, ring: float) -> float:
    """radii[k] is ring k + 1; a fractional ring lies between two rings."""
    low = int(ring)
    return radii[low - 1] + (radii[min(low, len(radii) - 1)] - radii[low - 1]) * (ring - low)
