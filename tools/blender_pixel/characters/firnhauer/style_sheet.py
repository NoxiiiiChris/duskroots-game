"""Pose-style test sheet of the Firnhauer and its calf (plain Python driver): clips rendered per pose-style
level with the C+ post, then one animated HTML page (every direction, the three levels side by side, each
clip at its own beat) and a static sheet of the SE direction.

    python3 tools/blender_pixel/characters/firnhauer/style_sheet.py <creature> render <level> <clip> [...]
    python3 tools/blender_pixel/characters/firnhauer/style_sheet.py <creature> sheet <clip>:<ms> [...]

level: neutral, deutlich or stark, each from a variant master built with --style={"body": amp} (the pose
parts' amplitude, poses.Body.amp; the regular master carries the chosen levels). The renders pass through
the regular raw and pixel folders and are removed there once copied, so no later step takes them for the
master's own (gait_preview.py). Frames are kept in build/sprites/<creature>/pose_style/<level>/<clip>/;
the page is build/sprites/<creature>/<creature>_pose_style.html (frames cropped per direction, lossless WebP;
open it in Safari). First used for the rig gate's pose-style question (2026-10-26).
"""
from __future__ import annotations

import base64
import io
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import build  # noqa: E402
import creature_layers  # noqa: E402

sys.path.insert(0, str(HERE))
import gait_preview  # noqa: E402

BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"
LEVELS = {"neutral": 1.0, "deutlich": 1.3, "stark": 1.6}   # style_variants.py body factors
GROUND = (128, 136, 150, 255)   # a mid snow-shadow ground
PAD = 6
STATIC_POSES = 6   # poses per row of the static sheet, evenly spread over the clip


def render(creature: str, level: str, clips: list[str]) -> None:
    gait_preview.forget(creature, clips)     # the regular folders hold a variant from here on
    char, prof = build.load(creature)
    blend = REPO / "build" / "variants" / f"{creature}_{level}.blend"
    if not blend.exists() or blend.stat().st_mtime < (REPO / char["blend"]).stat().st_mtime:
        cmd = [BLENDER, "--background", "--factory-startup", "--python",
               str(TOOLS / "characters" / creature / "build_master.py"), "--",
               f"--save-copy={blend}", f"--style={json.dumps({'body': LEVELS[level]})}"]
        proc = subprocess.run(cmd, capture_output=True, text=True, cwd=REPO)
        if proc.returncode != 0 or "CREATURE_BUILD" not in proc.stdout:
            sys.stderr.write(proc.stdout[-3000:] + proc.stderr[-3000:])
            raise SystemExit("variant build failed")
    build.BLEND_OVERRIDE = blend
    raw_root = creature_layers.SPRITES / creature / "renders" / "raw"
    for clip in clips:
        build.render_raw(creature, clip, raw_root)
    creature_layers.post_character(creature, char, prof, clips)
    for clip in clips:
        src = creature_layers.SPRITES / creature / "pixel" / "main" / clip
        dst = creature_layers.SPRITES / creature / "pose_style" / level / clip
        shutil.rmtree(dst, ignore_errors=True)
        shutil.copytree(src, dst)
        shutil.rmtree(src)                      # not the master's own render: removed where the master's go
        shutil.rmtree(raw_root / clip)
    print("RENDERED", creature, level, clips)


def _frames(creature: str, level: str, clip: str, d: str) -> list[Path]:
    return sorted((creature_layers.SPRITES / creature / "pose_style" / level / clip / d).glob("*.png"))


def sheet(creature: str, clips: list[str]) -> None:
    char, prof = build.load(creature)
    dirs = prof["direction_order"]
    names = [c.split(":")[0] for c in clips]
    ms = {c.split(":")[0]: int(c.split(":")[1]) for c in clips}
    # one crop box per clip over every level and direction, so the levels line up
    boxes = {}
    for clip in names:
        box = None
        for level in LEVELS:
            for d in dirs:
                for f in _frames(creature, level, clip, d):
                    b = Image.open(f).getbbox()
                    if b:
                        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        boxes[clip] = (box[0] - PAD, box[1] - PAD, box[2] + PAD, box[3] + PAD)

    def tile(f: Path, clip: str) -> Image.Image:
        img = Image.open(f).convert("RGBA").crop(boxes[clip])
        bg = Image.new("RGBA", img.size, GROUND)
        bg.alpha_composite(img)
        return bg

    # HTML: per clip, per direction a row of the three levels, playing at the clip's beat; frames cropped per
    # direction, transparent, lossless WebP (the ground is the page's CSS)
    data = {}
    for clip in names:
        for d in dirs:
            box = None
            for level in LEVELS:
                for f in _frames(creature, level, clip, d):
                    b = Image.open(f).getbbox()
                    box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
            for level in LEVELS:
                out = []
                for f in _frames(creature, level, clip, d):
                    buf = io.BytesIO()
                    img = Image.open(f).convert("RGBA").crop(box)
                    img.save(buf, "WEBP", lossless=True, method=6)
                    out.append("data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode())
                data[f"{clip}|{level}|{d}"] = out
    html = ["<!doctype html><meta charset=utf-8><title>Firnhauer Pose-Stil</title><style>",
            "body{background:#1c1f26;color:#e8e8e8;font:14px system-ui;margin:16px}",
            "img{image-rendering:pixelated;display:block;background:rgb(128,136,150)}td{padding:4px;vertical-align:top;text-align:center}",
            "h2{margin:24px 0 8px}select,button{font-size:14px}</style>",
            f"<h1>{char['character']} – Pose-Stil-Testblatt</h1>",
            "<p>neutral = Posen wie geplant · deutlich = Körperbewegung x1.3 · stark = x1.6 "
            "(Schrittlänge, Tempo und stehende Füße bleiben gleich). Skalierung: "
            "<select id=z><option>0.5</option><option selected>1</option><option>2</option></select> "
            "<button id=p>Pause</button></p>"]
    for clip in names:
        html.append(f"<h2>{clip} ({ms[clip]} ms je Pose)</h2><table><tr><td></td>"
                    + "".join(f"<td><b>{lv}</b></td>" for lv in LEVELS) + "</tr>")
        for d in dirs:
            html.append(f"<tr><td>{d}</td>" + "".join(
                f"<td><img data-k='{clip}|{lv}|{d}' data-ms='{ms[clip]}'></td>" for lv in LEVELS) + "</tr>")
        html.append("</table>")
    html.append("<script>const F=" + json.dumps(data) + ";let run=true;"
                "const imgs=[...document.querySelectorAll('img[data-k]')];"
                "imgs.forEach(i=>{i.i=0;i.src=F[i.dataset.k][0];i.t=0;});"
                "let last=performance.now();function step(now){const dt=now-last;last=now;if(run)imgs.forEach(i=>{"
                "i.t+=dt;const ms=+i.dataset.ms;while(i.t>=ms){i.t-=ms;i.i=(i.i+1)%F[i.dataset.k].length;"
                "i.src=F[i.dataset.k][i.i];}});requestAnimationFrame(step);}requestAnimationFrame(step);"
                "const z=document.getElementById('z');function zoom(){imgs.forEach(i=>{i.style.width=(i.naturalWidth*z.value)+'px';});}"
                "z.onchange=zoom;imgs.forEach(i=>i.onload=zoom);"
                "document.getElementById('p').onclick=e=>{run=!run;e.target.textContent=run?'Pause':'Weiter';};"
                "</script>")
    page = REPO / "build" / "sprites" / creature / f"{creature}_pose_style.html"
    page.write_text("\n".join(html))
    # static sheet: per clip the SE direction, every pose, one row per level (labelled)
    rows = []
    for clip in names:
        for level in LEVELS:
            files = _frames(creature, level, clip, "SE")
            pick = sorted({round(k * (len(files) - 1) / (STATIC_POSES - 1)) for k in range(STATIC_POSES)})
            frames = [tile(files[k], clip) for k in pick]
            w, h = frames[0].size
            row = Image.new("RGBA", (w * len(frames) + 120, h + 4), (28, 31, 38, 255))
            ImageDraw.Draw(row).text((6, 6), f"{clip}\n{level}", fill=(232, 232, 232, 255))
            for k, fr in enumerate(frames):
                row.alpha_composite(fr, (120 + k * w, 2))
            rows.append(row)
    W = max(r.width for r in rows)
    out = Image.new("RGBA", (W, sum(r.height for r in rows)), (28, 31, 38, 255))
    y = 0
    for r in rows:
        out.alpha_composite(r, (0, y))
        y += r.height
    png = REPO / "build" / "sprites" / creature / f"{creature}_pose_style_SE.png"
    out.save(png)
    print("SHEET", page, png, out.size, round(page.stat().st_size / 1e6, 1), "MB")


if __name__ == "__main__":
    creature, mode, *rest = sys.argv[1:]
    if mode == "render":
        render(creature, rest[0], rest[1:])
    else:
        sheet(creature, rest)
