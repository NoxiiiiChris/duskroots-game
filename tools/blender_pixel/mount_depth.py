"""Depth images of a mount's frames (mount readiness, user 2026-10-27; docs/pipeline/README.md).

Every posted frame of a rideable kind (character.json "mount") gets a depth image beside it, so the game can
lay a rider or a saddle at the seat anchor and draw the mount's pixels that lie in front of them over them.
One 8-bit channel per frame pixel: the pixel's depth toward the camera from the pivot's plane in output pixels
(the unit of the hand and seat anchors), stored as ZERO + round(depth / step) with the mount's
"depth_step_px"; EMPTY where the frame is transparent. A depth outside the encodable range fails (no clipped
value is ever written). Pixels the post adds round the figure (its outline) take the nearest depth of the
figure's own pixels beside them, within FILL_REACH_PX.
"""
from __future__ import annotations

from PIL import Image

DEPTH_DIR = "depth"     # build/sprites/<id>/pixel/depth/<clip>/<dir>/: the depth image of each posted frame
EMPTY = 0               # a transparent frame pixel
ZERO = 128              # the pivot's plane
TOP = 255
FILL_REACH_PX = 4       # an outline pixel takes the nearest depth within this many pixels
NEIGHBOURS = [(dx, dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dx or dy]


def depth_px(depth_m: float, camera_m: float, metres_per_px: float) -> float:
    """A view depth (metres from the camera) as output pixels toward the camera from the pivot's plane (the
    pivot lies at the camera distance)."""
    return (camera_m - depth_m) / metres_per_px


def encode(depths: dict[tuple[int, int], float], frame: Image.Image, step_px: float) -> Image.Image:
    """The depth image of a posted frame: `depths` maps the figure's pixels to their depth in output pixels;
    every opaque pixel of `frame` gets a value."""
    mask = frame.getchannel("A")
    alpha = mask.load()
    w, h = frame.size
    box = mask.getbbox() or (0, 0, 0, 0)
    known = {p: d for p, d in depths.items() if 0 <= p[0] < w and 0 <= p[1] < h and alpha[p] > 0}
    missing = {(x, y) for y in range(box[1], box[3]) for x in range(box[0], box[2])
               if alpha[x, y] > 0 and (x, y) not in known}
    for _ in range(FILL_REACH_PX):
        if not missing:
            break
        found = {}
        for x, y in missing:
            near = [known[q] for q in ((x + dx, y + dy) for dx, dy in NEIGHBOURS) if q in known]
            if near:
                found[x, y] = max(near)   # the nearest surface: the outline belongs to what is in front
        known.update(found)
        missing -= found.keys()
    if missing:
        raise ValueError(f"{len(missing)} opaque pixels lie farther than {FILL_REACH_PX} px from the figure's "
                         f"depth, e.g. {sorted(missing)[0]}")
    out = Image.new("L", (w, h), EMPTY)
    px = out.load()
    for p, d in known.items():
        value = ZERO + round(d / step_px)
        if not EMPTY < value <= TOP:
            raise ValueError(f"depth {d:.1f} px at {p} lies outside what step {step_px} px encodes "
                             f"({(EMPTY + 1 - ZERO) * step_px:.0f} to {(TOP - ZERO) * step_px:.0f} px)")
        px[p] = value
    return out


def decode(img: Image.Image, step_px: float) -> dict[tuple[int, int], float]:
    """The depths (output pixels toward the camera) of a depth image's non-empty pixels."""
    data = img.convert("L").load()
    w, h = img.size
    return {(x, y): (data[x, y] - ZERO) * step_px for y in range(h) for x in range(w) if data[x, y] != EMPTY}
