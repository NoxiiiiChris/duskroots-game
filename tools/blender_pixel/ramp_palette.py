"""The sprite palette of a self-modelled creature from its colour ramps.

A creature built by `creature_source.py` has no reference art to cut a palette from. Its looks are flat
tones taken from character.json "ramps" (name -> colours, dark to light); the toon light multiplies a
tone by one of the "light" steps and the pixel post snaps the result to the nearest palette colour
(`pixelpost.apply_palette`). A ramp whose neighbours stand one light step apart is closed under the
light: a tone at index i renders at i, i-1, i-2 and i-3. This tool writes the palette (every ramp
colour plus the reserved bands) and checks that closure with the post's own metric.

    python3 tools/blender_pixel/ramp_palette.py <creature> [--write]
    python3 tools/blender_pixel/ramp_palette.py <creature> --series R,G,B [--count N] [--shift R,G,B]

--series prints a ramp for character.json: the exact colours a tone renders at under the creature's
light steps, continued down the same ratio. A key ramp (one the game recolours per variant) uses these
as they are, so it can never leave its ramp. --shift turns every step down toward another hue (shadows
toward violet). The check names every tone whose lit colour snaps off its ramp or onto the wrong step.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
Colour = tuple[int, int, int]


def decode(value: float) -> float:
    """An sRGB-encoded 0-1 value as linear light."""
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def encode(value: float) -> float:
    """Linear light as an sRGB-encoded 0-1 value."""
    return value * 12.92 if value <= 0.0031308 else 1.055 * value ** (1.0 / 2.4) - 0.055


def lit(colour: Colour, mult: float) -> Colour:
    """A texture tone under a light step, as the render stores it."""
    return tuple(round(255.0 * encode(min(1.0, decode(c / 255.0) * mult))) for c in colour)


def nearest(colour: Colour, palette: list[Colour]) -> Colour:
    """The post's snap: the smallest squared RGB distance, the first entry on a tie."""
    return min(palette, key=lambda p: sum((a - b) ** 2 for a, b in zip(p, colour)))


def steps(char: dict) -> list[float]:
    """The light's multipliers from full light down."""
    return sorted((mult for _, mult in char["light"]["steps"]), reverse=True)


def series(char: dict, top: Colour, count: int, shift: Colour = (0, 0, 0)) -> list[Colour]:
    """A ramp, dark to light, whose neighbours stand one light step apart: `top` and what it renders at,
    continued down the light's ratio. Without `shift` it is the exact light series (a key ramp). With it,
    every step down also moves the colour by `shift` (sRGB units at the top's brightness, less in the
    dark): shadows turn toward another hue while the ramp stays closed, which `check` proves."""
    mults = steps(char)
    ratio = mults[1] / mults[0]
    if any(abs(b / a - ratio) > 1e-6 for a, b in zip(mults, mults[1:])):
        raise SystemExit(f"light steps {mults} are no geometric series: a ramp cannot be closed under them")
    if not any(shift):
        return [lit(top, ratio ** k) for k in reversed(range(count))]
    colours = [top]
    while len(colours) < count:
        pure = lit(colours[-1], ratio)
        share = max(pure) / max(top)
        colours.append(tuple(max(0, min(255, round(c + s * share))) for c, s in zip(pure, shift)))
    return colours[::-1]


def palette(char: dict) -> list[Colour]:
    """Every ramp colour once, then the reserved bands (outline, energy, face) as the post expects them."""
    style, colours = char["style"], []
    for ramp in char["ramps"].values():
        colours += [tuple(c) for c in ramp if tuple(c) not in colours]
    reserved = [tuple(char["bands"][style[k]]) for k in ("outline_band", "energy_band", "face_band")]
    clash = [c for c in colours if c in reserved]
    if clash:
        raise SystemExit(f"ramp colours equal a reserved band: {clash}")
    return colours + list(dict.fromkeys(reserved))


def check(char: dict) -> tuple[list[str], list[str]]:
    """(table rows, faults). Every ramp colour is tried as a texture tone under every light step; a tone
    too close to its ramp's dark end only clamps there, which is no fault."""
    colours = palette(char)
    where = {tuple(c): (name, i) for name, ramp in char["ramps"].items() for i, c in enumerate(ramp)}
    mults = steps(char)
    rows, faults = [], []
    for name, ramp in char["ramps"].items():
        for i, tone in enumerate(ramp):
            cells = []
            for k, mult in enumerate(mults):
                hit = nearest(lit(tuple(tone), mult), colours)
                owner = where.get(hit, ("band", 0))
                cells.append(f"{owner[0]}[{owner[1]}]")
                if i - k >= 0 and owner != (name, i - k):
                    faults.append(f"{name}[{i}] under light step {k} (x{mult:g}) snaps to {owner[0]}[{owner[1]}], "
                                  f"not {name}[{i - k}]")
            rows.append(f"{name}[{i}] {tuple(tone)}: " + "  ".join(cells))
    return rows, faults


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("creature")
    ap.add_argument("--write", action="store_true", help="store the palette in character.json")
    ap.add_argument("--series", help="R,G,B: print the key ramp of this top tone")
    ap.add_argument("--count", type=int, default=6)
    ap.add_argument("--shift", default="0,0,0", help="R,G,B added per step down (with --series)")
    a = ap.parse_args()
    path = TOOLS / "characters" / a.creature / "character.json"
    raw = path.read_text()
    char = json.loads(raw)
    if a.series:
        top = tuple(int(v) for v in a.series.split(","))
        shift = tuple(int(v) for v in a.shift.split(","))
        print(json.dumps([list(c) for c in series(char, top, a.count, shift)]))
        return
    rows, faults = check(char)
    print("\n".join(rows))
    if faults:
        raise SystemExit("ramps not closed under the light:\n" + "\n".join(faults))
    if a.write:
        char["palette"] = [list(c) for c in palette(char)]
        char["palette_note"] = "ramp_palette.py --write: every colour of character.json ramps plus the reserved bands"
        path.write_text(json.dumps(char, indent=1, ensure_ascii=raw.isascii()) + "\n")
        print(f"palette: {len(char['palette'])} colours")


if __name__ == "__main__":
    main()
