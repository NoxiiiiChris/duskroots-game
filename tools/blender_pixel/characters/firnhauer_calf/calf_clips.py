"""The Firnhauer calf's keyed clips (pure Python; characters/firnhauer_calf/actions.py keys them on the calf's
rig through the adult's pose parts at the calf's scale, poses.Body(char, CALF_SCALE)).

User decisions (character.json decisions.clips; 2026-10-26 and 2026-10-29): the calf takes over the adult's
clips in TAKEN with their poses as they are, about three quarters of their time on the world's 100 ms beat
(calf_timing); its own clips are the squeak alarm, hiding under its mother (in, a hold the game keeps, out),
suckling (in, a loop, out), the rare play buck, and plopping down onto the belly with a wobbly standing up (it lies in
the adult's belly posture A, so lying is taken over). Its own clips replace the adult's of the same role under
the same names (alarm, lie_down, stand_up), so the game plays one herd's clip names.

Values are offsets from the stance in the adult's distances (Body.p scales them to the calf) at the clip's
pose-style level (deutlich); a lying depth goes through endings._exact, which fits it to the calf's lower
belly (character.json pose_fit). A foot that moves on the ground is lifted on the way.

    python3 tools/blender_pixel/characters/firnhauer_calf/calf_clips.py   # writes the clips' specs
"""
from __future__ import annotations

import json
import math
import sys
from fractions import Fraction
from pathlib import Path

HERE = Path(__file__).resolve().parent
ADULT = HERE.parent / "firnhauer"
if str(ADULT) not in sys.path:
    sys.path.insert(0, str(ADULT))
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import endings  # noqa: E402
import rest  # noqa: E402

# the adult's clips the calf plays with their own poses (user 2026-10-26: idles, dozing, the greeting, hurt and
# exhausted; 2026-10-29: clear_patch, hurt_heavy and recovering as well; lying in belly posture A)
TAKEN = ("idle", "graze_in", "graze", "graze_out", "clear_patch", "snow_shower", "scent", "twitch",
         "trunk_helicopter_in", "trunk_helicopter", "trunk_helicopter_out", "doze_in", "doze", "doze_out", "lying",
         "greet", "hurt", "hurt_heavy", "exhausted_in", "exhausted", "exhausted_out", "recovering")
TEMPO = Fraction(3, 4)    # a taken clip plays this share of the adult's time (user 2026-10-29)
BEAT_MS = 100
POSE_STYLE = 1.3          # deutlich (user 2026-10-26), like every keyed clip of both models
FX_KEYS = ("fx", "fx_ground", "ground_mask")   # a clip's effect declaration (fx_clips.write), kept by main
SUCKLE_POSES = 8


def calf_timing(durations_ms: list[int]) -> list[int]:
    """The adult's pose times at TEMPO: each pose ends at its scaled end rounded to the beat (half up), at least
    a beat after the one before, so the poses stay and the clip keeps its rhythm."""
    out, done, elapsed = [], 0, 0
    for duration in durations_ms:
        elapsed += duration
        end = max(done + BEAT_MS, math.floor(TEMPO * elapsed / BEAT_MS + Fraction(1, 2)) * BEAT_MS)
        out.append(end - done)
        done = end
    return out


def map_ms(value, adult_ms: list[int], calf_ms: list[int]):
    """An event time (or a list of them) of the adult's clip at the same place of the calf's: a pose's start
    stays its start, a time inside a pose keeps its share of it."""
    if isinstance(value, list):
        return [map_ms(v, adult_ms, calf_ms) for v in value]
    start_a = start_c = 0
    for da, dc in zip(adult_ms, calf_ms):
        if value < start_a + da:
            return start_c + round((value - start_a) * dc / da)
        start_a, start_c = start_a + da, start_c + dc
    return start_c


# hiding under the mother: crouched with the legs bent, head low, ears laid flat, tail tucked
HIDE = dict(drop=0.18, lean=2, withers=(-3, 0, 0), neck=(-6, 0, 0), head=(-10, 0, 0), trunk=(-4, 0), scoop=-6,
            ears=(18, -10), tail=(-10, 0))
# suckling under the mother's chest: the head tilted up, the trunk laid back over the forehead (as the snow
# shower carries it over the head), the mouth at the teat
SUCKLE = dict(lean=-2, withers=(2, 0, 0), neck=(6, 0, 0), trunk=(8, 0), trunk_lift=26, scoop=18)
KICK = {"HL": (-0.22, 0.4), "HR": (-0.22, 0.4)}   # (forward, up) adult m: the play buck's hind feet at the top
# the rump rises less than the kick and the body sinks a little with it: the first build had the hind legs
# 6 to 35 mm out of reach at a pelvis lift of 10 and 14 degrees (2026-10-29)


def alarm(body) -> list[dict]:
    """The squeak alarm: head and trunk up, ears wide, a short high squeak with the mouth open, then it ducks
    (the game runs it to its mother after)."""
    p = body.p
    return [
        p(lean=-2, neck=(4, 0, 0), head=(10, 0, 0), trunk=(4, 0), trunk_lift=18, scoop=12, ears=(-6, 30),
          tail=(8, 0)),                                                                    # head up
        p(drop=0.02, lean=-4, withers=(3, 0, 0), neck=(6, 0, 0), head=(16, 0, 0), jaw=22, trunk=(8, 0),
          trunk_lift=30, scoop=30, ears=(-10, 42), tail=(16, 0)),                          # the squeak
        p(drop=0.02, lean=-4, withers=(3, 0, 0), neck=(6, 0, 0), head=(15, 0, 0), jaw=16, trunk=(8, 0),
          trunk_lift=28, scoop=26, ears=(-10, 40), tail=(14, 0)),
        p(drop=0.08, lean=1, withers=(-2, 0, 0), neck=(-3, 0, 0), head=(-6, 0, 0), trunk=(-2, 0), ears=(14, -6),
          tail=(-6, 0)),                                                                   # ducks
        p(drop=0.07, lean=1, neck=(-2, 0, 0), head=(-4, 0, 0), ears=(12, -4), tail=(-4, 0)),
        p(),
    ]


def hide_in(body) -> list[dict]:
    p = body.p
    return [
        p(drop=0.04, head=(-3, 0, 0), ears=(6, -2), tail=(-3, 0)),
        p(drop=0.1, lean=1, withers=(-1, 0, 0), neck=(-3, 0, 0), head=(-6, 0, 0), trunk=(-2, 0), ears=(12, -6),
          tail=(-6, 0)),
        p(drop=0.16, lean=2, withers=(-3, 0, 0), neck=(-5, 0, 0), head=(-9, 0, 0), trunk=(-3, 0), scoop=-4,
          ears=(16, -9), tail=(-9, 0)),
        p(**HIDE),
    ]


def hide(body) -> list[dict]:
    """The hold the game keeps under the mother: pressed down with a slight tremble."""
    p = body.p
    return [
        p(**HIDE),
        p(**{**HIDE, "drop": 0.185, "roll": 0.6, "ears": (19, -10)}),
        p(**{**HIDE, "drop": 0.175, "roll": -0.4, "head": (-10, 0, 1)}),
        p(**{**HIDE, "drop": 0.185, "roll": -0.6, "ears": (19, -11)}),
    ]


def hide_out(body) -> list[dict]:
    """It rises and shakes its ears."""
    p = body.p
    return [
        p(drop=0.1, lean=1, head=(-2, 0, 0), ears=(8, 0), tail=(-2, 0)),
        p(drop=0.03, head=(4, 0, 2), ear_l=(-4, 26), ear_r=(8, 4), tail=(4, 6)),
        p(head=(2, 0, -2), ear_l=(8, 2), ear_r=(-4, 24), tail=(4, -6)),
        p(),
    ]


def suckle_in(body) -> list[dict]:
    """Up to the teat: the head lifts and the trunk lays itself back over the forehead (user 2026-10-29: an in
    and an out round the loop, chosen over the loop alone)."""
    p = body.p
    return [
        p(neck=(2, 0, 0), head=(5, 0, 0), trunk=(3, 0), trunk_lift=9, scoop=6, ears=(0, 6), tail=(2, 4)),
        p(lean=-1, withers=(1, 0, 0), neck=(4, 0, 0), head=(10, 0, 0), jaw=4, trunk=(6, 0), trunk_lift=18, scoop=12,
          ears=(-2, 10), tail=(3, 8)),
        p(**SUCKLE, head=(14, 0, 0), jaw=6, ears=(-2, 14), tail=(4, 8)),
    ]


def suckle(body) -> list[dict]:
    """The loop under the mother: it sucks in short pulls (the mouth and the head bob), the ears wiggle in turn,
    the tail swishes."""
    out = []
    for k in range(SUCKLE_POSES):
        a = 2.0 * math.pi * k / SUCKLE_POSES
        pull = k % 2 == 0
        out.append(body.p(**SUCKLE, drop=0.01 if pull else 0.0, head=(16 if pull else 14, 0, 0),
                          jaw=10 if pull else 4, ear_l=(-2, 14 + 6 * math.sin(a)), ear_r=(-2, 14 - 6 * math.sin(a)),
                          tail=(4, 10 * math.cos(a)), tail_wave=4 * math.sin(a)))
    return out


def suckle_out(body) -> list[dict]:
    """Done: the head comes down and the trunk drops back in front."""
    p = body.p
    return [
        p(lean=-1, withers=(1, 0, 0), neck=(4, 0, 0), head=(10, 0, 0), trunk=(6, 0), trunk_lift=16, scoop=10,
          ears=(-2, 10), tail=(3, 4)),
        p(head=(4, 0, 0), trunk=(3, 0), trunk_lift=6, scoop=4, ears=(0, 6), tail=(2, 2)),
        p(),
    ]


def play_buck(body) -> list[dict]:
    """Rarely, at play: head down, both hind legs kick up and back while the forelegs stay planted, the hind
    feet come down on their spots, then a head shake with flapping ears."""
    p = body.p
    return [
        p(drop=0.05, lean=2, neck=(-3, 0, 0), head=(-6, 0, 0), trunk=(-2, 0), ears=(4, 10), tail=(4, 0)),   # crouch
        p(drop=0.05, lean=4, pelvis=(6, 0, 0), neck=(-5, 0, 0), head=(-12, 0, 0), trunk=(-4, 0), ears=(-4, 24),
          tail=(16, 0), feet={"HL": (-0.1, 0.22), "HR": (-0.1, 0.22)}),                                   # kick
        p(drop=0.06, lean=5, pelvis=(9, 0, 0), neck=(-6, 0, 0), head=(-14, 0, 0), trunk=(-2, 4), ears=(-6, 30),
          tail=(28, 6), tail_wave=6, feet=KICK),                                                           # top
        p(drop=0.02, lean=4, pelvis=(8, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), ears=(-4, 24), tail=(18, 0),
          feet={"HL": (-0.08, 0.18), "HR": (-0.08, 0.18)}),                                               # down
        p(drop=0.06, lean=1, head=(-4, 0, 0), trunk=(2, 0), ears=(2, 16), tail=(8, 0)),                       # landed
        p(drop=0.02, roll=1.5, neck=(0, 0, 6), head=(2, 0, 12), trunk=(6, 18), ear_l=(-6, 34), ear_r=(6, 6),
          tail=(6, 8)),                                                                                    # shake
        p(drop=0.02, roll=-1.5, neck=(0, 0, -6), head=(2, 0, -12), trunk=(6, -18), ear_l=(6, 6), ear_r=(-6, 34),
          tail=(6, -8)),
        p(drop=0.01, roll=1.0, neck=(0, 0, 4), head=(1, 0, 8), trunk=(4, 12), ear_l=(-4, 26), ear_r=(4, 8),
          tail=(4, 6)),
        p(head=(1, 0, 0), trunk=(2, 0), ears=(0, 8), tail=(2, 0)),
        p(),
    ]


def lie_down(body) -> list[dict]:
    """It plops down: the hind legs give first, the rump drops, the front follows and the belly lands in one
    jolt (belly posture A, head, trunk and ears swinging with it), then it settles into lying's first pose."""
    p, e = body.p, endings._exact
    belly_feet = endings.BELLY_FEET
    return [
        p(drop=0.05, head=(-3, 0, 0), ears=(4, 4), tail=(-2, 0)),                                          # gather
        p(drop=e(body, 0.5), lean=-6, head=(2, 0, 0), ears=(6, 6), tail=(-4, 0),
          feet={"HL": (-0.4, 0.15), "HR": (-0.4, 0.15)}),                                                 # hind give
        p(drop=e(body, 1.0), lean=-6, head=(4, 0, 0), **endings.TRUNK_LYING, ears=(6, 8), tail=(-4, 0),
          feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12), "HL": belly_feet["HL"], "HR": belly_feet["HR"]}),    # rump down
        endings.belly(body, head=(-10, 0, 0), trunk=(12, 0), trunk_lift=22, ears=(-4, 26), tail=(6, 0)),    # plop
        endings.belly(body, head=(-3, 0, 0), ears=(4, 14), tail=(-2, 0)),                                   # bounce
        endings.belly(body, head=(-6, 0, 0), ears=(10, 0)),
        endings.belly(body, **rest.SLEEP),
    ]


def stand_up(body) -> list[dict]:
    """A little wobbly up: the forelegs push the chest up with the rump at its lying height, it tips from side
    to side, the hind legs step in and push, the forefeet step back onto the stance and it steadies itself."""
    p, e = body.p, endings._exact
    front = {"FL": (0.2, 0.0), "FR": (0.2, 0.0)}
    return [
        endings.belly(body, head=(-2, 0, 0), ears=(6, 2), tail=(-4, 0)),
        p(drop=e(body, 1.25), lean=-3, roll=2, head=(4, 0, 2), **endings.TRUNK_LYING, ears=(4, 6), tail=(-2, 0),
          feet=endings.BELLY_FEET),                                                                        # front pushes
        p(drop=e(body, 1.0), lean=-6, roll=-2, head=(6, 0, -3), trunk=(6, 0), trunk_lift=8, ear_l=(2, 12),
          ear_r=(6, 2), feet=endings.BELLY_FEET),                                                          # tips over
        p(drop=e(body, 0.6), lean=-6, roll=1.5, head=(4, 0, 2), trunk=(4, 0), trunk_lift=4, ears=(2, 8),
          feet={**front, "HL": (-0.35, 0.2), "HR": (-0.35, 0.2)}),                                         # hind step in
        p(drop=e(body, 0.3), lean=-3, roll=-2, head=(2, 0, -2), trunk=(2, 0), ears=(2, 6), feet=front),     # push, wobble
        p(drop=0.15, lean=-1, roll=1.5, head=(1, 0, 2), ear_l=(-2, 14), ear_r=(4, 4),
          feet={"FL": (0.1, 0.12), "FR": (0.1, 0.12)}),                                                    # fore step
        p(drop=0.05, roll=-1, head=(0, 0, -1), ears=(0, 8), tail=(2, 4)),                                  # steadies
        p(),
    ]


# clip -> pose function; durations and the rest of each spec in OWN (written into character.json by main)
CLIPS = {"alarm": alarm, "hide_in": hide_in, "hide": hide, "hide_out": hide_out, "suckle_in": suckle_in,
         "suckle": suckle, "suckle_out": suckle_out, "play_buck": play_buck, "lie_down": lie_down,
         "stand_up": stand_up}
# clip -> (loop, pose times ms, pose semantics, rationale, game events)
OWN = {
    "alarm": (False, [100, 200, 200, 200, 200, 100],
              ["head up", "the squeak", "the squeak rings", "ducks", "ducked", "stance"],
              "the calf's squeak alarm (user 2026-10-29: head up, a short high squeak, ducked back, no stamp), 1.0 s",
              {"sound_ms": 100}),
    "hide_in": (False, [100, 200, 200, 200], ["sinking", "ears back", "crouching", "hidden"],
                "down into hiding under the mother (user 2026-10-29: head low, ears flat, tail tucked), 0.7 s", None),
    "hide": (True, [200, 200, 200, 200], ["pressed", "trembling", "trembling", "trembling"],
             "the hold under the mother the game keeps: pressed down, a slight tremble (user 2026-10-29: 4 x 200 ms)",
             None),
    "hide_out": (False, [200, 100, 100, 200], ["rising", "ear shake", "ear shake", "stance"],
                 "out of hiding: it rises and shakes its ears (user 2026-10-29), 0.6 s", None),
    "suckle_in": (False, [100, 100, 200], ["head lifts", "trunk lays back", "at the teat"],
                  "up to the teat under the mother's chest (user 2026-10-29: an in and an out round the loop), 0.4 s",
                  None),
    "suckle": (True, [200] * SUCKLE_POSES, ["pull", "rest", "pull", "rest", "pull", "rest", "pull", "rest"],
               "suckling under the mother's chest with the mouth, the trunk laid back over the forehead (user "
               "2026-10-29: 8 x 200 ms)", None),
    "suckle_out": (False, [100, 100, 200], ["head comes down", "trunk drops", "stance"],
                   "from the teat back to the stance (user 2026-10-29), 0.4 s", None),
    "play_buck": (False, [100, 100, 200, 100, 100, 100, 100, 100, 200, 100],
                  ["crouch", "kick", "top", "coming down", "landed", "head shake", "head shake", "head shake",
                   "settling", "stance"],
                  "the rare play buck (user 2026-10-29: the hind legs kick up, the forelegs stay, a head shake; no "
                  "lift-off), 1.2 s", {"kick_ms": 100, "land_ms": 500}),
    "lie_down": (False, [100, 100, 100, 100, 100, 200, 100],
                 ["gather", "hind legs give", "rump down", "plop", "bounce", "settling", "lying"],
                 "the calf plops down onto its belly in one jolt, hind end first (user 2026-10-29: belly posture A, "
                 "instead of the adult's calm lying down), 0.8 s", {"down_ms": 300}),
    "stand_up": (False, [200, 100, 200, 100, 200, 100, 200, 100],
                 ["lying", "front pushes", "tips over", "hind step in", "push, wobble", "fore step", "steadies",
                  "stance"],
                 "a little wobbly up from the belly (user 2026-10-29), 1.2 s", None),
}


def _spec(prefix: str, name: str, loop: bool, durations: list[int], semantics: list[str], rationale: str,
          events: dict | None) -> dict:
    n = len(durations)
    game = {"height_px": [0] * n, "movement_weights": [0] * n}
    if events:
        game["events"] = events
    return {"action": f"{prefix}_{name.upper()}", "frame_start": 1, "frame_end": 2 * n,
            "sample_frames": [1 + 2 * k for k in range(n)], "fps": 10, "loop": loop, "frame_durations_ms": durations,
            "frame_semantics": semantics, "frame_count_rationale": rationale, "pose_style": {"body": POSE_STYLE},
            "pose_style_level": "deutlich (user 2026-10-26)", "game": game}


def specs(adult_anims: dict, prefix: str) -> dict[str, dict]:
    """Every keyed clip's spec: the taken ones from the adult's at the calf's timing, then the calf's own."""
    out = {}
    for name in TAKEN:
        adult = adult_anims[name]
        times = calf_timing(adult["frame_durations_ms"])
        events = {key: map_ms(value, adult["frame_durations_ms"], times)
                  for key, value in (adult.get("game", {}).get("events") or {}).items()}
        out[name] = _spec(prefix, name, adult["loop"], times, list(adult["frame_semantics"]),
                          f"the adult's {name} on the calf with its poses, {sum(times)} ms against the adult's "
                          f"{sum(adult['frame_durations_ms'])} (user 2026-10-29: about three quarters of its time on "
                          "the 100 ms beat)", events or None)
    for name, (loop, durations, semantics, rationale, events) in OWN.items():
        if len(durations) != len(semantics):
            raise ValueError(f"{name}: {len(durations)} times, {len(semantics)} semantics")
        out[name] = _spec(prefix, name, loop, durations, semantics, rationale, events)
    return out


def main() -> None:
    path = HERE / "character.json"
    char = json.loads(path.read_text())
    adult = json.loads((ADULT / "character.json").read_text())
    made = specs(adult["animations"], char["prefix"])
    for name, spec in made.items():   # the snow shower's snow stays declared (fx_clips.write)
        spec.update({k: v for k, v in char["animations"].get(name, {}).items() if k in FX_KEYS})
    anims = {name: spec for name, spec in char["animations"].items() if name not in made}
    char["animations"] = {**anims, **made}
    path.write_text(json.dumps(char, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(made)} keyed clips written: {', '.join(made)}")


if __name__ == "__main__":
    main()
