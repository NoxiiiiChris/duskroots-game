"""Firnhauer Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Rig gate (2026-10-25): the stance every clip stands on and the stress poses. Gaits, idles and the other clips
come after the gate. Pose parts, bone axes and the stance: poses.py.

A rig without rig_setup.plan (the first build, before plan_measure.py has measured it) keys both clips on the
rig's rest pose: the plan is what the stance is made from.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402
import creature_gait as cg  # noqa: E402

poses, = ca.local_modules(HERE, ["poses"])
CHAR = json.loads((HERE / "character.json").read_text())
PREFIX = CHAR["prefix"]
ANIMS = CHAR["animations"]
PLANNED = "plan" in CHAR["rig_setup"]


def stress_poses(body: "poses.Body") -> list[dict]:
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


# --- STANCE TEST (review only, deleted with the user's pick): three stance heights, each beside the walk's
# farthest pose (a front foot planted its reach ahead, the hind foot on that side its reach behind, the body
# down as far as the hind legs need it). Stance drops in adult master m below the rig's rest.
STANCE_TEST_DROPS = (0.08, 0.17, 0.27)
WALK_REACH = 0.945          # master m a planted foot stands ahead of or behind its stance spot (walk 1.6 m, duty 0.7)


def stance_test_poses(body: "poses.Body") -> list[dict]:
    legs, pad = body.legs, body.char["rig_setup"]["pad_float"]
    reach = WALK_REACH * body.scale
    farthest = {"FL": (reach, 0.0), "FR": (-reach / 3, 0.0), "HL": (-reach, 0.0), "HR": (0.0, 0.15)}
    feet = [cg.Foot(0.0, farthest[n][0], farthest[n][1] - pad[n], 0.0, farthest[n][1] == 0.0, 0.0) for n in legs.names]
    need = max(d for d, foot in zip(legs.limb_needs(feet), feet) if foot.planted)
    out = []
    for drop in STANCE_TEST_DROPS:
        out.append(body.p(drop=drop - poses.STANCE_DROP))
        out.append(body.p(drop=max(drop, need) - poses.STANCE_DROP, feet=farthest))
    return out


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}."""
    if not PLANNED:
        return {ANIMS["stance"]["action"]: ca.keyed([{}]),
                **{ANIMS[clip]["action"]: ca.keyed([{}] * len(ANIMS[clip]["sample_frames"]))
                   for clip in ("rig_stress", "stance_test")}}
    body = poses.Body(CHAR)
    return {ANIMS["stance"]["action"]: ca.keyed([body.p()]),
            ANIMS["rig_stress"]["action"]: ca.keyed(stress_poses(body)),
            ANIMS["stance_test"]["action"]: ca.keyed(stance_test_poses(body))}


def planned_frames() -> dict[str, list[int]]:
    """Action name -> key frames whose feet the legs must reach (checked after the build: creature_rig.ik_misses)."""
    if not PLANNED:
        return {}
    return {ANIMS[clip]["action"]: ANIMS[clip]["sample_frames"] for clip in ("stance", "rig_stress", "stance_test")}


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
