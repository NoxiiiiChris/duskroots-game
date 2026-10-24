"""The fish's clips as stepped key poses (plain Python): every pose is the rest model bent by a few numbers.

User 2026-10-23 (swim round): the locomotion rule reads for fish as glide + stepped poses, as for the
Eisschnepfe in flight: the body glides on through the water at its pace while the tail-beat poses change on
the world's 100 ms beat; start, stop and turns by 45 degrees are clips of their own. Clips: swim (6 poses of
100 ms), sprint (4 of 100 ms), hover with fanning fins (4 of 200 ms), start, stop, turn left and right, snap;
a jump for the jumpers (the game drives the height through its phases) and a rest on the bed for the bottom
fish. Every exported frame is its own key pose: no in-betweens.

A pose bends the rest model (anatomy.Model) along its axis, the way a fish swims: a travelling wave whose
amplitude grows toward the tail (wavelength and growth per swimming style: the carangiform fish beat with
the rear third, the eel-like wels, loach and sturgeon with the whole body), a C-bend for turns and snaps,
the whole fish turned (yaw), nosed up or down (pitch) and lifted, the pectoral fins fanned out or laid back.
Positions along the axis come from each vertex's rest y, so fins, barbels and growths follow the body they
sit on; a pectoral fin turns about its rays' roots.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import anatomy

BEAT_MS = 100        # the world's beat (one pose of a swimming gait)
HOVER_MS = 200       # the hover's slower fanning
REST_MS = 300        # the bottom rest's breathing
ENVELOPE_REACH = 1.6 # body positions beyond this (a veil fin's tip) bend as if they were here
MID_BODY = 0.5       # the wave's amplitude grows linearly from the head to here, then quadratically to the tail
BEND_CENTRE = 0.45   # a C-bend's middle (body position): head and tail swing against it
SLOPE_STEP = 0.01    # step along the body for the bent axis's slope (sections turn with it)
REACH_SPAN = 0.4     # a snap pushes the body forward up to here, the head most


@dataclass(frozen=True)
class Style:
    """How a species swims: wavelength of the body wave and the share of the amplitude at the head and at
    mid-body (the rest grows toward the tail), cruise and sprint amplitude at the caudal base (shares of SL),
    pace in body lengths per second."""
    wavelength: float
    head_share: float
    mid_share: float
    cruise_amp: float
    sprint_amp: float
    cruise_bl_s: float
    sprint_bl_s: float


CARANGIFORM = Style(1.1, 0.04, 0.18, 0.09, 0.15, 1.0, 3.0)    # trout, perch, carp, rudd, tetras ...
PIKE = Style(1.2, 0.03, 0.14, 0.07, 0.17, 0.7, 4.0)           # a slow drift and a burst from ambush
EEL_LIKE = Style(0.75, 0.12, 0.45, 0.08, 0.13, 0.6, 1.8)     # wels, cave loach: the whole body waves
STURGEON = Style(0.95, 0.06, 0.3, 0.07, 0.11, 0.6, 1.6)
BULLHEAD = Style(0.9, 0.05, 0.25, 0.08, 0.14, 0.5, 2.0)
VEIL = Style(1.0, 0.04, 0.2, 0.08, 0.12, 0.6, 1.8)           # the veil fins trail, the body beats gently
STYLES = {"pike": PIKE, "wels": EEL_LIKE, "cave_loach": EEL_LIKE, "sturgeon": STURGEON, "bullhead": BULLHEAD,
          "veil": VEIL}
JUMPERS = ("trout", "grayling", "veil")                       # user 2026-10-23
BOTTOM = ("wels", "sturgeon", "bullhead", "cave_loach")       # user 2026-10-23


@dataclass(frozen=True)
class Pose:
    phase: float = 0.0       # the body wave's phase (turns: 1 = a whole beat)
    amp: float = 0.0         # the wave's amplitude at the caudal base, a share of SL
    bend: float = 0.0        # a C-bend: lateral offset of head and tail against the middle, share of SL (+ = left)
    yaw: float = 0.0         # the whole fish turned, degrees (+ = to its left)
    pitch: float = 0.0       # nose up (+) or down, degrees
    lift: float = 0.0        # raised by this share of SL (a rest on the bed: 0)
    fan: float = 0.0         # pectoral fins: + spread out and fanned forward, - laid back along the flank (degrees)
    reach: float = 0.0       # the head pushed forward (a snap), share of SL


@dataclass(frozen=True)
class Clip:
    name: str
    poses: tuple             # (Pose, duration ms) per frame
    loop: bool
    pace_bl_s: float = 0.0   # the glide's pace while this clip plays, body lengths per second
    phases: tuple = ()       # (name, first frame) the game reads (the jump)
    turn_deg: float = 0.0    # the facing after the clip, against before


def style(kind: str) -> Style:
    return STYLES.get(kind, CARANGIFORM)


def _beat(count: int, amp: float, ms: int, fan: float = -10.0) -> tuple:
    return tuple((Pose(phase=i / count, amp=amp, fan=fan), ms) for i in range(count))


def clips(kind: str) -> list[Clip]:
    """The kind's clips (the same for every morph of it)."""
    st = style(kind)
    a, s = st.cruise_amp, st.sprint_amp
    out = [
        Clip("swim", _beat(6, a, BEAT_MS), True, st.cruise_bl_s),
        Clip("sprint", _beat(4, s, BEAT_MS, fan=-30.0), True, st.sprint_bl_s),
        Clip("hover", tuple((Pose(phase=i / 4, amp=a * 0.25, fan=25.0 + 15.0 * math.sin(i * math.pi / 2)), HOVER_MS)
                            for i in range(4)), True, 0.0),
        # start out of the hover into the swim's first pose; stop: the fins brake, the wave dies down
        Clip("swim_start", ((Pose(phase=0.5, amp=a * 0.4, fan=15.0), BEAT_MS),
                            (Pose(phase=0.75, amp=a * 0.8, fan=0.0), BEAT_MS),
                            (Pose(phase=0.0, amp=a * 1.1, fan=-10.0), BEAT_MS)), False, st.cruise_bl_s * 0.6),
        Clip("swim_stop", ((Pose(phase=0.25, amp=a * 0.7, fan=30.0), BEAT_MS),
                           (Pose(phase=0.5, amp=a * 0.4, fan=40.0), BEAT_MS),
                           (Pose(phase=0.75, amp=a * 0.2, fan=25.0), BEAT_MS)), False, st.cruise_bl_s * 0.4),
    ]
    for side, name in ((1.0, "turn_left"), (-1.0, "turn_right")):
        # a C toward the turn, the tail sweeping round, straight again on the new facing
        out.append(Clip(name, ((Pose(bend=0.07 * side, yaw=12.0 * side, fan=20.0), BEAT_MS),
                               (Pose(bend=0.11 * side, yaw=30.0 * side, fan=10.0), BEAT_MS),
                               (Pose(bend=-0.03 * side, yaw=45.0 * side, amp=a * 0.5, phase=0.5), BEAT_MS)),
                        False, st.cruise_bl_s * 0.5, turn_deg=45.0 * side))
    out.append(Clip("snap", ((Pose(bend=-0.04, amp=a * 0.5, phase=0.75, fan=20.0), BEAT_MS),
                             (Pose(reach=0.06, pitch=6.0, amp=a, phase=0.0, fan=-25.0), BEAT_MS),
                             (Pose(reach=0.02, pitch=2.0, amp=a * 0.6, phase=0.25), BEAT_MS)), False, 0.0))
    if kind in JUMPERS:
        # in place; the game lifts the body through the phases (takeoff, rise, apex, fall, entry)
        out.append(Clip("jump", ((Pose(phase=0.5, amp=s, pitch=35.0, fan=-30.0), BEAT_MS),
                                 (Pose(bend=0.05, pitch=40.0, fan=-20.0), BEAT_MS),
                                 (Pose(bend=0.08, pitch=0.0, fan=10.0), BEAT_MS),
                                 (Pose(bend=0.04, pitch=-40.0, fan=-10.0), BEAT_MS),
                                 (Pose(phase=0.25, amp=a, pitch=-60.0, fan=-30.0), BEAT_MS)), False, st.cruise_bl_s,
                        phases=(("takeoff", 0), ("rise_hold", 1), ("apex", 2), ("fall_hold", 3), ("entry", 4))))
    if kind in BOTTOM:
        out.append(Clip("rest", tuple((Pose(phase=i / 4, amp=a * 0.12, fan=35.0 + 10.0 * math.sin(i * math.pi / 2)),
                                       REST_MS) for i in range(4)), True, 0.0))
    return out


# ---------------------------------------------------------------- posing
def _parts(model: anatomy.Model) -> list[str]:
    part = [""] * len(model.verts)
    for f in model.faces:
        for i in f.verts:
            part[i] = f.part
    return part


def _rotate_z(x: float, y: float, deg: float) -> tuple[float, float]:
    r = math.radians(deg)
    return x * math.cos(r) - y * math.sin(r), x * math.sin(r) + y * math.cos(r)


def posed(model: anatomy.Model, kind: str, pose: Pose) -> list[tuple]:
    """The model's vertices in this pose (same order as model.verts)."""
    st, sl = style(kind), model.sl
    parts = _parts(model)
    mid_z = (max(v[2] for v in model.verts) + min(v[2] for v in model.verts)) / 2

    def amp_at(s: float) -> float:
        s = min(max(s, 0.0), ENVELOPE_REACH)
        if s < MID_BODY:
            grow = st.head_share + (st.mid_share - st.head_share) * s / MID_BODY
        else:
            grow = st.mid_share + (1.0 - st.mid_share) * ((s - MID_BODY) / (1.0 - MID_BODY)) ** 2
        return pose.amp * grow

    def lateral(s: float) -> float:
        wave = amp_at(s) * math.sin(2.0 * math.pi * (s / st.wavelength - pose.phase)) if pose.amp else 0.0
        bend = pose.bend * ((s - BEND_CENTRE) / (1.0 - BEND_CENTRE)) ** 2 if pose.bend else 0.0
        return (wave + bend) * sl

    out = []
    pectoral = []
    for i, (x, y, z) in enumerate(model.verts):
        s = (y - model.snout_y) / sl
        ds = SLOPE_STEP
        slope = (lateral(s + ds) - lateral(s - ds)) / (2 * ds * sl)
        ang = math.atan(slope)
        nx = x * math.cos(ang) + lateral(s)
        ny = y - x * math.sin(ang) - pose.reach * sl * max(0.0, 1.0 - s / REACH_SPAN)
        out.append([nx, ny, z])
        if parts[i] == "pectoral":
            pectoral.append(i)
    # the pectoral fins turn about their rays' roots: fanned out and forward, or laid back on the flank
    if pose.fan:
        for i in pectoral:
            root = model.vert_root[i]
            if root < 0:
                continue
            rx, ry, rz = out[root]
            px, py, pz = out[i][0] - rx, out[i][1] - ry, out[i][2] - rz
            side = 1.0 if model.verts[root][0] >= 0 else -1.0
            px, py = _rotate_z(px, py, -pose.fan * side)   # + turns the left fin clockwise: outward
            out[i] = [rx + px, ry + py, rz + pz]
    # the whole fish: pitch about its middle, then yaw, then lift
    centre_y = (max(v[1] for v in model.verts) + min(v[1] for v in model.verts)) / 2
    res = []
    for x, y, z in out:
        if pose.pitch:
            r = math.radians(pose.pitch)
            dy, dz = y - centre_y, z - mid_z
            y, z = centre_y + dy * math.cos(r) + dz * math.sin(r), mid_z - dy * math.sin(r) + dz * math.cos(r)
        if pose.yaw:
            x, y = _rotate_z(x, y, pose.yaw)   # facing -Y, its left is +X: a left turn is counter-clockwise
        res.append((x, y, z + pose.lift * sl))
    if pose.pitch:  # a pitched fish keeps its lowest point where the rest pose had it
        low = min(v[2] for v in res)
        res = [(x, y, z - low) for x, y, z in res]
    return res
