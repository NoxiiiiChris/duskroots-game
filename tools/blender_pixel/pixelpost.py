"""Deterministic pixel post-processing (plain Python + Pillow, no Blender needed).

raw logical render -> alpha cleanup -> palette quantization -> NN integer upscale
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image


def clean_alpha(img: Image.Image, threshold: int) -> Image.Image:
    """Binary alpha: {0,255}. Colour of dropped pixels is zeroed for clean PNGs."""
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= threshold else (0, 0, 0, 0)
    return img


def build_palette(images: list[Image.Image], limit: int) -> list[tuple[int, int, int]]:
    """One deterministic palette shared by every frame of a character (median cut over all opaque pixels)."""
    counts: dict[tuple[int, int, int], int] = {}
    for img in images:
        for r, g, b, a in img.get_flattened_data():
            if a:
                counts[(r, g, b)] = counts.get((r, g, b), 0) + 1
    colours = sorted(counts)
    if len(colours) <= limit:
        return colours
    strip = Image.new("RGB", (len(colours), 1))
    strip.putdata(colours)
    # weight by frequency by repeating rows proportional to log count would be non-trivial; median cut
    # on the unique colour set keeps rare bright marks/gloss, which matters for this character.
    q = strip.quantize(colors=limit, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = q.getpalette()[: limit * 3]
    return sorted({tuple(pal[i:i + 3]) for i in range(0, len(pal), 3)})


def apply_palette(img: Image.Image, palette: list[tuple[int, int, int]],
                  keep: set[tuple[int, int, int]] | None = None) -> Image.Image:
    """Nearest palette colour per opaque pixel; colours in `keep` stay unchanged."""
    out = img.copy()
    px = out.load()
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if not a:
                continue
            key = (r, g, b)
            if keep and key in keep:
                continue
            if key not in cache:
                cache[key] = min(palette, key=lambda p: (p[0] - r) ** 2 + (p[1] - g) ** 2 + (p[2] - b) ** 2)
            px[x, y] = (*cache[key], 255)
    return out


def upscale(img: Image.Image, factor: int) -> Image.Image:
    return img.resize((img.width * factor, img.height * factor), Image.Resampling.NEAREST)


def process_frames(raw_paths: list[Path], profile: dict, fixed_palette: list | None = None,
                   style: dict | None = None) -> tuple[list[Image.Image], list[Image.Image], list]:
    """Returns (logical_frames, final_frames, palette).

    A character-level fixed palette (character.json "palette") keeps every
    animation on identical colours; without one, a shared median-cut palette is
    derived from this frame set. Supersampled renders are reduced with pixelize()
    (style = character "style" + "bands").
    """
    cleaned = [clean_alpha(Image.open(p), profile["alpha_threshold"]) for p in raw_paths]
    if style and style.get("prequantize") and fixed_palette:
        # texture-coloured creatures: snap the supersampled render to the palette first, so the
        # majority reduction counts palette colours; the reserved bands are exact and stay out
        bands = style["bands"]
        keep = {tuple(bands[style[k]]) for k in ("energy_band", "face_band", "outline_band")}
        cleaned = [apply_palette(c, [tuple(p) for p in fixed_palette if tuple(p) not in keep], keep)
                   for c in cleaned]
    ss = profile.get("supersample", 1)
    if ss > 1 or profile.get("line_mode") == "thin_1px":
        bands = style["bands"]
        line, face = tuple(bands[style["energy_band"]]), tuple(bands[style["face_band"]])
        outline = tuple(bands[style["outline_band"]]) if profile.get("outline") == "inner_dark" else None
        cleaned = [pixelize(c, ss, line, face, outline, outline_width=profile.get("outline_width", 1))
                   for c in cleaned]
    if fixed_palette:
        palette = [tuple(c) for c in fixed_palette]
    else:
        palette = build_palette(cleaned, profile["palette_limit"])
    logical = [apply_palette(c, palette) for c in cleaned]
    if style and style.get("cel"):
        cel = style["cel"]
        bands = style["bands"]
        keep = {tuple(bands[b]) for b in bands} | {tuple(c) for c in cel.get("keep", [])}
        logical = [cel_tones(l, cel, keep) for l in logical]
        palette = palette + [tuple(c) for c in (*cel["tones"], cel["rim"]) if tuple(c) not in palette]
    final = [upscale(l, profile["integer_scale"]) for l in logical]
    return logical, final, palette


def _luma(c) -> float:
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def cel_tones(img: Image.Image, cel: dict, keep: set) -> Image.Image:
    """Hand-pixelled look for dark texture-coloured creatures (Fadenfuchs, user decision
    2026-09-27, variant B): every body colour darker than cel["max_luma"] (not in `keep`)
    becomes one of three hard tones by fixed luma thresholds (fixed, so the tone areas do not
    flicker between frames), lone tone pixels take their neighbours' majority
    (cel["iterations"] passes, a pixel needs cel["min_same"] equal 8-neighbours), and body
    pixels right below the silhouette top (transparent or outline above) get a 1-px rim light
    (shadow -> light, else cel["rim"])."""
    shadow, base, light = (tuple(c) for c in cel["tones"])
    rim = tuple(cel["rim"])
    t0, t1 = cel["thresholds"]
    outline = tuple(cel["outline"])
    tones = {shadow, base, light}
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    out = img.copy()
    o = out.load()
    for y in range(h):
        for x in range(w):
            c = px[x, y]
            if c[3] > 127 and c[:3] not in keep and _luma(c) < cel["max_luma"]:
                lu = _luma(c)
                o[x, y] = (shadow if lu < t0 else base if lu < t1 else light) + (255,)
    for _ in range(cel.get("iterations", 2)):
        src = out.copy()
        s = src.load()
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = s[x, y][:3]
                if c not in tones or s[x, y][3] < 128:
                    continue
                counts: dict = {}
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        n = s[x + dx, y + dy]
                        if (dx or dy) and n[3] > 127 and n[:3] in tones:
                            counts[n[:3]] = counts.get(n[:3], 0) + 1
                if counts.get(c, 0) < cel.get("min_same", 2) and counts:
                    o[x, y] = max(sorted(counts), key=lambda k: counts[k]) + (255,)
    src = out.copy()
    s = src.load()
    for y in range(1, h):
        for x in range(w):
            c = s[x, y]
            if c[3] < 128 or c[:3] not in tones:
                continue
            up = s[x, y - 1]
            if up[3] < 128 or up[:3] == outline:
                o[x, y] = (light if c[:3] == shadow else rim) + (255,)
    return out


# ------------------------------------------------------------------ pixel-art finishing (profile options)
def majority_downsample(img: Image.Image, factor: int, priority: list[tuple[int, int, int]] | None = None
                        ) -> Image.Image:
    """Supersampled render -> logical size: each block takes its most frequent colour (alpha by majority).

    Colours listed in `priority` (energy lines, face) win if present in a block, so thin
    markings survive the reduction.
    """
    img = img.convert("RGBA")
    w, h = img.width // factor, img.height // factor
    src = img.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = out.load()
    prio = set(priority or [])
    for y in range(h):
        for x in range(w):
            counts: dict = {}
            opaque = 0
            for j in range(factor):
                for i in range(factor):
                    p = src[x * factor + i, y * factor + j]
                    if p[3] >= 128:
                        opaque += 1
                        counts[p[:3]] = counts.get(p[:3], 0) + 1
            if opaque * 2 < factor * factor:
                continue
            hit = [c for c in counts if c in prio]
            c = max(hit, key=lambda k: counts[k]) if hit else max(sorted(counts), key=lambda k: counts[k])
            dst[x, y] = (*c, 255)
    return out


_N8 = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
_N4 = [(0, -1), (-1, 0), (1, 0), (0, 1)]


def inner_outline(img: Image.Image, colour: tuple[int, int, int], keep: list[tuple[int, int, int]],
                  width: int = 1) -> Image.Image:
    """Silhouette pixels within `width` px (4-neighbourhood steps) of transparency become the outline colour.

    Rings beyond the first skip marking pixels and only follow the silhouette, so
    energy lines that reach the edge stay intact.
    """
    out = img.copy()
    w, h = img.size
    keep = set(keep)
    edge = {(x, y) for y in range(h) for x in range(w) if not img.getpixel((x, y))[3]}
    ring = edge
    for _ in range(width):
        src = out.load()
        nxt = set()
        for x, y in ring:
            for dx, dy in _N4:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in edge:
                    p = src[nx, ny]
                    if p[3] and p[:3] not in keep:
                        nxt.add((nx, ny))
        # frame border counts as transparency
        if ring is edge:
            nxt |= {(x, y) for y in range(h) for x in range(w) if (x in (0, w - 1) or y in (0, h - 1))
                    and src[x, y][3] and src[x, y][:3] not in keep}
        for x, y in nxt:
            src[x, y] = (*colour, 255)
        edge |= nxt
        ring = nxt
    return out


def cleanup(img: Image.Image, line_colours: list[tuple[int, int, int]]) -> Image.Image:
    """Remove orphan pixels (no same-colour 8-neighbour) and close 1-px gaps in marking lines."""
    out = img.copy()
    src, dst = img.load(), out.load()
    w, h = img.size
    lines = set(line_colours)

    def at(x, y):
        return src[x, y] if 0 <= x < w and 0 <= y < h else (0, 0, 0, 0)

    for y in range(h):
        for x in range(w):
            p = at(x, y)
            if not p[3]:
                continue
            neigh = [at(x + dx, y + dy) for dx, dy in _N8]
            opaque = [n for n in neigh if n[3]]
            if p[:3] in lines:
                if not any(n[:3] == p[:3] for n in neigh):  # orphan speck of a line
                    others = [n[:3] for n in opaque if n[:3] not in lines]
                    if others:
                        dst[x, y] = (*max(set(others), key=others.count), 255)
                continue
            # gap closing: a non-line pixel between two opposite line pixels becomes line
            for (ax, ay), (bx, by) in (((-1, 0), (1, 0)), ((0, -1), (0, 1))):
                a, b = at(x + ax, y + ay), at(x + bx, y + by)
                if a[3] and b[3] and a[:3] == b[:3] and a[:3] in lines:
                    dst[x, y] = a
                    break
            else:
                same = sum(1 for n in opaque if n[:3] == p[:3])
                if same == 0 and len(opaque) >= 7:  # single-pixel shading noise
                    others = [n[:3] for n in opaque if n[:3] not in lines]
                    if others:
                        dst[x, y] = (*max(set(others), key=others.count), 255)
    return out


def finish(img: Image.Image, profile: dict, style: dict) -> Image.Image:
    """Apply the profile's pixel-art finishing steps to a logical, paletted frame."""
    lines = [tuple(c) for c in style.get("line_colours", [])]
    if profile.get("cleanup"):
        img = cleanup(img, lines)
    if profile.get("outline") == "inner_dark":
        img = inner_outline(img, tuple(style["outline_colour"]), lines)
    return img


def _thin(mask: list[list[bool]]) -> list[list[bool]]:
    """Zhang-Suen thinning -> 1-px skeleton (pixel-perfect line width)."""
    h, w = len(mask), len(mask[0])
    m = [row[:] for row in mask]

    def nb(x, y):
        g = lambda xx, yy: 1 if 0 <= xx < w and 0 <= yy < h and m[yy][xx] else 0  # noqa: E731
        return [g(x, y - 1), g(x + 1, y - 1), g(x + 1, y), g(x + 1, y + 1),
                g(x, y + 1), g(x - 1, y + 1), g(x - 1, y), g(x - 1, y - 1)]
    changed = True
    while changed:
        changed = False
        for step in (0, 1):
            drop = []
            for y in range(h):
                for x in range(w):
                    if not m[y][x]:
                        continue
                    p = nb(x, y)
                    b = sum(p)
                    a = sum(1 for i in range(8) if p[i] == 0 and p[(i + 1) % 8] == 1)
                    if not (2 <= b <= 6 and a == 1):
                        continue
                    if step == 0 and p[0] * p[2] * p[4] == 0 and p[2] * p[4] * p[6] == 0:
                        drop.append((x, y))
                    if step == 1 and p[0] * p[2] * p[6] == 0 and p[0] * p[4] * p[6] == 0:
                        drop.append((x, y))
            for x, y in drop:
                m[y][x] = False
            changed = changed or bool(drop)
    return m


def _prune_spurs(m: list[list[bool]], length: int) -> list[list[bool]]:
    """Remove side branches up to `length` px (end points next to a junction) -> calmer lines."""
    h, w = len(m), len(m[0])
    m = [row[:] for row in m]

    def deg(x, y):
        return sum(1 for dx, dy in _N8 if 0 <= x + dx < w and 0 <= y + dy < h and m[y + dy][x + dx])
    for _ in range(length):
        ends = []
        for y in range(h):
            for x in range(w):
                if m[y][x] and deg(x, y) == 1:
                    # only prune if this end belongs to a short branch that meets a junction
                    path, (px, py), prev = [(x, y)], (x, y), None
                    for _step in range(length):
                        nxt = [(px + dx, py + dy) for dx, dy in _N8 if 0 <= px + dx < w and 0 <= py + dy < h
                               and m[py + dy][px + dx] and (px + dx, py + dy) not in path]
                        if len(nxt) != 1:
                            break
                        px, py = nxt[0]
                        if deg(px, py) >= 3:
                            ends.append((x, y))
                            break
                        path.append((px, py))
        if not ends:
            break
        for x, y in ends:
            m[y][x] = False
    return m


def pixelize(hi: Image.Image, factor: int, line: tuple[int, int, int], face: tuple[int, int, int],
             outline: tuple[int, int, int] | None, min_line: int = 3, spur: int = 2,
             outline_width: int = 1) -> Image.Image:
    """Supersampled render -> pixel-art logical frame.

    Body colours: majority of non-marking pixels per block (stable clusters, no
    point-sampling noise). Energy lines: any-coverage mask thinned to a 1-px
    skeleton, specks shorter than `min_line` removed. Face: blocks with >= half
    face pixels. Optional dark inner outline on the silhouette.
    """
    hi = hi.convert("RGBA")
    w, h = hi.width // factor, hi.height // factor
    src = hi.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dst = out.load()
    lmask = [[False] * w for _ in range(h)]
    fmask = [[False] * w for _ in range(h)]
    half = factor * factor / 2
    for y in range(h):
        for x in range(w):
            counts: dict = {}
            opaque = nline = nface = 0
            for j in range(factor):
                for i in range(factor):
                    p = src[x * factor + i, y * factor + j]
                    if p[3] < 128:
                        continue
                    opaque += 1
                    c = p[:3]
                    if c == line:
                        nline += 1
                    elif c == face:
                        nface += 1
                    else:
                        counts[c] = counts.get(c, 0) + 1
            if opaque < half:
                continue
            body = max(sorted(counts), key=lambda k: counts[k]) if counts else (line if nline >= nface else face)
            dst[x, y] = (*body, 255)
            lmask[y][x] = nline > 0
            fmask[y][x] = nface >= half
    skel = _prune_spurs(_thin(lmask), spur)
    # drop tiny specks (connected components smaller than min_line)
    seen = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if not skel[y][x] or seen[y][x]:
                continue
            comp, stack = [], [(x, y)]
            seen[y][x] = True
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx, dy in _N8:
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and skel[ny][nx] and not seen[ny][nx]:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            if len(comp) >= min_line:
                for cx, cy in comp:
                    if dst[cx, cy][3]:
                        dst[cx, cy] = (*line, 255)
    for y in range(h):
        for x in range(w):
            if fmask[y][x] and dst[x, y][3]:
                dst[x, y] = (*face, 255)
    if outline:
        out = inner_outline(out, outline, [line, face], outline_width)
    return out
