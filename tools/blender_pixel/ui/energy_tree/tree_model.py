"""Energy tree data: tree.json and branches/<id>.json loaded, checked and flattened.

The wheel: the element core in the middle, one sector per verb branch, rings
as tiers, a seam node on every border between two neighbouring branches. A
node's id is "<branch>.<node>", a seam's "seam.<a>|<b>". Every reader-facing
text needs every book language (the Dämmerkodex rule, alpha-plan §15.2); a
missing text, an unknown parent or a duplicate id stops the build with the
node named.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "dusk_codex"))   # the codex kit, for every tree module
from codex_data import LANGUAGES  # noqa: E402
from codex_pages import CELESTIAL  # noqa: E402
from page_kit import ELEMENTS  # noqa: E402

TREE = json.loads((HERE / "tree.json").read_text())
CORE = "core"
KINDS = ("node", "keystone")
BASE_ELEMENTS = [e for e in ELEMENTS if e not in CELESTIAL]   # the terrestrial forces: a branch has an imprint for each
MAX_CORE_RANK = 6          # the core's rank is shown as a Roman numeral I..VI


def _localized(value, where: str) -> dict:
    if not isinstance(value, dict) or any(not value.get(lang) for lang in LANGUAGES):
        raise ValueError(f"{where}: needs a text in every language {LANGUAGES}")
    return value


def branches() -> list[dict]:
    """The branches in wheel order, each with its glyph, imprints and nodes."""
    out = []
    for path in sorted((HERE / "branches").glob("*.json")):
        branch = {**json.loads(path.read_text()), "id": path.stem}
        _localized(branch["name"], path.name)
        for element in BASE_ELEMENTS:
            _localized(branch["imprint"].get(element), f"{path.name} imprint {element}")
        out.append(branch)
    out.sort(key=lambda b: b["order"])
    if [b["order"] for b in out] != list(range(len(out))):
        raise ValueError("branches: 'order' must count 0, 1, 2, … without gaps")
    return out


def nodes(tree_branches: list[dict]) -> dict:
    """Every node by id, branch nodes first, then one seam per listed border."""
    out, sector = {}, 360 / len(tree_branches)
    index = {b["id"]: k for k, b in enumerate(tree_branches)}
    for bi, branch in enumerate(tree_branches):
        local = {n["id"] for n in branch["nodes"]}
        for n in branch["nodes"]:
            nid = f"{branch['id']}.{n['id']}"
            if nid in out or n.get("kind", "node") not in KINDS or not 1 <= n["ring"] <= TREE["rings"]:
                raise ValueError(f"{nid}: duplicate id, unknown kind or ring outside 1..{TREE['rings']}")
            if not n["from"] or any(p != CORE and p not in local for p in n["from"]):
                raise ValueError(f"{nid}: 'from' must name the core or nodes of its own branch")
            if not isinstance(n["ring"], int) or not isinstance(n["ranks"], int) or n["ranks"] < 1:
                raise ValueError(f"{nid}: 'ring' and 'ranks' must be whole numbers, ranks at least 1")
            out[nid] = {"id": nid, "branch": bi, "kind": n.get("kind", "node"), "ring": n["ring"], "ranks": n["ranks"],
                        "angle": bi * sector + n["angle"], "local": n["angle"],
                        "from": [p if p == CORE else f"{branch['id']}.{p}" for p in n["from"]],
                        "name": _localized(n["name"], nid), "base": _localized(n["base"], nid)}
    below = math.ceil(TREE["seam_ring"]) - 1   # a seam grows from the ring below it
    for seam in TREE["seams"]:
        nid = "seam." + "|".join(seam["between"])
        if nid in out or any(k not in index for k in seam["between"]):
            raise ValueError(f"{nid}: listed twice or names an unknown branch")
        a, b = (index[k] for k in seam["between"])
        if (a + 1) % len(tree_branches) != b:
            raise ValueError(f"{nid}: the branches must be neighbours in wheel order")
        parents = []
        for k, nearest in ((a, max), (b, min)):   # in each branch the node nearest to the shared border
            ring = [n for n in tree_branches[k]["nodes"] if n["ring"] == below]
            if not ring:
                raise ValueError(f"{nid}: branch {tree_branches[k]['id']} has no node on ring {below} to grow from")
            parents.append(f"{tree_branches[k]['id']}.{nearest(ring, key=lambda n: n['angle'])['id']}")
        out[nid] = {"id": nid, "branches": [a, b], "kind": "seam", "ring": TREE["seam_ring"], "ranks": TREE["seam_ranks"],
                    "angle": a * sector + sector / 2, "from": parents,
                    "name": _localized(seam["name"], nid), "base": _localized(seam["base"], nid)}
    return out


def export() -> dict:
    """The tree as the view reads it (and the game later): branches, nodes, ring, strings, starting progress."""
    tree_branches = branches()
    all_nodes = nodes(tree_branches)
    progress, steps = TREE["progress"], range(len(tree_branches))
    wrong = [nid for nid, rank in progress["taken"].items() if nid not in all_nodes or not 1 <= rank <= all_nodes[nid]["ranks"]]
    if wrong:
        raise ValueError(f"progress.taken: unknown node or rank outside 1..ranks: {sorted(wrong)}")
    if progress["free_points"] < 0 or not 1 <= progress["core_rank"] <= MAX_CORE_RANK or set(progress["bonds_open"]) - set(ELEMENTS):
        raise ValueError(f"progress: free_points below 0, core_rank outside 1..{MAX_CORE_RANK} or an unknown element in bonds_open")
    if any(lens is not None and lens not in steps for lens in TREE["ring_lenses"]) or TREE["ring_lens_gap"] not in steps:
        raise ValueError(f"ring_lenses / ring_lens_gap: seats must be branch steps 0..{len(tree_branches) - 1} (or null)")
    for key, value in TREE["strings"].items():
        _localized(value, f"strings.{key}")
    return {"title": _localized(TREE["title"], "title"), "rings": TREE["rings"],
            "branches": [{k: b[k] for k in ("name", "glyph", "imprint")} for b in tree_branches],
            "nodes": all_nodes, "lenses": TREE["ring_lenses"], "lensGap": TREE["ring_lens_gap"],
            "strings": TREE["strings"], "progress": {k: v for k, v in TREE["progress"].items() if not k.startswith("_")}}
