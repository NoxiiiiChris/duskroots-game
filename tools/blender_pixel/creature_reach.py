"""The legs of a planned figure: its stance, its foot controls and how far each leg reaches (pure Python).

A creature's poses.py builds one `Legs` from its character.json (`rig_setup.plan` and `rig_setup.legs`)
and takes from it what every many-legged figure of the creature kit needs: the foot controls on the
stance, the controls of a planned motion (creature_gait.py), the body turned about the sprite's pivot, the
reach model (how far the body has to come down so every leg reaches its foot, a foot in the air carried
along, a girdle that gives toward its planted feet) and the whole figure moved as one rigid thing (a
figure on a wall, hanging on a thread or tipped over).

The rig is the creature kit's (creature_rig.py): +X = the model's left, -Y = forward. The bones' own axes:
- COG and POLE_* (local X = +X, Y = up, Z = forward),
- IK foot controls (local X = the model's right, Y = forward, Z = up),
- a girdle bone that points forward (rot x + lifts its front) or back (rot x + lifts its rear).
The planner's ground plane is (right, forward).

First used by the cave creatures (Erzknacker, Hohlspinne, 2026-10-09); the older figures keep the same
model inside their own poses.py and gaits.py.
"""
from __future__ import annotations

import dataclasses
import math

import creature_gait as cg

Vec3 = tuple[float, float, float]
Mat = tuple[Vec3, Vec3, Vec3]

MAX_STRETCH = 0.985         # a leg is never longer than this share of its stretched length (the joints stay soft)
AIR_STRETCH = 0.99          # ... a leg carrying its foot through the air a little less (inside MAX_STRETCH)
AIR_MIN_UP = 0.01           # m a carried foot stays above its rest height (it is in the air, never a footfall)
OFF_GROUND = "_off_ground"  # pose key: the figure has left the ground (a wall, a thread, a roll onto its back),
                            # creature_actions keys such a pose without the rig's ground guards
# A bone's own axes in rig space, as columns.
BASIS_COG: Mat = ((1.0, 0.0, 0.0), (0.0, 0.0, -1.0), (0.0, 1.0, 0.0))
BASIS_CONTROL: Mat = ((-1.0, 0.0, 0.0), (0.0, -1.0, 0.0), (0.0, 0.0, 1.0))


def plane(point: tuple[float, ...]) -> tuple[float, float]:
    """A rig point (+X = left, -Y = forward) on the planner's ground plane (right, forward), or back: the
    mapping is its own inverse."""
    return (-point[0], -point[1])


def pitched(v: Vec3, deg: float) -> Vec3:
    """A point (x, y, z about a pivot) pitched about the side axis: + raises what lies ahead (-Y)."""
    a = math.radians(deg)
    return (v[0], v[1] * math.cos(a) + v[2] * math.sin(a), v[2] * math.cos(a) - v[1] * math.sin(a))


def yawed(v: Vec3, deg: float) -> Vec3:
    """A point turned to the left about the up axis."""
    a = math.radians(deg)
    return (v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a), v[2])


# ---------------------------------------------------------------- small matrices (a rigid move)
def _mul(a: Mat, b: Mat) -> Mat:
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def _apply(m: Mat, v: Vec3) -> Vec3:
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def _transposed(m: Mat) -> Mat:
    return tuple(tuple(m[j][i] for j in range(3)) for i in range(3))


def _euler_matrix(rot: Vec3) -> Mat:
    """Degrees XYZ (x first) as Blender's pose bones read them."""
    x, y, z = (math.radians(a) for a in rot)
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return ((cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz),
            (cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz),
            (-sy, sx * cy, cx * cy))


def _matrix_euler(m: Mat) -> Vec3:
    y = -math.asin(min(max(m[2][0], -1.0), 1.0))
    return (math.degrees(math.atan2(m[2][1], m[2][2])), math.degrees(y), math.degrees(math.atan2(m[1][0], m[0][0])))


def world_rotation(pitch: float = 0.0, roll: float = 0.0, yaw: float = 0.0) -> Mat:
    """The figure turned in rig space: pitched head down (+), rolled onto its left side (+), turned to its
    left (+), in this order."""
    return _euler_matrix((pitch, roll, yaw))


# ---------------------------------------------------------------- the legs
@dataclasses.dataclass(frozen=True)
class Legs:
    """A figure's legs as the plan has them (character.json rig_setup.plan, in rig_setup.legs order)."""
    plan: dict
    controls: tuple[str, ...]
    poles: tuple[str, ...]
    foot_bones: tuple[str, ...]
    forward_girdles: frozenset[str]       # girdle bones that point forward; the others point back
    stance_loc: tuple[tuple[float, float], ...]   # each control's stance off the rig's rest (right, forward)
    foot_trail: float = 0.0               # deg a foot segment's tip trails at the top of its swing

    @classmethod
    def of(cls, char: dict, forward_girdles: tuple[str, ...], stance_feet: dict | None = None,
           foot_trail: float = 0.0) -> "Legs":
        """`stance_feet`: {limb: (toward the body middle, forward)} m off the rig's rest spot (a figure whose
        legs stand too stretched as modelled stands on a drawn-in stance)."""
        setup = char["rig_setup"]
        plan = setup["plan"]
        stance_feet = stance_feet or {}
        loc = tuple((stance_feet.get(limb["name"], (0.0, 0.0))[0] * math.copysign(1.0, limb["paw"][0]),
                     stance_feet.get(limb["name"], (0.0, 0.0))[1]) for limb in plan["limbs"])
        return cls(plan, tuple(leg["ik"] for leg in setup["legs"]), tuple(leg["pole"] for leg in setup["legs"]),
                   tuple(leg["foot"] for leg in setup["legs"]), frozenset(forward_girdles), loc, foot_trail)

    @property
    def names(self) -> tuple[str, ...]:
        return tuple(limb["name"] for limb in self.plan["limbs"])

    @property
    def girdles(self) -> tuple[str, ...]:
        seen: list[str] = []
        for limb in self.plan["limbs"]:
            if limb["girdle"] not in seen:
                seen.append(limb["girdle"])
        return tuple(seen)

    @property
    def foot_rest(self) -> tuple[tuple[float, float], ...]:
        """The feet's stance spots about the ground centre (the planner's rest)."""
        return tuple((plane(limb["paw"])[0] + off[0], plane(limb["paw"])[1] + off[1])
                     for limb, off in zip(self.plan["limbs"], self.stance_loc))

    def side(self, k: int) -> float:
        """+1 for a leg on the model's left (+X), -1 on its right: toward the body middle is local +X of a
        left control."""
        return math.copysign(1.0, self.plan["limbs"][k]["paw"][0])

    # ---- foot controls
    def foot_offsets(self, offsets: dict[str, tuple] | None = None) -> dict:
        """All foot controls on the stance, moved by {limb: (forward, up) or (inward, forward, up)}; inward
        is toward the body middle."""
        offsets = offsets or {}
        unknown = set(offsets) - set(self.names)
        if unknown:
            raise ValueError(f"unknown limbs {sorted(unknown)}")
        pose = {}
        for k, (limb, control, stance) in enumerate(zip(self.names, self.controls, self.stance_loc)):
            value = offsets.get(limb, (0.0, 0.0))
            inward, fwd, up = value if len(value) == 3 else (0.0, *value)
            pose[control] = {"loc": (stance[0] + inward * self.side(k), stance[1] + fwd, up)}
        return pose

    def planned_feet(self, planned: list) -> dict:
        """The foot controls of a planned motion (creature_gait.Foot per limb; its offsets are from the
        stance spots) and each foot segment's trail: the tip hangs back while the foot swings."""
        pose = {}
        for control, bone, stance, foot in zip(self.controls, self.foot_bones, self.stance_loc, planned):
            pose[control] = {"loc": (stance[0] + foot.right, stance[1] + foot.forward, foot.up),
                             "rot": (0.0, 0.0, foot.yaw)}
            if self.foot_trail and not foot.planted:
                pose[bone] = {"rot": (self.foot_trail * math.sin(math.pi * foot.swing), 0.0, 0.0)}
        return pose

    # ---- the body turned on the spot
    def turned(self, pose: dict, yaw: float) -> dict:
        """The pose with the whole body turned `yaw` degrees to its left about the ground centre (the
        sprite's pivot: the game turns the figure about it): the COG turns and is carried round the centre,
        the IK poles go round with it; a forward shift of the COG then points along the turned body (as
        limb_roots has it). The foot controls are not touched: a planned motion places them. A new dict (the
        bones it does not touch are shared: never write into a pose's bone)."""
        out = dict(pose)
        if not yaw:
            return out
        cog = dict(out.get("COG", {}))
        lean = cog.get("rot", (0, 0, 0))[0]
        _, drop, shift = cog.get("loc", (0.0, 0.0, 0.0))
        rest = plane(self.plan["cog"])
        at = cg.rot((rest[0], rest[1] + shift), yaw)
        moved = plane((at[0] - rest[0], at[1] - rest[1]))
        cog["rot"] = (lean, yaw, 0.0)          # XYZ Euler: the lean about its own side axis, then the yaw about up
        cog["loc"] = (moved[0], drop, -moved[1])
        out["COG"] = cog
        for name, limb in zip(self.poles, self.plan["limbs"]):
            rest = plane(limb["pole"])
            at = cg.rot(rest, yaw)
            moved = plane((at[0] - rest[0], at[1] - rest[1]))
            out[name] = {"loc": (moved[0], 0.0, -moved[1])}
        return out

    # ---- the whole figure as one rigid thing
    def rigid(self, pose: dict, rotation: Mat, about: Vec3, move: Vec3 = (0.0, 0.0, 0.0)) -> dict:
        """The pose with the whole figure turned by `rotation` (world_rotation) about the rig point `about`
        and then moved by `move`: the COG, every foot control (with the foot that hangs on it) and every pole
        go along, so the legs keep the shape the pose gave them. For a figure that leaves the ground plane (on
        a wall, on a thread, tipped over); a planned clip never uses it."""
        out = dict(pose)

        def carried(bone: str, basis: Mat, rest: Vec3, turn: bool) -> None:
            had = pose.get(bone, {})
            inverse = _transposed(basis)
            at = tuple(r + d for r, d in zip(rest, _apply(basis, had.get("loc", (0.0, 0.0, 0.0)))))
            to = _apply(rotation, tuple(a - p for a, p in zip(at, about)))
            to = tuple(t + p + m for t, p, m in zip(to, about, move))
            new = {**had, "loc": _apply(inverse, tuple(t - r for t, r in zip(to, rest)))}
            if turn:
                local = _mul(_mul(inverse, rotation), basis)
                new["rot"] = _matrix_euler(_mul(local, _euler_matrix(had.get("rot", (0.0, 0.0, 0.0)))))
            out[bone] = new

        carried("COG", BASIS_COG, tuple(self.plan["cog"]), True)
        for limb, control, pole in zip(self.plan["limbs"], self.controls, self.poles):
            carried(control, BASIS_CONTROL, tuple(limb["paw"]), True)
            carried(pole, BASIS_COG, tuple(limb["pole"]), False)
        return out

    # ---- reach
    def limb_roots(self, lean: float = 0.0, girdles: dict[str, Vec3] | None = None, yaw: float = 0.0,
                   shift: float = 0.0) -> list[Vec3]:
        """Where each leg hangs on the body (rig space) for a body pose: its girdle bone (rot x, y, z) pitched
        and turned about the girdles' shared pivot, the COG leaning about its foot and pushed `shift` m
        forward, the whole turned about the ground centre. Without the COG's drop."""
        girdles = girdles or {}
        pivot, cog = self.plan["pivot"], self.plan["cog"]
        out = []
        for limb in self.plan["limbs"]:
            rot = girdles.get(limb["girdle"], (0.0, 0.0, 0.0))
            v = tuple(a - b for a, b in zip(limb["root"], pivot))
            v = yawed(pitched(v, rot[0] if limb["girdle"] in self.forward_girdles else -rot[0]), rot[2])
            at = tuple(a + b - c for a, b, c in zip(v, pivot, cog))
            at = pitched(at, -lean)                              # a forward lean lowers what lies ahead
            out.append(yawed((at[0] + cog[0], at[1] + cog[1] - shift, at[2] + cog[2]), yaw))
        return out

    def _foot_at(self, k: int, foot: cg.Foot) -> tuple[float, float]:
        """A planned foot's spot in rig space (x, y)."""
        rest = self.foot_rest[k]
        return plane((rest[0] + foot.right, rest[1] + foot.forward))

    def limb_needs(self, planned: list, lean: float = 0.0, girdles: dict[str, Vec3] | None = None,
                   yaw: float = 0.0, shift: float = 0.0) -> list[float | None]:
        """Per leg, how far the body must be below the rig's rest height so the leg reaches its foot without
        stretching (negative: the leg has slack; None: the foot is out of the leg's reach at any height)."""
        needs = []
        roots = self.limb_roots(lean, girdles, yaw, shift)
        for k, (limb, root, foot) in enumerate(zip(self.plan["limbs"], roots, planned)):
            at = self._foot_at(k, foot)
            across = math.hypot(at[0] - root[0], at[1] - root[1])
            limit = limb["length"] * MAX_STRETCH
            needs.append(None if across >= limit else
                         root[2] - limb["paw"][2] - foot.up - math.sqrt(limit ** 2 - across ** 2))
        return needs

    def carried(self, planned: list, drop: float, lean: float = 0.0, girdles: dict[str, Vec3] | None = None,
                yaw: float = 0.0, shift: float = 0.0) -> list:
        """The feet with every foot in the air that its leg cannot reach pulled toward its root until the leg
        reaches it (a trailing leg is carried along by the body; a planted foot is never moved). `drop`: how
        far the body is below the rig's rest height."""
        out = []
        roots = self.limb_roots(lean, girdles, yaw, shift)
        for k, (limb, root, foot) in enumerate(zip(self.plan["limbs"], roots, planned)):
            at, ankle, rest = self._foot_at(k, foot), limb["paw"][2], self.foot_rest[k]
            off = (at[0] - root[0], at[1] - root[1], ankle + foot.up - (root[2] - drop))
            length = math.sqrt(sum(v * v for v in off))
            limit = limb["length"] * MAX_STRETCH * AIR_STRETCH
            if foot.planted or length <= limit:
                out.append(foot)
                continue
            s = limit / length
            x, y, z = root[0] + off[0] * s, root[1] + off[1] * s, root[2] - drop + off[2] * s
            out.append(dataclasses.replace(foot, right=-x - rest[0], forward=-y - rest[1],
                                           up=max(z - ankle, AIR_MIN_UP)))
        return out

    def fit(self, pose: dict, feet: list, yaw: float, bob: float, max_bend: int) -> tuple[dict, list, float | None]:
        """A planned pose fitted to the legs' reach: the pose with each girdle turned as far as its planted
        feet need it (a shoulder or a hip stays over the foot that stands; at most `max_bend` degrees, and
        only once the body would have to come down more than `bob`), the feet with the ones in the air
        carried along, and how far below the rig's rest height the body has to be for its planted feet (None:
        a planted foot is out of reach)."""
        pose = dict(pose)
        lean = _rot(pose, "COG")[0]
        loc = pose.get("COG", {}).get("loc", (0.0, 0.0, 0.0))
        designed, shift = -loc[1], loc[2]
        budget = max(bob, designed)
        limbs = self.plan["limbs"]
        for girdle in self.girdles:
            standing = [k for k, limb in enumerate(limbs) if limb["girdle"] == girdle and feet[k].planted]
            if not standing:
                continue
            was = _rot(pose, girdle)
            best, best_need = was, math.inf
            for bend in sorted(range(-max_bend, max_bend + 1), key=abs):
                rot = (was[0], was[1], was[2] + bend)
                needs = self.limb_needs(feet, lean, {**self._girdle_rots(pose), girdle: rot}, yaw, shift)
                if any(needs[k] is None for k in standing):
                    continue
                need = max(needs[k] for k in standing)
                if need < best_need:
                    best, best_need = rot, need
                if need <= budget:
                    break
            pose[girdle] = {**pose.get(girdle, {}), "rot": best}
        rots = self._girdle_rots(pose)
        needs = self.limb_needs(feet, lean, rots, yaw, shift)
        planted = [needs[k] for k, foot in enumerate(feet) if foot.planted]
        if any(need is None for need in planted):
            return pose, feet, None
        drop = max([designed] + planted)
        return pose, self.carried(feet, drop, lean, rots, yaw, shift), drop

    def _girdle_rots(self, pose: dict) -> dict[str, Vec3]:
        return {girdle: _rot(pose, girdle) for girdle in self.girdles}


def _rot(pose: dict, bone: str) -> Vec3:
    return pose.get(bone, {}).get("rot", (0.0, 0.0, 0.0))
