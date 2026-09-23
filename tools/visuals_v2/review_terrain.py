#!/usr/bin/env python3
"""Check v2 static terrain dimensions, palette, imports and periodic seams."""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

from draw_props import ROOT
from draw_terrain import BIOMES

TERRAIN=ROOT/"game/assets/runtime/world/terrain"
OUT=ROOT/"visuals_v2_review/B_terrain"


def expected():
    for biome in BIOMES:
        for v in "abc": yield f"ground_{biome}_{v}",(160,160),True,True
        yield f"cliff_face_{biome}_a",(160,30),True,False
        for kind in ("outer","inner"):
            yield f"cliff_corner_{biome}_{kind}",(30,30),False,False
        yield f"shore_edge_{biome}",(160,12),True,False


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    failures={}; records=[]
    for name,size,check_x,check_y in expected():
        path=TERRAIN/f"{name}.png"
        errors=[]
        if not path.exists():
            failures[name]=["missing"]
            continue
        im=Image.open(path).convert("RGBA")
        pix=im.load()
        if im.size!=size: errors.append(f"size={im.size}")
        colors={p for p in im.get_flattened_data() if p[3]}
        alpha={p[3] for p in im.get_flattened_data()}
        if len(colors)>32: errors.append(f"palette={len(colors)}")
        if not alpha.issubset({0,255}): errors.append("soft alpha")
        if check_x and any(pix[0,y]!=pix[im.width-1,y] for y in range(im.height)):
            errors.append("horizontal seam")
        if check_y and any(pix[x,0]!=pix[x,im.height-1] for x in range(im.width)):
            errors.append("vertical seam")
        imp=path.with_suffix(".png.import")
        if not imp.exists(): errors.append("missing import")
        elif any(x not in imp.read_text() for x in ("compress/mode=0","mipmaps/generate=false","detect_3d/compress_to=0")):
            errors.append("import parameters")
        if name.startswith("ground_"):
            tiled=Image.new("RGBA",(im.width*3,im.height*3))
            for row in range(3):
                for col in range(3): tiled.paste(im,(col*im.width,row*im.height))
            tiled.save(OUT/f"{name}_3x3.png")
        if errors: failures[name]=errors
        records.append({"name":name,"size":list(im.size),"colors":len(colors),"errors":errors})
    result={"status":"FAIL" if failures else "PASS","asset_count":len(records),
            "water_surface_frames":"owned by Claude shader, not generated here",
            "failures":failures,"assets":records}
    (OUT/"technical_gate.json").write_text(json.dumps(result,indent=2)+"\n")
    print(result["status"],len(records),"static terrain assets",len(failures),"failures")
    if failures:
        for name,errors in failures.items():print(name,errors)
        raise SystemExit(1)


if __name__=="__main__":main()
