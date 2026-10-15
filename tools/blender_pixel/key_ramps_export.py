"""The key ramps the game recolours, copied from each creature's character.json into one game file.

A self-modelled creature wears a key ramp where the game swaps its colours per variant (the
Erzknacker's ore per vein, the Hohlspinne's mark by the rift's element, the rock splinters' stone by
the ground): the exact light series of one tone, which nothing else on the creature comes near.
character.json holds the ramp and its variants; the game cannot read tools/, so this writes them to
game/data/creatures/key_ramps.json (KeyRamp reads it; the full suite runs this with --check, so the
copy stays current). It refuses a key ramp the swap shader could mistake another palette colour for.

    python3 tools/blender_pixel/key_ramps_export.py [--check]
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import ramp_palette

ROOT = Path(__file__).resolve().parents[2]
CHARACTERS = Path(__file__).resolve().parent / "characters"
TARGET = ROOT / "game" / "data" / "creatures" / "key_ramps.json"
# creature -> its key ramp (character.json `ramps`).
KEYS = {"erzknacker": "ore", "hohlspinne": "mark", "erzknacker_splinter": "stone"}
# The swap shader takes a pixel for a key tone within this distance (sRGB 0..255), on the stored
# colour and on its linearised or encoded value (the sampler returns either, by renderer).
MATCH = 2.5
CLEAR = MATCH * 2.0


def _seen(colour: tuple) -> list[tuple]:
    """What the shader may compare for a stored colour: itself, linearised, encoded."""
    unit = [c / 255.0 for c in colour]
    return [tuple(colour), tuple(255.0 * ramp_palette.decode(c) for c in unit), tuple(255.0 * ramp_palette.encode(c) for c in unit)]


def _faults(name: str, char: dict, key: str) -> list[str]:
    tones = [tuple(tone) for tone in char["ramps"][key]]
    # A thrown object shows only its own tones (fx_bands); a creature its whole palette.
    shown = char.get("fx_bands", {}).values() if "fx_bands" in char else char.get("palette", [])
    others = [tuple(colour) for colour in shown if tuple(colour) not in tones]
    faults = []
    for other in others:
        for seen in _seen(other):
            for tone in tones:
                if sum((a - b) ** 2 for a, b in zip(seen, tone)) ** 0.5 < CLEAR:
                    faults.append(f"{name}: palette colour {other} reads as the {key} tone {tone}")
    return faults


def build() -> dict:
    table, faults = {}, []
    for name, key in KEYS.items():
        char = json.loads((CHARACTERS / name / "character.json").read_text(encoding="utf-8"))
        mults = ramp_palette.steps(char)
        faults += _faults(name, char, key)
        variants = {}
        for variant, entry in char.get("variants", {}).items():
            ramp = entry.get("ramps", {}).get(key)
            if ramp is None:
                continue
            if len(ramp) != len(char["ramps"][key]):
                faults.append(f"{name}: variant {variant} has {len(ramp)} tones, the {key} ramp {len(char['ramps'][key])}")
            variants[variant] = {"ramp": ramp, "glow": bool(entry.get("glow", False))}
        table[name] = {"key": key, "ramp": char["ramps"][key], "light_step": mults[1] / mults[0], "variants": variants}
    if faults:
        raise SystemExit("\n".join(faults))
    return table


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when the game file is not current")
    args = parser.parse_args()
    text = json.dumps(build(), ensure_ascii=False) + "\n"
    if args.check:
        if not TARGET.exists() or TARGET.read_text(encoding="utf-8") != text:
            raise SystemExit(f"{TARGET.relative_to(ROOT)} is not current: run key_ramps_export.py")
        print("KEY RAMPS: current")
        return
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_text(text, encoding="utf-8")
    print(f"wrote {TARGET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
