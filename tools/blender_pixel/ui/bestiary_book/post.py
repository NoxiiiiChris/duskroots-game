"""Pixel post of the bestiary book: raw passes -> Duskroot C+ frames (Pillow only).

    python3 tools/blender_pixel/ui/bestiary_book/post.py [clip ...]

Per output pixel (2x2 supersampled block): the majority albedo colour names
the material (book.json palette), the light pass gives a tone step against
the flat page (fixed cuts, so tone areas never flicker between frames),
lone steps fold into their neighbours, a nearer neighbour above or beside
draws the C+ inner line, and the silhouette gets the navy outline. A flat lit
surface keeps the authored texture colour exactly.

Writes build/book/frames/<clip>/: frame_NNN.png (the art), glow_NNN.png
(white = rune and crystal pixels for a glow shader), uv_NNN.png (R page
texel x, G page texel y, B slot, A tone code where page content may be
drawn: 255 there, 0 elsewhere). B = slot | (tone index + 1) << 4, tone index
0 deep, 1 shadow, 2 base, 3 light: the map stays opaque, because a browser
canvas premultiplies alpha and would shift the texel values).
"""
from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
sys.path.insert(0, str(HERE.parents[1] / "props"))
import world_props  # noqa: E402  (C+ ramps: one look for every prop)

SPEC = json.loads((HERE / "book.json").read_text())
RAW = REPO / "build/book/raw"
OUT = REPO / "build/book/frames"
POST = SPEC["post"]
CUTS = SPEC["light"]["cuts"]
OUTLINE = tuple(POST["outline"])
TONE_INDEX = {-2: 0, -1: 1, 0: 2, 1: 3}   # tone step -> index in the uv map's B high nibble
SLOT_BITS = 4
BASE_TONE = 3  # ramp index of the authored colour (line, deep, shadow, base, light)
BLOCK_PAGES = (1, 2)  # uv B values of the two block pages (slot + 1)
NONE = 255   # uv B value: no page


def palette() -> tuple[dict, dict]:
    """colour -> (name, kind); name -> five-tone ramp or glow levels."""
    by_colour, tones = {}, {}
    for name, entry in SPEC["palette"].items():
        if name == "notes":
            continue
        rgb = tuple(entry["rgb"])
        by_colour[rgb] = (name, entry["kind"])
        if entry["kind"] == "glow":
            tones[name] = [tuple(c) for c in entry["levels"]]
        elif entry["kind"] == "crystal":
            tones[name] = {"ramp": [tuple(c) for c in entry["ramp"]], "flash": [tuple(c) for c in entry["flash"]]}
        else:
            tones[name] = list(world_props.ramp(rgb))
    return by_colour, tones


BY_COLOUR, TONES = palette()


def nearest(rgb) -> tuple:
    return min(BY_COLOUR, key=lambda c: sum((a - b) ** 2 for a, b in zip(c, rgb)))


def flat_light() -> float:
    """Median light of the open pages in the rest pose (the base-tone reference)."""
    man = json.loads((RAW / "static_open" / "manifest.json").read_text())
    light = Image.open(RAW / "static_open" / man["frames"][0]["light"]).convert("L")
    uv = Image.open(RAW / "static_open" / man["frames"][0]["uv"]).convert("RGBA")
    values = sorted(l for l, (_, _, b, _) in zip(light.get_flattened_data(), uv.get_flattened_data())
                    if b in BLOCK_PAGES)
    return values[len(values) // 2]


def step_of(ratio: float) -> int:
    return -2 if ratio < CUTS[0] else -1 if ratio < CUTS[1] else 0 if ratio < CUTS[2] else 1


def frame(paths: dict, man: dict, flat: float, glow_level: int, crystal_level: int):
    ss = man["supersample"]
    alb = Image.open(paths["albedo"]).convert("RGBA")
    bbox = alb.getchannel("A").getbbox()
    W, H = alb.width // ss, alb.height // ss
    A = alb.load()
    Lp = Image.open(paths["light"]).convert("L").load()
    Dp = Image.open(paths["depth"]).load()
    Up = Image.open(paths["uv"]).convert("RGBA").load()
    to_units = man["depth_span_m"] / 65535.0 / man["px_m"]
    mat, step, depth, uv = {}, {}, {}, {}
    for y in range(bbox[1] // ss, min(H, bbox[3] // ss + 1)):
        for x in range(bbox[0] // ss, min(W, bbox[2] // ss + 1)):
            samples = [(x * ss + i, y * ss + j) for j in range(ss) for i in range(ss)]
            opaque = [s for s in samples if A[s][3] >= 128]
            if len(opaque) * 2 < len(samples):
                continue
            colours = Counter(A[s][:3] for s in opaque)
            rgb = colours.most_common(1)[0][0]
            mine = [s for s in opaque if A[s][:3] == rgb]
            rgb = rgb if rgb in BY_COLOUR else nearest(rgb)
            mat[x, y] = BY_COLOUR[rgb][0]
            step[x, y] = step_of(sum(Lp[s] for s in mine) / len(mine) / flat)
            depth[x, y] = min(Dp[s] for s in opaque) * to_units
            uv[x, y] = Up[mine[0]]
    # Lone tone steps fold into their neighbours (material details stay: only steps change).
    folded = dict(step)
    for (x, y), st in step.items():
        near = [step[q] for q in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy)
                if q in step and mat[q] == mat[x, y]]
        if near and st not in near:
            folded[x, y] = Counter(near).most_common(1)[0][0]
    art = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    glow = Image.new("L", (W, H), 0)
    uvmap = Image.new("RGBA", (W, H), (0, 0, NONE, 0))
    out, gl, um = art.load(), glow.load(), uvmap.load()
    for p, name in mat.items():
        kind = SPEC["palette"][name]["kind"]
        st = folded[p]
        if kind == "glow":
            out[p] = TONES[name][glow_level] + (255,)
            gl[p] = 255
        elif kind == "crystal":
            ramp = TONES[name]["flash" if crystal_level > 1 else "ramp"]
            out[p] = ramp[BASE_TONE + st] + (255,)
            gl[p] = 255
        else:
            out[p] = TONES[name][BASE_TONE + st] + (255,)
        r, g, b, _ = uv[p]
        if 0 < b < NONE:
            um[p] = (r, g, (b - 1) | (TONE_INDEX[st] + 1) << SLOT_BITS, 255)
    # C+ inner lines: a pixel under or beside a clearly nearer surface.
    for (x, y), d in depth.items():
        name = mat[x, y]
        if SPEC["palette"][name]["kind"] != "diffuse":
            continue
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in depth and d - depth[q] > POST["line_jump"]:
                out[x, y] = TONES[name][0 if d - depth[q] > POST["deep_jump"] else 1] + (255,)
                r, g, b, _ = um[x, y]
                um[x, y] = (r, g, b, 0)
                break
    # Navy outline round the silhouette.
    for y in range(H):
        for x in range(W):
            if (x, y) in mat:
                continue
            if any(q in mat for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                out[x, y] = OUTLINE + (255,)
    return art, glow, uvmap


def post_clip(clip: str, flat: float) -> dict:
    man = json.loads((RAW / clip / "manifest.json").read_text())
    spec = SPEC["clips"][clip]
    dest = OUT / clip
    dest.mkdir(parents=True, exist_ok=True)
    for old in dest.glob("*.png"):
        old.unlink()
    for i, names in enumerate(man["frames"]):
        paths = {k: RAW / clip / v for k, v in names.items()}
        f = spec["frames"][i]
        art, glow, uvmap = frame(paths, man, flat, f.get("glow", 1), f.get("crystal", 1))
        art.save(dest / f"frame_{i:03d}.png")
        glow.save(dest / f"glow_{i:03d}.png")
        uvmap.save(dest / f"uv_{i:03d}.png")
    meta = {"clip": clip, "frames": len(man["frames"]), "durations_ms": spec["durations_ms"], "loop": spec["loop"],
            "slot_roles": spec.get("slot_roles", {}), "rationale": spec.get("rationale", ""),
            "flat_light": flat, "frame_size": list(art.size)}
    (dest / "clip.json").write_text(json.dumps(meta, indent=2))
    return meta


def main() -> None:
    clips = sys.argv[1:] or [c for c in SPEC["clips"] if (RAW / c / "manifest.json").exists()]
    flat = flat_light()
    for clip in clips:
        post_clip(clip, flat)
        print("post", clip)


if __name__ == "__main__":
    main()
