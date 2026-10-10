"""Glimmfalter Blender Actions (keying in tools/blender_pixel/creature_actions.py).

Every pose is built by `poses.p` from a few named angles on the rest pose (the moth lying flat with
spread wings): how far the body rears up, how high it hangs, where the wings stand in their beat.
Pose parts and bone axes: poses.py.

The moth flies and sits, it never walks (locomotion rule as read for the Eisschnepfe, user 2026-10-09: each
moth is a figure of its own, the body flies on smoothly, the wing poses change at the 100 ms beat). No foot
stands, so nothing is planned by the step planner: the clips are keyed pose by pose. Flight clips hold the
body above the ground anchor by character.json "flight_lift_m" per frame (the game takes it off again through
height_px and adds its own altitude), so a wing at the bottom of its beat stays inside the frame. Read here,
never duplicated.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1]))
import creature_actions as ca  # noqa: E402

# its own helpers, loaded fresh from this folder (another character's poses may be cached in a live session)
(poses,) = ca.local_modules(HERE, ["poses"])
_p = poses.p
CHAR = json.loads((HERE / "character.json").read_text())
ANIMS, PREFIX = CHAR["animations"], CHAR["prefix"]
REAR, SIT = poses.HOVER_REAR, poses.SIT_LIFT

# --- POSTURES (rig gate only, never exported to the game): the rest pose, then the postures the clips
# will be built from: hovering upright with the wings level, at the top and at the bottom of a beat,
# sitting with the wings folded to a roof, sitting with them half open, and a banked hover.
POSTURE_POSES = [
    {},
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=0.0),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=1.0),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=-1.0),
    _p(lift=SIT, fold=1.0),
    _p(lift=SIT, fold=0.45),
    _p(rear=poses.HOVER_REAR, lift=poses.HOVER_LIFT, beat=0.4, bank=18.0),
]

# --- FLUTTER: 6 poses x 100 ms (loop), its flight while the swarm wanders. Reared up so the wings face the
# viewer, two beats to the cycle (top, through, bottom; the wing snaps from the bottom back to the top), the
# second one shallower and a little uneven: it flutters, it does not row. The body bobs against the wings.
FLUTTER_POSES = [
    _p(rear=REAR, lift=-0.012, beat=1.0, feel=8),
    _p(rear=REAR, beat=0.1, split=0.15, bank=4, curl=4),
    _p(rear=REAR, lift=0.018, beat=-1.0, curl=8, feel=-4),
    _p(rear=REAR, lift=-0.008, beat=0.8, bank=-3, feel=6),
    _p(rear=REAR, lift=0.004, beat=-0.1, split=-0.15, bank=-4, curl=3),
    _p(rear=REAR, lift=0.014, beat=-0.8, bank=3, curl=7),
]

# --- GLIDE: 3 poses x 200 ms (loop). It glides or sinks: the wings held in a high V, trembling, the body
# a little flatter.
GLIDE_POSES = [
    _p(rear=44, beat=0.62, sweep=8, feel=6),
    _p(rear=44, lift=-0.006, beat=0.5, bank=3, sweep=8, curl=4),
    _p(rear=44, lift=0.004, beat=0.7, bank=-3, sweep=8, feel=10),
]

# --- SCATTER: 4 poses x 100 ms (loop), fleeing at speed. The body pitched forward, the wings swept back and
# beating their whole way from pose to pose, thrown from side to side.
SCATTER_POSES = [
    _p(rear=30, lift=-0.01, beat=1.0, bank=8, sweep=14, feel=-8),
    _p(rear=30, lift=0.016, beat=-1.0, bank=-6, sweep=14, curl=10, feel=-12),
    _p(rear=30, lift=-0.006, beat=0.85, bank=-8, sweep=14, feel=-8),
    _p(rear=30, lift=0.012, beat=-0.9, bank=6, sweep=14, curl=8, feel=-12),
]

# --- SIT: 4 poses (1.4 s, loop). It sits with its wings folded to a roof and opens them slowly to half
# (user 2026-10-09: the slow wing beat); the antennae feel.
SIT_POSES = [
    _p(lift=SIT, fold=1.0),
    _p(lift=SIT, fold=0.8, feel=6),
    _p(lift=SIT, fold=0.45, feel=10, nod=4),
    _p(lift=SIT, fold=0.8, feel=4),
]

# --- TAKEOFF: 4 poses x 100 ms. Off its find: the wings open, it throws them up and rears, the first beat
# lifts it, the second one has it in its flight.
TAKEOFF_POSES = [
    _p(lift=SIT, fold=0.45, feel=12, nod=6),
    _p(rear=18, lift=SIT, beat=1.0, feel=6),
    _p(rear=40, beat=-0.9, curl=8),
    _p(rear=REAR, beat=0.9, feel=6),
]

# --- LAND: 4 poses x 100 ms. Onto a find: it brakes reared far back with the wings high, sinks on a down
# beat, touches with the wings up and folds them half; the sit closes them.
LAND_POSES = [
    _p(rear=72, beat=0.9, curl=-6, feel=8),
    _p(rear=46, beat=-0.8, curl=8),
    _p(rear=10, lift=SIT, beat=0.7, feel=10),
    _p(lift=SIT, fold=0.6, feel=6, nod=4),
]

# --- HURT: 3 poses x 100 ms, in the air. Thrown back and onto one wing, crumpled, caught again.
HURT_POSES = [
    _p(rear=84, bank=28, beat=1.0, curl=-10, feel=-10),
    _p(rear=66, bank=-16, beat=-0.4, fold=0.25, split=0.3),
    _p(rear=REAR, beat=0.6, bank=4, feel=4),
]

# --- DEATH: 8 poses (1.3 s). Struck, it is thrown back, its wings crumple, it tumbles over backward as it
# falls (the game lets it fall to the ground while these poses show, events fall_ms), lies on the ground
# with its wings spread, twitches once and is still. Where it lands the game drops its glow dust.
DEATH_POSES = [
    _p(rear=95, bank=34, beat=1.0, curl=-14, feel=-12),
    _p(rear=140, bank=-30, beat=0.2, fold=0.3, split=0.3),
    _p(rear=200, bank=40, beat=-0.5, fold=0.5),
    _p(rear=270, bank=-20, beat=0.6, fold=0.35, split=-0.3),
    _p(rear=330, bank=25, beat=-0.2, fold=0.6),
    _p(beat=0.3, curl=6, feel=-6),
    _p(beat=0.12, split=0.2, feel=-10),
    _p(beat=0.04, feel=-14),
]

_CLIPS: dict[str, list[dict]] = {
    "flutter": FLUTTER_POSES, "glide": GLIDE_POSES, "scatter": SCATTER_POSES, "sit": SIT_POSES,
    "takeoff": TAKEOFF_POSES, "land": LAND_POSES, "hurt": HURT_POSES, "death": DEATH_POSES,
}


def _flight(clip: str, clip_poses: list[dict]) -> list[dict]:
    """Each frame held at its flight lift (poses are written at lift 0)."""
    lifts = ANIMS[clip].get("flight_lift_m", [0.0] * len(clip_poses))
    if len(lifts) != len(clip_poses) or len(ANIMS[clip]["frame_durations_ms"]) != len(clip_poses):
        raise ValueError(f"{clip}: {len(clip_poses)} poses, character.json has {len(lifts)} lifts and "
                         f"{len(ANIMS[clip]['frame_durations_ms'])} durations")
    return [poses.lifted(pose, lift) if lift else pose for pose, lift in zip(clip_poses, lifts)]


def action_keys() -> dict[str, dict[int, dict]]:
    """Action name -> {timeline frame: pose}."""
    keys = {ANIMS[name]["action"]: ca.keyed(_flight(name, clip)) for name, clip in _CLIPS.items()}
    keys[f"{PREFIX}_POSTURES"] = ca.keyed(POSTURE_POSES)
    return keys


def build_all(rig, style: dict | None = None) -> list[str]:
    return ca.build_all(rig, HERE, action_keys(), style)
