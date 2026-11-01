"""Test: the tree data tool refuses art that does not match the tree (2026-10-15) and spell texts
that name numbers their combat data lacks (2026-10-21).

Run: python3 tools/riftweave/test_tree_data.py
"""
import copy
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tree_data  # noqa: E402

TREE = tree_data.tree_model.export()
ART = json.loads(tree_data.ART.read_text())


def refused(art: dict) -> bool:
    try:
        tree_data.check_art(TREE, art)
    except SystemExit:
        return True
    return False


def main() -> None:
    cases = {"the approved art": (ART, False)}
    no_socket = copy.deepcopy(ART)
    del no_socket["sockets"]["shape.reach"]
    cases["a node without socket"] = (no_socket, True)
    stray = copy.deepcopy(ART)
    stray["roots"].append({"from": "core", "to": "shape.bridge", "segments": [], "texels": 0})
    cases["a root the tree does not have"] = (stray, True)
    one_side = copy.deepcopy(ART)
    del one_side["sockets"]["seam.resonance|shape:east"]
    cases["the edge seam on one side only"] = (one_side, True)
    wrong = [name for name, (art, expected) in cases.items() if refused(art) != expected]
    icons = set(json.loads(tree_data.ICONS.read_text())["icons"])
    stray_disc = copy.deepcopy(TREE)
    stray_disc["nodes"]["shape.reach"]["disc"] = "no_such_icon"
    for name, (tree, expected) in {"the approved discs": (TREE, False), "a disc the atlas lacks": (stray_disc, True)}.items():
        try:
            tree_data.check_discs(tree, icons)
            got = False
        except SystemExit:
            got = True
        if got != expected:
            wrong.append(name)
    combat = json.loads(tree_data.COMBAT.read_text(encoding="utf-8"))
    unknown_key = copy.deepcopy(TREE)
    unknown_key["spells"]["discharge"]["text"]["de"] += " {no_such_value}"
    no_entry = copy.deepcopy(TREE)
    no_entry["spells"]["glide"]["text"]["en"] += " {length_m}"
    for name, (tree, expected) in {"the approved numbers": (TREE, False), "a number the combat data lacks": (unknown_key, True),
                                   "a number of a spell without combat data": (no_entry, True)}.items():
        try:
            tree_data.check_numbers(tree, combat)
            got = False
        except SystemExit:
            got = True
        if got != expected:
            wrong.append(name)
    if wrong:
        print(f"FAIL: {wrong}")
        sys.exit(1)
    print(f"PASS: {len(cases)} cases")


if __name__ == "__main__":
    main()
