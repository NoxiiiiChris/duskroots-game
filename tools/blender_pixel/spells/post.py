"""Post of a spell effect's data render into pixel art (pure: numpy + Pillow), Documentation/plan/spells.md §5.

    python3 tools/blender_pixel/spells/post.py build/spells/bolt_flame/chunky/fly

Reads <dir>/raw/manifest.json (render.py) and writes <dir>/pixel/<dir token>/<effect>_<pose>.png at the
profile's frame size. Per frame:

1. Downsample the supersampled data: a texel is opaque when most of its samples are; it takes the nearest
   opaque sample's class, value and depth (what is in front wins, as the eye sees it).
2. Band each texel into its class's tones by its value (heat or toon light) at the class's cuts.
3. Rim: a texel on the silhouette's edge takes its class's rim tone (the dark edge of the element), and a
   texel behind a nearer part (a depth jump) its line tone, so overlapping parts read apart.
4. Clean: a lone texel whose four neighbours share one other tone takes that tone (no speckle).
5. The chunky variant shows each texel as k x k (the same frame and anchor in the game).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import effects  # noqa: E402
import look  # noqa: E402

ALPHA_CUT = 128
# a neighbour this much nearer (m of view depth) is a part in front: the texel behind takes the line tone
DEPTH_JUMP_M = 0.06
# texels at the frame's edge that must stay empty (nothing of an effect is cut off by its frame)
EDGE_MARGIN = 1


def _hex(c: str) -> tuple[int, int, int]:
    c = c.lstrip("#")
    return int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)


def decode(path: Path, manifest: dict) -> dict:
    a = np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32)
    return {"alpha": a[..., 3] >= ALPHA_CUT, "value": a[..., 0] / 255.0,
            "cls": np.rint(a[..., 1] / manifest["class_step"]).astype(int),
            "depth": a[..., 2] / 255.0 * manifest["depth_span_m"]}


def downsample(data: dict, k: int) -> dict:
    """k x k samples to one texel: opaque by majority, the nearest opaque sample's class, value and depth."""
    h, w = data["alpha"].shape
    hh, ww = h // k, w // k

    def blocks(x):
        return x[:hh * k, :ww * k].reshape(hh, k, ww, k).transpose(0, 2, 1, 3).reshape(hh, ww, k * k)
    alpha = blocks(data["alpha"])
    depth = np.where(alpha, blocks(data["depth"]), np.inf)
    front = np.argmin(depth, axis=2)[..., None]
    out = {"alpha": alpha.sum(axis=2) * 2 >= k * k}
    for key in ("value", "cls", "depth"):
        out[key] = np.take_along_axis(blocks(data[key]), front, axis=2)[..., 0]
    out["cls"] = np.where(out["alpha"], out["cls"], 0)
    return out


def _neighbours(x: np.ndarray, fill) -> list[np.ndarray]:
    p = np.pad(x, 1, constant_values=fill)
    return [p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]]


def band(tex: dict, classes: dict) -> np.ndarray:
    """Tone per texel (an index into the frame's colour list, -1 transparent) and the colour list."""
    colours: list[tuple[int, int, int]] = []

    def index(c: str) -> int:
        rgb = _hex(c)
        if rgb not in colours:
            colours.append(rgb)
        return colours.index(rgb)
    tone = np.full(tex["alpha"].shape, -1, dtype=int)
    edge = np.zeros_like(tex["alpha"])
    for n in _neighbours(tex["alpha"], False):
        edge |= ~n
    edge &= tex["alpha"]
    # a part too thin to have an inside keeps its tones (a spark or an ember is no dark dot)
    inside = tex["alpha"].copy()
    for n in _neighbours(tex["alpha"], False):
        inside &= n
    near_inside = inside.copy()
    for n in _neighbours(inside, False):
        near_inside |= n
    edge &= near_inside
    behind = np.zeros_like(tex["alpha"])
    for n in _neighbours(tex["depth"], np.inf):
        behind |= n < tex["depth"] - DEPTH_JUMP_M
    behind &= tex["alpha"]
    for cls, rule in classes.items():
        mine = tex["alpha"] & (tex["cls"] == cls)
        if not mine.any():
            continue
        steps = np.searchsorted(np.asarray(rule["cuts"], dtype=float), tex["value"], side="right")
        lut = np.array([index(c) for c in rule["tones"]])
        tone[mine] = lut[np.clip(steps, 0, len(lut) - 1)][mine]
        if rule.get("dither") is not None:
            # thin mist: below the cut every other texel is left out (a checkerboard on the frame's grid)
            h, w = tone.shape
            checker = (np.add.outer(np.arange(h), np.arange(w)) % 2) == 1
            tone[mine & (tex["value"] < rule["dither"]) & checker] = -1
        if rule.get("line"):
            tone[mine & behind] = index(rule["line"])
        if rule.get("rim"):
            tone[mine & edge] = index(rule["rim"])
    return tone, colours


def clean(tone: np.ndarray) -> np.ndarray:
    """A lone texel whose four neighbours are all one other opaque tone takes it."""
    n = _neighbours(tone, -1)
    same = (n[0] == n[1]) & (n[1] == n[2]) & (n[2] == n[3]) & (n[0] >= 0) & (tone >= 0) & (n[0] != tone)
    out = tone.copy()
    out[same] = n[0][same]
    return out


def picture(tone: np.ndarray, colours: list, texel: int) -> Image.Image:
    h, w = tone.shape
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    for i, c in enumerate(colours):
        rgba[tone == i] = (*c, 255)
    img = Image.fromarray(rgba, "RGBA")
    return img.resize((w * texel, h * texel), Image.NEAREST) if texel > 1 else img


def edge_faults(tone: np.ndarray, margin: int) -> list[str]:
    """Where an opaque texel lies within `margin` texels of the frame's edge (a part cut off by the frame)."""
    h, w = tone.shape
    out = []
    for name, band in (("top", tone[:margin]), ("bottom", tone[h - margin:]), ("left", tone[:, :margin]),
                       ("right", tone[:, w - margin:])):
        if (band >= 0).any():
            out.append(name)
    return out


def post(folder: Path) -> dict:
    manifest = json.loads((folder / "raw" / "manifest.json").read_text())
    effect = effects.EFFECTS[manifest["effect"]]
    classes = look.classes(effect["element"])
    prof = manifest["profile"]
    texel = effect["variants"][manifest["variant"]]["texel"]
    ss = prof.get("supersample", 1)
    written = {}
    faults = []
    for d, paths in manifest["frames"].items():
        tok = prof["direction_file_tokens"][d]
        for i, raw in enumerate(paths):
            tex = downsample(decode(Path(raw), manifest), ss)
            tone, colours = band(tex, classes)
            tone = clean(tone)
            faults += [f"{tok} pose {i}: {side}" for side in edge_faults(tone, EDGE_MARGIN)]
            img = picture(tone, colours, texel)
            out = folder / "pixel" / tok / f"{manifest['effect']}_{manifest.get('clip', 'fly')}_{i:02d}.png"
            out.parent.mkdir(parents=True, exist_ok=True)
            img.save(out)
            written.setdefault(tok, []).append(str(out))
    (folder / "pixel" / "frames.json").write_text(json.dumps(written, indent=1))
    if faults:
        raise SystemExit(f"{manifest['effect']} {manifest.get('clip', 'fly')}: parts reach the frame's edge: "
                         f"{', '.join(faults[:8])}")
    return written


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("folder", type=Path)
    a = ap.parse_args()
    print(json.dumps({k: len(v) for k, v in post(a.folder).items()}))
