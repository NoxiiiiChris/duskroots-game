"""Menu codex: review sheet and runtime export of the "menu" build variant.

    python3 tools/blender_pixel/ui/dusk_codex/build.py --variant menu
    python3 tools/blender_pixel/ui/dusk_codex/export_menu.py            # checks + review (build/codex_menu/review/)
    python3 tools/blender_pixel/ui/dusk_codex/export_menu.py --export   # after the user's review: runtime folder
    python3 tools/blender_pixel/ui/dusk_codex/export_menu.py --check    # verify the runtime folder (tools/check.py)

The menu books (A4.95) are the Dämmerkodex without chapter tabs (v1 also
without the ribbon; v2, user 2026-10-15: the rebuilt slate cover graded to
the title scene, the ribbon, the title's oblique rest and its turn to the
front; v3, user 2026-10-16: the title's book hovers front-on and rocks instead,
clip hover with its front poses in the manifest's "front_frames").
Review: every frame at original size, the art alone and with its glow, the
closed and the open book at 2x nearest, and one GIF per clip. The export
writes one strip per clip and pass (frames, glow, uv), a manifest and the
provenance hashes to game/assets/runtime/ui/dusk_codex_menu/v<VERSION>/. It refuses
to overwrite an exported version (a change is a new reviewed version).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
SPEC = json.loads((HERE / "codex.json").read_text())
VARIANT = "menu"
FRAMES = REPO / SPEC["variants"][VARIANT]["out"] / "frames"
REVIEW = REPO / SPEC["variants"][VARIANT]["out"] / "review"
VERSION = 3
RUNTIME = REPO / f"game/assets/runtime/ui/dusk_codex_menu/v{VERSION}"
# Clips the menus play; static_open only serves the post as its flat-light reference.
CLIPS = ("static_closed", "open", "idle", "close", "turn_fwd", "turn_back", "hover")
PASSES = ("frame", "glow", "uv")
FRAME_SIZE = (432, 360)
PAGE_SIZE = (SPEC["layout"]["page_w"], SPEC["layout"]["page_h"])
SLOT_BITS = 4
PAGE_SLOTS = 2 + 2 * len(SPEC["slots"]["sheets"])
BEAT_MS = 100
GROUND = (11, 13, 28)            # the menus' space navy
GLOW_TINT = (120, 245, 225)      # rift teal of the glow overlay
GLOW_OPACITY = 0.55
REVIEW_COLUMNS = 4
INPUTS = ("codex.json", "geometry.py", "variant.py", "build_master.py", "render.py", "post.py", "export_menu.py")


class ExportError(Exception):
    pass


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pixels_sha256(image: Image.Image) -> str:
    return hashlib.sha256(("%s:%dx%d:" % (image.mode, *image.size)).encode() + image.tobytes()).hexdigest()


def load_clip(name: str) -> dict:
    folder = FRAMES / name
    if not (folder / "clip.json").is_file():
        raise ExportError(f"clip {name} is not built: run build.py --variant {VARIANT}")
    meta = json.loads((folder / "clip.json").read_text())
    clip = {"name": name, "meta": meta, "frame": [], "glow": [], "uv": []}
    for i in range(meta["frames"]):
        clip["frame"].append(Image.open(folder / f"frame_{i:03d}.png").convert("RGBA"))
        clip["glow"].append(Image.open(folder / f"glow_{i:03d}.png").convert("L"))
        clip["uv"].append(Image.open(folder / f"uv_{i:03d}.png").convert("RGBA"))
        tabs = Image.open(folder / f"tabs_{i:03d}.png").convert("L")
        if tabs.getextrema()[1] != 0:
            raise ExportError(f"{name} frame {i}: a chapter tab is drawn; the menu variant has none")
    return clip


def check_clip(clip: dict) -> None:
    """Technical gate of one clip; raises on the first violation."""
    name, meta = clip["name"], clip["meta"]
    if meta["frames"] != len(meta["durations_ms"]) or meta["frames"] != len(clip["frame"]):
        raise ExportError(f"{name}: frame count and durations disagree")
    if any(ms <= 0 or ms % BEAT_MS for ms in meta["durations_ms"]):
        raise ExportError(f"{name}: durations must be multiples of {BEAT_MS} ms")
    for i in range(meta["frames"]):
        art, glow, uv = clip["frame"][i], clip["glow"][i], clip["uv"][i]
        if art.size != FRAME_SIZE or glow.size != FRAME_SIZE or uv.size != FRAME_SIZE:
            raise ExportError(f"{name} frame {i}: not {FRAME_SIZE[0]}x{FRAME_SIZE[1]}")
        if set(art.getchannel("A").getdata()) - {0, 255}:
            raise ExportError(f"{name} frame {i}: half-transparent art pixels")
        if ImageChops.subtract(glow, art.getchannel("A")).getextrema()[1] != 0:
            raise ExportError(f"{name} frame {i}: glow outside the art")
        for r, g, b, a in set(uv.getdata()):
            if a == 0:
                continue
            slot, tone = b & ((1 << SLOT_BITS) - 1), (b >> SLOT_BITS) - 1
            if a != 255 or r >= PAGE_SIZE[0] or g >= PAGE_SIZE[1] or slot >= PAGE_SLOTS or not 0 <= tone <= 3:
                raise ExportError(f"{name} frame {i}: invalid uv value {(r, g, b, a)}")
            if str(slot) not in meta["slot_roles"]:
                raise ExportError(f"{name} frame {i}: slot {slot} has no role in clip.json")


def composite(art: Image.Image, glow: Image.Image, with_glow: bool) -> Image.Image:
    """The frame on the menus' space ground, optionally with its glow screened on."""
    base = Image.new("RGBA", art.size, GROUND + (255,))
    base.alpha_composite(art)
    if not with_glow:
        return base
    light = Image.merge("RGB", [glow.point(lambda v, c=c: int(v * c / 255 * GLOW_OPACITY)) for c in GLOW_TINT])
    return ImageChops.screen(base.convert("RGB"), light).convert("RGBA")


def review(clips: list[dict]) -> list[Path]:
    REVIEW.mkdir(parents=True, exist_ok=True)
    for old in REVIEW.glob("*"):
        old.unlink()
    w, h = FRAME_SIZE
    label_h, margin = 18, 12
    tiles = []
    for clip in clips:
        for with_glow in (False, True):
            for i in range(clip["meta"]["frames"]):
                caption = "%s %d/%d  %d ms%s" % (clip["name"], i + 1, clip["meta"]["frames"], clip["meta"]["durations_ms"][i],
                                                 "  + glow" if with_glow else "")
                tiles.append((caption, composite(clip["frame"][i], clip["glow"][i], with_glow)))
    rows = -(-len(tiles) // REVIEW_COLUMNS)
    sheet = Image.new("RGBA", (margin + REVIEW_COLUMNS * (w + margin), margin + rows * (h + label_h + margin)), (4, 5, 12, 255))
    draw = ImageDraw.Draw(sheet)
    for n, (caption, tile) in enumerate(tiles):
        x, y = margin + (n % REVIEW_COLUMNS) * (w + margin), margin + (n // REVIEW_COLUMNS) * (h + label_h + margin)
        draw.text((x, y), caption, fill=(206, 200, 178, 255))
        sheet.paste(tile, (x, y + label_h))
    written = [REVIEW / "frames_original_size.png"]
    sheet.save(written[0])
    by_name = {clip["name"]: clip for clip in clips}
    big = Image.new("RGBA", (2 * (2 * w) + 3 * margin, 2 * h + 2 * margin), (4, 5, 12, 255))
    for n, name in enumerate(("static_closed", "idle")):
        tile = composite(by_name[name]["frame"][0], by_name[name]["glow"][0], True)
        big.paste(tile.resize((2 * w, 2 * h), Image.NEAREST), (margin + n * (2 * w + margin), margin))
    written.append(REVIEW / "closed_and_open_2x_nearest.png")
    big.save(written[-1])
    for clip in clips:
        if clip["meta"]["frames"] < 2:
            continue
        frames = [composite(clip["frame"][i], clip["glow"][i], True).resize((2 * w, 2 * h), Image.NEAREST).convert("P", palette=Image.ADAPTIVE)
                  for i in range(clip["meta"]["frames"])]
        path = REVIEW / f"{clip['name']}_2x.gif"
        frames[0].save(path, save_all=True, append_images=frames[1:], duration=clip["meta"]["durations_ms"], loop=0, disposal=2)
        written.append(path)
    return written


def front_frames(name: str) -> list[int] | None:
    """The frames of a tilting clip that face front (no tilt): the book opens
    from one of them. None for a clip that never tilts."""
    frames = SPEC["clips"][name]["frames"]
    if not any(any(frame.get("tilt", (0, 0, 0))) for frame in frames):
        return None
    front = [i for i, frame in enumerate(frames) if not any(frame.get("tilt", (0, 0, 0)))]
    if not front:
        raise ExportError(f"{name}: a tilting clip needs a front pose to open from")
    return front


def strip(images: list[Image.Image]) -> Image.Image:
    out = Image.new(images[0].mode, (FRAME_SIZE[0] * len(images), FRAME_SIZE[1]))
    for i, image in enumerate(images):
        out.paste(image, (i * FRAME_SIZE[0], 0))
    return out


def export(clips: list[dict]) -> None:
    if RUNTIME.exists() and any(RUNTIME.iterdir()):
        raise ExportError(f"{RUNTIME.relative_to(REPO)} already holds an export: approved assets are never overwritten; export a new version")
    RUNTIME.mkdir(parents=True, exist_ok=True)
    outputs, manifest_clips = {}, {}
    for clip in clips:
        for layer in PASSES:
            image = strip(clip[layer])
            path = RUNTIME / f"{clip['name']}_{layer}.png"
            image.save(path, optimize=False, compress_level=9)
            outputs[path.name] = {"sha256": sha256(path), "pixels_sha256": pixels_sha256(image), "size": list(image.size)}
        meta = clip["meta"]
        manifest_clips[clip["name"]] = {"frames": meta["frames"], "durations_ms": meta["durations_ms"], "loop": meta["loop"],
                                        "slot_roles": meta["slot_roles"]}
        front = front_frames(clip["name"])
        if front is not None:
            manifest_clips[clip["name"]]["front_frames"] = front
    manifest = {"version": VERSION, "frame_size": list(FRAME_SIZE), "page_size": list(PAGE_SIZE), "slot_bits": SLOT_BITS,
                "uv": "R page texel x, G page texel y, B = slot | (tone + 1) << 4 (tone 0 deep, 1 shadow, 2 base, 3 light), A 255 where a page shows",
                "passes": list(PASSES), "clips": manifest_clips}
    path = RUNTIME / "manifest.json"
    path.write_text(json.dumps(manifest, indent=1, sort_keys=True) + "\n")
    outputs[path.name] = {"sha256": sha256(path)}
    record = {"version": VERSION, "asset": "Dämmerkodex, menu variant (no chapter tabs; slate cover graded to the title "
                                         "scene, ribbon; user 2026-10-15; the title's front-on rocking hover, "
                                         "user 2026-10-16)",
              "source": {"variant": VARIANT, "build": "tools/blender_pixel/ui/dusk_codex/build.py --variant menu",
                         "tool": "tools/blender_pixel/ui/dusk_codex/export_menu.py"},
              "inputs": {name: sha256(HERE / name) for name in INPUTS}, "outputs": outputs}
    (RUNTIME / "provenance.json").write_text(json.dumps(record, indent=1, sort_keys=True) + "\n")
    print(f"MENU CODEX: exported {len(clips)} clips to {RUNTIME.relative_to(REPO)}")


def check() -> None:
    """The runtime folder against its provenance: every file listed, nothing else."""
    if not (RUNTIME / "provenance.json").is_file():
        raise ExportError(f"runtime folder missing: {RUNTIME.relative_to(REPO)}")
    record = json.loads((RUNTIME / "provenance.json").read_text())
    for name, entry in record["outputs"].items():
        path = RUNTIME / name
        if not path.is_file() or sha256(path) != entry["sha256"]:
            raise ExportError(f"runtime file changed or missing: {name}")
        if name.endswith(".png"):
            image = Image.open(path)
            if list(image.size) != entry["size"] or image.size[1] != FRAME_SIZE[1] or image.size[0] % FRAME_SIZE[0]:
                raise ExportError(f"unexpected strip size: {name}")
    listed = set(record["outputs"]) | {"provenance.json"}
    extra = sorted(p.name for p in RUNTIME.iterdir() if p.is_file() and p.suffix in (".png", ".json") and p.name not in listed)
    if extra:
        raise ExportError("files the provenance does not list: " + ", ".join(extra))
    manifest = json.loads((RUNTIME / "manifest.json").read_text())
    for name, clip in manifest["clips"].items():
        for layer in manifest["passes"]:
            if record["outputs"][f"{name}_{layer}.png"]["size"][0] != clip["frames"] * FRAME_SIZE[0]:
                raise ExportError(f"{name}_{layer}.png does not hold {clip['frames']} frames")
    print(f"MENU CODEX: {len(manifest['clips'])} clips, {len(record['outputs'])} files verified.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--export", action="store_true", help="write the runtime folder (after the user's review)")
    parser.add_argument("--check", action="store_true", help="verify the runtime folder")
    args = parser.parse_args()
    try:
        if args.check:
            check()
            return 0
        clips = [load_clip(name) for name in CLIPS]
        for clip in clips:
            check_clip(clip)
            front_frames(clip["name"])
        print(f"MENU CODEX PASS: {len(clips)} clips, {sum(c['meta']['frames'] for c in clips)} frames, no tabs")
        if args.export:
            export(clips)
        else:
            for path in review(clips):
                print("review", path.relative_to(REPO))
    except ExportError as error:
        print(f"MENU CODEX FAILED: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
