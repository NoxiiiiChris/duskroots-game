#!/usr/bin/env python3
"""Technical gate and 1x/4x light/dark review sheets for world props v2."""
from __future__ import annotations

import json
import math
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw

from draw_props import DENSITY, INK, REGISTRY, ROOT

OUT = ROOT / "visuals_v2_review/A_props"


def check(entry):
    path = ROOT / "game" / entry["texture"].removeprefix("res://")
    im = Image.open(path).convert("RGBA")
    errors = []
    pixels = im.load()
    alpha = {a for _, _, _, a in im.get_flattened_data()}
    colors = {rgb for rgb in im.get_flattened_data() if rgb[3] == 255}
    if alpha != {0, 255}: errors.append(f"alpha={sorted(alpha)}")
    if len(colors) > 32: errors.append(f"palette={len(colors)}")
    expected = im.height / DENSITY
    actual = float(entry["world_height_m"])
    if abs(actual-expected) > .05*expected: errors.append(f"height={actual} vs {expected}")
    if entry["anchor_px"] != [im.width//2,im.height-1]: errors.append("anchor")
    dark = tuple(bytes.fromhex(INK.removeprefix("#")))
    broken = 0
    for y in range(im.height):
        for x in range(im.width):
            if pixels[x,y][3] == 0: continue
            if any(nx<0 or ny<0 or nx>=im.width or ny>=im.height or pixels[nx,ny][3]==0
                   for nx,ny in ((x-1,y),(x+1,y),(x,y-1),(x,y+1))):
                if pixels[x,y][:3] != dark: broken += 1
    if broken: errors.append(f"outline boundary pixels={broken}")
    if not path.with_suffix(".png.import").exists(): errors.append("missing import")
    return im, errors


def sheet(entries, category, scale, bg):
    columns = 3 if category == "tree" else 4 if category in ("rock","prop") else 5
    cell_w = max(110, max(im.width for _,im in entries) * scale + 28)
    cell_h = max(70, max(im.height for _,im in entries) * scale + 29)
    out = Image.new("RGB",(cell_w*columns,cell_h*math.ceil(len(entries)/columns)),bg)
    d = ImageDraw.Draw(out)
    ink = "#edf1ee" if bg=="#172330" else "#25302e"
    for i,(name,im) in enumerate(entries):
        col,row=i%columns,i//columns
        art=im.resize((im.width*scale,im.height*scale),Image.Resampling.NEAREST)
        x=col*cell_w+(cell_w-art.width)//2
        y=row*cell_h+4
        out.paste(art,(x,y),art)
        d.text((col*cell_w+7,(row+1)*cell_h-22),name,fill=ink)
    path=OUT/f"{category}_{scale}x_{'dark' if bg=='#172330' else 'light'}.png"
    out.save(path)


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    manifest=json.loads(REGISTRY.read_text())
    reports=[]
    by_category={c:[] for c in ("tree","rock","bush","plant","prop")}
    for entry in manifest["props"]:
        im,errors=check(entry)
        reports.append({"id":entry["id"],"size":list(im.size),"colors":len(set(im.get_flattened_data())),
                        "errors":errors})
        by_category[entry["category"]].append((entry["id"],im))
    for category,entries in by_category.items():
        for scale in (1,4):
            for bg in ("#e5e0cf","#172330"):
                sheet(entries,category,scale,bg)
    failures={r["id"]:r["errors"] for r in reports if r["errors"]}
    result={"density_px_per_m":DENSITY,"status":"FAIL" if failures else "PASS",
            "counts":{k:len(v) for k,v in by_category.items()},"failures":failures,
            "assets":reports}
    (OUT/"technical_gate.json").write_text(json.dumps(result,indent=2)+"\n")
    print(result["status"],len(reports),"props",len(failures),"failures")
    if failures:
        for name,errors in failures.items(): print(name,errors)
        raise SystemExit(1)


if __name__=="__main__": main()
