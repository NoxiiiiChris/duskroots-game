"""The Firnhauer's modelled effects per key pose (pure Python; actions.py keys them on the FX objects fx.py
builds, creature_fx.build_fx_actions). The calf plays the snow shower's snow at its own size.

User decisions (character.json decisions.fx, 2026-10-29): stomp = a ring of upturned snow slabs to about 3 m
round the forefeet, a crack star under the slam, clumps and settling snow dust; ice spikes = five spikes in a
line of about 4 m from the tusks' strike, breaking out one after another, larger ahead, standing briefly and
shattering into splinters; frost breath = soft cloud puffs streaming from the trunk's tip in a cone of about
3 m with glittering ice crystals in it; the charge hit = snow clumps and ice splinters thrown forward from the
tusks' hit with a dust cloud; the snow shower = snow sucked up, blown in arcs over back and crest, trickling
down; clear_patch = snow and powder pushed aside on each shove and flung forward at the end. Lasting marks are
effects of their own the game lays on the ground (only_fx clips): the crack star heals, the frost crust grows,
stands for a while and thaws (terrain changes only temporary, nothing is saved). The cracks and the ice glow
ice-blue in the energy band (the crystals' glow).

Positions are in the direction root's space (master metres, the figure facing -Y, +Z up); the points the
effects start from are measured on the master per key pose (fx_anchors.py -> character.json "fx_anchors"), so
they follow the clips as built. Sizes and speeds are the adult's, scaled for the calf (Ctx.scale).

    python3 tools/blender_pixel/characters/firnhauer/fx_clips.py   # writes the FX specs into character.json
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))
from clip_motion import burst, envelope, fall, puffs, shockwave  # noqa: E402


def _numbered(prefix: str, count: int) -> list[str]:
    return [f"{prefix}_{i + 1}" for i in range(count)]


# the FX objects (fx.py builds them under these names)
CLUMPS = _numbered("Clump", 10)       # snow and ground torn out (the ground's texture)
DUST = _numbered("Dust", 6)           # snow dust (fx_ground dust: the ground's own dust tone)
SHOCK, RING_BONE = "Shock", "Ring"
SHOCK_SLABS = 14
SLAB_BONES = _numbered("Slab", SHOCK_SLABS)
CRACK = "Crack"
SPIKES = _numbered("Spike", 5)
SPLINTERS = _numbered("Splinter", 10)
FROST = _numbered("Frost", 12)        # the frost breath's soft cloud puffs
GLINTS = _numbered("Glint", 8)        # the glittering ice crystals in it
CRUST = "Crust"
SNOW = _numbered("Snow", 10)          # snow balls carried by the trunk
POWDER = _numbered("Powder", 6)       # soft snow powder

GRAVITY_GAME = 9.81                   # m/s^2 the thrown pieces fall with, in game metres
# stomp
SHOCK_REST = 1.6                      # m master: the ring's rest radius (its slabs keep this size)
SHOCK_RADIUS_GAME = 3.0               # game m: how far the ring runs out round the forefeet (user 2026-10-29)
SHOCK_LIFE = 0.45
# the ring sinks into the snow in the stomp's last two poses (user 2026-10-29): first the slabs half their height (the
# flat ring stays), then the whole ring below the snow (m master; a slab stands about 0.4 m)
SLAB_SINK, RING_SINK = 0.2, 0.45
STOMP_CLUMPS = dict(speed=3.2, lift=4.4, life=0.55)
STOMP_DUST = dict(spread=1.4, life=0.5, rise=0.5, drift=1.6)
# ice spikes: five in a line of about 4 game m from the tusks' strike, one per beat, larger ahead
SPIKE_START = 1.0                     # m master ahead of the strike: the first spike
SPIKE_GAP_GAME = 0.8                  # game m between two spikes (five reach about 4 m)
SPIKE_BEAT = 0.1                      # s between two spikes breaking out
SPIKE_RISE = 0.1                      # s a spike takes to break out
SPIKE_SINK = 0.45                     # share of its height a spike stands lower as it starts to break out
SPIKE_STAND = 0.7                     # s after the strike the spikes shatter
SPIKE_HEIGHTS = (1.9, 2.3, 2.7, 3.1, 3.5)     # m master: larger ahead (fx.py builds them)
SPLINTER_FLIGHT = dict(speed=2.6, lift=4.0, life=0.4)
STRIKE_CLUMPS = dict(speed=2.4, lift=4.0, life=0.45, spread=220.0)
STRIKE_DUST = dict(spread=0.6, life=0.5, rise=0.4, drift=0.9)
# frost breath: a cone of about 3 game m, the puffs sinking toward the snow
BREATH_REACH_GAME = 3.0
BREATH_SINK = 0.35                    # m master the cloud's far end still hovers over the snow
BREATH_GROW = (0.4, 2.2)              # a puff's scale at the tip and at the far end
BREATH_WIDTH = 1.4                    # m master the cone is wide either side at its far end
BREATH_FADE = 0.15                    # it shrinks away over the last share of its way
GLINT_SIDE = 0.35                     # m master the crystals wander off the cone's middle line
BREATH_PERIOD = 0.8                   # s a puff takes from the tip to the far end (the hold's length)
# charge hit
HIT_SPLINTERS = dict(speed=3.6, lift=3.6, life=0.6, spread=140.0)
HIT_CLUMPS = dict(speed=3.0, lift=4.4, life=0.6, spread=160.0)
HIT_DUST = dict(spread=0.5, life=0.6, rise=0.5, drift=1.0)
HIT_PIECES = 6
# snow shower
SUCK_RING = 0.5                       # m master round the scoop the snow is sucked from
BLOW = dict(speed=3.5, lift=5.5, spread=50.0)
BLOW_HEADINGS = (180.0, 215.0, 145.0)  # over the back, then to its right and to its left (deg, 0 = forward)
TRICKLE_SPREAD = 1.0
# clear_patch
SHOVE = dict(speed=2.2, lift=3.0, life=0.45, spread=50.0)
SHOVE_HEADING = 70.0                  # deg off forward the snow flies on a shove (+ = to its left)
FLING = dict(speed=3.0, lift=3.4, life=0.5, spread=60.0)
FLING_DUST = dict(spread=0.4, life=0.5, rise=0.4, drift=1.2)


@dataclass
class Ctx:
    """One clip as the effects see it: the key poses' start times (s), the measured points per pose, the size
    against the adult's, master metres per game metre, the body's way forward per pose (master m) and the clip's
    game events (ms)."""
    starts: list
    total: float
    anchors: dict
    scale: float
    per_game_m: float
    walked: list
    events: dict

    def at(self, point: str, k: int) -> tuple:
        return tuple(self.anchors[point][k])

    def pose_at(self, t: float) -> int:
        """The key pose shown at t (s)."""
        return max(k for k, s in enumerate(self.starts) if s <= t + 1e-9)

    def event(self, key: str, index: int | None = None) -> float:
        value = self.events[key]
        return (value[index] if index is not None else value) / 1000.0

    @property
    def gravity(self) -> float:
        return GRAVITY_GAME * self.per_game_m

    def sized(self, values: dict, angles: bool = True) -> dict:
        """A motion's distances and speeds at this figure's size; times and angles stay (a burst's spread is an
        angle, angles=False: a puffs' spread is a distance)."""
        keep = ("life", "heading") + (("spread",) if angles else ())
        return {k: (v if k in keep else v * self.scale) for k, v in values.items()}


def _ground(p: tuple) -> tuple:
    return (p[0], p[1], 0.0)


def _mid(a: tuple, b: tuple) -> tuple:
    return tuple((x + y) / 2.0 for x, y in zip(a, b))


def _moved(part: dict, dy: float) -> dict:
    """Effect entries shifted along the root's Y: a world-fixed piece while the body walks on."""
    return {n: {**ch, "loc": (ch["loc"][0], ch["loc"][1] + dy, ch["loc"][2])} for n, ch in part.items()}


# ---------------------------------------------------------------- clips
def stomp(c: Ctx, k: int) -> dict:
    t, t0 = c.starts[k], c.event("impact_ms")
    hit = c.pose_at(t0)
    centre = _ground(_mid(c.at("foot_fl", hit), c.at("foot_fr", hit)))
    out = {}
    if t >= t0:
        out[CRACK] = {"loc": centre}
    ring = shockwave(SHOCK, RING_BONE, SLAB_BONES, SHOCK_REST * c.scale, t, t0,
                     SHOCK_RADIUS_GAME * c.per_game_m * c.scale, SHOCK_LIFE, centre)
    if ring and k == len(c.starts) - 2:   # it sinks into the snow instead of vanishing with the clip
        for bone in SLAB_BONES:
            ch = ring[SHOCK]["bones"][bone]
            ch["loc"] = (ch["loc"][0], ch["loc"][1], ch["loc"][2] - SLAB_SINK * c.scale)
    elif ring and k == len(c.starts) - 1:
        ring[SHOCK]["loc"] = (centre[0], centre[1], -RING_SINK * c.scale)
    out.update(ring)
    out.update(burst(CLUMPS, t, t0, (centre[0], centre[1], 0.1 * c.scale), gravity=c.gravity,
                     **c.sized(STOMP_CLUMPS)))
    out.update(puffs(DUST, t, t0 + 0.1, centre, **c.sized(STOMP_DUST, angles=False)))
    return out


def _spike_spots(c: Ctx) -> tuple[list[tuple], tuple]:
    """Where the spikes break out (a line ahead of the tusks' strike) and the strike itself."""
    hit = c.pose_at(c.event("impact_ms"))
    strike = _ground(_mid(c.at("tusk_low_l", hit), c.at("tusk_low_r", hit)))
    gap = SPIKE_GAP_GAME * c.per_game_m * c.scale
    return [(strike[0], strike[1] - SPIKE_START * c.scale - i * gap, 0.0) for i in range(len(SPIKES))], strike


def ice_spikes(c: Ctx, k: int) -> dict:
    t, t0 = c.starts[k], c.event("impact_ms")
    spots, strike = _spike_spots(c)
    shatter = t0 + SPIKE_STAND
    out = {}
    for i, (name, spot) in enumerate(zip(SPIKES, spots)):
        ti = t0 + SPIKE_BEAT * i
        if ti <= t < shatter:
            grown = envelope(t, [(ti, 0.0), (ti + SPIKE_RISE, 1.0)])
            out[name] = {"loc": (spot[0], spot[1], -SPIKE_SINK * (1.0 - grown) * SPIKE_HEIGHTS[i] * c.scale),
                         "rot": (0.0, 0.0, 37.0 * i), "scale": 0.7 + 0.3 * grown}
    for i, spot in enumerate(spots):
        pair = SPLINTERS[2 * i:2 * i + 2]
        top = (spot[0], spot[1], 0.6 * SPIKE_HEIGHTS[i] * c.scale)
        out.update(burst(pair, t, shatter, top, gravity=c.gravity, heading=72.0 * i, **c.sized(SPLINTER_FLIGHT)))
    out.update(burst(CLUMPS[:6], t, t0, (strike[0], strike[1], 0.08 * c.scale), gravity=c.gravity,
                     **c.sized(STRIKE_CLUMPS)))
    out.update(puffs(DUST[:4], t, t0, strike, **c.sized(STRIKE_DUST, angles=False)))
    return out


def _breath_flat(c: Ctx, k: int) -> tuple[float, float]:
    """The trunk's aim at pose k laid flat on the ground, from its root to its tip (the scoop at the tip folds
    up and back while it breathes, so its own direction does not say where the trunk points)."""
    tip, root = c.at("trunk_tip", k), c.at("trunk_root", k)
    dx, dy = tip[0] - root[0], tip[1] - root[1]
    n = math.hypot(dx, dy)
    return (dx / n, dy / n) if n > 1e-3 else (0.0, -1.0)


def _breath(c: Ctx, k_from: int, ages: list[float], names: list[str], side: float, fade: float) -> dict:
    """Puffs (or crystals) at `ages` (0 at the tip, 1 at the far end) streaming from the tip of pose k_from."""
    tip = c.at("trunk_tip", k_from)
    fx, fy = _breath_flat(c, k_from)
    reach = BREATH_REACH_GAME * c.per_game_m * c.scale
    hover = BREATH_SINK * c.scale
    out = {}
    for i, (name, u) in enumerate(zip(names, ages)):
        if not 0.0 <= u < 1.0:
            continue
        fan = 2.0 * ((0.618 * i) % 1.0) - 1.0          # each puff its own way across the cone (-1 .. 1)
        off = (BREATH_WIDTH * fan * u + side * math.sin(2.3 * i + 5.0 * u)) * c.scale
        z = tip[2] + (hover - tip[2]) * u ** 1.5
        size = (BREATH_GROW[0] + (BREATH_GROW[1] - BREATH_GROW[0]) * u) * min(1.0, (1.0 - u) / BREATH_FADE) * fade
        if size <= 0.01:
            continue
        out[name] = {"loc": (tip[0] + fx * reach * u - fy * off, tip[1] + fy * reach * u + fx * off, z),
                     "rot": (25.0 * i, 40.0 * u, 57.0 * i + 90.0 * u), "scale": size}
    return out


def _stream(c: Ctx, t: float, period: float, k_from: int, fade: float = 1.0, renew: bool = True) -> dict:
    """Every puff and crystal of the stream at t: puff i is (t / period + i / n) of the way along, a puff past
    the far end leaves the tip again (renew) or is gone (the breath runs out)."""
    def ages(n: int, shift: float) -> list[float]:
        return [(t / period + (i + shift) / n) % 1.0 if renew else t / period + (i + shift) / n for i in range(n)]
    return {**_breath(c, k_from, ages(len(FROST), 0.0), FROST, 0.0, fade),
            **_breath(c, k_from, ages(len(GLINTS), 0.5), GLINTS, GLINT_SIDE, fade)}


def frost_breath_in(c: Ctx, k: int) -> dict:
    """The breath is held: only the last pose (the trunk aims ahead) lets the first puffs out."""
    if k < len(c.starts) - 1:
        return {}
    return _breath(c, k, [0.05, 0.15], FROST[:2], 0.0, 1.0)


def frost_breath(c: Ctx, k: int) -> dict:
    """The hold the game keeps: the stream runs the loop's length once, so it closes on itself."""
    return _stream(c, c.starts[k], c.total, k)


def frost_breath_out(c: Ctx, k: int) -> dict:
    """The breath runs out: the puffs out already drift on and fade, no new one leaves the tip."""
    t = c.starts[k]
    return _stream(c, t, BREATH_PERIOD, 0, fade=1.0 - t / c.total, renew=False)


def _charge_hit(c: Ctx, k: int, side: str) -> dict:
    t, t0 = c.starts[k], c.event("impact_ms")
    hit = c.pose_at(t0)
    tip = c.at(f"tusk_front_{side}", hit)
    out = {**burst(SPLINTERS[:HIT_PIECES], t, t0, tip, gravity=c.gravity, **c.sized(HIT_SPLINTERS)),
           **burst(CLUMPS[:HIT_PIECES], t, t0, (tip[0], tip[1], 0.1 * c.scale), gravity=c.gravity,
                   **c.sized(HIT_CLUMPS)),
           **puffs(DUST[:4], t, t0 + 0.1, _ground(tip), **c.sized(HIT_DUST, angles=False))}
    return _moved(out, c.walked[k] - c.walked[hit])   # the pieces stay where they flew while it charges on


def charge_hit_l(c: Ctx, k: int) -> dict:
    return _charge_hit(c, k, "l")


def charge_hit_r(c: Ctx, k: int) -> dict:
    return _charge_hit(c, k, "r")


def snow_shower(c: Ctx, k: int) -> dict:
    """Pose roles (idles.snow_shower): 1 the scoop opens, 2 suck, 3 lift, 5 blow, 6 sweep right, 7 sweep left,
    8 the shake (the snow trickles down to the end)."""
    s, t = c.starts, c.starts[k]
    out = {}
    spot = _ground(c.at("trunk_tip", 2))
    if s[1] <= t < s[3]:
        u = (t - s[1]) / (s[3] - s[1])
        tip = c.at("trunk_tip", k)
        for i, name in enumerate(SNOW[:5] + POWDER[:2]):
            a = 2.0 * math.pi * i / 7.0
            src = (spot[0] + SUCK_RING * c.scale * math.cos(a), spot[1] + SUCK_RING * c.scale * math.sin(a), 0.05)
            out[name] = {"loc": tuple(p + (q - p) * u for p, q in zip(src, tip)), "rot": (30.0 * i, 0.0, 50.0 * u),
                         "scale": 1.0 - 0.6 * u}
    life = s[8] - s[5] - 0.01            # the blown snow is gone when the shake starts
    for wave, (names, pose) in enumerate(((SNOW[:4], 5), (SNOW[4:7], 6), (SNOW[7:10], 7))):
        out.update(burst(names, t, s[pose], c.at("trunk_tip", pose), gravity=c.gravity, life=life,
                         heading=BLOW_HEADINGS[wave], **c.sized(BLOW)))
    if s[5] <= t < s[8]:                       # powder blown along the arc onto the crest
        u = (t - s[5]) / (s[8] - s[5])
        tip, crest = c.at("trunk_tip", 5), c.at("crest_top", k)
        for i, name in enumerate(POWDER[:3]):
            w = min(1.0, u + 0.2 * i)
            arc = 0.6 * c.scale * math.sin(math.pi * w)
            out[name] = {"loc": (tip[0] + (crest[0] - tip[0]) * w, tip[1] + (crest[1] - tip[1]) * w,
                                 tip[2] + (crest[2] - tip[2]) * w + arc), "rot": (0.0, 0.0, 60.0 * i),
                         "scale": 0.8 + 0.8 * w}
    crest = c.at("crest_top", k)
    trickle = fall(POWDER[3:] + SNOW[:3], t, s[8], c.total - s[8], crest[2], TRICKLE_SPREAD * c.scale)
    out.update({n: {**ch, "loc": (ch["loc"][0] + crest[0], ch["loc"][1] + crest[1], ch["loc"][2])}
                for n, ch in trickle.items()})
    return out


def clear_patch(c: Ctx, k: int) -> dict:
    """Each shove throws snow and powder to the side it sweeps to (left, right, left, right), the fling throws
    the gathered snow forward."""
    t = c.starts[k]
    out = {}
    snow = (SNOW[0:3], SNOW[3:6], SNOW[6:9], SNOW[0:3])
    powder = (POWDER[0:2], POWDER[2:4], POWDER[4:6], POWDER[0:2])
    for j in range(len(c.events["shove_ms"])):
        t0 = c.event("shove_ms", j)
        tip = _ground(c.at("trunk_tip", c.pose_at(t0)))
        heading = SHOVE_HEADING * (1 if j % 2 == 0 else -1)
        out.update(burst(snow[j], t, t0, (tip[0], tip[1], 0.1 * c.scale), gravity=c.gravity, heading=heading,
                         **c.sized(SHOVE)))
        out.update(puffs(powder[j], t, t0, tip, spread=0.3 * c.scale, life=SHOVE["life"], rise=0.3 * c.scale,
                         drift=0.8 * c.scale))
    t0 = c.event("fling_ms")
    tip = c.at("trunk_tip", c.pose_at(t0))
    out.update(burst(SNOW[3:10], t, t0, (tip[0], tip[1], max(tip[2], 0.1 * c.scale)), gravity=c.gravity,
                     **c.sized(FLING)))
    out.update(puffs(POWDER[2:6], t, t0, _ground(tip), **c.sized(FLING_DUST, angles=False)))
    return out


def crack_star(c: Ctx, k: int) -> dict:
    """The stomp's lasting mark (only_fx, the game lays it where the forefeet slammed): it stands, then heals
    by shrinking toward its middle."""
    return {CRACK: {"loc": (0.0, 0.0, 0.0), "scale": CRACK_HEAL[k]}}


def ice_crust(c: Ctx, k: int) -> dict:
    """The frost breath's crust (only_fx, the game lays it where the breath meets the snow): it grows, stands
    and thaws."""
    return {CRUST: {"loc": (0.0, 0.0, 0.0), "rot": (0.0, 0.0, 0.0), "scale": CRUST_SIZE[k]}}


CRACK_HEAL = (1.0, 0.85, 0.68, 0.5, 0.32, 0.15)
CRUST_SIZE = (0.3, 0.55, 0.8, 1.0, 1.0, 0.8, 0.6, 0.4, 0.2)

# clip -> (pose effects, its FX objects, fx_ground, ground_mask)
CLIPS = {
    "stomp": (stomp, [SHOCK, CRACK, *CLUMPS, *DUST], True, True),
    "ice_spikes": (ice_spikes, [*SPIKES, *SPLINTERS, *CLUMPS[:6], *DUST[:4]], True, True),
    "frost_breath_in": (frost_breath_in, FROST[:2], False, False),
    "frost_breath": (frost_breath, [*FROST, *GLINTS], False, False),
    "frost_breath_out": (frost_breath_out, [*FROST, *GLINTS], False, False),
    "charge_hit_l": (charge_hit_l, [*SPLINTERS[:HIT_PIECES], *CLUMPS[:HIT_PIECES], *DUST[:4]], True, True),
    "charge_hit_r": (charge_hit_r, [*SPLINTERS[:HIT_PIECES], *CLUMPS[:HIT_PIECES], *DUST[:4]], True, True),
    "snow_shower": (snow_shower, [*SNOW, *POWDER], False, True),
    "clear_patch": (clear_patch, [*SNOW, *POWDER], False, True),
    "crack_star": (crack_star, [CRACK], True, True),
    "ice_crust": (ice_crust, [CRUST], False, True),
}
# the calf: only the snow shower's snow (user 2026-10-29)
CALF_CLIPS = ("snow_shower",)
ANCHORED = {"firnhauer": tuple(c for c in CLIPS if c not in ("crack_star", "ice_crust")),
            "firnhauer_calf": CALF_CLIPS}
# the lasting marks the game lays on the ground: clip -> (pose times ms, semantics, phases, note)
ONLY_FX = {
    "crack_star": ([100, 200, 200, 200, 200, 200], ["stands", "heals", "heals", "heals", "heals", "nearly gone"],
                   {"stand": [0, 0], "heal": [1, 5]},
                   "the stomp's crack star (user 2026-10-29: terrain changes only temporary): the game lays it where "
                   "the forefeet slammed at impact_ms, holds the stand pose a while, then plays the heal"),
    "ice_crust": ([200, 200, 200, 200, 200, 200, 200, 200, 200],
                  ["grows", "grows", "grows", "grown", "stands", "thaws", "thaws", "thaws", "nearly gone"],
                  {"grow": [0, 3], "stand": [4, 4], "thaw": [5, 8]},
                  "the frost breath's ice crust (user 2026-10-29: it grows while the breath streams, stays about 20 s "
                  "as a ground effect, then thaws): the game lays it where the breath meets the snow"),
}


def ctx(char: dict, clip: str, scale: float, per_game_m: float, walked: list | None = None) -> Ctx:
    spec = char["animations"][clip]
    durations = spec["frame_durations_ms"]
    starts = [sum(durations[:i]) / 1000.0 for i in range(len(durations))]
    return Ctx(starts, sum(durations) / 1000.0, char.get("fx_anchors", {}).get(clip, {}), scale, per_game_m,
               walked or [0.0] * len(durations), spec.get("game", {}).get("events", {}))


def poses(char: dict, clip: str, scale: float, per_game_m: float, walked: list | None = None) -> list[dict]:
    """The clip's effect part per key pose ({object: channels}, objects left out are hidden)."""
    c = ctx(char, clip, scale, per_game_m, walked)
    return [CLIPS[clip][0](c, k) for k in range(len(c.starts))]


# ---------------------------------------------------------------- character.json
GLOW_BAND = [150, 225, 255]   # the energy band: ice-blue like his crystals (user 2026-10-29), cracks and ice facets
FX_BANDS = {"ice": [40, 210, 110], "snow": [230, 200, 30], "frost": [30, 110, 250], "powder": [250, 120, 40],
            "dust": [200, 80, 220],
            "note": "marker colours of the Firnhauer's own FX meshes (toon-lit like the body), far from the snow and "
                    "stone sets' texels so the post tells them apart; the post gives each its fx_looks colour, "
                    "frost and powder are soft (fx_soft), dust takes the ground's dust tone (fx_ground dust); "
                    "glowing parts use the energy band, parts torn from the ground wear the ground"}
FX_LOOKS = {"ice": [130, 182, 232], "snow": [232, 238, 246], "frost": [206, 228, 248], "powder": [240, 245, 252]}
FX_SOFT = ["frost", "powder"]
FX_GROUND = {"default": "snow", "preview_sets": ["snow", "stone"],
             "dust": {"band": "dust", "lighten": 0.35, "from_side": []},
             "note": "what is torn out of the ground wears the texture of the ground it happens on (user 2026-10-29: "
                     "snow, and stone where the snow is thin; no frozen-earth set exists)"}
FX_CANVAS_SCALE = 2           # the ice spikes run about 4 game m ahead of the tusks, beyond the frame


def _only_fx_spec(prefix: str, name: str) -> dict:
    durations, semantics, phases, note = ONLY_FX[name]
    n = len(durations)
    return {"action": f"{prefix}_{name.upper()}", "frame_start": 1, "frame_end": 2 * n,
            "sample_frames": [1 + 2 * k for k in range(n)], "fps": 10, "loop": False,
            "frame_durations_ms": durations, "frame_semantics": semantics, "frame_count_rationale": note,
            "phases": phases, "only_fx": True,
            "game": {"height_px": [0] * n, "movement_weights": [0] * n}}


def write(character: str, clips: tuple) -> list[str]:
    """The FX declarations of `clips` (and the lasting marks among them) into the character's character.json."""
    path = TOOLS / "characters" / character / "character.json"
    char = json.loads(path.read_text())
    char["bands"]["glow"] = GLOW_BAND
    out = {}
    for key, value in char.items():
        if key == "animations":
            out.update(fx_bands=FX_BANDS, fx_looks=FX_LOOKS, fx_soft=FX_SOFT, fx_canvas_scale=FX_CANVAS_SCALE)
            if any(CLIPS[c][2] for c in clips):
                out["fx_ground"] = FX_GROUND
        if key not in ("fx_bands", "fx_looks", "fx_soft", "fx_canvas_scale", "fx_ground"):
            out[key] = value
    anims = out["animations"]
    for clip in clips:
        if clip in ONLY_FX and clip not in anims:
            anims[clip] = _only_fx_spec(char["prefix"], clip)
        _, objects, ground, mask = CLIPS[clip]
        anims[clip].update(fx=objects, fx_ground=ground, ground_mask=mask)
    mount = out.get("mount")
    if mount:
        mount["except"] = sorted(set(mount["except"]) | {c for c in clips if c in ONLY_FX})
    path.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n")
    return list(clips)


if __name__ == "__main__":
    print("adult:", ", ".join(write("firnhauer", tuple(CLIPS))))
    print("calf:", ", ".join(write("firnhauer_calf", CALF_CLIPS)))
