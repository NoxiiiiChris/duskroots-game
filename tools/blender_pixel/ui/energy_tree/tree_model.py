"""Riftweave data: tree.json, branches/<id>.json and spells/<id>.json loaded, checked and flattened.

The wheel: the element core in the middle, one sector per verb branch, rings
as tiers (opened by deeds), a seam node on every border between two
neighbouring branches. A node's id is "<branch>.<node>", a seam's
"seam.<a>|<b>"; a node has named stages (one point each), a hint shown while
no root reaches it, a knowledge line, and a keystone or seam may unlock a
spell. Spells are entries of their own (form of casting, role, source,
levels, sockets, combos). Every reader-facing text needs every book language
and only characters of the codex pixel font (the Dämmerkodex rule, alpha-plan
§15.2); a missing text, an unknown reference or a duplicate id stops the
build with the entry named.
"""
from __future__ import annotations

import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "dusk_codex"))   # the codex kit, for every tree module
import pixelfont  # noqa: E402
from codex_data import LANGUAGES  # noqa: E402
from codex_pages import CELESTIAL  # noqa: E402
from page_kit import ELEMENTS  # noqa: E402

TREE = json.loads((HERE / "tree.json").read_text())
CORE = "core"
KINDS = ("node", "keystone")
BASE_ELEMENTS = [e for e in ELEMENTS if e not in CELESTIAL]   # the terrestrial forces: a branch has an imprint for each
SPELL_TEXTS = ("levels", "imprint", "socket", "fusion", "companion", "combo", "chain")   # optional parts of a spell
SPELL_SOURCES = ("node", "element", "find")
SPELL_NODE_KINDS = ("keystone", "seam")   # the nodes that may unlock a spell
MAX_SPELL_LEVEL = len(TREE["spell_levels"]) + 1
STAGE_TEXT_MAX = 100       # characters: a stage's text has to fit the detail page under the stage rows
SPELL_FIELD = re.compile(r"\{(\w+)(?:\|([^|{}]*)\|([^|{}]*))?\}")   # a spell's number in its texts: {key} or {key|one|many} (SpellText)


def _localized(value, where: str, fields: bool = False, numbers: bool = False) -> dict:
    """A text in every language, printable in the codex pixel font; fields: it may carry {fields} the view fills;
    numbers: it may name its spell's numbers ({key} or {key|one|many}, filled by the game from combat.json)."""
    if not isinstance(value, dict) or any(not value.get(lang) for lang in LANGUAGES):
        raise ValueError(f"{where}: needs a text in every language {LANGUAGES}")
    for lang in LANGUAGES:
        shown = re.sub(r"\{\w+\}", "", value[lang]) if fields else value[lang]
        if numbers:   # the glyphs of a number and its words
            shown = SPELL_FIELD.sub(lambda m: " ".join(part for part in ("0,5", m.group(2), m.group(3)) if part), shown)
        unknown = {ch for ch in pixelfont.expand(shown) if ch != " " and ch not in pixelfont.G}
        if unknown:
            raise ValueError(f"{where} ({lang}): the pixel font has no glyph for {sorted(unknown)} (add it to pixelfont.G)")
    return value


def _stages(entry: dict, where: str) -> list:
    if not entry["stages"]:
        raise ValueError(f"{where}: needs at least one stage")
    for stage in entry["stages"]:
        if any(len(stage["text"].get(lang, "")) > STAGE_TEXT_MAX for lang in LANGUAGES):
            raise ValueError(f"{where}: a stage text is longer than {STAGE_TEXT_MAX} characters (it would not fit its page)")
    return [{"name": _localized(s["name"], where), "text": _localized(s["text"], where)} for s in entry["stages"]]


def branches() -> list[dict]:
    """The branches in wheel order, each with its glyph, imprints, deeds (one per ring after the first) and nodes."""
    out = []
    for path in sorted((HERE / "branches").glob("*.json")):
        branch = {**json.loads(path.read_text()), "id": path.stem}
        _localized(branch["name"], path.name)
        for element in BASE_ELEMENTS:
            _localized(branch["imprint"].get(element), f"{path.name} imprint {element}")
        if len(branch["deeds"]) != TREE["rings"] - 1:
            raise ValueError(f"{path.name}: needs a deed for every ring after the first ({TREE['rings'] - 1})")
        for deed in branch["deeds"]:
            _localized(deed, f"{path.name} deed")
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
            if nid in out or n.get("kind", "node") not in KINDS or n["ring"] not in range(1, TREE["rings"] + 1):
                raise ValueError(f"{nid}: duplicate id, unknown kind or ring outside 1..{TREE['rings']}")
            if not n["from"] or n["id"] in n["from"] or any(p != CORE and p not in local for p in n["from"]):
                raise ValueError(f"{nid}: 'from' must name the core or other nodes of its own branch")
            if not isinstance(n.get("disc"), str):
                raise ValueError(f"{nid}: needs its disc (an id of the ability icon atlas)")
            out[nid] = {"id": nid, "branch": bi, "kind": n.get("kind", "node"), "ring": n["ring"], "icon": n["icon"], "disc": n["disc"],
                        "angle": bi * sector + n["angle"], "local": n["angle"],
                        "from": [p if p == CORE else f"{branch['id']}.{p}" for p in n["from"]],
                        "name": _localized(n["name"], nid), "hint": _localized(n["hint"], nid), "lore": _localized(n["lore"], nid),
                        "stages": _stages(n, nid)}
            if "tag" in n:
                out[nid]["tag"] = _localized(n["tag"], nid)
            if "spell" in n:
                out[nid]["spell"] = n["spell"]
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
        if not isinstance(seam.get("disc"), str):
            raise ValueError(f"{nid}: needs its disc (an id of the ability icon atlas)")
        out[nid] = {"id": nid, "branches": [a, b], "kind": "seam", "ring": TREE["seam_ring"], "icon": nid, "disc": seam["disc"],
                    "angle": a * sector + sector / 2, "from": parents,
                    "name": _localized(seam["name"], nid), "hint": _localized(seam["hint"], nid), "lore": _localized(seam["lore"], nid),
                    "stages": _stages(seam, nid)}
        if "spell" in seam:
            out[nid]["spell"] = seam["spell"]
    return out


def spells(all_nodes: dict) -> dict:
    """Every spell by id (its file name), in the order of the casting forms."""
    forms = [f["id"] for f in TREE["forms"]]
    out = {}
    for path in sorted((HERE / "spells").glob("*.json")):
        raw, sid = json.loads(path.read_text()), path.stem
        source = raw["source"]
        if raw["form"] not in forms or raw["role"] not in TREE["roles"]:
            raise ValueError(f"spell {sid}: unknown form or role")
        if len(source) != 1 or next(iter(source)) not in SPELL_SOURCES:
            raise ValueError(f"spell {sid}: needs exactly one source out of {SPELL_SOURCES}")
        if "node" in source and all_nodes.get(source["node"], {}).get("spell") != sid:
            raise ValueError(f"spell {sid}: its source node must name it as 'spell'")
        if ("element" in source and source["element"] not in ELEMENTS) or ("find" in source and source["find"] is not True):
            raise ValueError(f"spell {sid}: an element source names an element, a find source is true")
        if "levels" in raw and not 1 <= len(raw["levels"]) <= len(TREE["spell_levels"]):
            raise ValueError(f"spell {sid}: 'levels' needs one text per step up (or one for all), at most {len(TREE['spell_levels'])}")
        spell = {"id": sid, "form": raw["form"], "role": raw["role"], "source": source, "icon": raw["icon"],
                 "name": _localized(raw["name"], sid), "text": _localized(raw["text"], sid, numbers=True)}
        for key in SPELL_TEXTS:
            if key == "imprint" and key in raw:
                spell[key] = {e: _localized(raw[key].get(e), f"{sid} imprint {e}", numbers=True) for e in BASE_ELEMENTS}
            elif key == "levels" and key in raw:
                spell[key] = [_localized(level, f"{sid} level", numbers=True) for level in raw[key]]
            elif key in raw:
                spell[key] = _localized(raw[key], f"{sid} {key}", numbers=True)
        out[sid] = spell
    for node in all_nodes.values():   # a spell hangs on exactly one keystone or seam, and that node is its source
        if "spell" in node and (node["kind"] not in SPELL_NODE_KINDS or out.get(node["spell"], {}).get("source") != {"node": node["id"]}):
            raise ValueError(f"{node['id']}: only a keystone or seam unlocks a spell, and the spell's source must be this node")
    return dict(sorted(out.items(), key=lambda item: forms.index(item[1]["form"])))


def _check_progress(progress: dict, all_nodes: dict, all_spells: dict, tree_branches: list[dict]) -> None:
    wrong = [nid for nid, rank in progress["taken"].items() if nid not in all_nodes or not 1 <= rank <= len(all_nodes[nid]["stages"])]
    if wrong:
        raise ValueError(f"progress.taken: unknown node or more stages than the node has: {sorted(wrong)}")
    rings = range(1, TREE["rings"] + 1)
    if progress["free_points"] not in range(10 ** 6) or set(progress["bonds_open"]) - set(ELEMENTS):
        raise ValueError("progress: free_points must be a whole number from 0, bonds_open known elements")
    if progress["ring_turn"] not in range(len(tree_branches)):
        raise ValueError(f"progress.ring_turn: a branch step 0..{len(tree_branches) - 1}")
    if set(progress["deeds"]) != {b["id"] for b in tree_branches} or any(r not in rings for r in progress["deeds"].values()):
        raise ValueError(f"progress.deeds: needs the highest open ring (1..{TREE['rings']}) for every branch")
    for sid, entry in progress["spells"].items():
        if sid not in all_spells or not 1 <= entry["level"] <= MAX_SPELL_LEVEL or entry["uses"] < 0:
            raise ValueError(f"progress.spells.{sid}: unknown spell, level outside 1..{MAX_SPELL_LEVEL} or negative uses")
    spent = sum(progress["taken"].values())
    slots = [rank for rank in TREE["core"] if spent >= rank["at"]][-1]["slots"]
    equipped = progress["equipped"]
    forms = [all_spells[sid]["form"] for sid in equipped if sid in all_spells]
    known = [sid for sid in equipped if sid in all_spells and (sid in progress["spells"] or all_spells[sid]["source"].get("node") in progress["taken"])]
    if len(known) != len(equipped) or len(set(equipped)) != len(equipped) or len(set(forms)) != len(forms) or len(equipped) > slots:
        raise ValueError(f"progress.equipped: known spells only, each once, one per casting form, at most {slots} at this core rank")
    if any("element" in all_spells[sid]["source"] for sid in equipped):
        raise ValueError("progress.equipped: an element spell lies in the tool's Element mode and takes no slot")


def export() -> dict:
    """The tree as the view reads it (and the game later): branches, nodes, spells, ring, core, strings, starting progress."""
    tree_branches = branches()
    all_nodes = nodes(tree_branches)
    all_spells = spells(all_nodes)
    progress, steps = TREE["progress"], range(len(tree_branches))
    _check_progress(progress, all_nodes, all_spells, tree_branches)
    lenses, core, levels = TREE["ring_lenses"], TREE["core"], [level["uses"] for level in TREE["spell_levels"]]
    if any(lens not in steps for lens in lenses) or len(set(lenses)) != len(lenses):
        raise ValueError(f"ring_lenses: distinct branch steps 0..{len(tree_branches) - 1}")
    if core[0]["at"] != 0 or any(rank["lenses"] > len(lenses) for rank in core):
        raise ValueError("core: the first rank starts at 0 stages; no rank has more lenses than the ring has seats")
    if any(a["at"] >= b["at"] or a["slots"] > b["slots"] or a["lenses"] > b["lenses"] for a, b in zip(core, core[1:])):
        raise ValueError("core: every rank needs more stages than the one before and never fewer slots or lenses")
    if levels[0] <= 0 or any(a >= b for a, b in zip(levels, levels[1:])):
        raise ValueError("spell_levels: 'uses' must be above 0 and rise from step to step")
    if len({f["id"] for f in TREE["forms"]}) != len(TREE["forms"]):
        raise ValueError("forms: ids must be unique")
    for key, value in TREE["strings"].items():
        _localized(value, f"strings.{key}", fields=True)
    forms = [{"id": f["id"], "glyph": f["glyph"], **{k: _localized(f[k], f"form {f['id']}") for k in ("name", "how", "mastery")}}
             for f in TREE["forms"]]
    return {"title": _localized(TREE["title"], "title"), "rings": TREE["rings"],
            "branches": [{k: b[k] for k in ("id", "name", "glyph", "imprint", "deeds")} for b in tree_branches],
            "nodes": all_nodes, "spells": all_spells, "lenses": TREE["ring_lenses"], "core": TREE["core"], "forms": forms,
            "roles": {k: _localized(v, f"role {k}") for k, v in TREE["roles"].items()},
            "spellLevels": [{"uses": level["uses"], "cost": _localized(level["cost"], "spell level cost")} for level in TREE["spell_levels"]],
            "strings": TREE["strings"], "progress": {k: v for k, v in progress.items() if not k.startswith("_")}}
