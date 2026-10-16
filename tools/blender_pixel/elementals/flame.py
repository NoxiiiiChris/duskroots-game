"""The flame elemental's own parts and looks (runs inside Blender).

User 2026-10-10: its body is made of real flames throughout, nothing on it is solid. Every part is a
bundle of smooth tongues of fire in one marker tone; the C+ post layers each flame by how deep a pixel
lies inside it (creature_cplus `_burn`, character.json cplus "fire": a red rim, orange, a yellow heart
in the glow band), so the fire reads the same from every side and under every pose. Its whirl is a
funnel of fire: bands of flame and of darker blaze, embers and a few cinders riding on them. Colours
come from the figure's character.json ramps `fire`, `blaze`, `spark` and `slag` and its glow band.
"""
from __future__ import annotations

import math

import bmesh
from mathutils import Vector

from elementals import kit as ek, whirl as wh

cs = ek.cs
mk = ek.mk

# A tongue of flame: its width along its length (foot, belly, neck, tip) as shares of its radius and
# where its belly and neck stand along it.
TONGUE_RADII = (0.7, 1.0, 0.42, 0.02)
TONGUE_KNEES = (0.28, 0.62)
TONGUE_SIDES = 10
# A body part's bundle of tongues: the smaller ones round the main one (how far out as a share of the
# part's radii, width and height as shares of the main one's) and how far a tongue's belly sways (share of its width).
BUNDLE = ((0.5, 0.55, 0.72), (0.55, 0.48, 0.58), (0.45, 0.45, 0.85))
BUNDLE_SWAY = 0.45
INLAY_LIFT, INLAY_DETAIL = 0.03, 5        # an inlaid mark stands this share of the surface's radii proud; its mesh detail
FOOT_SINK = 0.9                           # a bundle's foot stands this share of the part's height under its middle
# Whirl: a band's lit rim and the dark line under it (m), the tones of its sides counted from its own
# (the inner side shows on the far half).
BAND_RIM, BAND_SHADE, BAND_LEAN = 0.016, 0.012, 0.45
WISP = 0.09                               # a band thinner than this is a wisp
BAND_SIDES = {"out": 0, "in": -2, "top": 1, "bottom": -2, "rim": 1, "shade": -3, "streak": 1}
BAND_STREAKS = ((0.08, ((0.3, 0.012, 0.06, 0.6), (-0.35, 0.011, 0.34, 0.92))), (0.045, ((0.1, 0.01, 0.2, 0.8),)))
CINDER_SQUASH = (1.0, 0.8, 0.85)
EMBER_UP, EMBER_DOWN, EMBER_SIDES = 1.6, 1.0, 4      # an ember's points as multiples of its radius, its corners
PUFF_HEIGHT = 0.45                        # a puff's middle's height as a share of its radius
WHIRL_RAMPS = ("fire", "blaze", "slag")


def tongue(foot, tip, radius: float, rnd, bend: tuple = (0.0, 0.0)):
    """A tongue of flame from `foot` to `tip`: a belly low down, a thin neck and a point; its belly
    leans `bend` (x, y) off the straight line and its neck half as far the other way."""
    foot, tip = Vector(foot), Vector(tip)
    lean = Vector((bend[0], bend[1], 0.0))
    path = [foot, foot.lerp(tip, TONGUE_KNEES[0]) + lean, foot.lerp(tip, TONGUE_KNEES[1]) - lean * 0.5, tip]
    return mk.limb([tuple(p) for p in path], [radius * share for share in TONGUE_RADII], rnd, TONGUE_SIDES, 0.0)


def blaze(centre, radii, rnd, rise: float, lean: tuple = (0.0, 0.0)) -> list:
    """A body part of fire: a bundle of tongues that rise from the part's foot. The main one is as
    wide as the part and ends `rise` times the part's height above its top, `lean` (x, y; m) off its
    middle; BUNDLE smaller ones stand round it. Returns the tongues."""
    at = Vector(centre)
    foot = at - Vector((0.0, 0.0, radii[2] * FOOT_SINK))
    top = radii[2] * (1.0 + rise)
    wide = min(radii[0], radii[1])
    sway = (rnd.uniform(-1.0, 1.0) * wide * BUNDLE_SWAY, rnd.uniform(-1.0, 1.0) * wide * BUNDLE_SWAY)
    main = tongue(foot, at + Vector((lean[0], lean[1], top)), wide, rnd, sway)
    out = [cs.shape(main, lambda p: Vector((at.x + (p.x - at.x) * radii[0] / wide, at.y + (p.y - at.y) * radii[1] / wide, p.z)))]
    spin = rnd.uniform(0.0, math.tau)
    for index, (reach, size, height) in enumerate(BUNDLE):
        angle = spin + math.tau * index / len(BUNDLE)
        off = Vector((math.cos(angle) * radii[0] * reach, math.sin(angle) * radii[1] * reach, 0.0))
        tip = at + off * 1.5 + Vector((lean[0] * height, lean[1] * height, top * height))
        bend = (math.cos(angle) * wide * BUNDLE_SWAY, math.sin(angle) * wide * BUNDLE_SWAY)
        out.append(tongue(foot + off, tip, wide * size, rnd, bend))
    return out


def inlay(centre, radii, outline: list, lift: float = INLAY_LIFT):
    """A mark that lies in a rounded surface (an eye in a face of fire): the part of the ellipsoid
    `radii` round `centre` whose front (-Y) falls inside `outline` (x, z corners), `lift` proud of it,
    so it never stands off the surface as a blade from the side."""
    part = cs.ellipsoid(centre, tuple(r * (1.0 + lift) for r in radii), INLAY_DETAIL)
    count = len(outline)

    def inside(p) -> bool:
        hit = False
        for i in range(count):
            (x1, z1), (x2, z2) = outline[i], outline[(i + 1) % count]
            if (z1 > p.z) != (z2 > p.z) and p.x < x1 + (p.z - z1) * (x2 - x1) / (z2 - z1):
                hit = not hit
        return hit
    drop = [face for face in part.faces if face.calc_center_median().y > centre[1] or not inside(face.calc_center_median())]
    bmesh.ops.delete(part, geom=drop, context="FACES")
    return part


def ember(centre, radius: float, rnd) -> list:
    """A floating ember: a small splinter with two points, as its faces."""
    return [part for part, _ in ek.bipyramid(centre, radius, radius * EMBER_UP, radius * EMBER_DOWN, rnd, "ember", (0, 0, 0, 0),
                                              sides=EMBER_SIDES)]


def whirl_looks(char: dict) -> dict[str, cs.Look]:
    """The looks of the whirl's parts: flat tones (the same from every side, so the spin loops)."""
    return {f"{name}_{index}": ek.flat(tone) for name in WHIRL_RAMPS for index, tone in enumerate(char["ramps"][name])}


def whirl(src: cs.Source, rnd, char: dict, funnel: wh.Funnel, bands: list, cinders: list, embers: list, puffs: list) -> None:
    """The whirl of fire, one sector's tables set round the axis. `bands`: (tier, start, sweep, low,
    high, width, ramp, tone, out); `cinders`: (tier, angle, height, out, radius, tone) in the slag
    ramp's tones; `embers`: (tier, angle, height, out, radius) glowing; `puffs`: (angle, reach, radius,
    ramp, tone) at the foot."""
    parts: list[wh.Part] = []
    for tier, start, sweep, low, high, width, ramp, tone, out in bands:
        top = len(char["ramps"][ramp]) - 1
        sides = {side: f"{ramp}_{max(0, min(tone + step, top))}" for side, step in BAND_SIDES.items()}
        wisp = width < WISP         # a thin wisp is one tone all round (a dark inner side or lower line would read as a wire)
        if wisp:
            sides["in"] = sides["bottom"] = f"{ramp}_{tone - 1}"
        streaks = next((lines for least, lines in BAND_STREAKS if width >= least), ())
        parts += wh.band(funnel, f"whirl_{tier}", start, sweep, low, high, width, sides, out=out, lean=BAND_LEAN,
                         rim=BAND_RIM if tone < top else 0.0, shade=0.0 if wisp else BAND_SHADE, streaks=streaks)
    for tier, angle, height, out, radius, tone in cinders:
        turn = (rnd.uniform(0, 360), rnd.uniform(0, 360), rnd.uniform(0, 360))
        radii = tuple(radius * share for share in CINDER_SQUASH)
        parts.append((ek.hewn(funnel.spot(angle, height, out), radii, rnd, 5, keep=(0.45, 0.8), turn=turn, detail=1),
                      f"slag_{tone}", f"whirl_{tier}"))
    for tier, angle, height, out, radius in embers:
        parts += [(part, "glow", f"whirl_{tier}") for part in ember(funnel.spot(angle, height, out), radius, rnd)]
    for angle, reach, radius, ramp, tone in puffs:
        parts.append((wh.puff(wh.polar(angle, reach, radius * PUFF_HEIGHT), radius), f"{ramp}_{tone}", "whirl_1"))
    wh.build(src, parts)
