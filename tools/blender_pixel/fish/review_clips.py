"""Fish clips for the review: C+ post of the clip renders, a review export packed into 6s sheets, the clip
sheet and playback GIFs (plain Python + Pillow).

    Blender ... render_blender.py -- --kind <kind> --morph <morph> --clips --out build/fish/raw
    python3 tools/blender_pixel/fish/review.py post <kind> [--morph <morph>]   (the rest pose first: it fixes the cuts)
    python3 tools/blender_pixel/fish/review_clips.py <kind>[,<kind>...] [--morph <morph>]

Writes build/fish/pixel/<kind>/<morph>/clips/<clip>/<dir>_<i>.png; the review export
build/fish/export/<kind>/<morph>/ in the runtime layout (<clip>/<direction>/frame_NN.png and a library
table) packed by creature_sheets.pack into sheets/page_N.png + sheets.json (the binding 6s schema, user
2026-10-17: every animation ships packed sheets); build/fish/sheets/<kind>_clips.png (every clip's poses
seen from E and NE) and build/fish/sheets/gif/<kind>_<clip>.gif (all eight directions playing at the
clip's own durations). Review only: nothing goes into game/.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
import creature_cplus  # noqa: E402
import creature_sheets  # noqa: E402
import character  # noqa: E402
import duskroot  # noqa: E402
import morphs  # noqa: E402
import review  # noqa: E402
import swim  # noqa: E402
from looks import Morph  # noqa: E402

EXPORT = review.OUT / "export"
GIFS = review.SHEETS / "gif"
# profile direction -> the runtime's direction name (library.json "directions", game order)
NAMES = {"S": "south", "SW": "south-west", "W": "west", "NW": "north-west", "N": "north", "NE": "north-east",
         "E": "east", "SE": "south-east"}
SHEET_DIRS = ("E", "NE")       # the clip sheet: a side view and a back diagonal
GIF_GRID = ("NW", "N", "NE", "W", "E", "SW", "S", "SE")   # 4 x 2, as the directions lie round the fish
GIF_COLS = 4


def _morph(kind: str, name: str | None) -> Morph:
    if kind not in morphs.MORPHS:
        raise SystemExit(f"unknown kind {kind!r}")
    found = morphs.MORPHS[kind]()
    chosen = next((m for m in found if m.name == name), None) if name else found[0]
    if chosen is None:
        raise SystemExit(f"{kind} has no morph {name!r}")
    return chosen


def post_clips(kind: str, morph: Morph) -> dict:
    """The C+ frames of every rendered clip of the morph, with the rest pose's cuts; returns the manifests."""
    char = review.morph_character(kind, morph)
    cuts = review.PIXEL / kind / morph.name / review.CUTS_FILE
    if not cuts.exists():
        raise SystemExit(f"{kind}/{morph.name}: post the rest pose first (review.py post {kind} --morph {morph.name})")
    char["cplus"]["cuts"] = json.loads(cuts.read_text())["cuts"]
    clips_dir = review.RAW / kind / morph.name / "clips"
    if not clips_dir.is_dir():
        raise SystemExit(f"{kind}/{morph.name}: no clips rendered (render_blender.py ... --clips)")
    look = creature_cplus.Look(char)
    prof = review.profile(kind)
    size = (prof["output_width"], prof["output_height"])
    anchor = prof["frame_anchor"][1]
    manifests = {}
    for folder in sorted(clips_dir.iterdir()):
        man = json.loads((folder / "manifest.json").read_text())
        frame = creature_cplus.Frame(char, prof, man["data"])
        out = review.PIXEL / kind / morph.name / "clips" / man["clip"]
        for d, paths in man["frames"].items():
            for i, toon in enumerate(paths):
                px = frame.reduce(review.REPO / toon, review.REPO / man["data"]["frames"][d][i], anchor)
                path = out / f"{d.lower()}_{i:03d}.png"
                path.parent.mkdir(parents=True, exist_ok=True)
                look.stylise(px, size, frame.m_px, effect=False).save(path)
        manifests[man["clip"]] = man
    return manifests


def export(kind: str, morph: Morph, manifests: dict) -> Path:
    """The review export in the runtime layout, packed into 6s sheets by the shared packer."""
    root = EXPORT / kind / morph.name
    if root.exists():
        shutil.rmtree(root)
    timing = {clip: man["durations_ms"] for clip, man in manifests.items()}
    for clip, man in manifests.items():
        for d, name in NAMES.items():
            for i in range(len(man["durations_ms"])):
                src = review.PIXEL / kind / morph.name / "clips" / clip / f"{d.lower()}_{i:03d}.png"
                dst = root / clip / name / f"frame_{i:02d}.png"
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dst)
    k = duskroot.KINDS[kind]
    prof = review.profile(kind)
    library = {"schema_version": "fish-review-1", "character": f"fish_{kind}", "version": f"review_{morph.name}",
               "label": f"{k.label} {morph.label}", "element": k.element, "profile": prof["profile"],
               "frame_size": [prof["output_width"], prof["output_height"]],
               "pivot": prof["frame_anchor"], "directions": [NAMES[d] for d in NAMES],
               "pixel_size": character.GAME_PIXEL_SIZE, "timing_ms": timing,
               "loop": {c: m["loop"] for c, m in manifests.items()},
               "pace_bl_s": {c: m["pace_bl_s"] for c, m in manifests.items()},
               "turn_deg": {c: m["turn_deg"] for c, m in manifests.items() if m["turn_deg"]},
               "phases": {c: m["phases"] for c, m in manifests.items() if m["phases"]},
               "length_m": k.anatomy.length_m}
    (root / "library.json").write_text(json.dumps(library, indent=1))
    table = creature_sheets.pack(root, root)
    print(f"{kind}/{morph.name}: {table['source']['frames']} frames, {table['source']['unique_cells']} cells, "
          f"{len(table['pages'])} page(s)")
    return root


def clip_sheet(kind: str, morph: Morph, manifests: dict) -> Path:
    """Per clip and per SHEET_DIRS direction a row of its poses at review.ZOOM on the mid ground."""
    frames = {(c, d): [Image.open(review.PIXEL / kind / morph.name / "clips" / c / f"{d.lower()}_{i:03d}.png")
                       .convert("RGBA") for i in range(len(m["durations_ms"]))]
              for c, m in manifests.items() for d in SHEET_DIRS}
    box = review.crop_box([im for ims in frames.values() for im in ims])
    cw, ch = (box[2] - box[0]) * review.ZOOM, (box[3] - box[1]) * review.ZOOM
    longest = max(len(m["durations_ms"]) for m in manifests.values())
    rows = list(frames)
    page = Image.new("RGB", (review.LABEL_W + longest * (cw + review.PAD) + review.PAD,
                             40 + len(rows) * (ch + review.PAD)), review.PAGE)
    draw = ImageDraw.Draw(page)
    k = duskroot.KINDS[kind]
    draw.text((review.PAD, 8), f"{k.label} {morph.label}: clips (poses left to right)", fill=review.TEXT,
              font=review.label_font())
    y = 40
    for clip, d in rows:
        man = manifests[clip]
        ms = "/".join(str(v) for v in sorted(set(man["durations_ms"])))
        draw.text((review.PAD, y + 4), f"{clip} ({d})\n{len(man['durations_ms'])} x {ms} ms"
                  f"{'  loop' if man['loop'] else ''}", fill=review.TEXT, font=review.label_font())
        for i, im in enumerate(frames[clip, d]):
            cell = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), review.GROUNDS["mid"] + (255,))
            cell.alpha_composite(im.crop(box))
            page.paste(cell.resize((cw, ch), Image.NEAREST), (review.LABEL_W + i * (cw + review.PAD), y))
        y += ch + review.PAD
    path = review.SHEETS / f"{kind}_clips.png"
    page.save(path)
    return path


def gifs(kind: str, morph: Morph, manifests: dict) -> list[Path]:
    """Each clip as a GIF: the eight directions in a 4 x 2 grid, every pose held for its own duration."""
    out = []
    GIFS.mkdir(parents=True, exist_ok=True)
    for clip, man in manifests.items():
        n = len(man["durations_ms"])
        frames = {d: [Image.open(review.PIXEL / kind / morph.name / "clips" / clip / f"{d.lower()}_{i:03d}.png")
                      .convert("RGBA") for i in range(n)] for d in GIF_GRID}
        box = review.crop_box([im for ims in frames.values() for im in ims])
        cw, ch = (box[2] - box[0]) * review.ZOOM, (box[3] - box[1]) * review.ZOOM
        rows = -(-len(GIF_GRID) // GIF_COLS)
        pages = []
        for i in range(n):
            page = Image.new("RGB", (GIF_COLS * cw, rows * ch), review.GROUNDS["mid"])
            for j, d in enumerate(GIF_GRID):
                cell = Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), review.GROUNDS["mid"] + (255,))
                cell.alpha_composite(frames[d][i].crop(box))
                page.paste(cell.resize((cw, ch), Image.NEAREST), ((j % GIF_COLS) * cw, (j // GIF_COLS) * ch))
            pages.append(page)
        path = GIFS / f"{kind}_{clip}.gif"
        pages[0].save(path, save_all=True, append_images=pages[1:], duration=man["durations_ms"],
                      loop=0, disposal=1)
        out.append(path)
    return out


def clips_page(kinds: list[str]) -> Path:
    """build/fish/sheets/clips.html: every kind's clip GIFs on one page, in swim.py's clip order."""
    parts = ["<!doctype html><meta charset='utf-8'><title>Fish clips</title>",
             "<style>body{background:#24282f;color:#e8e8de;font:14px Helvetica,sans-serif;margin:16px}"
             "h2{margin:28px 0 8px}figure{display:inline-block;margin:6px 10px 6px 0;vertical-align:top}"
             "img{image-rendering:pixelated;display:block;background:#566860}figcaption{font-size:12px}</style>",
             "<h1>Duskroot fish: clips (the first morph of each kind; directions NW N NE W / E SW S SE)</h1>"]
    for kind in kinds:
        k = duskroot.KINDS[kind]
        parts.append(f"<h2>{k.label} <small>({k.species}, {k.element})</small></h2>")
        for clip in swim.clips(kind):
            if (GIFS / f"{kind}_{clip.name}.gif").exists():
                parts.append(f"<figure><img src='gif/{kind}_{clip.name}.gif'><figcaption>{clip.name}</figcaption></figure>")
    path = review.SHEETS / "clips.html"
    path.write_text("\n".join(parts) + "\n")
    return path


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("kinds")
    ap.add_argument("--morph", default=None, help="the morph whose clips were rendered (default: the first)")
    ap.add_argument("--all-morphs", action="store_true",
                    help="post and export every morph; the clip sheet and the GIFs stay the first morph's")
    a = ap.parse_args()
    for kind in a.kinds.split(","):
        first = _morph(kind, a.morph)
        for morph in morphs.MORPHS[kind]() if a.all_morphs else [first]:
            manifests = post_clips(kind, morph)
            export(kind, morph, manifests)
            if morph.name == first.name:
                print(clip_sheet(kind, morph, manifests))
                print(len(gifs(kind, morph, manifests)), "gifs")
    print(clips_page([k for k in duskroot.KINDS if (GIFS.parent / f"{k}_clips.png").exists()]))


if __name__ == "__main__":
    main()
