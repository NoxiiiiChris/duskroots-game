"""The Duskroot fish kinds: the real species of `species.py` made into Duskroot creatures (plain Python).

User 2026-10-23, after the first round looked "too normal, the Duskroot touch is missing" (mock-up
build/fish/touch_mockup.png, direction D): like the new creatures (Documentation/domains/entities/
new-creatures-brief.md: stylized, never chibi, the signature feature exaggerated as a clear shape, the
element built into the body as a material), every kind keeps its species' anatomy but stands bolder: a
deeper body, a thinner peduncle, larger fins and its own signature pushed further, and it carries ONE
element (the one that fits its water) as growths on the body (slag, slate, ice crystals, moss, pebbles,
moonstone, dripstone) and in its colours. Only the elements that glow (flame, frost, sun, moon, star) give a
kind glowing detail; its morphs (`morphs.py`) stay colour variants within the element. The names are
proposals for the review sheet.
"""
from __future__ import annotations

import copy
from dataclasses import dataclass

import species
from anatomy import Anatomy, Scutes

# How much bolder than the real fish: body depth between head and peduncle, the peduncle's depth, the fins'
# and the caudal fin's length (user pick D: stylized, adult proportions; eyes stay their real size).
DEPTH = 1.12
PEDUNCLE = 0.82
FINS = 1.3
CAUDAL = 1.35


@dataclass
class Kind:
    name: str
    label: str
    species: str
    element: str
    anatomy: Anatomy


def _scale(curve_points: list, k, s_lo: float = 0.0, s_hi: float = 1.0) -> list:
    return [(s, v * (k(s) if callable(k) else k) if s_lo <= s <= s_hi else v) for s, v in curve_points]


def stylise(a: Anatomy, depth: float = DEPTH, fins: float = FINS, caudal: float = CAUDAL,
            peduncle: float = PEDUNCLE) -> Anatomy:
    """The bolder copy of a real anatomy: the middle of the body deeper, the peduncle thinner, every fin
    longer. A kind pushes its own signature further on top (the functions below)."""
    b = copy.deepcopy(a)

    def body(s: float) -> float:
        if s < 0.12:
            return 1.0 + (depth - 1.0) * s / 0.12
        if s > 0.8:
            return depth + (peduncle - depth) * (s - 0.8) / 0.2
        return depth

    b.top, b.bottom = _scale(b.top, body), _scale(b.bottom, body)
    for f in b.fins:
        f.length = [(r, v * (caudal if f.kind == "caudal" else fins)) for r, v in f.length]
    return b


def _fin(a: Anatomy, name: str):
    return next(f for f in a.fins if f.name == name)


def _kind(name: str, label: str, element: str, sig, **bold) -> Kind:
    a = stylise(species.SPECIES[name], **bold)
    sig(a)
    return Kind(name, label, name, element, a)


# ---------------------------------------------------------------- signatures and growths
def _trout(a: Anatomy) -> None:
    """Glutforelle (flame): a crust of slag on the shoulders, the spawning male's high back."""
    a.top = _scale(a.top, 1.08, 0.2, 0.6)
    a.scutes = [Scutes("slag", 0.2, 0.4, 90.0, 4, 0.034, paired=False, height=0.95, lean=0.45, taper=0.35),
                Scutes("slag_side", 0.24, 0.38, 62.0, 3, 0.024, height=0.7, lean=0.4)]


def _perch(a: Anatomy) -> None:
    """Schieferbarsch (earth): the humped back higher, the spiny dorsal a comb of flint blades, slate
    plates along the back."""
    a.top = _scale(a.top, 1.12, 0.2, 0.5)
    spiny = _fin(a, "dorsal_spiny")
    spiny.notch, spiny.length = 0.48, [(r, v * 1.15) for r, v in spiny.length]
    a.scutes = [Scutes("slate", 0.17, 0.66, 66.0, 6, 0.03, height=0.32, lean=0.2, taper=0.25)]


def _pike(a: Anatomy) -> None:
    """Frosthecht (frost): the duck-bill longer and flatter, a crest of ice crystals along the back and a
    row of smaller ones on each shoulder."""
    a.top = _scale(a.top, 0.8, 0.0, 0.2)
    a.width = _scale(a.width, 1.25, 0.0, 0.16)
    a.scutes = [Scutes("crystal", 0.22, 0.64, 90.0, 7, 0.02, paired=False, height=3.2, lean=0.5, taper=0.6),
                Scutes("crystal_side", 0.3, 0.56, 40.0, 4, 0.014, height=2.4, lean=0.6)]


def _carp(a: Anatomy) -> None:
    """Moosrücken (nature): the carp's high back higher, moss cushions on it and one sprout."""
    a.top = _scale(a.top, 1.12, 0.22, 0.62)
    a.scutes = [Scutes("moss", 0.2, 0.38, 90.0, 4, 0.05, paired=False, height=0.55, taper=0.3),
                Scutes("moss_side", 0.22, 0.42, 58.0, 3, 0.036, height=0.5, taper=0.3),
                Scutes("sprout", 0.27, 0.31, 90.0, 1, 0.012, paired=False, height=5.0, lean=-0.2)]


def _wels(a: Anatomy) -> None:
    """Nebelwels (water): the head broader, the barbels longer, the long anal fin and the tail fraying
    into strands of mist."""
    a.width = _scale(a.width, 1.15, 0.0, 0.25)
    for b in a.barbels:
        b.length *= 1.3
    anal = _fin(a, "anal")
    anal.notch, anal.rays = 0.45, 14
    tail = _fin(a, "caudal")
    tail.notch, tail.rays = 0.4, 7


def _grayling(a: Anatomy) -> None:
    """Sonnensegel (sun): the sail even larger, swept back like a fan of rays."""
    sail = _fin(a, "dorsal")
    sail.length = [(r, v * 1.3) for r, v in sail.length]
    sail.notch = 0.12


def _rudd(a: Anatomy) -> None:
    """Mohnfeder (nature): the body deeper, the red fins cut into petals."""
    a.top = _scale(a.top, 1.08, 0.2, 0.7)
    a.bottom = _scale(a.bottom, 1.08, 0.2, 0.7)
    for f in a.fins:
        if f.name in ("caudal", "anal", "pelvic"):
            f.notch, f.rays = 0.35, 5 if f.name == "caudal" else 4


def _sturgeon(a: Anatomy) -> None:
    """Mondsteinstör (moon): the rostrum longer, the scutes grown into moonstone plates."""
    a.top = _scale(a.top, 0.85, 0.0, 0.16)
    a.bottom = _scale(a.bottom, 0.85, 0.0, 0.16)
    for row in a.scutes:
        row.radius *= 1.45
        row.height = 0.95
    # the shark tail keeps its real reach: the bold factor made the upper lobe a needle
    tail = _fin(a, "caudal")
    tail.length = [(0.0, 0.12), (0.35, 0.075), (0.7, 0.15), (1.0, 0.26)]
    tail.angle = [(0.0, -38.0), (0.35, -10.0), (0.7, 6.0), (1.0, 12.0)]


def _bullhead(a: Anatomy) -> None:
    """Kieselgroppe (earth): the flat head broader, pebbles bedded into head and back, the fans larger."""
    a.width = _scale(a.width, 1.12, 0.0, 0.3)
    _fin(a, "pectoral").length = [(r, v * 1.15) for r, v in _fin(a, "pectoral").length]
    a.scutes = [Scutes("pebble", 0.08, 0.3, 70.0, 3, 0.05, height=0.45, taper=0.3),
                Scutes("pebble_top", 0.12, 0.62, 90.0, 4, 0.045, paired=False, height=0.45, taper=0.4)]


def _cave_tetra(a: Anatomy) -> None:
    """Kristallsalmler (frost): crystals grown out of the skin where its eyes were."""
    a.scutes = [Scutes("crystal_eye", 0.07, 0.11, 34.0, 2, 0.045, height=2.4, lean=-0.25, taper=0.35),
                Scutes("crystal_crown", 0.13, 0.22, 90.0, 2, 0.035, paired=False, height=2.6, lean=0.3)]


def _cave_loach(a: Anatomy) -> None:
    """Tropfsteinschmerle (earth): the barbels longer (it feels its way), dripstone knobs along the back."""
    for b in a.barbels:
        b.length *= 1.4
    a.scutes = [Scutes("dripstone", 0.16, 0.6, 80.0, 5, 0.032, height=1.4, lean=0.35, taper=0.3)]


def _veil(a: Anatomy) -> None:
    """Mondschleier (moon): the veil fins as they are (already its signature), the moon on their rim."""


def _lantern(a: Anatomy) -> None:
    """Sternlaterne (star): its photophores are the stars (morphs.py), the body as the real lanternfish's."""


KINDS = {k.name: k for k in (
    _kind("trout", "Glutforelle", "flame", _trout),
    _kind("perch", "Schieferbarsch", "earth", _perch),
    _kind("pike", "Frosthecht", "frost", _pike),
    _kind("carp", "Moosrücken", "nature", _carp),
    _kind("wels", "Nebelwels", "water", _wels),
    _kind("grayling", "Sonnensegel", "sun", _grayling),
    _kind("rudd", "Mohnfeder", "nature", _rudd),
    _kind("sturgeon", "Mondsteinstör", "moon", _sturgeon),
    _kind("bullhead", "Kieselgroppe", "earth", _bullhead),
    _kind("cave_tetra", "Kristallsalmler", "frost", _cave_tetra),
    _kind("cave_loach", "Tropfsteinschmerle", "earth", _cave_loach),
    _kind("veil", "Mondschleier", "moon", _veil, fins=1.0, caudal=1.0),
    _kind("lantern", "Sternlaterne", "star", _lantern))}
