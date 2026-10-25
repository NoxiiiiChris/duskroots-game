"""The Riftweave's data for the game: checked and copied from the prototype's one source (user 2026-10-15).

Usage:
  python3 tools/riftweave/tree_data.py write   write game/data/riftweave/riftweave.json and its index
  python3 tools/riftweave/tree_data.py check   fail when the game's copy differs from the source

The JSON under tools/blender_pixel/ui/energy_tree/ (tree.json, branches/, spells/) stays the one
source; its own loader (`tree_model.export`) checks texts in every language, references, ids,
spell sources and the sample state. This tool adds what the game screen needs on top: every node
has a socket in the art version's roots.json (the sixth seam one per screen edge, `<id>:east` and
`<id>:west`), the other sockets are the core and the eight sealed ones, and every parent link of the
tree is a drawn root and every drawn root a parent link, and every number a spell's texts name
({key} or {key|one|many}, filled by the game's SpellText) is a number of that spell's entry in
game/data/spells/combat.json, the one source of the values (user 2026-10-21). The game loads the
copy at the world's start (plan progression.md section 6.2, "Opening, world and data").
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "tools/blender_pixel/ui/energy_tree"
sys.path.insert(0, str(SOURCE))
import tree_model  # noqa: E402

ART_VERSION = "v1"
ART = ROOT / "game/assets/runtime/ui/riftweave" / ART_VERSION / "roots.json"
## The node discs: ids of the game's ability icon atlas, the folder AbilityIcons.FOLDER names
## (read from its script, so a new atlas version needs no change here).
ICONS_SCRIPT = ROOT / "game/scripts/presentation/ability_icons.gd"
ICONS = ROOT / "game" / re.search(r'const FOLDER := "res://([^"]+)"', ICONS_SCRIPT.read_text(encoding="utf-8")).group(1) / "index.json"
TARGET = ROOT / "game/data/riftweave"
COMBAT = ROOT / "game/data/spells/combat.json"
DATA = "riftweave.json"
INDEX = "index.json"
SIDES = ("east", "west")          # a seam at both screen edges has one socket per side
SEALED = "ancient."               # the eight sealed sockets of the Ancients
SEALED_COUNT = 8


def fail(message: str) -> None:
    print(f"riftweave data: {message}", file=sys.stderr)
    sys.exit(1)


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sources() -> list[Path]:
    return [SOURCE / "tree.json"] + sorted((SOURCE / "branches").glob("*.json")) + sorted((SOURCE / "spells").glob("*.json"))


def base(socket: str) -> str:
    return socket.split(":")[0]


def check_art(tree: dict, art: dict) -> None:
    """Every node is drawn, nothing else is, and the roots are the tree's parent links."""
    sockets = set(art["sockets"])
    for node in tree["nodes"]:
        sided = {f"{node}:{side}" for side in SIDES}
        if node not in sockets and not sided <= sockets:
            fail(f"{node} has no socket in {ART.relative_to(ROOT)}")
    extra = {s for s in sockets if base(s) not in tree["nodes"] and s != tree_model.CORE and not s.startswith(SEALED)}
    if extra:
        fail(f"sockets that are no node: {sorted(extra)}")
    if sum(1 for s in sockets if s.startswith(SEALED)) != SEALED_COUNT:
        fail(f"the art needs {SEALED_COUNT} sealed sockets")
    drawn = {(base(root["from"]), base(root["to"])) for root in art["roots"]}
    links = {(parent, node_id) for node_id, node in tree["nodes"].items() for parent in node["from"]}
    if drawn != links:
        fail(f"roots and parent links differ: not drawn {sorted(links - drawn)}, not in the tree {sorted(drawn - links)}")


def check_discs(tree: dict, icons: set) -> None:
    """Every node's disc is an icon of the game's ability icon atlas."""
    unknown = sorted(f"{node_id}: {node['disc']}" for node_id, node in tree["nodes"].items() if node["disc"] not in icons)
    if unknown:
        fail(f"discs missing from {ICONS.relative_to(ROOT)}: {unknown}")


def texts(value):
    """Every string inside `value`."""
    if isinstance(value, dict):
        for item in value.values():
            yield from texts(item)
    elif isinstance(value, list):
        for item in value:
            yield from texts(item)
    elif isinstance(value, str):
        yield value


def check_numbers(tree: dict, combat: dict) -> None:
    """Every number a spell's texts name is a number of its combat entry (the game's SpellText fills it)."""
    entries = combat.get("spells", {})
    wrong = set()
    for sid, spell in tree["spells"].items():
        for text in texts(spell):
            for match in tree_model.SPELL_FIELD.finditer(text):
                value = entries.get(sid, {}).get(match.group(1))
                if isinstance(value, bool) or not isinstance(value, (int, float)):
                    wrong.add(f"{sid}: {{{match.group(1)}}}")
    if wrong:
        fail(f"spell texts name numbers their combat data lacks: {sorted(wrong)}")


def build() -> tuple[bytes, bytes]:
    """The game's data file and its index, as bytes."""
    try:
        tree = tree_model.export()
    except (ValueError, KeyError) as error:
        fail(f"the source does not hold: {error}")
    if not ART.exists():
        fail(f"{ART} is missing")
    art_bytes = ART.read_bytes()
    check_art(tree, json.loads(art_bytes))
    check_discs(tree, set(json.loads(ICONS.read_text())["icons"]))
    check_numbers(tree, json.loads(COMBAT.read_text(encoding="utf-8")))
    data = json.dumps({"art": ART_VERSION, **tree}, indent=1, ensure_ascii=False).encode() + b"\n"
    index = {"data": DATA, "sha256": digest(data), "art": {"file": str(ART.relative_to(ROOT)), "sha256": digest(art_bytes)},
             "sources": {str(path.relative_to(ROOT)): digest(path.read_bytes()) for path in sources()}}
    return data, json.dumps(index, indent=1).encode() + b"\n"


def main() -> None:
    if len(sys.argv) != 2 or sys.argv[1] not in ("write", "check"):
        fail(__doc__.split("\n\n")[1])
    data, index = build()
    if sys.argv[1] == "write":
        TARGET.mkdir(parents=True, exist_ok=True)
        (TARGET / DATA).write_bytes(data)
        (TARGET / INDEX).write_bytes(index)
        print(f"riftweave data: wrote {TARGET.relative_to(ROOT)} ({len(data)} bytes)")
        return
    for name, expected in ((DATA, data), (INDEX, index)):
        path = TARGET / name
        if not path.exists() or path.read_bytes() != expected:
            fail(f"{path.relative_to(ROOT)} differs from the source: run tree_data.py write")
    print(f"riftweave data: {TARGET.relative_to(ROOT)} matches the source")


if __name__ == "__main__":
    main()
