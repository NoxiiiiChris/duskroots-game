"""Markings of the fish morphs (plain Python): which flat colour every face of a fish wears.

A morph (`morphs.py`) names its colours and stacks marking layers; every body face asks the layers in order
where it sits (anatomy.Face.at: body position s, theta round the section, v the share of the contour height,
+ above the axis, - below, the side) and the last layer that claims it wins. Markings are placed by anatomy,
as on a real fish: zones by the height on the flank, spots in the regions where the species carries them
(seeded per side, so the two flanks differ like a real fish's), bars as wedges from the back, the lateral
band along the lateral line, koi patches drawn as ellipses round the back, mottling as cells darker toward
the back, the mirror carp's large scales in their rows, photophores in their rows. Fins wear rays, rims,
leading edges, spots and blotches. Flat tones only: the C+ post lights them (creature_cplus.Look).
"""
from __future__ import annotations

import math
import random
from dataclasses import dataclass, field
from typing import Callable

from anatomy import Face, curve

Tone = str
Depth = Callable[[float], float]   # s -> the contour's height above (or depth below) the axis, a share of SL

SPOT_JITTER = 0.8      # a spot moves at most this share of the grid spacing from its cell's centre
MIN_DEPTH = 0.05       # contour heights below this share of SL count as this (the snout tip, the peduncle)
GILL_BOW = 0.035       # the gill cover's rim bows forward by this share of SL at mid-height
GILL_V = (-0.85, 0.75) # ... from this low to this high on the flank (v)
MOUTH_LEAD = 0.3       # the mouth line reaches its corner's height this soon after the snout tip
RAY_WIDTH = 0.18       # a fin ray's line: its share of the gap between two rays
SPOT_ROOT = 0.15       # fin spots start this far out from the root (q)
BASE_SHARE = 0.33      # a fin's base tone covers this share from the root
PUPIL = 0.28           # an eye's pupil: this share of the way from its front to its back


@dataclass
class Zones:
    """Back, flank and belly: the back above v = back(s), the belly below v = belly(s) (curves over s)."""
    back: Tone
    flank: Tone
    belly: Tone
    back_v: list = field(default_factory=lambda: [(0.0, 0.45), (1.0, 0.4)])
    belly_v: list = field(default_factory=lambda: [(0.0, -0.45), (1.0, -0.5)])

    def __post_init__(self) -> None:
        self._back, self._belly = curve(self.back_v), curve(self.belly_v)

    def tone(self, at: dict) -> Tone | None:
        if at["v"] >= self._back(at["s"]):
            return self.back
        if at["v"] <= self._belly(at["s"]):
            return self.belly
        return self.flank


@dataclass
class Band:
    """A band along the flank: v within width/2 of centre(s), between s0 and s1 (the rainbow's pink band)."""
    tone: Tone
    centre: list
    width: float
    s0: float = 0.0
    s1: float = 1.0

    def __post_init__(self) -> None:
        self._centre = curve(self.centre)

    def tone_at(self, at: dict) -> Tone | None:
        if self.s0 <= at["s"] <= self.s1 and abs(at["v"] - self._centre(at["s"])) <= self.width / 2:
            return self.tone
        return None


@dataclass
class Spots:
    """Round spots (radius a share of SL) on a jittered grid between s0..s1 and v0..v1, `share` of the grid's
    cells carry one; `halo`: a ring of that tone and width round each spot (the brown trout's red spots)."""
    tone: Tone
    radius: float
    spacing: float
    s0: float
    s1: float
    v0: float
    v1: float
    share: float = 0.7
    seed: int = 1
    halo: Tone | None = None
    halo_width: float = 0.0
    size_spread: float = 0.3
    stretch: float = 1.0           # > 1: spots longer than high (the pike's beans)
    _cache: dict = field(default_factory=dict, repr=False)

    def _spots(self, side: int, grid_depth: Depth) -> list:
        """The spots of one flank (seeded per side). The grid's rows are spaced by the dorsal contour's height
        on both halves of the flank, so a spot's place does not jump at the axis."""
        if side not in self._cache:
            rnd = random.Random(self.seed * 7919 + (1 if side > 0 else 2))
            spots = []
            s = self.s0
            while s <= self.s1:
                v = self.v0
                while v <= self.v1:
                    if rnd.random() < self.share:
                        js = s + (rnd.random() - 0.5) * self.spacing * SPOT_JITTER
                        jv = v + (rnd.random() - 0.5) * self.spacing * SPOT_JITTER / max(MIN_DEPTH, grid_depth(js))
                        r = self.radius * (1.0 + (rnd.random() - 0.5) * 2 * self.size_spread)
                        spots.append((js, jv, r))
                    v += self.spacing / max(MIN_DEPTH, grid_depth(s))
                s += self.spacing
            self._cache[side] = spots
        return self._cache[side]

    def tone_at(self, at: dict, depth_at: Depth, grid_depth: Depth) -> Tone | None:
        """depth_at(s): the contour height on this face's side of the axis (turns v into SL);
        grid_depth: the dorsal contour, which spaces the spots' grid."""
        best = None
        for js, jv, r in self._spots(at["side"], grid_depth):
            ds = (at["s"] - js) / self.stretch
            dv = (at["v"] - jv) * depth_at(at["s"])
            d = math.hypot(ds, dv)
            if d <= r:
                return self.tone
            if self.halo and d <= r + self.halo_width:
                best = self.halo
        return best


@dataclass
class Bars:
    """Vertical bars from the back down (the perch's wedges): centre s per bar, width at the back tapering to
    `taper` of it at v_low; they lean forward by `lean` (share of SL per unit of v)."""
    tone: Tone
    centres: list
    width: float
    v_high: float = 1.0
    v_low: float = -0.35
    taper: float = 0.35
    lean: float = 0.0

    def tone_at(self, at: dict) -> Tone | None:
        v = at["v"]
        if not self.v_low <= v <= self.v_high:
            return None
        k = (v - self.v_low) / (self.v_high - self.v_low)
        half = self.width / 2 * (self.taper + (1.0 - self.taper) * k)
        for c in self.centres:
            if abs(at["s"] - (c - self.lean * v)) <= half:
                return self.tone
        return None


@dataclass
class Patches:
    """Koi patches: ellipses in (s, theta) round the body: (s, theta, half length, half arc in degrees)."""
    tone: Tone
    blobs: list

    def tone_at(self, at: dict) -> Tone | None:
        for s, th, ls, lt in self.blobs:
            dth = ((at["theta"] - th + 180.0) % 360.0) - 180.0
            if ((at["s"] - s) / ls) ** 2 + (dth / lt) ** 2 <= 1.0:
                return self.tone
        return None


@dataclass
class Mottle:
    """Cells (Voronoi on (s, v) scaled to SL) in `tones`, dark to light: the darker the higher on the body
    (`back_bias`), as marbled or mottled fish are. `saddles`: s centres of dark saddles over the back."""
    tones: list
    cell: float
    seed: int = 3
    back_bias: float = 0.6
    saddles: list = field(default_factory=list)
    saddle_width: float = 0.05
    saddle_low: float = -0.1
    _cache: dict = field(default_factory=dict, repr=False)

    def _points(self, side: int) -> list:
        if side not in self._cache:
            rnd = random.Random(self.seed * 104729 + (1 if side > 0 else 2))
            pts = []
            n = int(1.0 / self.cell) + 2
            for i in range(n):
                for j in range(int(0.4 / self.cell) + 2):
                    pts.append(((i + rnd.random()) * self.cell, (j + rnd.random()) * self.cell - 0.2, rnd.random()))
            self._cache[side] = pts
        return self._cache[side]

    def tone_at(self, at: dict, depth_at: Depth) -> Tone | None:
        h = at["v"] * depth_at(at["s"])
        for c in self.saddles:
            if abs(at["s"] - c) < self.saddle_width * (0.4 + 0.6 * max(0.0, at["v"])) and at["v"] > self.saddle_low:
                return self.tones[0]
        near = min(self._points(at["side"]), key=lambda p: (p[0] - at["s"]) ** 2 + (p[1] - h) ** 2)
        lift = (at["v"] + 1.0) / 2.0
        value = near[2] * (1.0 - self.back_bias) + (1.0 - lift) * self.back_bias
        return self.tones[min(len(self.tones) - 1, int(value * len(self.tones)))]


@dataclass
class Scales:
    """The mirror carp's few large scales: rows along s at v, each an oval of `radius` with a rim tone."""
    tone: Tone
    rim: Tone
    rows: list                     # (v, s0, s1, count)
    radius: float
    rim_width: float = 0.25

    def tone_at(self, at: dict, depth_at: Depth) -> Tone | None:
        for v, s0, s1, count in self.rows:
            for i in range(count):
                cs = s0 + (s1 - s0) * (i + 0.5) / count
                d = math.hypot((at["s"] - cs) / 1.2, (at["v"] - v) * depth_at(at["s"]))
                if d <= self.radius:
                    return self.rim if d > self.radius * (1.0 - self.rim_width) else self.tone
        return None


@dataclass
class Dots:
    """Organs in rows (the lanternfish's photophores): (s0, s1, v, count) per row, radius a share of SL."""
    tone: Tone
    rows: list
    radius: float

    def tone_at(self, at: dict, depth_at: Depth) -> Tone | None:
        for s0, s1, v, count in self.rows:
            for i in range(count):
                cs = s0 + (s1 - s0) * i / max(1, count - 1)
                if math.hypot(at["s"] - cs, (at["v"] - v) * depth_at(at["s"])) <= self.radius:
                    return self.tone
        return None


@dataclass
class Lines:
    """The gill cover's rim (a curve at the head's end) and the mouth (from the snout tip to its corner)."""
    gill: Tone | None = None
    mouth: Tone | None = None
    gill_width: float = 0.012
    mouth_width: float = 0.09      # share of v

    def tone_at(self, at: dict) -> Tone | None:
        s, v = at["s"], at["v"]
        if self.gill:
            rim = at["head"] - GILL_BOW * (1.0 - v * v)
            if abs(s - rim) <= self.gill_width and GILL_V[0] < v < GILL_V[1]:
                return self.gill
        if self.mouth:
            ms, mv = at["mouth"]
            if s <= ms and abs(v - mv * min(1.0, s / ms + MOUTH_LEAD)) <= self.mouth_width:
                return self.mouth
        return None


@dataclass
class FinLook:
    """A fin's colours: membrane, rays (every ray a thin line), a rim at the outer edge, a leading edge,
    spots (in r, q), a blotch (r0, r1, q0, q1), and bands across the rays (q positions)."""
    membrane: Tone
    ray: Tone | None = None
    rim: Tone | None = None
    rim_width: float = 0.18
    lead: Tone | None = None
    lead_width: float = 0.12
    spots: Tone | None = None
    spot_grid: tuple = (5, 3)
    spot_size: float = 0.3
    blotch: Tone | None = None
    blotch_box: tuple = (0.7, 1.0, 0.25, 0.8)
    bands: Tone | None = None
    band_at: tuple = ()
    band_width: float = 0.1
    base: Tone | None = None       # a tone near the root (the first third)

    def tone_at(self, at: dict) -> Tone:
        r, q, rays = at["r"], at["q"], at["rays"]
        r0, r1, q0, q1 = self.blotch_box
        if self.blotch and r0 <= r <= r1 and q0 <= q <= q1:
            return self.blotch
        if self.rim and q >= 1.0 - self.rim_width:
            return self.rim
        # the leading edge: a caudal fin has two, its lowest and its highest ray
        leading = r <= self.lead_width or (at["fin"] == "caudal" and r >= 1 - self.lead_width)
        if self.lead and leading:
            return self.lead
        if self.bands and any(abs(q - b) <= self.band_width / 2 for b in self.band_at):
            return self.bands
        if self.spots:
            gr, gq = self.spot_grid
            cr, cq = r * gr, q * gq
            offset = 0.5 if int(math.floor(cq)) % 2 else 0.0   # every other row shifted half a cell
            fr, fq = (cr + offset) - math.floor(cr + offset) - 0.5, cq - math.floor(cq) - 0.5
            if fr * fr + fq * fq <= self.spot_size ** 2 and q > SPOT_ROOT:
                return self.spots
        if self.ray and rays > 1 and abs(r * (rays - 1) - round(r * (rays - 1))) < RAY_WIDTH:
            return self.ray
        if self.base and q < BASE_SHARE:
            return self.base
        return self.membrane


@dataclass
class Morph:
    """One colour morph of a species: its colours (name -> sRGB), the body's layers (bottom first), fin looks
    (by fin name, "*" for the rest), eyes, barbels and scutes, and the colours that glow."""
    name: str
    label: str
    colours: dict
    body: list
    fins: dict
    iris: Tone
    pupil: Tone
    barbel: Tone | None = None
    scute: Tone | None = None
    growths: dict = field(default_factory=dict)   # growth row name -> tone (crystals, moss); else `scute`
    glow: tuple = ()
    source: str = ""               # the real variant it follows

    def tone(self, face: Face, depth_up: Depth, depth_down: Depth) -> Tone | None:
        part, at = face.part, face.at
        if part == "body":
            depth_at = depth_up if at["v"] >= 0 else depth_down
            chosen = None
            for layer in self.body:
                if isinstance(layer, Spots):
                    t = layer.tone_at(at, depth_at, depth_up)
                elif isinstance(layer, (Mottle, Scales, Dots)):
                    t = layer.tone_at(at, depth_at)
                elif isinstance(layer, Zones):
                    t = layer.tone(at)
                else:
                    t = layer.tone_at(at)
                if t is not None:
                    chosen = t
            return chosen
        if part == "eye":
            return self.pupil if at["phi"] <= PUPIL else self.iris
        if part.startswith("barbel"):
            return self.barbel
        if part in self.growths:
            return self.growths[part]
        if part.startswith("scute"):
            return self.scute
        look = self.fins.get(part) or self.fins["*"]
        return look.tone_at(at)
