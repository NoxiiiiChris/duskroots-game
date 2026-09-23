#!/usr/bin/env python3
"""SUPERSEDED by Codex visuals v2. Historical reference importer; do not rerun.

Import Duskroot world assets from the approved reference sheet.

Source: tools/world_props/source/world_assets_reference_v1.png (user-supplied
HD pixel-art reference, 2026-09-23). The sheet is upscaled pixel art on a
slightly irregular ~4.2 x 4.0 px grid over a blurred backdrop. For every
listed asset this script segments the object, recovers the native pixel grid
(per-crop phase, bounded period), takes the median of each cell centre,
peels backdrop-coloured fringe, quantizes the palette and trims. It also
synthesizes a seamless ground tile in the sheet's grass palette.

Deterministic. Requires numpy, opencv-python, scipy.
Usage: python3 tools/world_props/import_reference.py [--preview out.png]
"""
from __future__ import annotations
import json, math, sys
from pathlib import Path
import numpy as np, cv2
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
SHEET = Path(__file__).resolve().parent / "source" / "world_assets_reference_v1.png"
OUT = ROOT / "game/assets/runtime/world"
MANIFEST = ROOT / "game/assets/registry/world_props.json"
FOLDERS = {"tree": "trees", "rock": "rocks", "bush": "bushes", "plant": "plants", "prop": "props"}
## Native pixels per world metre. Trees use half the density (chunkier pixels)
## so they reach ~5 m; everything else is 20 px/m. The fixed 2:1 ratio keeps
## both pixel grids visually related.
DENSITY = {"tree": 10.0, "default": 20.0}
COVER = {"plant"}  # dense, collision-free ground-cover layer
MAIN_DENSITY = 0.3
COVER_DENSITY = 0.28
IMPORT_STUB = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
detect_3d/compress_to=0
"""

# id, category, box (x0,y0,x1,y1) in sheet pixels, collision radius (m, before scale), weight
ASSETS = [  # id, category, sheet box, collision radius m, scatter weight (0 = placement-only)
 ("tree_oak_a","tree",(10,60,190,297),0.35,8),
 ("tree_plum_a","tree",(190,64,346,299),0.35,2),
 ("tree_pine_a","tree",(348,46,486,294),0.3,10),
 ("tree_oak_b","tree",(81,301,199,444),0.28,5),
 ("tree_oak_c","tree",(218,330,299,448),0.22,4),
 ("tree_dead_a","tree",(324,289,445,462),0.22,1),
 ("stump_a","prop",(38,457,176,561),0.4,2),
 ("log_mossy_a","prop",(210,478,379,567),0.45,1),
 ("sprout_a","plant",(396,466,473,551),0.0,2),
 ("rock_boulder_a","rock",(1051,56,1212,215),0.7,1),
 ("rock_mossy_a","rock",(1215,61,1374,215),0.7,1),
 ("rock_boulder_b","rock",(1381,81,1511,211),0.6,1),
 ("rock_mossy_b","rock",(1065,235,1174,350),0.45,1),
 ("rock_cluster_a","rock",(1194,235,1342,370),0.6,1),
 ("rock_small_a","rock",(1367,254,1431,322),0.25,1),
 ("rock_small_b","rock",(1443,267,1512,327),0.25,1),
 ("rock_spire_a","rock",(1051,372,1212,568),0.6,1),
 ("rock_cluster_b","rock",(1211,394,1367,558),0.65,1),
 ("pebble_a","plant",(1423,334,1467,374),0.0,3),
 ("pebble_b","plant",(1465,372,1500,405),0.0,3),
 ("pebble_c","plant",(1370,376,1412,422),0.0,3),
 ("pebble_d","plant",(1370,453,1411,492),0.0,3),
 ("pebble_e","plant",(1370,508,1411,540),0.0,3),
 ("rock_pair_a","rock",(1423,458,1510,548),0.35,1),
 ("grass_a","plant",(44,671,136,750),0.0,10),
 ("grass_b","plant",(180,668,286,754),0.0,10),
 ("grass_c","plant",(317,670,423,750),0.0,10),
 ("grass_flowers_a","plant",(454,659,572,754),0.0,5),
 ("grass_d","plant",(602,665,701,754),0.0,8),
 ("flower_yellow_a","plant",(35,779,94,841),0.0,3),
 ("clover_a","plant",(125,779,197,850),0.0,4),
 ("weed_a","plant",(222,775,309,870),0.0,5),
 ("daisy_a","plant",(332,767,407,855),0.0,3),
 ("daisy_b","plant",(434,775,508,855),0.0,3),
 ("flower_purple_a","plant",(540,766,619,860),0.0,2),
 ("sprout_tall_a","plant",(643,766,705,859),0.0,3),
 ("plant_broad_a","plant",(23,868,116,985),0.0,4),
 ("fern_a","plant",(140,880,228,978),0.0,5),
 ("flower_yellow_b","plant",(255,889,352,990),0.0,3),
 ("berry_bush_a","bush",(377,878,462,985),0.0,3),
 ("plant_small_a","plant",(495,895,578,982),0.0,4),
 ("fern_curl_a","plant",(611,884,691,985),0.0,3),
 ("signpost_a","prop",(766,641,880,809),0.2,0),
 ("fence_a","prop",(906,692,1065,799),0.3,0),
 ("fence_post_a","prop",(1101,690,1180,799),0.15,0),
 ("lantern_post_a","prop",(1249,634,1346,821),0.2,0),
 ("barrels_crates_a","prop",(1365,649,1512,817),0.7,0),
 ("log_mossy_b","prop",(774,825,956,902),0.45,1),
 ("stump_b","prop",(997,821,1107,908),0.4,2),
 ("branches_a","plant",(1137,825,1268,886),0.0,2),
 ("leaves_pile_a","plant",(1293,840,1398,902),0.0,2),
 ("pebbles_a","plant",(1430,860,1499,897),0.0,3),
 ("rock_small_c","rock",(762,912,868,990),0.4,1),
 ("pebble_pair_a","plant",(894,930,977,987),0.0,3),
 ("sticks_a","plant",(1009,933,1111,987),0.0,2),
 ("mushroom_red_a","plant",(1133,918,1185,977),0.0,1),
 ("mushrooms_red_b","plant",(1186,923,1260,983),0.0,2),
 ("pebbles_b","plant",(1278,956,1325,990),0.0,2),
 ("twigs_a","plant",(1320,933,1390,975),0.0,2),
 ("rock_pile_a","rock",(1408,914,1492,982),0.35,1),
]


im = cv2.imread(str(SHEET))[:, :, ::-1].astype(np.float32)
L = im.mean(2)
grad = np.hypot(cv2.Sobel(L, cv2.CV_32F, 1, 0), cv2.Sobel(L, cv2.CV_32F, 0, 1))
LOW_CONTRAST={"tree_oak_a":35,"tree_plum_a":32}

def period(sig, lo, hi):
    s=sig-sig.mean(); best=(0,(lo+hi)/2,0.0)
    for p in np.arange(lo,hi,0.005):
        z=(s*np.exp(2j*np.pi*np.arange(len(s))/p)).sum()
        if abs(z)>best[0]: best=(abs(z),p,np.angle(z))
    return best[1], best[2]

def bg_fit(crop):
    h,w=crop.shape[:2]; ring=np.zeros((h,w),bool); ring[:3]=ring[-3:]=True; ring[:,:3]=ring[:,-3:]=True
    yy,xx=np.nonzero(ring); A=np.stack([np.ones_like(xx),xx,yy,xx*xx,yy*yy,xx*yy],1).astype(float)
    coef,_,_,_=np.linalg.lstsq(A,crop[ring],rcond=None)
    Y,X=np.mgrid[0:h,0:w]; F=np.stack([np.ones_like(X),X,Y,X*X,Y*Y,X*Y],-1).astype(float)
    return F@coef

def fg_mask(crop, g, thr):
    e=g>thr
    e=ndi.binary_closing(e,structure=np.ones((5,5)),iterations=2)
    f=ndi.binary_fill_holes(e)
    f=ndi.binary_opening(f,structure=np.ones((5,5)))
    lab,n=ndi.label(f)
    if n==0: return f
    sizes=ndi.sum(f,lab,range(1,n+1))
    return np.isin(lab,[i+1 for i,s in enumerate(sizes) if s>=max(60,0.08*sizes.max())])

def quantize(rgba,k=22):
    a=rgba[...,3]>0; px=rgba[a][:,:3].astype(np.float32)
    k=min(k,len(np.unique(px,axis=0)))
    if k<2: return rgba
    crit=(cv2.TERM_CRITERIA_EPS+cv2.TERM_CRITERIA_MAX_ITER,50,0.5)
    cv2.setRNGSeed(7)
    _,lab,cent=cv2.kmeans(px,k,None,crit,4,cv2.KMEANS_PP_CENTERS)
    out=rgba.copy(); out[a,:3]=np.clip(cent[lab.ravel()],0,255).astype(np.uint8); return out



def extract(aid, box):
    x0, y0, x1, y1 = box
    crop = im[y0:y1, x0:x1]; g = grad[y0:y1, x0:x1]
    mask = fg_mask(crop, g, LOW_CONTRAST.get(aid, 60))
    bg = bg_fit(crop)
    ch_x = (np.abs(np.diff(crop, axis=1)).sum(2) > 20) & mask[:, 1:]
    ch_y = (np.abs(np.diff(crop, axis=0)).sum(2) > 20) & mask[1:, :]
    px, phx = period(ch_x.sum(0).astype(float), 4.12, 4.26)
    py, phy = period(ch_y.sum(1).astype(float), 3.97, 4.08)
    ox = (-phx / (2 * np.pi) * px) % px + 0.5; oy = (-phy / (2 * np.pi) * py) % py + 0.5
    xs = np.arange(ox - px, crop.shape[1], px); ys = np.arange(oy - py, crop.shape[0], py)
    H, W = len(ys) - 1, len(xs) - 1
    out = np.zeros((H, W, 4), np.uint8); bgn = np.zeros((H, W, 3))
    for j in range(H):
        for i in range(W):
            a0 = max(0, int(round(xs[i] + px * 0.3))); a1 = int(round(xs[i] + px * 0.7)) + 1
            b0 = max(0, int(round(ys[j] + py * 0.3))); b1 = int(round(ys[j] + py * 0.7)) + 1
            if a0 >= crop.shape[1] or b0 >= crop.shape[0] or a1 <= a0 or b1 <= b0: continue
            cm = mask[max(0, int(ys[j])):int(ys[j + 1]) + 1, max(0, int(xs[i])):int(xs[i + 1]) + 1]
            if cm.size == 0 or cm.mean() < 0.5: continue
            out[j, i, :3] = np.median(crop[b0:b1, a0:a1].reshape(-1, 3), axis=0); out[j, i, 3] = 255
            bgn[j, i] = bg[min(b0, bg.shape[0] - 1), min(a0, bg.shape[1] - 1)]
    for _ in range(2):  # peel backdrop-coloured silhouette fringe
        a = out[..., 3] > 0
        border = a & ~ndi.binary_erosion(a, structure=np.ones((3, 3)), border_value=0)
        close = np.linalg.norm(out[..., :3].astype(float) - bgn, axis=2) < 28
        out[border & close] = 0
    a = out[..., 3] > 0; lab, n = ndi.label(a, structure=np.ones((3, 3)))
    if n > 1:
        sizes = ndi.sum(a, lab, range(1, n + 1))
        out[~np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s >= 3])] = 0
    out = quantize(out)
    ys_, xs_ = np.nonzero(out[..., 3])
    return out[ys_.min():ys_.max() + 1, xs_.min():xs_.max() + 1]


def value_noise(n, cell, rng):
    g = n // cell
    lat = rng.uniform(-1, 1, size=(g + 1, g + 1)); lat[-1, :] = lat[0, :]; lat[:, -1] = lat[:, 0]
    y, x = np.mgrid[0:n, 0:n] / cell
    x0, y0 = x.astype(int), y.astype(int); fx, fy = x - x0, y - y0
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = lat[y0, x0] * (1 - sx) + lat[y0, x0 + 1] * sx
    b = lat[y0 + 1, x0] * (1 - sx) + lat[y0 + 1, x0 + 1] * sx
    return a * (1 - sy) + b * sy


def ground_tile(seed=7, metres=8.0):
    """Seamless grass in the sheet's grass palette: soft patches + leaf tufts."""
    rng = np.random.default_rng(seed)
    ramp = np.array([(38, 58, 30), (52, 78, 36), (66, 96, 40), (84, 116, 46), (108, 140, 56), (140, 168, 70)], np.uint8)
    n = int(metres * DENSITY["default"])
    v = 2.1 + value_noise(n, n // 4, rng) * 0.6 + value_noise(n, n // 16, rng) * 0.45
    img = ramp[np.clip(np.round(v), 1, 3).astype(int)].copy()
    tuft = [((0, 0), 4), ((-1, 1), 3), ((1, 1), 3), ((0, 1), 2), ((-1, 2), 1), ((1, 2), 1)]
    for _ in range(int(n * n / 30)):
        tx, ty = int(rng.integers(0, n)), int(rng.integers(0, n))
        lift = 1 if v[ty, tx] > 2.3 else 0
        for (dx, dy), shade in tuft if rng.random() < 0.55 else tuft[:1] + tuft[3:4]:
            img[(ty + dy) % n, (tx + dx) % n] = ramp[min(5, max(0, shade - 1 + lift))]
    for _ in range(int(n * n / 2200)):  # rare daisies and pebbles, as on the sheet
        tx, ty = int(rng.integers(0, n)), int(rng.integers(0, n))
        if rng.random() < 0.5:
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                img[(ty + dy) % n, (tx + dx) % n] = (236, 232, 222)
            img[ty, tx] = (232, 180, 64)
        else:
            img[ty, tx] = (120, 118, 124); img[ty, (tx + 1) % n] = (88, 86, 94)
    return img


def write_png(path: Path, rgba: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = cv2.COLOR_RGBA2BGRA if rgba.shape[2] == 4 else cv2.COLOR_RGB2BGR
    cv2.imwrite(str(path), cv2.cvtColor(rgba, mode))
    stub = path.with_name(path.name + ".import")
    if not stub.exists():
        stub.write_text(IMPORT_STUB)


def main():
    entries, previews = [], []
    for aid, cat, box, radius, weight in ASSETS:
        art = extract(aid, box)
        path = OUT / FOLDERS[cat] / aid / f"{aid}.png"
        write_png(path, art)
        bottom = np.nonzero(art[-1, :, 3])[0]
        anchor = [int(round((bottom.min() + bottom.max() + 1) / 2)) if len(bottom) else art.shape[1] // 2, art.shape[0]]
        density = DENSITY.get(cat, DENSITY["default"])
        entry = {"id": aid, "category": cat, "status": "approved",
                 "texture": "res://" + str(path.relative_to(ROOT / "game")),
                 "anchor_px": anchor, "world_height_m": round(art.shape[0] / density, 3),
                 "collision_radius_m": radius, "weight": weight,
                 "source": "reference:tools/world_props/source/world_assets_reference_v1.png"}
        if cat in COVER:
            entry["layer"] = "cover"
        entries.append(entry); previews.append(art)
    write_png(OUT / "terrain" / "grass_a.png", ground_tile())
    MANIFEST.write_text(json.dumps({"schema": 1, "density": MAIN_DENSITY, "cover_density": COVER_DENSITY,
                                    "props": entries}, indent=2) + "\n")
    if "--preview" in sys.argv:
        scale = 4; cols = 10; cell = 64 * scale
        rows = (len(previews) + cols - 1) // cols
        sheet = np.zeros((rows * cell, cols * cell, 3), np.uint8); sheet[:] = (48, 62, 40)
        for k, art in enumerate(previews):
            a = cv2.resize(art, (art.shape[1] * scale, art.shape[0] * scale), interpolation=cv2.INTER_NEAREST)[:cell, :cell]
            h, w = a.shape[:2]; r, c = divmod(k, cols); y = r * cell + cell - h; x = c * cell + (cell - w) // 2
            al = a[..., 3:4] / 255.0
            sheet[y:y + h, x:x + w] = (sheet[y:y + h, x:x + w] * (1 - al) + a[..., :3] * al).astype(np.uint8)
        cv2.imwrite(sys.argv[sys.argv.index("--preview") + 1], sheet[:, :, ::-1])
    print(f"imported {len(entries)} assets + ground tile")


if __name__ == "__main__":
    main()
