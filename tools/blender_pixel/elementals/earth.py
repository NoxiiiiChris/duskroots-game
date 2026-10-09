"""The earth elemental's own parts and looks (runs inside Blender).

Kin of Gaiathyr's rock: broken stones in layers (slate and thin rust strata), plates with dark joints
and a lit upper edge, amber crystals with facets, lit edges and a dark root, and a glowing amber core
whose veins run through the joints round it. Its whirl is rock dust: pale bands with a lit rim, stones
and amber splinters riding on them, dust puffs at its foot. Colours come from the figure's
character.json ramps `rock`, `rust`, `amber` and `dust` and its glow band.
"""
from __future__ import annotations

from mathutils import Vector

from elementals import kit as ek, whirl as wh

cs = ek.cs
mk = ek.mk

# Rock looks: plates of about 1 / PLATES metres, joints, each plate's lit upper edge, layers and pores.
PLATES, JOINT, EDGE = 3.6, 0.012, 0.012
VEIN_JOINT = 0.014
PORES = (30.0, 0.016, 0.2)
LAYER, LAYER_SHARE = 5.6, 0.27            # slate layers per metre, their share
RUST_LAYER, RUST_SHARE, RUST_SHIFT = 3.7, 0.12, 0.05
TILTS = {"a": (0.14, 0.05, 1.0), "b": (-0.1, 0.08, 1.0), "c": (0.32, -0.06, 1.0), "d": (-0.45, 0.2, 1.0)}
# Crystals: the tones of a crystal's faces (away from the light, between, toward it; its point one
# tone up), its foot's share of its width, its point's and its dark root's share of its length, the
# lit edge strip's width (m) and the glints (cells per metre, size, share).
CRYSTAL_TONES = (3, 4, 5, 1)
CRYSTAL_FOOT, CRYSTAL_POINT, CRYSTAL_ROOT, CRYSTAL_EDGE = 0.7, 0.4, 0.3, 0.014
GLINTS = (24.0, 0.016, 0.14)
CLAW_FLAT = 0.75                          # a claw's depth as a share of its width
CORE_SETTING = 1.3                        # the dark setting behind a core gem, as a share of the gem's size
# Whirl: a band's lit rim and the dark line under it (m), the tones of its sides counted from its own
# (the inner side shows on the far half), a stone's depth and height as shares of its width, and the
# amber splinters (face tones as CRYSTAL_TONES, points up and down as multiples of the radius, lit
# edge in metres, the most they lean in degrees).
BAND_RIM, BAND_SHADE, BAND_LEAN = 0.016, 0.012, 0.45
WISP = 0.07                               # a band thinner than this is a wisp
BAND_SIDES = {"out": 0, "in": -2, "top": 1, "bottom": -2, "rim": 1, "shade": -3, "streak": -1}
# The wind's lines in a band from this width on (m): where across it, height, from and to which share of its length.
BAND_STREAKS = ((0.08, ((0.3, 0.012, 0.06, 0.6), (-0.35, 0.011, 0.34, 0.92))), (0.045, ((0.1, 0.01, 0.2, 0.8),)))
DEBRIS_SQUASH = (1.0, 0.8, 0.85)
SPARK_TONES = (3, 4, 5, 1)
SPARK_UP, SPARK_DOWN, SPARK_EDGE, SPARK_LEAN = 2.0, 1.5, 0.008, 40.0
PUFF_TONE, PUFF_HEIGHT = 5, 0.45          # a dust puff's tone and its middle's height as a share of its radius


def colours(char: dict) -> tuple[list, list, list, list]:
    """The figure's rock, rust and amber ramps and its glow colour."""
    return (*(char["ramps"][name] for name in ("rock", "rust", "amber")), char["bands"][char["style"]["energy_band"]])


def rock(char: dict, tone: int, tilt: str, veins: tuple | None = None) -> cs.Look:
    """The stones: plates with dark joints and lit edges, slate and thin rust layers along `tilt`, pores;
    `veins` (the core's place, their reach): the joints round the core glow."""
    stone_ramp, rust, _, glow = colours(char)
    strata = [(TILTS[tilt], LAYER, LAYER_SHARE, stone_ramp[tone - 2], 0.0),
              (TILTS[tilt], RUST_LAYER, RUST_SHARE, rust[tone - 3], RUST_SHIFT)]
    return ek.stone(stone_ramp, tone, PLATES, JOINT, EDGE, strata=strata, pores=PORES,
                    veins=(*veins, glow, VEIN_JOINT) if veins else None)


def looks(char: dict, core: tuple, vein_reach: tuple, claw: cs.Look) -> dict[str, cs.Look]:
    """Every look an earth elemental's parts wear; `claw` is the figure's own (its claws' light tips)."""
    stone_ramp, _, amber, glow = colours(char)
    return {
        "rock_a": rock(char, 7, "a", (core, vein_reach)),
        "rock_b": rock(char, 6, "b", (core, vein_reach)),
        "rock_c": rock(char, 7, "c"),
        "rock_d": rock(char, 7, "d"),
        "rock_face": ek.stone(stone_ramp, 7, PLATES * 1.5, JOINT, EDGE, dark_share=0.0, pores=PORES),
        "rock_brow": ek.flat(stone_ramp[7]),
        "hollow": ek.flat(stone_ramp[2]),
        "claw": claw,
        "glow": ek.flat(glow),
        "glint": ek.flat(amber[6]),
        **ek.crystal_looks(amber, "amber", CRYSTAL_TONES, GLINTS),
    }


def whirl_looks(char: dict) -> dict[str, cs.Look]:
    """The looks of the whirl's parts: flat tones (the same from every side, so the spin loops)."""
    stone_ramp, _, amber, _ = colours(char)
    looks = {f"dust_{index}": ek.flat(tone) for index, tone in enumerate(char["ramps"]["dust"])}
    looks.update({f"grit_{index}": ek.flat(tone) for index, tone in enumerate(stone_ramp)})
    for name in ek.shard_looks("spark", SPARK_TONES):
        looks[name] = ek.flat(amber[-1] if name.endswith("_edge") else amber[int(name.rsplit("_", 1)[1])])
    return looks


def whirl(src: cs.Source, rnd, char: dict, funnel: wh.Funnel, bands: list, stones: list, sparks: list, puffs: list) -> None:
    """The dust whirl, one sector's tables set round the axis. `bands`: (tier, start, sweep, low, high,
    width, tone, out) in the dust ramp's tones; `stones`: (tier, angle, height, out, radius, tone) in
    the rock ramp's; `sparks`: (tier, angle, height, out, radius, glows) amber splinters; `puffs`:
    (angle, reach, radius) dust at the foot."""
    top = len(char["ramps"]["dust"]) - 1
    parts: list[wh.Part] = []
    for tier, start, sweep, low, high, width, tone, out in bands:
        sides = {side: f"dust_{min(tone + step, top)}" for side, step in BAND_SIDES.items()}
        wisp = width < WISP         # a thin wisp is pale all round (a dark inner side or lower line would read as a wire)
        if wisp:
            sides["in"] = sides["bottom"] = f"dust_{tone - 1}"
        streaks = next((lines for least, lines in BAND_STREAKS if width >= least), ())
        parts += wh.band(funnel, f"whirl_{tier}", start, sweep, low, high, width, sides, out=out, lean=BAND_LEAN,
                         rim=BAND_RIM if tone < top else 0.0, shade=0.0 if wisp else BAND_SHADE, streaks=streaks)
    for tier, angle, height, out, radius, tone in stones:
        turn = (rnd.uniform(0, 360), rnd.uniform(0, 360), rnd.uniform(0, 360))
        radii = tuple(radius * share for share in DEBRIS_SQUASH)
        parts.append((ek.hewn(funnel.spot(angle, height, out), radii, rnd, 5, keep=(0.45, 0.8), turn=turn, detail=1),
                      f"grit_{tone}", f"whirl_{tier}"))
    for tier, angle, height, out, radius, glows in sparks:
        at = funnel.spot(angle, height, out)
        lean = (rnd.uniform(-SPARK_LEAN, SPARK_LEAN), rnd.uniform(-SPARK_LEAN, SPARK_LEAN), 0.0)
        for part, look in ek.bipyramid(at, radius, radius * SPARK_UP, radius * SPARK_DOWN, rnd, "spark", SPARK_TONES, edge=SPARK_EDGE):
            parts.append((wh.tilted(part, at, lean), "glow" if glows else look, f"whirl_{tier}"))
    for angle, reach, radius in puffs:
        parts.append((wh.puff(wh.polar(angle, reach, radius * PUFF_HEIGHT), radius), f"dust_{PUFF_TONE}", "whirl_1"))
    wh.build(src, parts)


def stone(src: cs.Source, rnd, bone: str, look: str, centre, radii, turn, cuts: int, **more) -> None:
    """A broken stone on `bone`; on a `.L` bone also its partner on the right, cut on its own (never a
    mirror image)."""
    sides = [(bone, centre, turn)]
    if bone.endswith(".L"):
        sides.append((bone[:-2] + ".R", (-centre[0], centre[1], centre[2]), (turn[0], -turn[1], -turn[2])))
    for name, at, angles in sides:
        src.add(ek.hewn(at, radii, rnd, cuts, turn=angles, **more), look, name)


def crystal(src: cs.Source, rnd, bone: str, foot, tip, radius: float) -> None:
    """An amber crystal grown out of `bone`'s stone."""
    for part, look in ek.shard(foot, tip, radius, rnd, "amber", CRYSTAL_TONES,
                               point=CRYSTAL_POINT, foot_share=CRYSTAL_FOOT, root=CRYSTAL_ROOT, edge=CRYSTAL_EDGE):
        src.add(part, look, bone)


def claw(root: Vector, length: float, radii: list, rnd, lean: tuple, curl: float, up: bool = False):
    """A claw from `root`: it runs `length` down (or `up`), its middle curls `curl` metres forward and
    `lean` (across, forward) moves its tip; flattened front to back."""
    way = 1.0 if up else -1.0
    path = [root, root + Vector((lean[0] * 0.4, curl + lean[1] * 0.4, way * length * 0.5)),
            root + Vector((lean[0], curl * 0.5 + lean[1], way * length))]
    part = mk.limb([tuple(p) for p in path], radii, rnd, 6, 0.0)
    return cs.facet(cs.shape(part, lambda p: Vector((p.x, root.y + (p.y - root.y) * CLAW_FLAT, p.z))))


def core(src: cs.Source, at, outline: list, depth: float, glint: tuple, bone: str = "core") -> None:
    """The gem in the chest: its facets in the glow band, the facets `glint` pale, a dark setting behind it."""
    at = Vector(at)
    wide = max(abs(x) for x, _ in outline) * CORE_SETTING
    high = max(abs(z) for _, z in outline) * CORE_SETTING
    src.add(cs.ellipsoid(at + Vector((0.0, depth, 0.0)), (wide, depth * 1.2, high), 2), "hollow", bone)
    front, back = ek.gem(at, outline, depth)
    for index, part in enumerate(front):
        src.add(part, "glint" if index in glint else "glow", bone)
    for part in back:
        src.add(part, "hollow", bone)


def marks(src: cs.Source, outline: list, y: float, depth: int, look: str, bone: str) -> None:
    """A flat mark on a face's front and its mirror image (eye sockets, eyes): `outline` is the left
    one's x and z corners, `depth` how many mark layers it stands before the front at `y`."""
    for side in (1.0, -1.0):
        corners = [(side * x, z) for x, z in (outline if side > 0 else reversed(outline))]
        src.add(ek.slab(corners, y - ek.MARK_LIFT * depth), look, bone)
