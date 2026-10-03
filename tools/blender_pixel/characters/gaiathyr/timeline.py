"""Gaiathyr's authored clips as data (pure Python): how long each lasts, what its poses show, which effect
objects it moves. The clip modules take their event times from here (Timeline.at), gaits.specs() writes the
character.json entries; every clip is sampled at the world's 100 ms beat (user 2026-10-02: idle and attacks
too, from the start).
"""
from __future__ import annotations

from dataclasses import dataclass

import fx_layout as fxl
from creature_gait import BEAT, KEY_GAP

GRID_EPS = 1e-6  # a time this close to a multiple of BEAT is on the beat


def action_name(clip: str) -> str:
    """walk_heavy_stop_l -> Walk_Heavy_Stop_L."""
    return "_".join(part.capitalize() for part in clip.split("_"))


@dataclass(frozen=True)
class Timeline:
    seconds: float
    marks: tuple[tuple[float, str], ...]     # (seconds, what the poses from here on show)
    why: str
    loop: bool = False
    fx: tuple[str, ...] = ()
    fx_ground: bool = False                  # it moves parts torn from the ground (rendered per ground set)
    ground_mask: bool = False                # whatever is below the ground is hidden
    travel: bool = False

    def __post_init__(self) -> None:
        """A mark names the pose that begins on it, so it has to lie on the beat (like the clip's end)."""
        for t, name in (*self.marks, (self.seconds, "the clip's end")):
            if abs(t / BEAT - round(t / BEAT)) > GRID_EPS:
                raise ValueError(f"{name} at {t} s is not on the {BEAT} s beat")

    def at(self, mark: str) -> float:
        """The second a mark begins."""
        return next(t for t, name in self.marks if name == mark)

    def poses(self) -> int:
        return int(round(self.seconds / BEAT))

    def semantics(self) -> list[str]:
        """What each pose shows: the mark that begins on it, else that mark and the poses since."""
        first = {int(round(t / BEAT)): name for t, name in self.marks}
        names, name, since = [], "", 0
        for i in range(self.poses()):
            name, since = (first[i], 0) if i in first else (name, since + 1)
            names.append(name if since == 0 else f"{name}.{since}")
        return names


_SHOCK = (fxl.SHOCKWAVE,)
_DEBRIS, _DUST, _CHIPS = tuple(fxl.DEBRIS_NAMES), tuple(fxl.DUST_NAMES), tuple(fxl.CHIP_NAMES)

CLIPS = {
    "stance": Timeline(BEAT, ((0.0, "stance"),),
                       "the natural knuckle stance every clip starts from and ends in; the review page's rest pose"),
    # ---------------------------------------------------------------- movement
    "idle_ambient": Timeline(4.0, ((0.0, "inhale"), (1.6, "crest"), (2.0, "exhale"), (2.8, "shift_fist"),
                                   (3.4, "settle")),
                             "loop 4.0 s: slow primordial breathing, the weight wanders from fist to fist, one fist "
                             "is reseated; stone shifting with immense weight", loop=True),
    "emerge": Timeline(4.0, ((0.0, "rumble"), (0.6, "crest_breaks"), (1.2, "shoulders"), (1.8, "fists_out"),
                             (2.4, "push_up"), (3.0, "step_out"), (3.5, "settle")),
                       "one-shot 4.0 s: the Buried Colossus breaks out of the ground: it heaves, the crystal crest "
                       "breaks through, the fists punch out and he pushes himself up",
                       fx=(fxl.MOUND, *_SHOCK, *_DEBRIS, *_DUST), fx_ground=True, ground_mask=True),
    "submerge": Timeline(3.2, ((0.0, "crouch"), (0.6, "ground_opens"), (1.0, "sink"), (2.2, "crest_last"),
                               (2.8, "closed")),
                         "one-shot 3.2 s: he lowers himself, the ground opens and he sinks into it, the crystal "
                         "crest last; the mound settles",
                         fx=(fxl.MOUND, *_DEBRIS[:8], *_DUST), fx_ground=True, ground_mask=True),
    "stagger": Timeline(1.6, ((0.0, "struck"), (0.2, "rock_back"), (0.5, "brace"), (0.9, "pull_forward"),
                              (1.3, "settle")),
                        "one-shot 1.6 s: hit hard from the front, he is thrown back onto his haunches, the fists "
                        "come off the ground and the arms fling out, then he drops forward onto his fists again",
                        fx=(*_CHIPS, *_DUST[:2]), fx_ground=True),
    "hit_react": Timeline(0.6, ((0.0, "struck"), (0.1, "flinch"), (0.3, "recover")),
                          "one-shot 0.6 s: a short flinch, the chest jolts and the head turns away; stone chips "
                          "fly", fx=_CHIPS[:3]),
    "calm": Timeline(4.4, ((0.0, "sway"), (0.9, "sink"), (1.8, "fists_fold"), (2.6, "rest_down"), (3.4, "bow"),
                           (4.0, "still")),
                     "one-shot 4.4 s, the end of a boss fight (calming, never death): the force leaves him, he "
                     "sways, lowers himself onto his forearms and comes to rest like a mountain, the head bows; "
                     "pebbles settle round him", fx=(*_DEBRIS[4:10], *_DUST[:2]), fx_ground=True),
    "rock_shell_close": Timeline(1.2, ((0.0, "tuck"), (0.4, "plates_rise"), (0.9, "closed")),
                                 "one-shot 1.2 s: he draws fists and head in and crouches flat while slabs of ground "
                                 "thrust up round him: a closed heap of rock",
                                 fx=(*fxl.PLATE_NAMES, *_DUST[:4]), fx_ground=True, ground_mask=True),
    "rock_shell_hold": Timeline(1.6, ((0.0, "closed"), (0.8, "tremor")),
                                "loop 1.6 s: the closed shell, breathing faintly, held as long as the game needs",
                                loop=True, fx=tuple(fxl.PLATE_NAMES), fx_ground=True, ground_mask=True),
    "rock_shell_open": Timeline(1.4, ((0.0, "plates_sink"), (0.5, "unfold"), (1.0, "rise")),
                                "one-shot 1.4 s: the slabs sink back into the ground, he unfolds and rises into the "
                                "stance",
                                fx=(*fxl.PLATE_NAMES, *_DUST[:4]), fx_ground=True, ground_mask=True),
    "tectonic_leap": Timeline(3.0, ((0.0, "crouch"), (0.6, "push_off"), (0.8, "flight"), (1.5, "impact"),
                                    (1.6, "crater_hold"), (2.2, "recover"), (2.7, "settle")),
                              "one-shot 3.0 s: he gathers himself, leaps about 4 m forward and comes down on all "
                              "fours: a crater ring, slabs tipping up, dust",
                              fx=(*_SHOCK, *_DEBRIS, *_DUST), fx_ground=True, travel=True),
    # ---------------------------------------------------------------- combat
    "resonance_awaken": Timeline(5.0, ((0.0, "dormant"), (0.8, "stir"), (1.6, "rear"), (2.5, "open_hold"),
                                       (3.0, "pulse"), (3.3, "come_down"), (3.9, "fists_land"), (4.2, "alert")),
                                 "one-shot 5.0 s: the dormant slump stirs, he rears up and bares the chest core, the "
                                 "force pulses outward as an amber ring while pebbles rise round him, then he comes "
                                 "down into a raised, alert stance",
                                 fx=(fxl.PULSE, *_DEBRIS[4:], *_DUST[:2]), fx_ground=True),
    "attack_primordial": Timeline(4.0, ((0.0, "ready"), (0.5, "rear"), (1.2, "telegraph_hold"), (1.9, "fall"),
                                        (2.1, "impact"), (2.2, "shockwave_hold"), (2.9, "recover"), (3.5, "settle")),
                                  "one-shot 4.0 s: both fists swing up over the head, the hold at the top is the "
                                  "telegraph, the fall is short for weight; a tectonic shockwave runs out, slabs "
                                  "stand up, dust", fx=(*_SHOCK, *_DEBRIS, *_DUST), fx_ground=True),
    "fist_combo": Timeline(3.0, ((0.0, "wind_R"), (0.7, "hit_R"), (0.8, "wind_L"), (1.3, "hit_L"), (1.4, "rear"),
                                 (2.0, "hit_both"), (2.1, "hold"), (2.5, "settle")),
                           "one-shot 3.0 s: three hammer blows out of the knuckle stance, right, left, then both "
                           "fists; each tears a crack star into the ground",
                           fx=(*fxl.CRACK_NAMES, *_DEBRIS[4:], *_DUST[:6]), fx_ground=True),
    "basalt_pillars": Timeline(3.6, ((0.0, "raise_fist"), (0.9, "ram"), (1.0, "pillars_1_2"), (1.4, "pillars_3_4"),
                                     (1.8, "pillar_5"), (2.0, "hold"), (2.6, "pillars_sink"), (3.2, "settle")),
                               "one-shot 3.6 s: he rams a fist into the ground and a line of basalt columns breaks "
                               "out in front of him, holds and sinks back",
                               fx=(*fxl.PILLAR_NAMES, fxl.CRACK_NAMES[0], *_DEBRIS[:10], *_DUST[:7]),
                               fx_ground=True, ground_mask=True),
    "boulder_throw": Timeline(3.6, ((0.0, "dig_in"), (0.6, "tear_out"), (1.2, "heave_up"), (1.8, "aim_hold"),
                                    (2.2, "throw"), (2.4, "release"), (3.0, "boulder_lands"), (3.1, "settle")),
                              "one-shot 3.6 s: both fists dig in and tear a boulder out of the ground, he heaves it "
                              "overhead, aims and hurls it; it bursts where it lands",
                              fx=(fxl.BOULDER, fxl.CRACK_NAMES[0], *_DEBRIS, *_DUST[:6]), fx_ground=True,
                              ground_mask=True),
    "crystal_volley": Timeline(3.2, ((0.0, "brace"), (0.6, "charge_hold"), (1.2, "fire"), (1.3, "shards_fly"),
                                     (2.0, "shards_land"), (2.6, "shards_fade"), (2.9, "settle")),
                               "one-shot 3.2 s: he braces on wide fists, lowers the head and arches the back; the "
                               "crest fires a fan of amber shards that rain down in front and stick in the ground",
                               fx=tuple(fxl.SHARD_NAMES), ground_mask=True),
    "roar": Timeline(3.5, ((0.0, "inhale"), (0.9, "roar"), (1.0, "quake"), (2.2, "ebb"), (2.9, "settle")),
                     "one-shot 3.5 s: he heaves himself up, throws the head forward and roars; the ground quakes, "
                     "crack rings run outward, stones hop, dust rises",
                     fx=(*_SHOCK, *_DEBRIS[4:], *_DUST[:6]), fx_ground=True),
    "chest_drum": Timeline(3.0, ((0.0, "rear"), (0.8, "beat_R"), (1.0, "beat_L"), (1.2, "beat_R2"),
                                 (1.4, "beat_L2"), (1.9, "beat_both"), (2.2, "come_down"), (2.6, "settle")),
                           "one-shot 3.0 s: reared up, the fists drum on the chest core in turn, then both; every "
                           "beat flashes the core as a small amber ring and knocks stone chips loose",
                           fx=(fxl.PULSE, *_CHIPS, *_DUST[:2]), fx_ground=True),
}


def spec_entry(name: str, poses: int, loop: bool, semantics: list[str], why: str) -> dict:
    """A clip's character.json "animations" entry: one key pose per beat."""
    return {"action": action_name(name), "frame_start": 1, "frame_end": KEY_GAP * poses,
            "sample_frames": [1 + KEY_GAP * i for i in range(poses)], "fps": round(1.0 / BEAT), "loop": loop,
            "frame_durations_ms": [int(BEAT * 1000)] * poses, "frame_semantics": semantics,
            "frame_count_rationale": why}


def specs() -> dict:
    """character.json "animations" entries of the authored clips."""
    out = {}
    for name, clip in CLIPS.items():
        spec = spec_entry(name, clip.poses(), clip.loop, clip.semantics(), clip.why)
        for key in ("fx_ground", "ground_mask", "travel"):
            if getattr(clip, key):
                spec[key] = True
        if clip.fx:
            spec["fx"] = list(clip.fx)
        out[name] = spec
    return out
