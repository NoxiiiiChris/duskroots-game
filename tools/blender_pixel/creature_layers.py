"""Pixel post of a creature's raw layers into logical frames (plain Python + Pillow, one process per core).

For every rendered clip (blender_render_rig.render_character manifests under build/sprites/<id>/renders/raw/):
- the body in its look: the chosen one ("style" "post") or, while the user compares, each character.json
  "style_variants" entry ("post": "cplus" = creature_cplus.Look, "pixelpost" = the creature post,
  pixelpost.process_frames with the character palette and the variant's "style" keys on top of "style");
- the FX layer, always in look C+ (the binding prop look), in the default ground set and in every rendered
  ground variant (<clip>_ground_<set>); its outline and contour are drawn against the body of the same pose;
- for a rideable kind (character.json "mount") the depth image of the figure (mount_depth.py).

Writes build/sprites/<id>/pixel/<look>/<clip>/<dir>/*.png and build/sprites/<id>/pixel/fx/<layer>/<dir>/*.png
(layer = the clip or <clip>_ground_<set>; pixel_frame maps a raw frame to its logical frame), and a mount's
build/sprites/<id>/pixel/depth/<clip>/<dir>/*.png. The FX frames sit on the FX canvas (manifest "fx"
canvas_scale, frame_offset).
"""
from __future__ import annotations

import json
import os
import shutil
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

import creature_cplus
import mount_depth
import pixelpost

TOOLS = Path(__file__).resolve().parent
REPO = TOOLS.parents[1]   # manifest paths may be repo-relative; REPO / an absolute path is that path
SPRITES = REPO / "build" / "sprites"
FX_DIR = "fx"
GLOW_ID_DIR = "glow_id"   # pixel/glow_id/<clip>/<dir>/: a body frame's crystal numbers (creature_cplus.glow_id_image)
POST_CPLUS, POST_CREATURE = "cplus", "pixelpost"
GROUND_INFIX = "_ground_"


MAIN_LOOK = "main"   # the folder of the chosen look


def looks(char: dict) -> dict:
    """The body looks to post: character.json "style_variants" while the user compares, else the chosen look
    ("style" "post", "label"); each with a known "post"."""
    style = char["style"]
    variants = char.get("style_variants") or {MAIN_LOOK: {
        "post": style.get("post", POST_CREATURE), "style": {}, "label": style.get("label", MAIN_LOOK),
        "note": char.get("decisions", {}).get("look", "")}}
    for key, variant in variants.items():
        if variant.get("post") not in (POST_CPLUS, POST_CREATURE):
            raise ValueError(f"{char['character']}: style_variants.{key}.post must be {POST_CPLUS} or {POST_CREATURE}")
    return variants

_looks: dict = {}   # per worker process: (character, ground set) -> creature_cplus.Look


def _look(char: dict, ground: str | None) -> creature_cplus.Look:
    key = (char["character"], ground)
    if key not in _looks:
        _looks[key] = creature_cplus.Look(char, ground)
    return _looks[key]


def pixel_frame(character: str, layer: str, raw_path: str | Path) -> Path:
    """The logical frame of a raw frame: pixel/<layer>/<dir token>/<raw file name> (layer = "<look>/<clip>" or
    "fx/<clip>[_ground_<set>]")."""
    raw = Path(raw_path)
    return SPRITES / character / "pixel" / layer / raw.parent.name / raw.name


def _save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def _post_direction(task: dict) -> None:
    """Every pose of one clip in one direction."""
    char, profile, man, d, clip = task["char"], task["profile"], task["man"], task["dir"], task["clip"]
    who = char["character"]
    frame = creature_cplus.Frame(char, profile, man["data"])
    anchor_y = profile["frame_anchor"][1]
    size = (profile["output_width"], profile["output_height"])
    mount = char.get("mount")
    for i, toon in enumerate(man["frames"][d]):
        body = frame.reduce(REPO / toon, REPO / man["data"]["frames"][d][i], anchor_y,
                            REPO / man["glow_ids"][d][i] if "glow_ids" in man else None)
        figure = None   # the first look's picture with its layers: what the depth image covers
        for look, variant in looks(char).items():
            if variant["post"] == POST_CPLUS:
                img = _look(char, None).stylise(body, size, frame.m_px, effect=False)
            else:
                style = {**char["style"], **variant.get("style", {}), "bands": char["bands"]}
                img = pixelpost.process_frames([REPO / toon], profile, char["palette"], style)[0][0]
            if mount and figure is None:
                figure = img.copy()
            _save(img, pixel_frame(who, f"{look}/{clip}", toon))
        if "glow_ids" in man:   # which crystal each pixel shows: the game steps each on its own (cplus "inner_glow")
            _save(creature_cplus.glow_id_image(body, size), pixel_frame(who, f"{GLOW_ID_DIR}/{clip}", toon))
        # parts rendered as layers of their own (manifest "layers"): each in the body's looks, its outline and
        # contour drawn against the body and the other parts of the same pose
        parts = {layer: frame.reduce(REPO / entry["frames"][d][i], REPO / entry["data"][d][i], anchor_y)
                 for layer, entry in man.get("layers", {}).items()}
        for layer, px in parts.items():
            behind = dict(body)
            for other, other_px in parts.items():
                if other != layer:
                    behind.update(other_px)
            for k, (look, variant) in enumerate(looks(char).items()):
                if variant["post"] != POST_CPLUS:
                    raise ValueError(f"{who}: layered parts need the {POST_CPLUS} look")
                img = _look(char, None).stylise(px, size, frame.m_px, effect=False, body=behind)
                if mount and k == 0:
                    figure.alpha_composite(img)
                _save(img, pixel_frame(who, f"{look}/{clip}_{layer}", man["layers"][layer]["frames"][d][i]))
        for px in parts.values():
            body = {**body, **px}   # the effects see the whole figure
        if mount:   # a rideable kind: the depth image of the whole figure (mount_depth.py)
            depths = {p: mount_depth.depth_px(info["depth"], frame.cam, frame.m_px) for p, info in body.items()}
            _save(mount_depth.encode(depths, figure, mount["depth_step_px"]),
                  pixel_frame(who, f"{mount_depth.DEPTH_DIR}/{clip}", toon))
        shifted = None
        for layer, fx in task["fx"].items():
            ox, oy = fx["frame_offset"]
            k = fx["canvas_scale"]
            px = frame.reduce(REPO / fx["frames"][d][i], REPO / fx["data"][d][i], anchor_y + oy)
            shifted = shifted or {(x + ox, y + oy): v for (x, y), v in body.items()}  # every layer shares it
            img = _look(char, fx["ground"]).stylise(px, (size[0] * k, size[1] * k), frame.m_px, effect=True,
                                                    body=shifted)
            _save(img, pixel_frame(who, f"{FX_DIR}/{layer}", fx["frames"][d][i]))


def post_character(character: str, char: dict, profile: dict, clips: list[str]) -> None:
    """Post every listed clip that has a raw render with its data pass (see the module notes)."""
    raw = SPRITES / character / "renders" / "raw"
    pixel = SPRITES / character / "pixel"
    tasks = []
    for clip in clips:
        path = raw / clip / "manifest.json"
        if not path.exists():
            continue
        man = json.loads(path.read_text())
        if "data" not in man:
            raise ValueError(f"{character}/{clip}: rendered without the data pass (character.json data_pass); "
                             "render again (ancients_preview.py --render)")
        for old in [*(pixel / look / name for look in looks(char) for name in (clip, *(f"{clip}_{layer}" for layer in man.get("layers", {})))),
                    pixel / mount_depth.DEPTH_DIR / clip,
                    pixel / GLOW_ID_DIR / clip,
                    *pixel.glob(f"{FX_DIR}/{clip}"),
                    *pixel.glob(f"{FX_DIR}/{clip}{GROUND_INFIX}*")]:
            shutil.rmtree(old, ignore_errors=True)  # no stale frames of this clip linger
        fx = {}
        if "fx" in man:
            default = char["fx_ground"]["default"] if "fx_ground" in char else None
            fx[clip] = {**man["fx"], "ground": default}
            for var in sorted(raw.glob(f"{clip}{GROUND_INFIX}*/manifest.json")):
                vman = json.loads(var.read_text())
                fx[var.parent.name] = {**vman["fx"], "ground": vman["ground"]}
        for d in man["frames"]:
            tasks.append({"char": char, "profile": profile, "man": man, "dir": d, "clip": clip, "fx": fx})
    with ProcessPoolExecutor(max_workers=os.cpu_count()) as pool:
        list(pool.map(_post_direction, tasks))  # surfaces a worker's exception
