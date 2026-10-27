"""Firnhauer pose parts (pure Python; keyed by actions.py). The calf uses the same parts on its own rig, its
distances scaled (characters/firnhauer_calf/actions.py).

Pose = {bone: {"rot": (x, y, z) degrees local XYZ, "loc": (x, y, z), "scale": (x, y, z)}}.
Bone axes of the rig as built (creature_rig.roll_bone; .L = +X, the mammoth faces -Y; rig_scheme.py):
- COG stands on the ground (local Y = up, Z = forward): loc y lifts or lowers the body, loc z pushes it
  forward, rot x + leans it forward, rot z + banks it to its right. Never scaled (no squash on IK legs).
- Flat bones (local Z = up): SPINE.1-3, NECK, HEAD point forward (rot x + lifts the front, rot z + turns it to
  the left), PELVIS points back (rot x + lifts the rear, rot z + swings the rear to its right). JAW points
  forward and down: rot x - opens the mouth. SCOOP (the trunk's tip) points forward: rot x + folds it up.
- Steep bones (local Z = forward): TRUNK.1-6 hang down (rot x + curls the trunk forward and up, rot z + swings
  it to the model's left), TAIL.1-3 hang back and down (rot x - lifts the tail back, rot z + swings it to the
  left), EAR.L / EAR.R hang out and down (rot x - lays an ear back, rot z + spreads EAR.L, rot z - spreads
  EAR.R).
- IK_LEG_{F,H}.{L,R} own the feet (local X = the model's right, Y = forward, Z = up): loc (right, forward, up).
  LEG_*_FOOT.* hangs on its control.

The stance (decided at the rig gate's questions, user 2026-10-25): the feet squared, each under its leg's
root (the model stands in a half step, front feet 0.68 m apart along the body, hind 0.16 m), and the body a
little lower so the pillar legs stand slightly bent (STANCE_DROP). Every clip stands on it; pose values are
offsets from it.
"""
from __future__ import annotations

import dataclasses
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE.parents[1]) not in sys.path:
    sys.path.insert(0, str(HERE.parents[1]))
import creature_reach as cr  # noqa: E402

STANCE_DROP = 0.17          # adult master m (10 cm) the body stands below the rig's rest height (user 2026-10-25,
                            # stance test B: legs slightly bent, the walk's farthest poses dip at most 6 cm more)
TRUNK = tuple(f"TRUNK.{k}" for k in range(1, 7))
TRUNK_CURL_SHARE = (0.3, 0.6, 0.85, 1.0, 1.1, 1.2)   # a trunk curl grows from the root (in the face) to the tip
TRUNK_LIFT_SHARE = (1.0, 1.0, 0.9, 0.8, 0.6, 0.5)    # a trunk lift turns it from the root: the whole trunk rises
TAIL = ("TAIL.1", "TAIL.2", "TAIL.3")
TAIL_SHARE = (0.6, 1.0, 1.3)


def squared_feet(char: dict) -> dict[str, tuple[float, float]]:
    """Each foot moved along the body until it stands level with the other foot of its girdle, under the middle
    of their two roots (the smart rig's roots follow the model's half step): {limb: (inward, forward)}."""
    limbs = char["rig_setup"]["plan"]["limbs"]
    middle = {}
    for limb in limbs:
        middle.setdefault(limb["girdle"], []).append(limb["root"][1])
    return {limb["name"]: (0.0, limb["paw"][1] - sum(middle[limb["girdle"]]) / len(middle[limb["girdle"]]))
            for limb in limbs}


@dataclasses.dataclass(frozen=True)
class Body:
    """The pose parts of one rig: `scale` turns the adult's distances into this rig's (the calf); `amp` is
    the pose-style level (neutral 1.0, deutlich 1.3, stark 1.6): it scales every offset from the stance (angles,
    the COG's drop, lean, roll and shift) but never the stance itself nor the feet, so a planned gait keeps
    its pace and its planted feet (the shared creature_actions.stylize scales absolute values, which would
    move the stance and the feet)."""
    char: dict
    scale: float = 1.0
    amp: float = 1.0

    @property
    def legs(self) -> cr.Legs:
        return cr.Legs.of(self.char, forward_girdles=("SPINE.1",), stance_feet=squared_feet(self.char))

    def p(self, drop: float = 0.0, lean: float = 0.0, roll: float = 0.0, shift: float = 0.0,
          pelvis: tuple = (0, 0, 0), spine: tuple = (0, 0, 0), withers: tuple = (0, 0, 0), neck: tuple = (0, 0, 0),
          head: tuple = (0, 0, 0), jaw: float = 0.0, ears: tuple = (0.0, 0.0), ear_l: tuple | None = None,
          ear_r: tuple | None = None, trunk: tuple = (0.0, 0.0), trunk_lift: float = 0.0, scoop: float = 0.0,
          tail: tuple = (0.0, 0.0), tail_wave: float = 0.0, feet: dict | None = None) -> dict:
        """A pose on the stance: drop = COG down (adult m), lean = forward lean (deg), roll = bank to its right,
        shift = COG forward (adult m); pelvis / spine (SPINE.1) / withers (SPINE.2 and SPINE.3 alike) / neck /
        head = rot (x pitch, y, z turn) deg; jaw = mouth open (deg); ears = (laid back, spread) of both, ear_l /
        ear_r one ear's own (back, spread); trunk = (curl forward and up, swing to the model's left) shared out
        from root to tip; trunk_lift = the whole trunk raised from its root (deg, on top of the curl: scent,
        trumpet, the snow shower over the head); scoop = the tip folded up (deg, - = opened down); tail = (lift
        back, swing to the left), tail_wave = a sideways S-wave along the tail (deg); feet = {limb: (forward, up) or (inward, forward, up)}
        adult m off the stance (up from the ground: each control stands rig_setup.pad_float lower, as the model's
        pads float a little above its ground)."""
        s, a = self.scale, self.amp
        pose = {"COG": {"loc": (0.0, -(STANCE_DROP + drop * a) * s, shift * a * s), "rot": (lean * a, 0.0, roll * a)}}
        for bone, rot in (("PELVIS", pelvis), ("SPINE.1", spine), ("SPINE.2", withers), ("SPINE.3", withers),
                          ("NECK", neck), ("HEAD", head)):
            if any(rot):
                pose[bone] = {"rot": tuple(v * a for v in rot)}
        if jaw:
            pose["JAW"] = {"rot": (-jaw * a, 0.0, 0.0)}
        for bone, own, sign in (("EAR.L", ear_l, 1.0), ("EAR.R", ear_r, -1.0)):
            back, spread = own if own is not None else ears
            if back or spread:
                pose[bone] = {"rot": (-back * a, 0.0, sign * spread * a)}
        if any(trunk) or trunk_lift:
            for bone, share, lift in zip(TRUNK, TRUNK_CURL_SHARE, TRUNK_LIFT_SHARE):
                pose[bone] = {"rot": ((trunk[0] * share + trunk_lift * lift) * a, 0.0, trunk[1] * share * a)}
        if scoop:
            pose["SCOOP"] = {"rot": (scoop * a, 0.0, 0.0)}
        if any(tail) or tail_wave:
            for k, (bone, share) in enumerate(zip(TAIL, TAIL_SHARE)):
                wave = tail_wave * (1 if k % 2 == 0 else -1)
                pose[bone] = {"rot": (-tail[0] * share * a, 0.0, (tail[1] * share + wave) * a)}
        pad = self.char["rig_setup"]["pad_float"]
        planted = {limb: (0.0, 0.0, 0.0) for limb in pad}
        for limb, value in (feet or {}).items():
            planted[limb] = tuple(v * s for v in (value if len(value) == 3 else (0.0, *value)))
        pose.update(self.legs.foot_offsets({limb: (inward, fwd, up - pad[limb])
                                            for limb, (inward, fwd, up) in planted.items()}))
        return pose


def stress_poses(body: "Body") -> list[dict]:
    """The rig gate's stress poses (never exported to the game): the stance, then every part at its limits."""
    p = body.p
    return [
        p(),                                                                                   # stance
        p(shift=0.12, feet={"FL": (0.45, 0.25), "HR": (-0.3, 0.0), "FR": (-0.15, 0.0),         # stride
                           "HL": (0.2, 0.18)}, trunk=(8, 0), tail=(4, -6)),
        p(drop=0.2, lean=2, head=(-4, 0, 0), trunk=(-4, 0), ears=(10, 0)),                      # crouch
        p(drop=0.1, lean=-4, withers=(6, 0, 0), neck=(6, 0, 0), head=(14, 0, 0), jaw=18,       # trumpet
          trunk=(32, 0), scoop=35, ears=(-10, 40), tail=(20, 0)),
        p(drop=0.08, lean=5, withers=(-4, 0, 0), neck=(-6, 0, 0), head=(-12, 0, 0), jaw=8,       # graze
          trunk=(6, 6), scoop=-25, ears=(6, 6)),
        p(withers=(0, 0, 6), neck=(0, 0, 10), head=(4, 0, 14), trunk=(10, 30), ear_l=(-6, 30),  # trunk swing
          ear_r=(12, 4), tail=(0, 18)),
        p(pelvis=(0, 0, 10), spine=(0, 0, 10), withers=(0, 0, 6), head=(0, 0, 8), trunk=(4, 12),  # curve
          tail=(6, -14), tail_wave=12, ears=(20, -4)),
        p(drop=0.24, lean=6, shift=0.1, withers=(-6, 0, 0), neck=(-6, 0, 0), head=(-10, 0, 0),  # charge
          trunk=(14, 0), scoop=10, ears=(30, -6), tail=(30, 0)),
        p(drop=0.16, lean=-5, shift=-0.08, withers=(5, 0, 0), head=(10, 0, 0), jaw=10,          # stomp
          trunk=(22, -8), scoop=20, ears=(-6, 30), feet={"FL": (0.1, 0.55)}),
    ]
