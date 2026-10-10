"""The elementals' clip list (pure Python; decided by the user on 2026-10-10).

Every motion is a function (seconds, phase) -> pose of `clips_life`, `clips_move`, `clips_fight` or
the element's own module; a clip samples it at the 100 ms beat, one key pose per exported frame. A
clip of N poses is N beats long and hands over to the pose the next clip starts with; a clip marked
`held` adds its end pose (it ends in a state of its own: the heap of the slain).

Phases: below half health the figure is reared up with a wider, faster whirl. Every clip a fight can
show in that state exists a second time as `p2_<clip>`, so the whirl never jumps back.

    python3 tools/blender_pixel/elementals/rig.py <id>     writes the specs into character.json
"""
from __future__ import annotations

import functools

import clip_motion
from elementals import clips_earth, clips_fight as cf, clips_flame, clips_life as cl, clips_move as cm, fx_earth_motion, fx_flame_motion, layout
from elementals import poses as ps

ELEMENTS = {"earth": clips_earth.CLIPS, "flame": clips_flame.CLIPS}
EFFECTS = {"earth": fx_earth_motion, "flame": fx_flame_motion}     # each element's effects: its FX table and the effects that are actors of their own
ALIVE = {"flame": clips_flame.alive}     # what an element's matter does in every pose of every clip (fire flickers): (pose, pose index) -> pose


def _stance(t: float, phase: int = 1) -> dict:
    return ps.idle_at(0.0, phase)


def _rest(t: float, phase: int = 1) -> dict:
    return ps.rubble()


def _side(motion, side: str):
    return functools.partial(motion, side=side)


# name -> (motion, seconds, note, extras). extras: "loop", "held", "once" (no second-phase twin),
# "phases" and other keys that go into the clip's spec as they are.
SHARED = {
    "stance": (_stance, 0.1, "The review rest pose: hovering", {"once": True, "game": False}),
    "rest": (_rest, 0.1, "It rests as a heap of its element until the player enters its chamber", {"once": True}),
    "assemble": (cl.assemble_at, cl.ASSEMBLE, "The heap puts itself together: the whirl grows and carries part after part to its place", {"once": True}),
    "fall_apart": (cl.fall_apart_at, cl.FALL_APART, "The player has left its chamber: the whirl dies down and the stones drop onto the heap", {}),
    "idle": (ps.idle_at, ps.IDLE_LOOP, "Hovering in place, the whirl turns one loop", {"loop": True}),
    "glide_start": (cm.glide_start_at, cm.GLIDE_START, "It leans back for a beat and surges into its glide", {}),
    "glide": (cm.glide_at, cm.GLIDE, "It glides evenly, leaning into its way, the whirl's foot trailing", {"loop": True}),
    "glide_stop": (cm.glide_stop_at, cm.GLIDE_STOP, "It rears back against its way and settles", {}),
    "turn_left": (cm.turn_left_at, cm.TURN, "A turn on the spot by 45 degrees to its left; the next clip shows the new facing", {"turn_deg": cm.TURN_STEP}),
    "turn_right": (cm.turn_right_at, cm.TURN, "A turn on the spot by 45 degrees to its right", {"turn_deg": -cm.TURN_STEP}),
    "hit": (cl.hit_at, cl.HIT, "A blow lands on it: thrown back at once, then it gathers itself", {}),
    "death": (cl.death_at, cl.DEATH, "Its stones burst apart, the whirl collapses, they rain down on a wide heap; the core rolls out", {"held": True}),
    "blow_l": (_side(cf.blow_at, ".L"), cf.BLOW, "Blow: the left fist is wound up and thrown; from the launch pose on the game leads that hand",
               {"phases": {"wind_up": [0, cf.LAUNCH_POSE - 1], "launch": [cf.LAUNCH_POSE, cf.LAUNCH_POSE], "follow": [cf.LAUNCH_POSE + 1, 6]},
                "free_hand": {"layer": "hand_l", "from_pose": cf.LAUNCH_POSE}}),
    "blow_r": (_side(cf.blow_at, ".R"), cf.BLOW, "Blow with the right fist",
               {"phases": {"wind_up": [0, cf.LAUNCH_POSE - 1], "launch": [cf.LAUNCH_POSE, cf.LAUNCH_POSE], "follow": [cf.LAUNCH_POSE + 1, 6]},
                "free_hand": {"layer": "hand_r", "from_pose": cf.LAUNCH_POSE}}),
    "blow_catch_l": (_side(cf.blow_catch_at, ".L"), cf.BLOW_CATCH, "The left hand comes back: the body takes it with a recoil",
                     {"free_hand": {"layer": "hand_l", "until_pose": 0}}),
    "blow_catch_r": (_side(cf.blow_catch_at, ".R"), cf.BLOW_CATCH, "The right hand comes back", {"free_hand": {"layer": "hand_r", "until_pose": 0}}),
    "slam": (cf.slam_at, cf.SLAM, "Ground slam: both fists rise over its head and come down on the ground (a shock wave)",
             {"phases": {"rise": [0, cf.SLAM_POSE - 1], "slam": [cf.SLAM_POSE, cf.SLAM_POSE], "hold": [cf.SLAM_POSE + 1, 9], "lift": [10, 13]}}),
    "rush_start": (cf.rush_start_at, cf.RUSH_START, "Whirl rush: it gathers itself and bends low", {}),
    "rush": (cf.rush_at, cf.RUSH, "Whirl rush: it rams ahead inside its widened whirl", {"loop": True}),
    "rush_stop": (cf.rush_stop_at, cf.RUSH_STOP, "Whirl rush: it rears back and settles", {}),
    "throw": (cf.throw_at, cf.THROW, "Splinter throw: three chips gather over its left hand and are flung; new ones rise out of the whirl",
              {"phases": {"gather": [0, 4], "cock": [5, cf.THROW_POSE - 1], "throw": [cf.THROW_POSE, cf.THROW_POSE], "recover": [cf.THROW_POSE + 1, 11]}}),
    "phase_change": (cl.phase_change_at, cl.PHASE_CHANGE, "Below half health: it sags as if beaten, then rears up with a roar and its whirl widens", {"once": True}),
}
# The free hand's own pictures (the hand layer alone), for each hand.
HAND_CLIPS = {
    "fist_fly": (cf.fist_fly_at, cf.FIST_FLY, "The thrown fist in flight", {"loop": True}),
    "fist_hit": (cf.fist_hit_at, cf.FIST_HIT, "The fist strikes the ground and sticks (the last pose holds)", {}),
    "fist_pull": (cf.fist_pull_at, cf.FIST_PULL, "The stuck fist works itself loose and opens", {}),
    "hand_return": (cf.hand_return_at, cf.HAND_RETURN, "The open hand flying back to its body", {"loop": True}),
}
PHASE_TWO = "p2_"


def table(element: str) -> dict:
    """Every clip of an elemental of `element`: name -> (motion of seconds, seconds, note, extras)."""
    out: dict = {}
    both = {**SHARED, **ELEMENTS[element]}
    for name, (motion, seconds, note, extras) in both.items():
        out[name] = (functools.partial(motion, phase=1), seconds, note, {**extras, "phase": 1})
    for name, (motion, seconds, note, extras) in both.items():
        if not extras.get("once"):
            out[PHASE_TWO + name] = (functools.partial(motion, phase=2), seconds, note + " (second phase)", {**extras, "phase": 2})
    for name, (motion, seconds, note, extras) in HAND_CLIPS.items():
        for layer, side in layout.HAND_LAYERS.items():
            out[f"{name}_{layer[-1]}"] = (functools.partial(motion, side=side), seconds, note, {**extras, "only_layer": layer})
    if element in ALIVE:
        out = {name: (_alive(motion, seconds, ALIVE[element]), seconds, note, extras) for name, (motion, seconds, note, extras) in out.items()}
    effects = EFFECTS[element]
    for name, (seconds, note, extras) in effects.ALONE.items():
        out[name] = (effects.nothing, seconds, note, {**extras, "only_fx": True})
    return out


def _alive(motion, seconds: float, alive):
    """The motion with its element's own life laid over every pose; a clip's first pose and the pose
    it hands over to stay as they are."""
    count = round(seconds * 1000 / ps.BEAT_MS)
    return lambda t: alive(motion(t), round(t * 1000 / ps.BEAT_MS) % count)


def effect(name: str, element: str):
    """A clip's entry in its element's FX table (motion, objects, below the ground), or None: the
    second phase and each hand share the entry of the clip they are a twin of."""
    fx = EFFECTS[element].FX
    plain = name.removeprefix(PHASE_TWO)
    return fx.get(plain) or fx.get(plain[:-2] if plain.endswith(("_l", "_r")) else plain)


def times(seconds: float, extras: dict) -> list[float]:
    """When a clip's poses are sampled."""
    count = round(seconds * 1000 / ps.BEAT_MS) + (1 if extras.get("held") else 0)
    return [index * ps.BEAT_MS / 1000.0 for index in range(count)]


def hands_m(motion, moments: list[float], metres: float, only: str | None = None) -> dict:
    """Where each hand's palm is at every pose, in real metres from the ground under the figure:
    [to its left, forward, up]. The game takes a hand over and gives it back at these spots. `only`:
    the one layer a free hand's own clip shows (its palm over the frame's ground point)."""
    out = {}
    for layer, side in layout.HAND_LAYERS.items():
        if only not in (None, layer):
            continue
        spots = [ps.hand_spot(motion(t), side) for t in moments]
        out[layer] = [[round(x * metres, 4), round(-y * metres, 4), round(z * metres, 4)] for x, y, z in spots]
    return out


def specs(prefix: str, element: str, real_scale: float) -> dict:
    """The clips as character.json "animations": one key pose per 100 ms."""
    out = {}
    for name, (motion, seconds, note, extras) in table(element).items():
        moments = times(seconds, extras)
        count = len(moments)
        spec = {"action": f"{prefix}_{name.upper()}", "frame_start": 1, "frame_end": 2 * count,
                "sample_frames": [1 + 2 * i for i in range(count)], "fps": 10, "loop": bool(extras.get("loop")),
                "frame_durations_ms": [ps.BEAT_MS] * count, "note": note,
                **{key: value for key, value in extras.items() if key not in ("loop", "held", "once")}}
        if "only_fx" not in extras and name != "stance":
            spec["hands_m"] = hands_m(motion, moments, real_scale, extras.get("only_layer"))
        entry = effect(name, element)
        if entry:
            spec.update({"fx": list(entry[1]), "fx_ground": True, **({"ground_mask": True} if entry[2] else {})})
        out[name] = spec
    return out


def clip(name: str, element: str, metres: float) -> list[dict]:
    """A clip's key poses in the master's metres."""
    motion, seconds, _, extras = table(element)[name]
    entry = effect(name, element)
    out = []
    for t in times(seconds, extras):
        pose = ps.scaled(motion(t), metres)
        if entry:
            pose[clip_motion.FX_KEY] = _fx_scaled(entry[0](t, extras.get("phase", 1)), metres)
        out.append(pose)
    return out


RETURNS = 0.012     # a clip that hands over to the hover ends this close to its first pose (m, degrees / 100)


def _far(a: dict, b: dict) -> float:
    """The largest difference between two poses' moves (m) and turns (degrees / 100)."""
    worst = 0.0
    for bone in {*a, *b}:
        if bone.startswith("WHIRL_"):
            continue    # the tiers have turned by whole sectors
        for key, unit, rest in (("loc", 1.0, 0.0), ("rot", 0.01, 0.0), ("scale", 1.0, 1.0)):
            pa, pb = a.get(bone, {}).get(key, (rest,) * 3), b.get(bone, {}).get(key, (rest,) * 3)
            worst = max(worst, *(abs(x - y) * unit for x, y in zip(pa, pb)))
    return worst


def check(element: str) -> list[str]:
    """What breaks the rules the clips are built on: a loop that does not close, a clip that does not
    hand over to the pose the next one starts with, a whirl tier that turns half a sector or more per
    pose (the stepped spin would read backward) or not by whole sectors over a clip."""
    faults = []
    clips = table(element)
    for name, (motion, seconds, _, extras) in clips.items():
        if extras.get("only_layer") or extras.get("only_fx") or name in ("stance", "rest"):
            continue
        phase = extras.get("phase", 1)
        end = motion(seconds)
        for tier in range(1, len(ps.CALM) + 1):
            sectors = end.get(f"WHIRL_{tier}", {}).get("rot", (0.0, 0.0, 0.0))[1] / (360.0 / layout.FOLD)
            if abs(sectors - round(sectors)) > 1e-6:
                faults.append(f"{name}: whirl tier {tier} turns {sectors:.3f} sectors, not a whole number")
            if sectors / (seconds * 1000.0 / ps.BEAT_MS) >= 0.5:
                faults.append(f"{name}: whirl tier {tier} turns {sectors / (seconds * 10.0):.2f} sectors per pose")
        if extras.get("loop"):
            goal, what = motion(0.0), "its own first pose"
        elif name.endswith(("fall_apart",)):
            goal, what = ps.rubble(), "the heap"
        elif extras.get("held") or "turn_deg" in extras:
            continue    # ends in a state of its own / in the next facing
        elif name.endswith(("glide_start",)):
            goal, what = clips[name.replace("glide_start", "glide")][0](0.0), "the glide"
        elif name.endswith(("rush_start",)):
            goal, what = clips[name.replace("rush_start", "rush")][0](0.0), "the rush"
        elif name == "phase_change":
            goal, what = ps.idle_at(0.0, 2), "the second hover"
        elif "free_hand" in extras and "from_pose" in extras["free_hand"]:
            continue    # ends without its thrown hand
        else:
            goal, what = ps.idle_at(0.0, phase), "the hover"
        gap = _far({k: v for k, v in end.items() if k != "WHIRL"}, {k: v for k, v in goal.items() if k != "WHIRL"})
        if gap > RETURNS:
            faults.append(f"{name}: ends {gap:.3f} from {what}")
    return faults


def _fx_scaled(objects: dict, metres: float) -> dict:
    """A pose's effect part in the master's metres."""
    def moved(ch: dict) -> dict:
        new = {**ch, **({"loc": tuple(v * metres for v in ch["loc"])} if "loc" in ch else {})}
        if "bones" in ch:
            new["bones"] = {bone: moved(bch) for bone, bch in ch["bones"].items()}
        return new
    return {name: moved(ch) for name, ch in objects.items()}
