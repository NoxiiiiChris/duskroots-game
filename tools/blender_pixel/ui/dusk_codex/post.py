"""Pixel post of the Dämmerkodex: raw passes -> Duskroot C+ frames (Pillow only).

    python3 tools/blender_pixel/ui/dusk_codex/post.py [clip ...]

Per output pixel (2x2 supersampled block): the majority albedo colour names
the material (codex.json palette), the light pass gives a tone step against
the flat page (fixed cuts, so tone areas never flicker between frames),
lone steps fold into their neighbours, a nearer neighbour above or beside
draws the C+ inner line, and the silhouette gets the navy outline. A flat lit
surface keeps the authored texture colour exactly.

Writes build/codex/frames/<clip>/:
- frame_NNN.png: the art;
- glow_NNN.png: white on rune, crack, crystal and energy pixels (for a glow shader);
- uv_NNN.png: R page texel x, G page texel y, B = slot | (tone index + 1) << 4
  (tone 0 deep, 1 shadow, 2 base, 3 light), A = 255 where page content may be
  drawn, else 0; no partial alpha, since a browser canvas premultiplies it;
- tabs_NNN.png: chapter tab + 1 on each tab and its own outline (codex.json "tab_notes").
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
sys.path.insert(0, str(HERE))
import geometry  # noqa: E402  (layout: frame position of the margin cracks)
import tab_motion  # noqa: E402
from codes import BASE_TONE, SLOT_BITS, TONE_INDEX, palette as book_palette  # noqa: E402

SPEC = json.loads((HERE / "codex.json").read_text())
RAW = REPO / "build/codex/raw"
OUT = REPO / "build/codex/frames"
POST = SPEC["post"]
CUTS = SPEC["light"]["cuts"]
PALETTE = book_palette(SPEC)
OUTLINE = tuple(POST["outline"])
BLOCK_PAGES = (1, 2)  # uv B values of the two block pages (slot + 1)
NONE = 255   # uv B value: no page
MOTE_JITTER = 3   # spawns side by side spread over this many columns
MOTE_START = 2    # rows above the crack where a mote appears


def palette() -> tuple[dict, dict]:
    """colour -> (name, kind); name -> five-tone ramp or glow levels."""
    by_colour, tones = {}, {}
    for name, entry in PALETTE.items():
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


def mote_spawns() -> list[tuple[int, int]]:
    """Frame pixels of the margin crack starts on both open boards (cover_marks.json)."""
    marks = geometry.marks()
    ax, ay = geometry.PROFILE["frame_anchor"]
    rows_up = geometry.DC * geometry.SIN / 2 + geometry.TC * geometry.COS   # board top edge above the anchor
    spawns = []
    for x, row in marks.get("margin_cracks", []):
        y = int(ay - rows_up + row)
        spawns += [(ax + x, y), (ax - 1 - x, y)]
    return spawns


MOTES = SPEC["motes"]
MOTE_PERIOD = len(SPEC["clips"]["idle"]["frames"])   # one mote cycle per idle loop
SPAWNS = mote_spawns()


def motes(out, gl, um, phase: int) -> None:
    """Idle energy pixels: each spawn lets one pixel rise for `life` frames of the cycle,
    in front of the leather margins and the air, never on a page."""
    colour = TONES["rune_bright"][1]
    for k, (x, y) in enumerate(SPAWNS):
        age = (phase + k) % MOTE_PERIOD
        if age >= MOTES["life"]:
            continue
        p = (x + k % MOTE_JITTER - MOTE_JITTER // 2, y - MOTE_START - MOTES["rise"] * age)
        if not um[p][3]:
            out[p] = colour + (255,)
            gl[p] = 255


def frame(paths: dict, man: dict, flat: float, glow_level: int, crystal_level: int, mote_phase: int | None = None):
    ss = man["supersample"]
    alb = Image.open(paths["albedo"]).convert("RGBA")
    bbox = alb.getchannel("A").getbbox()
    W, H = alb.width // ss, alb.height // ss
    A = alb.load()
    Lp = Image.open(paths["light"]).convert("L").load()
    Dp = Image.open(paths["depth"]).load()
    Up = Image.open(paths["uv"]).convert("RGBA").load()
    to_units = man["depth_span_m"] / 65535.0 / man["px_m"]
    mat, step, depth, uv, tab = {}, {}, {}, {}, {}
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
            if uv[x, y][2] >= geometry.TAB_SLOT1:
                tab[x, y] = uv[x, y][2] - geometry.TAB_SLOT1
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
        kind = PALETTE[name]["kind"]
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
        if 0 < b < geometry.TAB_SLOT1:
            um[p] = (r, g, (b - 1) | (TONE_INDEX[st] + 1) << SLOT_BITS, 255)
    # C+ inner lines: a pixel under or beside a clearly nearer surface.
    for (x, y), d in depth.items():
        name = mat[x, y]
        if PALETTE[name]["kind"] != "diffuse":
            continue
        for q in ((x, y - 1), (x - 1, y), (x + 1, y)):
            if q in depth and (q not in tab or (x, y) in tab) and d - depth[q] > POST["line_jump"]:
                out[x, y] = TONES[name][0 if d - depth[q] > POST["deep_jump"] else 1] + (255,)
                r, g, b, _ = um[x, y]
                um[x, y] = (r, g, b, 0)
                break
    # Navy outline round the book without its tabs, so a hidden tab leaves the
    # outline whole; tabs keep only their pixels outside the book and its outline.
    book = {p for p in mat if p not in tab}
    tabs = Image.new("L", (W, H), 0)
    tm = tabs.load()

    def ring(shape: set) -> set:
        return {(x + dx, y + dy) for x, y in shape for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                if 0 <= x + dx < W and 0 <= y + dy < H and (x + dx, y + dy) not in shape}
    book_ring = ring(book)
    for p in book_ring:
        out[p] = OUTLINE + (255,)
    shown = {p for p in tab if p not in book_ring}
    for p in tab:
        if p in shown:
            tm[p] = tab[p] + 1
        else:
            out[p] = OUTLINE + (255,)
    for p in ring(shown) - book - book_ring:
        out[p] = OUTLINE + (255,)
        tm[p] = next(tab[q] + 1 for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1))
                     if q in shown)
    if mote_phase is not None:
        motes(out, gl, um, mote_phase)
    return art, glow, uvmap, tabs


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
        art, glow, uvmap, tabs = frame(paths, man, flat, f.get("glow", 1), f.get("crystal", 1), f.get("motes"))
        art.save(dest / f"frame_{i:03d}.png")
        glow.save(dest / f"glow_{i:03d}.png")
        uvmap.save(dest / f"uv_{i:03d}.png")
        tabs.save(dest / f"tabs_{i:03d}.png")
    meta = {"clip": clip, "frames": len(man["frames"]), "durations_ms": spec["durations_ms"], "loop": spec["loop"],
            "slot_roles": spec.get("slot_roles", {}), "rationale": spec.get("rationale", ""),
            "flat_light": flat, "frame_size": list(art.size), "tab_path": tab_motion.tab_paths(clip),
            "tab_format": tab_motion.FORMAT}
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
