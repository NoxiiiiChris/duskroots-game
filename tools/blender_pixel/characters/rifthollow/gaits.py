"""Rifthollow locomotion as functions of time (pure Python; locomotion quality rule, user 2026-10-01/02).

Every clip in which the Rifthollow walks is a planned motion (creature_gait.py): the feet stand on fixed spots
while the body moves on, so no foot slides or turns on the ground. Each gait has its loop, a start out of the
stance, a stop out of every pose of its loop, a turn by an octant out of every pose and a change into each
other gait on either strike; on the spot it turns an octant in steps and wider with a hop. Sampled at the
world's 100 ms beat (character.json frame_durations_ms, written from here by tools/blender_pixel/gait_specs.py).

What differs from a mob (the player is moved by its physics and input, which stay untouched):
- the game advances a pose when the body has covered the pose's travel (PlayerStride), so the paces here are
  the physics' own (player.gd WALK_SPEED, RUN_SPEED, WorldGait.SPEED). The physics is equally fast in every
  direction while a stride toward or away from the camera covers less ground (GaitMotion.depth_share); the
  gaits are planned so that a pose lasts 100 ms on the diagonals (about 114 ms sideways, 84 ms in depth);
- the body stops when the key is released, not on a strike: a stop is planned out of every loop pose
  (creature_gait.settle), over the way the physics still makes;
- the body's way turns at once when the key turns (the figure cannot wait for a strike): a turn by an octant
  is planned out of every loop pose (creature_gait.veer): the way turns at once, the body turns after it until
  the next strike, the foot that stands keeps its spot. Out of a pose whose standing foot lifts before the
  next pose the figure simply shows the next loop pose in the new facing (no foot stands in both);
- a one-shot starts out of a pose the figure already shows (a loop pose, the stance), so that pose is not
  rendered again: its key poses begin one beat later and the body's way up to its first key pose is its
  lead (motion.json lead_m). A start and a turn out of the stance take their key poses in the middle of
  each beat instead, so the figure answers the key at once: a start's pose is shown for the way the body
  covers in its beat (motion.json beat_m);
- the sprint brakes and reverses with the approved skids (run_stop, run_turn; user 2026-10-02), so the runs
  have no planned stops.

User decisions 2026-10-02/04: the paces stay (walk 1.9, run 3.9 m/s); the walk, the run and the trudge have
6 poses (2026-10-04, picked in the game over the 4-pose gaits of 2026-10-03), wading 6; turns of 90 degrees
or more are a hop; the figure moves on with the body between two poses (2026-10-04: standing where the pose
began read as a jumping camera), the feet's ground contact keeps the planned spots (PlayerStride); a gait
changes through a clip of its own.
User decisions 2026-10-16 (spells v1): the hold walk ("cast_hold_walk") walks at about half the walk's pace
with the arms of the cast's hold pose; it has its loop, start, stops, turns out of every pose and step turns on
the spot in the hold stance, and changes through a clip with the walk only.
No leg is stretched or pulled forward (the old walk and run reached
further than the leg is long): a foot strikes at most REACH ahead of its rest spot and the hips come down
until every leg reaches its foot (_hip_drop; check() refuses a pose in which one cannot). The legs are too
short for a walk at these paces with one foot always on the ground: between two steps the figure floats for
a moment (walking about 150 ms a step: two of a step's three poses show it).
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
for _path in (str(TOOLS), str(HERE)):
    if _path not in sys.path:
        sys.path.insert(0, _path)
import actions_cast  # noqa: E402
import creature_gait as cg  # noqa: E402
import pose_kit  # noqa: E402
from pose_kit import _arm, _feet  # noqa: E402

CHAR = json.loads((HERE / "character.json").read_text())
_PROFILE = json.loads((TOOLS / "profiles" / f"{CHAR['profile']}.json").read_text())
PREFIX = CHAR["prefix"]
GAME_PER_MASTER = CHAR["game_frame_metres"] / _PROFILE["ortho_scale"]   # game metres per master metre
BEAT = 0.1                   # s per key pose (the world's beat; PlayerStride.BEAT_S)
GAME_VIEW_SIN = 1.0 / math.sqrt(3.0)   # CardinalFacing.VIEW_SIN: the game's camera elevation
DEPTH_SHARE = math.sin(math.radians(_PROFILE["camera_elevation_deg"])) / GAME_VIEW_SIN   # GaitMotion.depth_share
# World metres the body moves per stride metre on a diagonal (GaitMotion.gain): the beat is planned for it.
BEAT_GAIN = math.hypot(math.sqrt(0.5), math.sqrt(0.5) * DEPTH_SHARE)
# The physics' paces, its gathering of speed and its braking (player.gd WALK_SPEED, RUN_SPEED, ACCELERATION,
# DECELERATION: m/s, m/s per second; a start covers the way the body makes meanwhile, a released key still
# makes the braking's way) and what the ground slows the walk to (WorldGait.SHALLOW_SPEED, TRUDGE_SPEED;
# pond and stream water show the wade at their own paces).
WALK_SPEED = 1.9
RUN_SPEED = 3.9
ACCELERATION = 14.0
DECELERATION = 20.0
SHALLOW_SHARE = 0.55
TRUDGE_SHARE = 0.85
# The hold walk (cast_hold_walk: charging, the shield held, the breath channel) is planned at about half the
# walk's pace (user 2026-10-16): 1.0 rather than 0.95 m/s. At 0.95 both feet stand at a strike (double
# support, which the planner's starts, turns and changes do not join); at 0.98 a foot that has just lifted
# stands 1.9 mm high at a key pose, counts as planted and drifts (godot_export's check). A spell's own slow
# factor still keeps the feet in step (PlayerStride advances a pose by the way covered), only the beat
# shifts (0.95 m/s: 105 ms a pose).
HOLD_SPEED = 1.0
REST = ((-pose_kit.FOOT_OUT, 0.0), (pose_kit.FOOT_OUT, 0.0))   # the feet's rest spots (left, right)
STRIKES = (0.0, 0.5)         # cycle phase of the left and the right foot's strike
FOOT_NAMES = ("l", "r")
TURN_DEG = 45.0              # one octant
TURN_SECONDS = 0.2           # a step turn: one foot per beat
TURN_LIFT = 0.05
TURN_HEAD = 12.0             # deg the head looks into a curve or a turn
JOIN_EPS = 1e-3              # a planted foot may differ this much where two clips meet (m master: 0.08 px)
KEY_GAP = 2                  # timeline frames between two key poses
# A foot strikes this far ahead of its rest spot and leaves the ground as far behind it (master m): the leg
# about 27 degrees off the upright, a natural step for these short legs (user 2026-10-02: no leg stretched
# forward). The same in every gait, so a foot that struck stands on the same spot in each of them: a gait
# changes on a strike without a slide.
REACH = 0.125
MAX_STRETCH = 0.99           # a leg is never longer than this share of its stretched length (the knee stays soft)
SKID, REVERSE = "run_stop", "run_turn"   # the sprint's approved keyed skids: its stop and its reversal
REVERSE_ENTERS = 1           # the loop pose the skid turn leads into: its last pose is the left strike (pose 0)
SPRINT_CHANGE = 2 * BEAT     # s a change out of the sprint lasts at most: in a longer step its standing leg outstretches
SETTLE_SQUASH = (1.03, 0.97, 1.03)   # the small squash a stop ends in
SETTLE_DROP = 0.008


@dataclass(frozen=True)
class Gait:
    """One gait: its pace and footfalls and how the body rides it (degrees, master m)."""
    speed_mps: float           # the physics' pace in the game (m/s)
    poses: int                 # key poses per cycle (two steps)
    lift: float                # swing height
    arm: float                 # the arms swing against the legs
    arm_out: float             # ... held this far out
    fore: float                # forearm bend
    fore_fwd: float = 0.0      # ... more on the arm swinging forward
    fore_back: float = 0.0     # ... and on the one swinging back
    lean: float = 0.0          # forward lean of the spine
    chest: float = 0.0
    head: float = 0.0          # head pitch against the lean
    twist: float = 0.0         # the torso turns with the arms
    head_twist: float = 0.0    # the head against it
    roll: float = 0.0          # the torso tips over the standing foot
    head_roll: float = 0.0
    sway: float = 0.0          # the hips shift over the standing foot
    hop: float = 0.0           # the body rises this much between two strikes
    drop: float = 0.0          # crouch
    toe: tuple = (12.0, -10.0, -18.0, 8.0)   # toe pitch: at the strike, at the lift, in the air after and before
    stops: bool = True         # planned stops out of every pose (False: the sprint's skid)
    hold: bool = False         # the hands stay held forward (the cast's hold pose, HOLD_STANCE): no arm swing

    def pattern(self) -> cg.Pattern:
        period = self.poses * BEAT
        speed = self.speed_mps / GAME_PER_MASTER / BEAT_GAIN
        return cg.Pattern(period, speed, 2.0 * REACH / (speed * period), self.lift, STRIKES)


_WALK = dict(arm=36.0, arm_out=14.0, fore=7.5, fore_fwd=17.5, fore_back=10.0, lean=5.2, head=-3.9, twist=6.5,
             head_twist=5.2, roll=3.9, head_roll=2.6, sway=0.018)
_RUN = dict(arm=30.0, arm_out=4.0, fore=74.0, fore_fwd=4.0, fore_back=-4.0, lean=13.0, chest=3.0, head=-10.0,
            twist=4.0, head_twist=3.0, hop=0.03, drop=0.01, toe=(10.0, -30.0, -32.0, 8.0), stops=False)
_TRUDGE = dict(arm=45.0, arm_out=29.0, fore=69.0, lean=15.6, head=-10.4, twist=9.0, head_twist=5.2, roll=3.9,
               head_roll=2.6, sway=0.018, drop=0.016)
STANCE = pose_kit.stylize(pose_kit.IDLE_POSES[0], {**pose_kit.DEFAULT_STYLE, **CHAR["animations"]["idle"]["pose_style"]})
# The stance of the hold walk: the first pose of the cast's hold loop (cast_charge_hold, in its own style), the
# feet on their rest spots; its starts come out of it, its stops and step turns end in it.
HOLD_STANCE = pose_kit.stylize(actions_cast.CHARGE_HOLD_POSES[0],
                               {**pose_kit.DEFAULT_STYLE, **CHAR["animations"]["cast_charge_hold"]["pose_style"]})
# The hold walk's careful steps; the upper body keeps the hold's lean and the arms its pose.
_HOLD = dict(arm=0.0, arm_out=0.0, fore=0.0, lean=HOLD_STANCE["SPINE"]["rot"][0], chest=HOLD_STANCE["CHEST"]["rot"][0],
             head=HOLD_STANCE["HEAD"]["rot"][0], roll=2.6, head_roll=1.3, sway=0.014,
             drop=-HOLD_STANCE["COG"]["loc"][1], hold=True)
# Each gait is named after the player state it shows (PlayerClips.gait_state; the hold walk after its clip).
GAITS = {
    # springy steps: three poses a step (the strike, two in the air)
    "walk": Gait(WALK_SPEED, 6, 0.09, **_WALK),
    # long leaps: the strike, the push-off and the reach in the air
    "run": Gait(RUN_SPEED, 6, 0.14, **_RUN),
    # shallow water: short steps lifted high out of it, the arms out for balance
    "wade": Gait(WALK_SPEED * SHALLOW_SHARE, 6, 0.2, arm=15.0, arm_out=56.0, fore=50.0, lean=10.4, head=-3.9,
                 twist=6.5, head_twist=5.2, roll=3.9, head_roll=2.6, sway=0.018),
    # snow and swamp: heavy high-knee steps, leaning in
    "trudge": Gait(WALK_SPEED * TRUDGE_SHARE, 6, 0.19, **_TRUDGE),
    # a slow walk with the hands held forward while a spell is charged, held or breathed
    "cast_hold_walk": Gait(HOLD_SPEED, 6, 0.07, **_HOLD),
}
# Gaits that change only into the ones named here (user 2026-10-16: the hold walk changes with the walk only;
# out of the run, wading or trudging the game switches on a strike without a clip, PlayerStride).
CHANGES_WITH = {"cast_hold_walk": ("walk",)}
HELD_TURNS = {"left": "cast_hold_turn_left", "right": "cast_hold_turn_right"}   # step turns in the hold stance
# turn_hop: a hop on the spot, keyed pose by pose; the game turns the facing from the "air" pose on
HOP_POSES = [
    {"COG": {"loc": (0, 0.03, 0), "scale": (0.95, 1.07, 0.95)}, "HEAD": {"rot": (4, 0, 0)},
     **_feet(0.04, rot=-25), **_arm("L", -20, 20, 30), **_arm("R", -20, 20, 30)},                    # off the ground
    {"COG": {"loc": (0, 0.05, 0)}, "SPINE": {"rot": (4, 0, 0)}, **_feet(0.10, 0.02, -8, zr=0.085),
     **_arm("L", 24, 30, 46), **_arm("R", 24, 30, 46)},                                              # round, tucked
    {"COG": {"loc": (0, -0.06, 0), "scale": (1.06, 0.92, 1.06)}, "SPINE": {"rot": (10, 0, 0)},
     "HEAD": {"rot": (-6, 0, 0)}, **_arm("L", 20, 25, 24), **_arm("R", 20, 25, 24)},                # landing squash
]
HOP_SEMANTICS = ["takeoff", "air", "landing"]


@dataclass(frozen=True)
class Clip:
    motion: cg.Motion | None       # None: the hop (keyed poses, no travel)
    times: tuple                   # seconds into the motion at which its key poses are taken
    loop: bool
    kind: str                      # loop, start, stop, veer, change, turn, hop
    gait: str = ""                 # the gait whose body motion the clip shows
    into: str = ""                 # a change: the gait it ends in
    strike: float = 0.0            # the cycle phase the clip starts on
    enters: tuple | None = None    # (gait, loop pose) the clip leads into
    why: str = ""
    held: bool = False             # a step turn in the hold stance (HOLD_STANCE)


def _beats(seconds: float) -> int:
    return int(round(seconds / BEAT))


def _after(seconds: float, last: bool) -> tuple:
    """Key-pose times of a one-shot out of a pose already shown: one beat apart from the first beat on;
    `last` also takes the beat on which the clip has ended (a stop's settled stance; else the end is the
    pose it leads into)."""
    return tuple(BEAT * (i + 1) for i in range(math.ceil(seconds / BEAT - 1e-9) - (0 if last else 1)))


def _centred(seconds: float) -> tuple:
    """Key-pose times of a one-shot out of the stance: the middle of each beat, so the first one already
    shows the figure moving."""
    return tuple(BEAT * (i + 0.5) for i in range(_beats(seconds)))


def _stride(metres: float) -> float:
    """Game metres of the body's way on a diagonal as stride metres of the master."""
    return metres / GAME_PER_MASTER / BEAT_GAIN


def _start_travel(pattern: cg.Pattern, seconds: float) -> float:
    """The way the physics makes in the first `seconds` out of a stand (stride m): the start's poses then
    follow each other on the beat."""
    gather = _stride(ACCELERATION)
    reached = min(seconds, pattern.speed / gather)
    return gather * reached ** 2 / 2.0 + pattern.speed * (seconds - reached)


def _stop_travel(pattern: cg.Pattern) -> float:
    """The way the body still makes when the key is released in a loop pose (stride m): half a pose on
    average since the pose began, then the physics' braking."""
    return pattern.speed * BEAT / 2.0 + pattern.speed ** 2 / (2.0 * _stride(DECELERATION))


def _clips() -> dict[str, Clip]:
    clips = {}
    for name, gait in GAITS.items():
        pattern = gait.pattern()
        count = gait.poses
        half = pattern.period / 2.0
        clips[name] = Clip(cg.loop(REST, pattern), tuple(BEAT * i for i in range(count)), True, "loop", name,
                           why=f"{count} poses at the 100 ms beat: {gait.speed_mps:.3g} m/s in the game")
        clips[f"{name}_start"] = Clip(cg.start(REST, pattern, half, _start_travel(pattern, half)),
                                      _centred(half), False, "start", name, enters=(name, 0),
                                      why="out of the stance: the body gathers speed, the left foot steps out "
                                          "and strikes on the loop's first pose")
        for pose in range(count if gait.stops else 0):
            # the foot in the air sets down within half a beat, each closing step takes a beat: a key pose
            # shows the stepping foot in the air (set down in two poses in a row it would read as a slide)
            motion = cg.settle(REST, pattern, pose / count, _stop_travel(pattern), BEAT, BEAT / 2.0, BEAT)
            clips[f"{name}_stop_{pose}"] = Clip(motion, _after(motion.duration, True), False, "stop", name,
                                                strike=pose / count,
                                                why="out of the loop's pose %d when the key is released: the foot "
                                                    "in the air sets down, the other closes up, a small settle" % pose)
        loop = clips[name].motion
        for pose in _veer_poses(loop, count):
            # the turn lasts to the next strike; one beat before a strike it lasts to the strike after it (a
            # clip of one beat has no key pose of its own: the next pose would show the standing foot turned)
            ahead = next(k for k in range(2, count + 2) if _strike_of((pose + k) % count, count) is not None)
            for side, angle in (("left", TURN_DEG), ("right", -TURN_DEG)):
                motion = cg.veer(REST, pattern, pose / count, angle, ahead * BEAT)
                clips[f"{name}_{side}_{pose}"] = Clip(motion, _after(motion.duration, False), False, "veer", name,
                                                      strike=pose / count, enters=(name, (pose + ahead) % count),
                                                      why="an octant out of this pose: the way turns at once, the "
                                                          "body after it until the next strike, the foot that "
                                                          "stands keeps its spot")
    for a, b in ((a, b) for a in GAITS for b in GAITS if a != b and _changes(a, b)):
        before, after = GAITS[a].pattern(), GAITS[b].pattern()
        # one step, as long as the quicker gait's (a long one out of a run would outstretch the leg that stands)
        seconds = min(before.period, after.period) / 2.0
        if not GAITS[a].stops:
            seconds = min(seconds, SPRINT_CHANGE)
        for foot, strike in zip(FOOT_NAMES, STRIKES):
            enters = (b, _beats(((strike + 0.5) % 1.0) * after.period))
            clips[f"{a}_to_{b}_{foot}"] = Clip(cg.change(REST, before, after, strike, seconds, 0.5), _after(seconds, False),
                                               False, "change", a, b, strike, enters,
                                               why="one step after this foot's strike in which the pace and the "
                                                   "body's ride change into the other gait")
    for side, angle, order in (("left", TURN_DEG, (0, 1)), ("right", -TURN_DEG, (1, 0))):
        clips[f"turn_{side}"] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order), _centred(TURN_SECONDS),
                                     False, "turn", why="an octant on the spot in two steps, the inner foot first")
        clips[HELD_TURNS[side]] = Clip(cg.step_turn(REST, angle, TURN_SECONDS, TURN_LIFT, order),
                                       _centred(TURN_SECONDS), False, "turn", held=True,
                                       why="an octant on the spot in two steps with the hands held forward")
    clips["turn_hop"] = Clip(None, tuple(BEAT * i for i in range(len(HOP_POSES))), False, "hop",
                             why="a hop on the spot: the game turns the facing while the feet are in the air")
    return clips


def _changes(a: str, b: str) -> bool:
    """Whether gait `a` changes into gait `b` through a clip of its own (CHANGES_WITH)."""
    return all(other in CHANGES_WITH.get(one, (other,)) for one, other in ((a, b), (b, a)))


def _strike_of(pose: int, count: int) -> int | None:
    """The foot that strikes on a loop pose (None: none)."""
    return next((k for k, strike in enumerate(STRIKES) if _beats(strike * count * BEAT) == pose), None)


def _veer_poses(loop: cg.Motion, count: int) -> list[int]:
    """The loop poses out of which a turn needs a clip: a foot stands in them and still in the next pose.
    Out of the others the next loop pose simply shows in the new facing."""
    return [pose for pose in range(count)
            if any(a.planted and b.planted for a, b in zip(loop.feet(pose * BEAT), loop.feet((pose + 1) * BEAT)))]


CLIPS = _clips()


def body_pose(gait: Gait, phase: float) -> dict:
    """The body riding a gait at cycle phase `phase` (0 = the left foot strikes): the arms swing against the
    legs, the torso turns with them, the hips shift over the standing foot."""
    swing = math.cos(2.0 * math.pi * phase)        # 1 at the left strike: the right arm is forward
    over = math.sin(2.0 * math.pi * phase)         # 1 in the middle of the left foot's stance
    air = 0.5 - 0.5 * math.cos(4.0 * math.pi * phase)   # 0 at each strike, 1 between two
    pose = {"COG": {"loc": (gait.sway * over, gait.hop * air - gait.drop, 0.0)},
            "SPINE": {"rot": (gait.lean, gait.twist * swing, -gait.roll * over)},
            "HEAD": {"rot": (gait.head, -gait.head_twist * swing, gait.head_roll * over)}}
    if gait.chest:
        pose["CHEST"] = {"rot": (gait.chest, 0.0, 0.0)}
    if gait.hold:
        pose.update({f"{bone}.{side}": {"rot": HOLD_STANCE[f"{bone}.{side}"]["rot"]}
                     for bone in ("UPPERARM", "FOREARM") for side in pose_kit.SIDES})
        return pose
    for side, forward, out in (("L", -swing, gait.arm_out), ("R", swing, -gait.arm_out)):
        bend = gait.fore + gait.fore_fwd * max(0.0, forward) + gait.fore_back * max(0.0, -forward)
        pose[f"UPPERARM.{side}"] = {"rot": (gait.arm * forward, 0.0, out)}
        pose[f"FOREARM.{side}"] = {"rot": (bend, 0.0, 0.0)}
    return pose


def _hip_drop(feet: list, yaw: float, sway: float) -> float | None:
    """How far the hips must be below their rest height so every leg reaches its foot without stretching
    (the legs are short: a foot ahead or behind pulls the body down, which is the gait's bob); `sway` is
    the hips' shift to the left. Negative: the legs have slack. None: a foot is out of a leg's reach."""
    limit = pose_kit.LEG * MAX_STRETCH
    need = -math.inf
    for sign, foot, at in zip(pose_kit.SIDE_SIGNS, feet, pose_kit.ankles(feet, yaw)):
        across = math.hypot(at[0] - (sign * pose_kit.HIP_OUT - sway), at[1])
        if across >= limit:
            return None
        need = max(need, pose_kit.HIP_UP - pose_kit.ANKLE_UP - foot.up - math.sqrt(limit ** 2 - across ** 2))
    return need


def _toes(gait: Gait, pattern: cg.Pattern, feet: list, phase: float) -> list[float]:
    """Toe pitch per foot: the heel strikes first and the toe leaves last; in the air the toe hangs, then
    reaches for the ground."""
    strike, off, hang, reach = gait.toe
    out = []
    for foot, at in zip(feet, STRIKES):
        if foot.planted:
            stood = min(((phase - at) % 1.0) / pattern.stance, 1.0)
            out.append(strike + (off - strike) * stood)
        else:
            out.append(hang + (reach - hang) * foot.swing)
    return out


def pose_at(name: str, t: float) -> dict:
    """The whole rig's pose of a clip at `t` seconds (always a new dict)."""
    clip = CLIPS[name]
    if clip.motion is None:
        return cg.blend(HOP_POSES[min(_beats(t), len(HOP_POSES) - 1)], {}, 0.0)
    motion = clip.motion
    feet = motion.feet(t)
    stand = motion.stand(t)
    toes = [0.0] * len(feet)
    stance = HOLD_STANCE if clip.held or (clip.gait and GAITS[clip.gait].hold) else STANCE
    pose = cg.blend(stance, stance, 0.0)
    if clip.gait:
        gait = GAITS[clip.into if clip.into and motion.mix(t) >= 0.5 else clip.gait]
        phase = motion.phase(t)
        ride = body_pose(GAITS[clip.gait], phase)
        if clip.into:
            ride = cg.blend(ride, body_pose(GAITS[clip.into], phase), motion.mix(t))
        pose = cg.blend(ride, stance, stand)
        toes = [toe * (1.0 - stand) for toe in _toes(gait, gait.pattern(), feet, phase)]
    yaw = motion.body(t)[2]
    x, y, z = pose["COG"].get("loc", (0.0, 0.0, 0.0))
    drop = _hip_drop(feet, yaw, x)
    if drop is None:
        raise ValueError(f"{name} at {t:.2f} s: a foot is out of its leg's reach")
    pose["COG"]["loc"] = (x, min(y, -drop), z)
    if clip.kind == "stop" and t >= motion.duration:
        pose["COG"] = {"loc": (x, min(y, -drop) - SETTLE_DROP, z), "scale": SETTLE_SQUASH}
    if motion.turn:
        # the head looks into the turn while it lasts
        share = math.sin(math.pi * min(t / motion.duration, 1.0))
        rot = pose["HEAD"].get("rot", (0.0, 0.0, 0.0))
        pose["HEAD"]["rot"] = (rot[0], rot[1] + math.copysign(TURN_HEAD, motion.turn) * share, rot[2])
        pose["ROOT"] = {"rot": (0.0, 0.0, yaw)}
    pose.update(pose_kit.planned_feet(feet, yaw, toes))
    return pose


def _marks(clip: Clip) -> list[float]:
    return [*clip.times, clip.motion.duration]


def travel(name: str) -> list[list[float]]:
    """Master metres the body moves from each key pose to the next (the last: to the clip's end),
    [forward, to its right]."""
    clip = CLIPS[name]
    if clip.motion is None:
        return [[0.0, 0.0]] * len(clip.times)
    spots = [clip.motion.body(t) for t in _marks(clip)]
    return [[round(b[1] - a[1], 5), round(b[0] - a[0], 5)] for a, b in zip(spots, spots[1:])]


def lead(name: str) -> list[float]:
    """Master metres the body moves from the clip's start (the pose it comes out of) to its first key pose,
    [forward, to its right]."""
    clip = CLIPS[name]
    if clip.motion is None:
        return [0.0, 0.0]
    start, first = clip.motion.body(0.0), clip.motion.body(clip.times[0])
    return [round(first[1] - start[1], 5), round(first[0] - start[0], 5)]


def beats(name: str) -> list[float] | None:
    """Master metres the body covers while each key pose is shown, for a clip whose key poses are taken in
    the middle of their beats (a start: the pose is shown from its beat's begin to its end, so it lasts a
    beat in the game); None where a pose is shown from its own moment to the next (travel)."""
    clip = CLIPS[name]
    if clip.kind != "start":
        return None
    way = [math.hypot(*clip.motion.body(BEAT * i)[:2]) for i in range(len(clip.times) + 1)]
    return [round(b - a, 5) for a, b in zip(way, way[1:])]


def _semantics(clip: Clip) -> list[str]:
    """What each key pose shows: a foot's strike, the feet that stand, or the flight."""
    names, seen = [], {}
    for t in clip.times:
        now = clip.motion.feet(t)
        before = clip.motion.feet(t - BEAT / 2.0) if t > 0.0 else None
        struck = [FOOT_NAMES[k].upper() for k, f in enumerate(now)
                  if f.planted and (not before[k].planted if before else
                                    clip.kind == "loop" and STRIKES[k] == clip.strike)]
        standing = [FOOT_NAMES[k].upper() for k, f in enumerate(now) if f.planted]
        label = "strike_" + "".join(struck) if struck else ("stand_" + "".join(standing) if standing else "flight")
        seen[label] = seen.get(label, 0) + 1
        names.append(label if seen[label] == 1 else f"{label}.{seen[label]}")
    return names


def specs() -> dict:
    """character.json "animations" entries of the locomotion clips."""
    out = {}
    for name, clip in CLIPS.items():
        count = len(clip.times)
        spec = {"action": f"{PREFIX}_{name.upper()}", "frame_start": 1, "frame_end": KEY_GAP * count,
                "sample_frames": [1 + KEY_GAP * i for i in range(count)], "fps": _beats(1.0), "loop": clip.loop,
                "frame_durations_ms": [int(BEAT * 1000)] * count,
                "frame_semantics": _semantics(clip) if clip.motion else HOP_SEMANTICS,
                "frame_count_rationale": clip.why}
        if clip.motion:
            spec["travel"] = True
        out[name] = spec
    return out


def runtime() -> dict:
    """The gait table the game walks by (motion.json runtime): per gait its pace, its loop and start, the loop
    poses its feet strike on and, per loop pose, the clips that may follow (a stop; a turn to either side
    where a foot stands into the next pose; on a foot's strike a change into each other gait); where each
    clip leads and how it turns."""
    gaits, enters, turns = {}, {}, {}
    for name, gait in GAITS.items():
        exits = {}
        for pose in range(gait.poses):
            leave = {"stop": f"{name}_stop_{pose}"} if gait.stops else {}
            if f"{name}_left_{pose}" in CLIPS:
                leave.update({"left": f"{name}_left_{pose}", "right": f"{name}_right_{pose}"})
            foot = _strike_of(pose, gait.poses)
            if foot is not None:
                leave["to"] = {b: f"{name}_to_{b}_{FOOT_NAMES[foot]}" for b in GAITS if b != name and _changes(name, b)}
            if leave:
                exits[str(pose)] = leave
        strikes = [_beats(strike * gait.poses * BEAT) for strike in STRIKES]
        gaits[name] = {"speed_mps": round(gait.speed_mps, 4), "loop": name, "start": f"{name}_start",
                       "strikes": strikes, "exits": exits}
        if not gait.stops:
            gaits[name].update({"skid": SKID, "reverse": REVERSE, "reverse_enters": REVERSE_ENTERS})
    for name, clip in CLIPS.items():
        if clip.enters:
            enters[name] = list(clip.enters)
        if clip.motion and clip.motion.turn:
            turns[name] = -1 if clip.motion.turn > 0 else 1      # OctantFacing.DIRECTIONS runs clockwise
    return {"gaits": gaits, "enters": enters, "turns": turns,
            "stand_turns": {"left": "turn_left", "right": "turn_right", "hop": "turn_hop",
                            "hop_pose": HOP_SEMANTICS.index("air")},
            "held_turns": dict(HELD_TURNS)}


def check() -> list[str]:
    """Every clip's planted feet: no slide inside a clip, none where two clips meet or a loop closes, and
    every one-shot that ends in the stance ends on the rest spots. Returns the faults."""
    faults = []
    for name, clip in CLIPS.items():
        motion = clip.motion
        if motion is None:
            continue
        try:
            for t in clip.times:
                pose_at(name, t)
        except ValueError as fault:
            faults.append(str(fault))
        slid = cg.slide(motion, [0.0, *clip.times] if clip.times[0] > 0.0 else list(clip.times))
        if slid > JOIN_EPS:
            faults.append(f"{name}: a planted foot slides {slid * 1000:.1f} mm")
        if clip.loop:
            gap = cg.gap(motion.feet(0.0), motion.end_feet())
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off where the loop closes")
        if clip.kind in ("stop", "veer", "change"):
            before = CLIPS[clip.gait].motion
            gap = cg.gap(before.feet(clip.strike * before.duration), motion.feet(0.0))
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off the {clip.gait} loop at its start")
        if clip.enters:
            gait, pose = clip.enters
            gap = cg.gap(motion.end_feet(), CLIPS[gait].motion.feet(pose * BEAT))
            if gap > JOIN_EPS:
                faults.append(f"{name}: {gap * 1000:.1f} mm off the {gait} loop at its end")
        elif not clip.loop:
            off = max(math.hypot(f.right, f.forward) for f in motion.end_feet())
            if off > JOIN_EPS or not all(f.planted for f in motion.end_feet()):
                faults.append(f"{name}: a foot ends {off * 1000:.1f} mm off its rest spot")
    return faults


if __name__ == "__main__":
    for clip_name, clip_ in CLIPS.items():
        total = [round((lead(clip_name)[i] + sum(t[i] for t in travel(clip_name))) * GAME_PER_MASTER, 3) for i in (0, 1)]
        print(f"{clip_name:20s} {len(clip_.times)} poses  travel {total} game m  "
              f"{' '.join(_semantics(clip_)) if clip_.motion else ''}")
    for gait_name, gait_ in GAITS.items():
        p = gait_.pattern()
        print(f"{gait_name}: stride speed {p.speed:.3f} m/s, cycle {p.speed * p.period:.3f} m, stance {p.stance:.3f} "
              f"({p.stance * p.period * 1000:.0f} ms on the ground, {(0.5 - p.stance) * p.period * 1000:.0f} ms afloat a step)")
    print("\n".join(check()) or "all clips: planted feet stay put")
