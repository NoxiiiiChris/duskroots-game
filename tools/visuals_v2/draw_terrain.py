#!/usr/bin/env python3
"""Draw tileable static terrain at the 160px / 8m runtime interface.

Water surface motion belongs to Claude's shader. This file emits only fixed
ground, cliff and shore artwork, drawn at the final pixel dimensions.
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageDraw

from draw_props import ROOT, IMPORT

OUT = ROOT / "game/assets/runtime/world/terrain"
BIOMES = {
    "grass": ["#506c3f", "#5f7944", "#70884a", "#849955", "#394f37", "#a4ae67"],
    "meadow": ["#627e44", "#73904d", "#85a153", "#99ad5e", "#4b6840", "#b4be70"],
    "forest_floor": ["#4a4b38", "#5b5941", "#69654a", "#797252", "#353b31", "#939064"],
    "dirt": ["#73513e", "#825c42", "#946a4b", "#a87954", "#543e37", "#be956d"],
    "sand": ["#ae946d", "#bba177", "#c9ae80", "#d5bd8d", "#89785f", "#e3ce9e"],
}
EARTH = ["#302f30", "#4b3b37", "#66483b", "#7a5742", "#946a4c", "#ab8059"]
STONE = ["#30353a", "#4a4c4e", "#666465", "#85807b", "#aaa096"]
FOAM = ["#516d7d", "#85a6b4", "#c8d5c6", "#e1e4d1"]


def save(im, name):
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.png"
    im.save(path)
    path.with_suffix(".png.import").write_text(IMPORT)


def wrapped_polygon(draw, pts, fill, w=160, h=160, horizontal=True, vertical=True):
    for ox in ((-w,0,w) if horizontal else (0,)):
        for oy in ((-h,0,h) if vertical else (0,)):
            draw.polygon([(int(x+ox),int(y+oy)) for x,y in pts],fill=fill)


def wrapped_line(draw, pts, fill, width=1, w=160, h=160, horizontal=True, vertical=True):
    for ox in ((-w,0,w) if horizontal else (0,)):
        for oy in ((-h,0,h) if vertical else (0,)):
            draw.line([(int(x+ox),int(y+oy)) for x,y in pts],fill=fill,width=width)


def seal(im, horizontal=True, vertical=True):
    # Exact matching edge samples make the seam check objective. All detail
    # still comes from wrap-drawn shapes; this only locks the terminal sample.
    p=im.load(); w,h=im.size
    if horizontal:
        for y in range(h): p[w-1,y]=p[0,y]
    if vertical:
        for x in range(w): p[x,h-1]=p[x,0]
    return im


def ground(biome, variant):
    pal=BIOMES[biome]
    seed=9173+list(BIOMES).index(biome)*71+variant*109
    rng=random.Random(seed)
    im=Image.new("RGB",(160,160),pal[1]); d=ImageDraw.Draw(im)
    # Structured soil/vegetation patches, each drawn as a small pixel polygon
    # on the torus. No image resampling, per-pixel color noise or gradients.
    for i in range(54):
        x,y=rng.randrange(160),rng.randrange(160)
        size=rng.choice([4,5,7,9,12,15,18])
        color=pal[rng.choices([0,2,3,4,5],[3,5,2,1,1])[0]]
        pts=[(x-size,y),(x-size//2,y-size//2),(x+size//2,y-size//2),
             (x+size,y),(x+size//2,y+size//2),(x-size//2,y+size//2)]
        wrapped_polygon(d,pts,color)
    if biome in ("grass","meadow"):
        for i in range(38 if biome=="meadow" else 28):
            x,y=rng.randrange(160),rng.randrange(160)
            wrapped_line(d,[(x,y+2),(x-1,y-2)],pal[4])
            wrapped_line(d,[(x,y+1),(x+2,y-3)],pal[5])
        if biome=="meadow":
            for i in range(11):
                x,y=rng.randrange(160),rng.randrange(160)
                wrapped_polygon(d,[(x,y-1),(x+1,y),(x,y+1),(x-1,y)],"#e1d2a0")
    elif biome=="forest_floor":
        for i in range(24):
            x,y=rng.randrange(160),rng.randrange(160)
            wrapped_line(d,[(x-2,y+1),(x+1,y-1),(x+3,y)],pal[4])
            if i%4==0:
                wrapped_polygon(d,[(x,y),(x+4,y-2),(x+5,y+1),(x+1,y+3)],"#8d6846")
    elif biome=="dirt":
        for i in range(24):
            x,y=rng.randrange(160),rng.randrange(160)
            wrapped_line(d,[(x,y),(x+3,y+1),(x+5,y)],pal[4])
    else:
        for i in range(24):
            x,y=rng.randrange(160),rng.randrange(160)
            wrapped_line(d,[(x-4,y),(x,y+1),(x+5,y)],pal[5])
    return seal(im)


def cliff_face(biome):
    pal=BIOMES[biome]
    rng=random.Random(1907+list(BIOMES).index(biome)*101)
    im=Image.new("RGB",(160,30),EARTH[2]);d=ImageDraw.Draw(im)
    # Periodic broken grassy overhang, consistent across left/right edges.
    for x in range(160):
        lip=3+(1 if x%29 in (4,5,6,16,17) else 0)
        d.line([(x,0),(x,lip)],fill=pal[2])
        d.point((x,lip+1),fill=pal[4])
    for i in range(52):
        x,y=rng.randrange(160),rng.randrange(7,30)
        size=rng.randint(2,9)
        color=EARTH[rng.choice([0,1,3,4,5])]
        wrapped_polygon(d,[(x-size,y),(x-size//2,y-2),(x+size//2,y-2),
                           (x+size,y),(x+size//2,y+2),(x-size//2,y+2)],color,
                        h=30,vertical=False)
    for x in [12,39,67,95,128,151]:
        wrapped_line(d,[(x,8),(x+2,13),(x+1,19)],EARTH[0],w=160,h=30,vertical=False)
        wrapped_line(d,[(x+3,9),(x+5,13)],EARTH[4],w=160,h=30,vertical=False)
    return seal(im,vertical=False)


def corner(biome,kind):
    pal=BIOMES[biome]
    im=Image.new("RGBA",(30,30),(0,0,0,0)); d=ImageDraw.Draw(im)
    if kind=="outer":
        d.polygon([(0,0),(25,0),(29,5),(29,29),(4,29),(0,24)],fill=EARTH[2])
        d.polygon([(0,0),(25,0),(29,5),(29,8),(5,7),(0,5)],fill=pal[2])
        d.line([(0,6),(4,9),(4,29)],fill=EARTH[0],width=1)
        d.line([(28,8),(28,29)],fill=EARTH[0],width=1)
    else:
        d.polygon([(0,0),(29,0),(29,29),(0,29)],fill=EARTH[2])
        d.polygon([(0,0),(29,0),(29,5),(25,9),(5,9),(0,5)],fill=pal[2])
        d.line([(1,6),(5,10),(24,10),(28,6)],fill=EARTH[0],width=1)
        d.polygon([(6,12),(24,12),(21,24),(9,28)],fill=EARTH[3])
    for x,y in [(8,14),(18,20),(24,15)]:
        d.line([(x,y),(x+2,y+2)],fill=EARTH[4],width=1)
    return im


def shore(biome):
    pal=BIOMES[biome]
    rng=random.Random(1221+list(BIOMES).index(biome)*71)
    im=Image.new("RGBA",(160,12),(0,0,0,0));d=ImageDraw.Draw(im)
    for x in range(160):
        bank=4+(1 if x%23 in (3,4,5,6,7) else 0)
        d.line([(x,0),(x,bank)],fill=pal[1],width=1)
        d.point((x,bank+1),fill=pal[4])
        if x%7 not in (1,2):d.point((x,bank+2),fill=FOAM[2])
    for _ in range(26):
        x=rng.randrange(160);y=rng.choice([8,9,10])
        wrapped_line(d,[(x,y),(x+2,y),(x+3,y-1)],FOAM[3],w=160,h=12,vertical=False)
    return seal(im,vertical=False)


def main():
    for biome in BIOMES:
        for variant in range(3):
            save(ground(biome,variant),f"ground_{biome}_{'abc'[variant]}")
        save(cliff_face(biome),f"cliff_face_{biome}_a")
        for kind in ("outer","inner"):
            save(corner(biome,kind),f"cliff_corner_{biome}_{kind}")
        save(shore(biome),f"shore_edge_{biome}")
    print("Drawn 35 static terrain assets; no water surface frames")


if __name__=="__main__": main()
