#!/usr/bin/env python3
"""Author Duskroots v2 sprites directly on their final 40 px/metre pixel grid.

This is native pixel drawing. It never samples, scales, traces, or quantizes the
old reference sheet or an Imagegen output. The old sheet is a style reference.
"""
from __future__ import annotations

import hashlib
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[2]
REGISTRY = ROOT / "game/assets/registry/world_props.json"
WORLD = ROOT / "game/assets/runtime/world"
FOLDERS = {"tree": "trees", "rock": "rocks", "bush": "bushes", "plant": "plants", "prop": "props"}
INK = "#1b2228"
WOOD = ["#523a32", "#6b4734", "#8b5836", "#ad7040", "#d29452"]
OAK = ["#203d3a", "#2e5340", "#426947", "#60804a", "#869c55", "#adba69"]
PLUM = ["#382b42", "#51364c", "#6b4157", "#875067", "#aa6c80", "#c38c91"]
PINE = ["#17333a", "#1e4247", "#27535a", "#35666a", "#4a7b78", "#71a297"]
GREEN = ["#223b34", "#345440", "#4b6c44", "#6b894c", "#99ad5a"]
STONE = ["#34363b", "#4a484b", "#615d60", "#7b7372", "#9b9088", "#c2ad9b"]
MOSS = ["#324b35", "#4d6e3f", "#719249", "#9db65a"]
RED = ["#6c2f35", "#ad453b", "#d35b42", "#ed9859"]
GOLD = ["#81613c", "#c08b43", "#e6bd62", "#ffdf84"]
WHITE = ["#aaa9a0", "#d8d1b6", "#fff0d0"]
IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
detect_3d/compress_to=0
'''
DENSITY = 40

# Canvas heights are authored at final resolution. The first six are trees.
HEIGHTS = {
    "tree_oak_a": 110, "tree_oak_b": 93, "tree_oak_c": 140,
    "tree_plum_a": 120, "tree_pine_a": 150, "tree_dead_a": 104,
    "stump_a": 23, "stump_b": 16, "log_mossy_a": 20, "log_mossy_b": 18,
    "rock_boulder_a": 45, "rock_mossy_a": 38, "rock_boulder_b": 31,
    "rock_mossy_b": 26, "rock_cluster_a": 37, "rock_cluster_b": 39,
    "rock_small_a": 13, "rock_small_b": 10, "rock_small_c": 15,
    "rock_spire_a": 50, "rock_pair_a": 18, "rock_pile_a": 15,
    "berry_bush_a": 26, "signpost_a": 40, "fence_a": 25,
    "fence_post_a": 24, "lantern_post_a": 49, "barrels_crates_a": 34,
    "grass_a": 10, "grass_b": 13, "grass_c": 15, "grass_d": 12,
    "grass_flowers_a": 16, "flower_yellow_a": 12, "flower_yellow_b": 15,
    "clover_a": 9, "weed_a": 18, "daisy_a": 15, "daisy_b": 13,
    "flower_purple_a": 17, "sprout_a": 18, "sprout_tall_a": 22,
    "plant_broad_a": 25, "plant_small_a": 14, "fern_a": 22,
    "fern_curl_a": 20, "branches_a": 11, "leaves_pile_a": 8,
    "pebbles_a": 6, "pebbles_b": 6, "pebble_pair_a": 7,
    "pebble_a": 5, "pebble_b": 4, "pebble_c": 6,
    "pebble_d": 5, "pebble_e": 4, "sticks_a": 7,
    "twigs_a": 7, "mushroom_red_a": 12, "mushrooms_red_b": 13,
}


class Sprite:
    def __init__(self, width: int, height: int):
        self.w, self.h = width, height
        self.image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.image)

    def p(self, points, color):
        self.d.polygon([(round(x * (self.w - 1)), round(y * (self.h - 1))) for x, y in points], fill=color)

    def box(self, xy, color):
        x0, y0, x1, y1 = xy
        self.d.rectangle((round(x0 * (self.w - 1)), round(y0 * (self.h - 1)),
                          round(x1 * (self.w - 1)), round(y1 * (self.h - 1))), fill=color)

    def oval(self, xy, color):
        x0, y0, x1, y1 = xy
        self.d.ellipse((round(x0 * (self.w - 1)), round(y0 * (self.h - 1)),
                        round(x1 * (self.w - 1)), round(y1 * (self.h - 1))), fill=color)

    def line(self, points, color, width=1):
        self.d.line([(round(x * (self.w - 1)), round(y * (self.h - 1))) for x, y in points], fill=color, width=width)

    def final(self):
        # One native pixel around the complete opaque silhouette, including gaps.
        interior = ImageOps.expand(self.image, border=1, fill=(0,0,0,0))
        alpha = interior.getchannel("A")
        grown = alpha.filter(ImageFilter.MaxFilter(3))
        outline = Image.new("RGBA", interior.size, INK)
        outline.putalpha(grown)
        outline.alpha_composite(interior)
        bbox = outline.getbbox()
        if not bbox:
            raise ValueError("empty sprite")
        return outline.crop(bbox)


def canopy(s: Sprite, cx, cy, rx, ry, pal, seed):
    # Overlapping uneven crowns create a readable layered volume.
    lobes = [(0.0, -.29, .58, .52), (-.52, -.02, .53, .5),
             (.51, -.03, .5, .49), (-.39, .37, .5, .42),
             (.38, .37, .55, .45), (-.23, -.5, .39, .38),
             (.25, -.51, .4, .37), (.04, .13, .48, .42)]
    for i, (dx, dy, sx, sy) in enumerate(lobes):
        x, y, w, h = cx+dx*rx, cy+dy*ry, sx*rx, sy*ry
        points = [(-.78,.66),(-1,.16),(-.86,-.3),(-.61,-.7),
                  (-.17,-.96),(.29,-.91),(.73,-.64),(1,-.12),
                  (.83,.39),(.47,.82),(-.04,1),(-.51,.9)]
        s.p([(x+a*w,y+b*h) for a,b in points],pal[0])
        s.p([(x+a*w*.9,y+b*h*.87) for a,b in points],pal[1 if i<5 else 2])
        s.p([(x-w*.73,y-h*.34),(x-w*.53,y-h*.69),
             (x-w*.12,y-h*.82),(x+w*.31,y-h*.67),
             (x+w*.52,y-h*.28),(x+w*.13,y-h*.12),
             (x-w*.29,y-h*.06)],pal[3])
        s.p([(x-w*.56,y-h*.52),(x-w*.31,y-h*.75),
             (x+w*.02,y-h*.71),(x-w*.14,y-h*.42)],pal[4])
        s.line([(x-w*.64,y+h*.34),(x-w*.37,y+h*.68),
                (x-w*.08,y+h*.72)],pal[0],1)
    # Native-resolution clustered leaf facets. Each is a shaped patch rather
    # than per-pixel noise; clip to the canopy silhouette already drawn.
    silhouette = s.image.getchannel("A")
    facets = Image.new("RGBA", s.image.size, (0, 0, 0, 0))
    fd = ImageDraw.Draw(facets)
    rng = random.Random(seed + s.h * 79 + s.w)
    for _ in range(max(42, s.w * s.h // 210)):
        x = round((cx + rng.uniform(-.86, .86) * rx) * (s.w-1))
        y = round((cy + rng.uniform(-.75, .73) * ry) * (s.h-1))
        if not (0 <= x < s.w and 0 <= y < s.h) or silhouette.getpixel((x,y)) == 0:
            continue
        wide = rng.randint(2, max(4, s.w//24))
        tall = rng.randint(2, max(3, s.h//56))
        light = (s.w-x)/s.w*.58+(s.h-y)/s.h*.42
        color = pal[5] if light>.72 and rng.random()<.36 else pal[4] if light>.55 else pal[3] if light>.43 else pal[2]
        fd.polygon([(x-wide,y),(x-wide//2,y-tall),(x+wide//2,y-tall),
                    (x+wide,y),(x+wide//3,y+tall//2),(x-wide//2,y+tall//2)],fill=color)
        if color in (pal[4],pal[5]) and wide >= 4:
            fd.line([(x-wide//2,y-tall),(x,y-tall)],fill=pal[5],width=1)
    facets.putalpha(Image.composite(facets.getchannel("A"),Image.new("L",s.image.size,0),silhouette))
    s.image.alpha_composite(facets)
    s.d = ImageDraw.Draw(s.image)
    # Selective low-right interior contour rather than complete lobe rings.
    s.line([(cx+.28*rx, cy+.52*ry), (cx+.58*rx, cy+.35*ry)], pal[0])
    s.line([(cx-.64*rx, cy+.22*ry), (cx-.49*rx, cy+.45*ry)], pal[0])


def tree(s: Sprite, name: str):
    pine = "pine" in name
    dead = "dead" in name
    plum = "plum" in name
    pal = PINE if pine else PLUM if plum else OAK
    s.p([(.46,.43),(.54,.43),(.58,.86),(.64,.96),(.57,.97),(.51,.91),
         (.46,.99),(.39,.98),(.44,.86)], WOOD[1])
    s.p([(.46,.45),(.50,.45),(.50,.87),(.45,.94),(.42,.94)], WOOD[3])
    s.line([(.55,.61),(.58,.83),(.61,.89)], WOOD[0])
    for x,y in [(.465,.54),(.49,.68),(.465,.79),(.52,.85),(.48,.75),
                (.55,.77),(.45,.88),(.53,.91),(.47,.63),(.52,.59)]:
        s.line([(x,y),(x+.012,y+.055)],WOOD[4],1)
    for x,y in [(.48,.57),(.51,.7),(.54,.8),(.45,.83),(.5,.9)]:
        s.line([(x,y),(x-.008,y+.05)],WOOD[0],1)
    s.p([(.47,.68),(.37,.57),(.25,.54),(.39,.60),(.49,.73)], WOOD[1])
    s.p([(.53,.64),(.66,.53),(.76,.52),(.63,.59),(.53,.71)], WOOD[1])
    if dead:
        for pts in [[(.46,.52),(.3,.39),(.29,.25),(.22,.17)],
                    [(.53,.55),(.7,.38),(.73,.19),(.81,.12)],
                    [(.49,.32),(.45,.18),(.48,.04)],
                    [(.33,.43),(.2,.4),(.16,.32)],
                    [(.7,.37),(.85,.33),(.9,.24)]]:
            s.line(pts, WOOD[1], max(2, s.w//28))
            s.line(pts[:2], WOOD[3], 1)
        s.line([(.48,.33),(.54,.45),(.53,.6)], WOOD[0])
    elif pine:
        for y, extent in [(.13,.13),(.24,.22),(.36,.30),(.49,.37),(.62,.43),(.74,.46)]:
            s.p([(.5,y-.13),(.5-extent*.72,y+.05),(.5-extent,y+.12),
                 (.5-extent*.58,y+.1),(.5,y+.05),(.5+extent*.58,y+.1),
                 (.5+extent,y+.12),(.5+extent*.7,y+.05)], PINE[1])
            s.p([(.5,y-.12),(.5-extent*.67,y+.03),(.5-extent*.73,y+.06),
                 (.5,y-.015),(.5+extent*.48,y+.055),(.5+extent*.73,y+.06)], PINE[3])
            s.line([(.5-extent*.58,y+.06),(.5-extent*.12,y-.06)],PINE[5])
            for f in [-.5,-.2,.19,.48]:
                x = .5 + f*extent
                s.line([(x,y+.025),(x+extent*.055,y+.072)],PINE[4],1)
        pine_pixels=s.image.load()
        rng=random.Random(s.h*231)
        for _ in range(s.h*2):
            xx=rng.randrange(s.w); yy=rng.randrange(max(1,int(s.h*.8)))
            if pine_pixels[xx,yy][:3] not in [tuple(bytes.fromhex(c[1:])) for c in PINE]:
                continue
            s.d.line([(xx,yy),(min(s.w-1,xx+rng.randint(1,3)),yy)],fill=PINE[4 if xx<s.w*.5 else 2],width=1)
    else:
        canopy(s,.5,.34,.43,.37,pal,0)
        if plum:
            for x,y in [(.26,.31),(.39,.2),(.69,.33),(.59,.51),(.44,.47)]:
                s.box((x,y,x+.025,y+.025), PLUM[5])


def rock_shape(s: Sprite, cx, cy, rx, ry, moss=False, spire=False):
    ytop = cy-ry
    s.p([(cx-rx*.86,cy+ry*.66),(cx-rx,cy+ry*.08),(cx-rx*.68,ytop+ry*.24),
         (cx-rx*.18,ytop),(cx+rx*.42,ytop+ry*.14),(cx+rx*.93,cy-ry*.12),
         (cx+rx,cy+ry*.64),(cx+rx*.52,cy+ry),(cx-rx*.56,cy+ry)], STONE[1])
    s.p([(cx-rx*.68,ytop+ry*.24),(cx-rx*.18,ytop),(cx+rx*.35,ytop+ry*.12),
         (cx+rx*.58,cy-ry*.35),(cx+rx*.05,cy+ry*.13),(cx-rx*.55,cy+ry*.16)], STONE[3])
    s.p([(cx-rx*.18,ytop),(cx+rx*.31,ytop+ry*.12),(cx+rx*.45,cy-ry*.45),
         (cx-rx*.1,cy-ry*.34),(cx-rx*.52,cy-ry*.31)], STONE[5])
    s.p([(cx+rx*.58,cy-ry*.35),(cx+rx*.93,cy-ry*.12),(cx+rx,cy+ry*.64),
         (cx+rx*.52,cy+ry),(cx+rx*.06,cy+ry*.15)], STONE[0])
    s.line([(cx-rx*.4,cy+ry*.18),(cx-rx*.16,cy+ry*.57),(cx+rx*.05,cy+ry*.63)], STONE[2])
    for dx,dy in [(-.32,-.23),(-.18,-.08),(.08,-.31),(.27,-.06),(-.43,.22)]:
        s.line([(cx+dx*rx,cy+dy*ry),(cx+(dx+.1)*rx,cy+(dy+.09)*ry)],STONE[4],1)
    s.line([(cx+.13*rx,cy+.17*ry),(cx+.29*rx,cy+.34*ry),
            (cx+.25*rx,cy+.53*ry)],STONE[0],1)
    if moss:
        s.p([(cx-rx*.57,ytop+ry*.3),(cx-rx*.24,ytop+ry*.03),
             (cx+rx*.2,ytop+ry*.13),(cx+rx*.35,ytop+ry*.4),
             (cx+rx*.05,ytop+ry*.33),(cx-rx*.18,ytop+ry*.4),
             (cx-rx*.33,ytop+ry*.67)], MOSS[1])
        s.line([(cx-rx*.46,ytop+ry*.27),(cx-rx*.2,ytop+ry*.14),
                (cx+rx*.08,ytop+ry*.2)], MOSS[3], 2)
        for dx,drop in [(-.48,.34),(-.25,.41),(.03,.3),(.31,.26)]:
            s.p([(cx+dx*rx,ytop+ry*.28),
                 (cx+(dx+.09)*rx,ytop+ry*.3),
                 (cx+(dx+.07)*rx,ytop+ry*drop),
                 (cx+(dx+.015)*rx,ytop+ry*drop)],MOSS[1])
            s.line([(cx+dx*rx,ytop+ry*.29),
                    (cx+(dx+.04)*rx,ytop+ry*.31)],MOSS[3],1)


def rocks(s: Sprite, name: str):
    moss = "mossy" in name
    if "cluster" in name or "pile" in name or "pair" in name:
        rock_shape(s,.28,.59,.23,.33,moss)
        rock_shape(s,.68,.54,.27,.38,moss)
        rock_shape(s,.47,.75,.24,.20,moss)
    elif "spire" in name:
        rock_shape(s,.49,.5,.37,.48,moss,True)
        rock_shape(s,.25,.82,.16,.13,False)
    else:
        rock_shape(s,.51,.52,.43,.46,moss)
        if "boulder" in name:
            rock_shape(s,.22,.81,.16,.13,False)


def leaf(s, x, y, dx, dy, color, shadow):
    s.p([(x,y),(x+dx*.18,y+dy*.15),(x+dx,y+dy*.54),
         (x+dx*.7,y+dy*.82),(x+dx*.3,y+dy*.8)], shadow)
    s.p([(x,y),(x+dx*.18,y+dy*.1),(x+dx*.82,y+dy*.46),
         (x+dx*.46,y+dy*.53)], color)
    s.line([(x+dx*.14,y+dy*.14),(x+dx*.57,y+dy*.47)],GREEN[4],1)


def plant(s: Sprite, name: str, rng):
    if "pebble" in name:
        count = 2 if any(k in name for k in ("pair","pebbles")) else 1
        for i in range(count):
            cx = .32 if i==0 and count==2 else .68 if count==2 else .5
            rock_shape(s,cx,.61,.25 if count==2 else .35,.34,False)
        return
    if "branch" in name or "stick" in name or "twig" in name:
        s.line([(.1,.72),(.39,.51),(.69,.4),(.9,.19)], WOOD[0],2)
        s.line([(.1,.68),(.39,.47),(.68,.36),(.9,.16)], WOOD[2],2)
        s.line([(.4,.49),(.31,.21)], WOOD[1],2)
        s.line([(.68,.37),(.69,.1)], WOOD[1],2)
        if "branches" in name:
            s.line([(.25,.82),(.51,.66),(.78,.73)], WOOD[2],2)
        return
    if "leaves_pile" in name:
        for x,y,c in [(.16,.67,WOOD[1]),(.37,.46,GOLD[0]),(.58,.67,WOOD[2]),
                      (.75,.47,RED[1]),(.45,.75,GOLD[1])]:
            s.p([(x-.13,y),(x,y-.22),(x+.14,y),(x+.07,y+.2),(x-.09,y+.16)],c)
        return
    if "mushroom" in name:
        xs = [.5] if name=="mushroom_red_a" else [.33,.68]
        for x in xs:
            s.box((x-.065,.47,x+.065,.91),WHITE[1])
            s.box((x-.075,.48,x-.025,.85),STONE[3])
            s.p([(x-.25,.49),(x-.18,.25),(x-.06,.14),(x+.1,.17),
                 (x+.23,.36),(x+.25,.49)],RED[1])
            s.p([(x-.23,.39),(x-.13,.2),(x+.04,.17),(x+.16,.3)],RED[2])
            s.box((x-.12,.26,x-.07,.32),WHITE[2]); s.box((x+.08,.32,x+.13,.38),WHITE[2])
        return
    if "clover" in name:
        s.line([(.5,.9),(.49,.38)],GREEN[1],2)
        for cx,cy in [(.35,.35),(.6,.28),(.5,.5)]:
            s.oval((cx-.16,cy-.16,cx+.16,cy+.16),GREEN[2])
            s.oval((cx-.1,cy-.13,cx+.02,cy),GREEN[4])
        return
    if "fern" in name:
        s.line([(.48,.92),(.5,.12)],GREEN[0],2)
        for y in [.22,.34,.46,.58,.7,.81]:
            size = (.86-y)*.42
            leaf(s,.5,y,-size,.15,GREEN[3],GREEN[0])
            leaf(s,.5,y+.035,size,.15,GREEN[2],GREEN[0])
        if "curl" in name:
            s.line([(.5,.17),(.58,.1),(.64,.16),(.61,.22)],GREEN[4],2)
        return
    if "berry_bush" in name:
        for cx,cy,r in [(.32,.61,.27),(.64,.61,.28),(.5,.37,.28)]:
            s.oval((cx-r,cy-r,cx+r,cy+r),GREEN[1])
            s.oval((cx-r*.8,cy-r*.9,cx+r*.45,cy+r*.25),GREEN[3])
        for x,y in [(.3,.55),(.6,.39),(.72,.66),(.43,.67),(.54,.51)]:
            s.box((x,y,x+.07,y+.07),RED[2])
            s.box((x,y,x+.03,y+.02),RED[3])
        return
    flower = any(k in name for k in ("flower","daisy"))
    broad = any(k in name for k in ("broad","sprout"))
    count = 3 if "grass" in name or "weed" in name else 2 if broad else 1
    for i in range(count):
        x = .5 + (i-(count-1)/2)*.22
        x += rng.choice([-.03,0,.03])
        s.line([(x,.92),(x+(.04 if i%2 else -.05),.32 if flower else .18)],GREEN[1],2)
        if flower:
            cy = .25 + (i%2)*.09
            petal = WHITE if "daisy" in name or "grass_flowers" in name else PLUM if "purple" in name else GOLD
            for dx,dy in [(-.07,0),(.07,0),(0,-.07),(0,.07)]:
                s.oval((x+dx-.055,cy+dy-.055,x+dx+.055,cy+dy+.055),petal[-1])
            s.box((x-.04,cy-.04,x+.04,cy+.04),GOLD[1])
        else:
            leaf(s,x,.54,-.23,-.32,GREEN[3],GREEN[0])
            leaf(s,x,.61,.25,-.34,GREEN[2],GREEN[0])
    if not flower:
        for x,dx,dy in [(.22,-.13,-.6),(.38,-.09,-.76),(.59,.1,-.84),(.77,.13,-.65)]:
            s.p([(.5,.95),(x,.64),(x+dx,1+dy),(x+.02,.76)],GREEN[1])
            s.line([(x,.64),(x+dx,1+dy)],GREEN[4])


def wood_poly(s, points):
    s.p(points,WOOD[0])


def prop(s: Sprite, name: str):
    if "stump" in name:
        s.p([(.18,.45),(.29,.33),(.73,.33),(.83,.48),(.82,.79),(.95,.91),
             (.79,.9),(.66,.79),(.58,.96),(.4,.96),(.32,.79),(.14,.92),(.06,.89),(.2,.72)],WOOD[1])
        s.p([(.17,.44),(.3,.24),(.69,.24),(.83,.43),(.7,.59),(.3,.59)],WOOD[3])
        s.oval((.25,.27,.74,.52),WOOD[4]);s.oval((.34,.33,.67,.47),WOOD[1]);s.oval((.42,.36,.6,.44),WOOD[3])
        s.line([(.3,.61),(.27,.83)],WOOD[4]);s.line([(.69,.62),(.73,.85)],WOOD[0])
    elif "log_mossy" in name:
        s.p([(.08,.48),(.16,.29),(.78,.32),(.93,.45),(.92,.76),(.76,.86),(.16,.76),(.07,.65)],WOOD[1])
        s.p([(.13,.39),(.2,.31),(.75,.34),(.82,.43),(.68,.51),(.16,.47)],WOOD[3])
        s.oval((.75,.37,.94,.78),WOOD[4]);s.oval((.79,.44,.9,.69),WOOD[1])
        s.p([(.28,.36),(.42,.23),(.51,.38),(.61,.28),(.75,.42),(.58,.5),(.42,.46),(.3,.58)],MOSS[1])
        s.line([(.31,.38),(.43,.28),(.51,.4)],MOSS[3],2)
        s.line([(.19,.66),(.66,.7)],WOOD[0])
    elif "signpost" in name:
        s.box((.44,.07,.56,.96),WOOD[0]);s.box((.46,.07,.52,.94),WOOD[3])
        for y,side in [(.24,-1),(.47,1)]:
            x0,x1 = (.1,.57) if side<0 else (.43,.92)
            s.p([(x0,y-.09),(x1-.05,y-.09),(x1,y),(x1-.04,y+.08),(x0,y+.08)],WOOD[1])
            s.box((x0+.04,y-.06,x1-.09,y-.025),WOOD[3])
            s.box((x0+.11,y+.02,x1-.14,y+.04),WOOD[0])
    elif "fence_post" in name or name=="fence_a":
        if name=="fence_a":
            for y in [.39,.67]:
                s.box((.08,y,.93,y+.14),WOOD[0]);s.box((.11,y+.02,.9,y+.09),WOOD[3])
        for x in ([.2,.8] if name=="fence_a" else [.5]):
            s.box((x-.08,.22,x+.08,.95),WOOD[0]);s.box((x-.05,.24,x+.015,.91),WOOD[3])
            s.p([(x-.09,.22),(x,.08),(x+.09,.22)],WOOD[2])
    elif "lantern" in name:
        s.box((.45,.1,.55,.96),WOOD[0]);s.box((.47,.1,.51,.94),WOOD[3])
        s.box((.5,.19,.8,.28),WOOD[0]);s.box((.53,.2,.77,.24),WOOD[3])
        s.line([(.72,.27),(.72,.39)],INK,2)
        s.p([(.61,.4),(.83,.4),(.87,.48),(.83,.68),(.61,.68),(.57,.48)],STONE[0])
        s.box((.64,.46,.8,.62),GOLD[3]);s.box((.67,.47,.73,.58),WHITE[2])
        s.box((.61,.65,.84,.72),STONE[0]);s.box((.63,.68,.82,.7),STONE[3])
    elif "barrels_crates" in name:
        s.box((.08,.48,.49,.92),WOOD[0]);s.box((.11,.51,.46,.88),WOOD[2])
        s.line([(.12,.56),(.45,.83)],WOOD[0],2);s.line([(.45,.56),(.12,.83)],WOOD[0],2)
        for x,y in [(.65,.47),(.8,.65)]:
            s.box((x-.14,y-.22,x+.14,y+.21),WOOD[0]);s.box((x-.11,y-.19,x+.11,y+.18),WOOD[2])
            s.box((x-.13,y-.16,x+.13,y-.1),STONE[2]);s.box((x-.13,y+.1,x+.13,y+.16),STONE[2])
            s.oval((x-.13,y-.25,x+.13,y-.12),WOOD[4])


def main():
    doc = json.loads(REGISTRY.read_text())
    assert len(doc["props"]) == 60 and set(HEIGHTS) == {p["id"] for p in doc["props"]}
    for entry in doc["props"]:
        name, category = entry["id"], entry["category"]
        height = HEIGHTS[name] * 2
        if category == "tree": width = round(height * (.63 if "pine" in name else .7))
        elif category == "rock": width = round(height * (1.0 if "spire" in name else 1.35))
        elif category == "prop": width = round(height * (2.0 if "log" in name or "fence_a" == name else .8))
        else: width = round(height * (1.8 if "grass" in name or "pebbles" in name else 1.25))
        width = max(width, 9)
        s = Sprite(width, height)
        rng = random.Random(int.from_bytes(hashlib.sha256(name.encode()).digest()[:4], "big"))
        if category == "tree": tree(s, name)
        elif category == "rock": rocks(s, name)
        elif category == "bush" or category == "plant": plant(s, name, rng)
        else: prop(s, name)
        im = s.final()
        path = WORLD / FOLDERS[category] / name / (name + ".png")
        path.parent.mkdir(parents=True, exist_ok=True)
        im.save(path)
        path.with_suffix(".png.import").write_text(IMPORT)
        entry["status"] = "staging"
        entry["texture"] = "res://assets/runtime/world/" + FOLDERS[category] + "/" + name + "/" + name + ".png"
        entry["anchor_px"] = [im.width // 2, im.height - 1]
        entry["world_height_m"] = im.height / DENSITY
        entry.pop("source", None)
        entry["source"] = "native-pixel-authoring:tools/visuals_v2/draw_props.py"
        if category == "plant" or category == "bush":
            entry["collision_radius_m"] = 0.0
            entry["layer"] = "cover"
        else:
            entry.pop("layer", None)
    REGISTRY.write_text(json.dumps(doc, indent=2) + "\n")
    print(f"Drawn {len(doc['props'])} native-resolution sprites; all remain staging")


if __name__ == "__main__": main()
