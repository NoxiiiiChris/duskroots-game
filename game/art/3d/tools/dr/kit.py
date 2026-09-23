"""Reusable sub-assemblies: the actual construction vocabulary of the kit.

Everything a Duskroot asset is made of lives here — board runs, timber
frames, shingle courses, stave barrels, spoked wheels, stone coursing, rope,
hinges, foliage masses. Generators compose these instead of re-deriving
geometry, which is what makes a barn wall and a crate lid look like they were
built by the same hands.

All helpers take an `Asset` and write into it; they never create objects.
"""

from __future__ import annotations

import math

from . import spec

TAU = math.tau
R = math.radians

WOOD_TONES = ("Wood_Warm", "Wood_Light", "Wood_Warm", "Wood_Weathered",
              "Wood_Warm", "Wood_Dark")


def wood_tone(a, i, tones=WOOD_TONES):
    """Deterministic tone rotation so neighbouring boards never match exactly."""
    return tones[(i + int(a.rng.random() * 0) ) % len(tones)]


# ================================================================ boards ====

def board_run(a, *, length, count, pitch, thickness=spec.PLANK_T,
              width=None, mat="Wood_Warm", tones=None, origin=(0, 0, 0),
              axis="X", along="Z", gap_jitter=0.006, tilt_jitter=0.0,
              bevel=spec.BEVEL_FINE, detail=False):
    """A run of boards.

    `axis` is the board's long axis; `along` is the direction they stack in.
    Per-board jitter in offset, thickness and tone gives the hand-built read
    that a single extruded slab cannot.
    """
    width = width if width is not None else pitch * 0.94
    ox, oy, oz = origin
    for i in range(count):
        off = i * pitch + a.j(gap_jitter)
        t = thickness * (1.0 + a.j(0.10))
        w = width * (1.0 + a.j(0.03))
        m = tones[i % len(tones)] if tones else mat
        tilt = a.j(tilt_jitter) if tilt_jitter else 0.0
        if along == "Z":
            loc = (ox, oy, oz + off)
            rot = (0, 0, tilt)
            size = (length, w, t) if axis == "X" else (w, length, t)
        elif along == "Y":
            loc = (ox, oy + off, oz)
            rot = (tilt, 0, 0)
            size = (length, t, w) if axis == "X" else (w, t, length)
        else:  # along X
            loc = (ox + off, oy, oz)
            rot = (0, tilt, 0)
            size = (t, length, w) if axis == "Y" else (t, w, length)
        a.box(size, m, loc=loc, rot=rot, bevel=bevel, detail=detail)


def plank_panel(a, *, width, height, thickness=0.045, mat=None, tones=None,
                origin=(0, 0, 0), plank_w=0.20, vertical=True, ledger=True,
                ledger_mat="Wood_Dark", gap=0.012):
    """A panel of butted boards with optional ledger braces on the back.

    Panel is centred on X, rises from `origin` along Z, thickness along Y.
    `vertical` boards divide the width; horizontal boards divide the height.
    """
    tones = tones or ("Wood_Warm", "Wood_Light", "Wood_Weathered", "Wood_Warm")
    ox, oy, oz = origin
    span = width if vertical else height
    n = max(1, int(round(span / (plank_w + gap))))
    step = span / n
    for i in range(n):
        w = step - gap + a.j(0.004)
        t = thickness * (1.0 + a.j(0.09))
        m = mat or tones[i % len(tones)]
        if vertical:
            a.box((w, t, height), m,
                  loc=(ox - width / 2 + step * (i + 0.5), oy, oz + height / 2),
                  bevel=spec.BEVEL_FINE)
        else:
            a.box((width, t, w), m,
                  loc=(ox, oy, oz + step * (i + 0.5)), bevel=spec.BEVEL_FINE)
    if ledger:
        for zf in (0.18, 0.82):
            a.box((width * 0.96, thickness * 1.1, 0.09), ledger_mat,
                  loc=(ox, oy - thickness * 0.9, oz + height * zf),
                  bevel=spec.BEVEL_FINE, detail=True)


# ========================================================== timber frame ====

def timber_frame(a, *, width, height, thickness=0.14, mat="Wood_Dark",
                 origin=(0, 0, 0), posts=True, braces=True, mid_rail=False,
                 depth=None):
    """Half-timbered exterior frame: sill, plate, corner posts, diagonal braces."""
    depth = depth if depth is not None else thickness
    ox, oy, oz = origin
    hw = width / 2
    # sill + plate
    a.box((width, depth, thickness), mat, loc=(ox, oy, oz + thickness / 2),
          bevel=spec.BEVEL_FINE)
    a.box((width, depth, thickness), mat,
          loc=(ox, oy, oz + height - thickness / 2), bevel=spec.BEVEL_FINE)
    if posts:
        for sx in (-1, 1):
            a.box((thickness, depth, height - thickness * 2), mat,
                  loc=(ox + sx * (hw - thickness / 2), oy, oz + height / 2),
                  bevel=spec.BEVEL_FINE)
    if mid_rail:
        a.box((width - thickness * 2, depth, thickness * 0.8), mat,
              loc=(ox, oy, oz + height * 0.55), bevel=spec.BEVEL_FINE)
    if braces:
        # Sized by horizontal run, not diagonal length, so a brace can never
        # push past the module's own grid cell and clash with its neighbour.
        run = min(width * 0.30, (height - thickness * 2) * 0.42)
        diag = run * math.sqrt(2.0)
        for sx in (-1, 1):
            a.box((thickness * 0.8, depth * 0.92, diag), mat,
                  loc=(ox + sx * (hw - thickness - run / 2), oy,
                       oz + thickness + run / 2),
                  rot=(0, sx * R(45), 0), bevel=spec.BEVEL_FINE, detail=True)


def stud_row(a, *, width, height, count=3, thickness=0.10, depth=0.12,
             mat="Wood_Dark", origin=(0, 0, 0)):
    ox, oy, oz = origin
    for i in range(count):
        x = -width / 2 + width * (i + 1) / (count + 1)
        a.box((thickness, depth, height), mat, loc=(ox + x, oy, oz + height / 2),
              bevel=spec.BEVEL_FINE, detail=True)


# ================================================================ roofing ===

def shingle_field(a, *, width, run, origin=(0, 0, 0), pitch_deg=spec.ROOF_PITCH,
                  course=0.27, mat="Roof_Shingle", tones=None, tile_w=0.34,
                  thickness=0.035, side=1, jitter=0.012):
    """Overlapping shingle courses on one roof slope.

    The slope starts at `origin` (eave, on the ridge axis at X=0) and climbs
    `run` metres up the rake toward the ridge. `side` is +1 or -1 for which
    way the slope faces along Y.
    """
    tones = tones or (mat, "Wood_Dark", mat, "Wood_Weathered")
    ang = R(pitch_deg)
    ox, oy, oz = origin
    n = max(1, int(round(run / course)))
    step = run / n
    ncols = max(1, int(round(width / tile_w)))
    cw = width / ncols
    nrm_y = -math.sin(ang) * side
    nrm_z = math.cos(ang)
    for c in range(n):
        d = step * (c + 0.5)
        lift = (c % 4) * 0.013      # exceeds the tile thickness jitter
        y = oy + side * d * math.cos(ang) + nrm_y * lift
        z = oz + d * math.sin(ang) + nrm_z * lift
        stagger = (cw / 2) if c % 2 else 0.0
        # Nudge each course's verge in by a hair: consecutive courses overlap
        # along the slope, so a shared verge plane z-fights the whole way up.
        verge = 0.004 * (c % 3)
        lo_x, hi_x = ox - width / 2 + verge, ox + width / 2 - verge
        for k in range(-1, ncols + 1):
            x0 = lo_x + cw * k + stagger
            x1 = x0 + cw * 0.94
            # Clip each tile to the module cell: a staggered course must not
            # spill into the neighbouring module when the kit is tiled.
            cx0, cx1 = max(x0, lo_x), min(x1, hi_x)
            w = cx1 - cx0
            if w <= 0.03:
                continue
            tone = tones[(c * 3 + (k % len(tones))) % len(tones)]
            a.box((w, step * 1.34, thickness * (1 + a.j(0.08))), tone,
                  loc=((cx0 + cx1) / 2, y, z + thickness * 0.6),
                  rot=(side * ang, 0, 0), bevel=0.0, detail=True)


def roof_plane(a, *, width, run, origin=(0, 0, 0), pitch_deg=spec.ROOF_PITCH,
               thickness=0.09, mat="Wood_Dark", side=1, inset=0.02):
    """The solid deck under a shingle or thatch field.

    Held slightly narrower than the covering so the verge tiles overhang it
    instead of sharing a plane with it.
    """
    ang = R(pitch_deg)
    ox, oy, oz = origin
    d = run / 2
    a.box((width - inset * 2, run, thickness), mat,
          loc=(ox, oy + side * d * math.cos(ang), oz + d * math.sin(ang)),
          rot=(side * ang, 0, 0), bevel=spec.BEVEL_FINE)


def thatch_field(a, *, width, run, origin=(0, 0, 0), pitch_deg=spec.ROOF_PITCH,
                 course=0.32, side=1, mat="Thatch", under="Thatch"):
    """Reed thatch: each course is a row of rounded bundles laid across the
    slope. Boxes, however chamfered, read as tiles; the cylindrical courses
    give thatch its stacked horizontal shadow lines."""
    ang = R(pitch_deg)
    ox, oy, oz = origin
    n = max(1, int(round(run / course)))
    step = run / n
    # Solid straw body under the bundles so no gap can show through.
    a.box((width - 0.05, run, 0.14), under,
          loc=(ox, oy + side * run / 2 * math.cos(ang),
               oz + run / 2 * math.sin(ang) + 0.03),
          rot=(side * ang, 0, 0), bevel=0.02)
    segs = max(2, int(width / 1.15))
    sw = width / segs
    for c in range(n):
        d = step * (c + 0.5)
        y = oy + side * d * math.cos(ang)
        z = oz + d * math.sin(ang)
        # Stagger the verge per course *and* per slope: at the ridge the two
        # opposing slopes otherwise end in one plane.
        trim = ((c + (0 if side > 0 else 1)) % 3) * 0.013 + \
               (0.007 if side < 0 else 0.0)
        for k in range(segs):
            x = ox - width / 2 + sw * (k + 0.5)
            r = step * 0.66 * (1.0 + a.j(0.12))
            a.cyl(r, sw * 1.01 - trim, mat,
                  loc=(x, y + side * a.j(0.012), z + r * 0.42 + a.j(0.010)),
                  rot=(0, R(90), a.j(R(1.0))), segments=7, bevel=0.0,
                  detail=True)
    # Cut, thick straw edge at the eave.
    a.cyl(step * 0.78, width - 0.02, mat, loc=(ox, oy + side * 0.05, oz + 0.06),
          rot=(0, R(90), 0), segments=9, bevel=0.0)


def ridge_cap(a, *, width, height, origin=(0, 0, 0), mat="Roof_Shingle",
              depth=0.34, count=None):
    ox, oy, oz = origin
    count = count or max(1, int(round(width / 0.34)))
    cw = width / count
    for i in range(count):
        x = ox - width / 2 + cw * (i + 0.5)
        a.prism([(-depth / 2, 0), (depth / 2, 0), (0, height)], cw * 0.94, mat,
                loc=(x, oy, oz), axis="X", bevel=0.008, detail=True)


def gable_wall(a, *, width, height, pitch_deg=spec.ROOF_PITCH, thickness=0.16,
               origin=(0, 0, 0), mat="Plaster_Cream"):
    """Triangular gable infill above the wall plate."""
    ang = R(pitch_deg)
    peak = (width / 2) * math.tan(ang)
    ox, oy, oz = origin
    a.prism([(-width / 2, 0), (width / 2, 0), (0, peak)], thickness, mat,
            loc=(ox, oy, oz), axis="Y", bevel=spec.BEVEL_FINE)
    return peak


def bargeboard(a, *, width, pitch_deg=spec.ROOF_PITCH, origin=(0, 0, 0),
               mat="Wood_Dark", thickness=0.05, depth=0.16, side=1):
    ang = R(pitch_deg)
    ox, oy, oz = origin
    run = (width / 2) / math.cos(ang)
    for sx in (-1, 1):
        # The two rakes cross at the apex; a 5 mm depth offset keeps them out
        # of one another's plane there.
        a.box((run, thickness, depth), mat,
              loc=(ox + sx * width / 4, oy + sx * 0.005,
                   oz + (width / 4) * math.tan(ang) + depth / 2),
              rot=(0, sx * ang, 0), bevel=spec.BEVEL_FINE, detail=True)


# ================================================================= stone ====

def stone_course(a, *, width, height, depth=0.22, origin=(0, 0, 0),
                 course_h=0.28, mat="Stone_Grey", tones=None, gap=0.02,
                 axis="X"):
    """Irregular coursed rubble; blocks vary in length, depth and tone."""
    tones = tones or ("Stone_Grey", "Stone_Warm", "Stone_Grey", "Stone_Dark")
    ox, oy, oz = origin
    rows = max(1, int(round(height / course_h)))
    rh = height / rows
    for r in range(rows):
        z = oz + rh * (r + 0.5)
        x = -width / 2
        i = 0
        while x < width / 2 - 0.02:
            bl = min(a.rng.uniform(0.30, 0.62), width / 2 - x)
            if bl < 0.06:
                break
            cx = x + bl / 2
            d = depth * (1.0 + a.j(0.10))
            m = tones[(r * 2 + i) % len(tones)]
            size = (bl - gap, d, rh - gap) if axis == "X" else (d, bl - gap, rh - gap)
            loc = (ox + cx, oy + a.j(0.012), z) if axis == "X" else \
                  (ox + a.j(0.012), oy + cx, z)
            a.box(size, m, loc=loc, rot=(0, 0, a.j(R(1.2))),
                  bevel=0.016, detail=True)
            x += bl
            i += 1


def foundation(a, *, width, depth, height=spec.FOUND_H, origin=(0, 0, 0),
               mat="Stone_Warm", overhang=0.06, overhang_x=None, ends=True):
    """Stone plinth. `overhang_x=0` keeps a run tileable end to end."""
    oxh = overhang if overhang_x is None else overhang_x
    ox, oy, oz = origin
    w = width + oxh * 2
    d = depth + overhang * 2
    a.box((w, d, height), mat, loc=(ox, oy, oz + height / 2),
          bevel=spec.BEVEL_BOLD)
    for dy in (d / 2, -d / 2):
        stone_course(a, width=w, height=height * 0.92, depth=0.16,
                     origin=(ox, oy + dy, oz + height * 0.04),
                     course_h=height * 0.46, mat=mat)
    if ends:
        for dx in (w / 2, -w / 2):
            stone_course(a, width=d, height=height * 0.92, depth=0.16,
                         origin=(ox + dx, oy, oz + height * 0.04),
                         course_h=height * 0.46, mat=mat, axis="Y")


# =============================================================== joinery ====

def peg_row(a, *, count, spacing, origin=(0, 0, 0), radius=0.016, depth=0.03,
            mat="Metal_Iron", rot=(R(90), 0, 0)):
    ox, oy, oz = origin
    for i in range(count):
        x = ox + (i - (count - 1) / 2) * spacing
        a.cyl(radius, depth, mat, loc=(x, oy, oz), rot=rot, segments=8,
              bevel=0.003, detail=True)


def hinge(a, *, origin=(0, 0, 0), length=0.22, mat="Metal_Iron", flip=1):
    ox, oy, oz = origin
    a.box((length, 0.022, 0.055), mat, loc=(ox + flip * length / 2, oy, oz),
          bevel=0.005, detail=True)
    a.cyl(0.026, 0.075, mat, loc=(ox, oy, oz), rot=(R(90), 0, 0), segments=10,
          bevel=0.004, detail=True)
    peg_row(a, count=2, spacing=length * 0.55,
            origin=(ox + flip * length / 2, oy - 0.016, oz), radius=0.011,
            depth=0.016, mat=mat)


def latch(a, *, origin=(0, 0, 0), mat="Metal_Iron"):
    ox, oy, oz = origin
    a.box((0.15, 0.02, 0.035), mat, loc=(ox, oy, oz), rot=(0, 0, R(-14)),
          bevel=0.005, detail=True)
    a.cyl(0.017, 0.05, mat, loc=(ox - 0.06, oy, oz), rot=(R(90), 0, 0),
          segments=8, bevel=0.003, detail=True)


def bracket(a, *, origin=(0, 0, 0), size=0.20, mat="Metal_Iron", rot=(0, 0, 0)):
    ox, oy, oz = origin
    a.box((size, 0.02, 0.05), mat, loc=(ox, oy, oz), rot=rot, bevel=0.004,
          detail=True)


def rope_coil(a, *, radius=0.09, turns=3, origin=(0, 0, 0), mat="Rope",
              thickness=0.022, segments=12):
    ox, oy, oz = origin
    for t in range(turns):
        z = oz + t * thickness * 1.9
        a.tube(radius + t * 0.004, thickness * 1.7, thickness, mat,
               loc=(ox, oy, z), segments=segments, detail=True)


def rope_line(a, *, start, end, mat="Rope", radius=0.014, sag=0.0, seg=1):
    """Straight (or lightly sagged) rope/cable between two points."""
    import mathutils
    s = mathutils.Vector(start)
    e = mathutils.Vector(end)
    if seg <= 1 or sag == 0.0:
        mid = (s + e) / 2
        d = e - s
        length = d.length
        if length < 1e-5:
            return
        yaw = math.atan2(d.y, d.x)
        pitch = math.asin(max(-1, min(1, d.z / length)))
        a.cyl(radius, length, mat, loc=tuple(mid),
              rot=(0, R(90) - pitch, yaw), segments=8, bevel=0.0, detail=True)
        return
    prev = s
    for i in range(1, seg + 1):
        t = i / seg
        p = s.lerp(e, t)
        p.z -= math.sin(math.pi * t) * sag
        rope_line(a, start=tuple(prev), end=tuple(p), mat=mat, radius=radius)
        prev = p


# ============================================================== vessels =====

def stave_barrel(a, *, radius=0.28, height=0.72, staves=14, bulge=0.045,
                 origin=(0, 0, 0), mat="Wood_Warm", tones=None,
                 hoop_mat="Metal_Iron", hoops=(0.14, 0.5, 0.86), open_top=False,
                 lid_mat=None):
    """A cooper's barrel built from individual tapered staves plus iron hoops.

    A revolved smooth surface reads as a blob at game scale; discrete staves
    keep the silhouette and the specular breakup that sell the object.
    """
    tones = tones or ("Wood_Warm", "Wood_Light", "Wood_Warm", "Wood_Weathered")
    ox, oy, oz = origin
    st_w = TAU * radius / staves * 1.06   # slight overlap: no open slots
    for i in range(staves):
        ang = TAU * i / staves
        r_mid = radius + bulge
        cx = ox + math.cos(ang) * (r_mid - 0.02)
        cy = oy + math.sin(ang) * (r_mid - 0.02)
        a.add(_stave_bm(st_w, height, bulge, a), tones[i % len(tones)],
              loc=(cx, cy, oz + height / 2), rot=(0, 0, ang))
    for h in hoops:
        # The stave surface sits at (radius + bulge - 0.02) + sin(pi*h)*bulge;
        # the hoop must clear that or it disappears inside the barrel.
        rr = (radius + bulge - 0.02) + math.sin(math.pi * h) * bulge + 0.014
        a.tube(rr, 0.055, 0.020, hoop_mat, loc=(ox, oy, oz + height * h),
               segments=max(12, staves), detail=True)
    if not open_top:
        a.cyl(radius * 0.94, 0.05, lid_mat or "Wood_Light",
              loc=(ox, oy, oz + height - 0.03), segments=staves, bevel=0.008)
    else:
        a.cyl(radius * 0.88, 0.04, "Wood_Dark",
              loc=(ox, oy, oz + 0.06), segments=staves, bevel=0.006)


def _stave_bm(width, height, bulge, a):
    """One barrel stave: a board bowed outward at its middle."""
    from . import core
    import bmesh
    from mathutils import Vector
    bm = bmesh.new()
    t = 0.035
    steps = 3
    rings = []
    for s in range(steps + 1):
        f = s / steps
        z = -height / 2 + height * f
        out = math.sin(math.pi * f) * bulge
        w = width * (0.80 + 0.20 * math.sin(math.pi * f))
        rings.append([
            Vector((out, -w / 2, z)), Vector((out, w / 2, z)),
            Vector((out - t, w / 2 * 0.96, z)), Vector((out - t, -w / 2 * 0.96, z)),
        ])
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    for s in range(steps):
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((vs[s][k], vs[s][j], vs[s + 1][j], vs[s + 1][k]))
    bm.faces.new(list(reversed(vs[0])))
    bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=0.006,
                    offset_type="OFFSET", segments=1, profile=0.5,
                    affect="EDGES", clamp_overlap=True)
    for f in bm.faces:
        f.smooth = False
    return bm


def bucket(a, *, radius=0.14, height=0.22, origin=(0, 0, 0), mat="Wood_Warm",
           handle=True, taper=0.78):
    ox, oy, oz = origin
    oz += 0.006   # never share a base plane with the object it stands on
    a.lathe([(radius * taper, 0.0), (radius * taper + 0.006, 0.02),
             (radius, height * 0.9), (radius, height)],
            mat, loc=(ox, oy, oz), segments=14, close_bottom=True)
    for h in (0.16, 0.82):
        a.tube(radius * (taper + (1 - taper) * h) + 0.008, 0.03, 0.012,
               "Metal_Iron", loc=(ox, oy, oz + height * h), segments=14,
               detail=True)
    if handle:
        a.add(_arc_bm(radius * 1.02, 0.012, R(180), 9), "Metal_Iron",
              loc=(ox, oy, oz + height * 0.96), rot=(0, R(-90), 0),
              detail=True)


def _arc_bm(radius, thickness, sweep, segments):
    from . import core
    import bmesh
    from mathutils import Vector
    bm = bmesh.new()
    rings = []
    for i in range(segments + 1):
        ang = -sweep / 2 + sweep * i / segments
        cx, cy = math.cos(ang) * radius, math.sin(ang) * radius
        nx, ny = math.cos(ang), math.sin(ang)
        ring = []
        for dx, dz in ((-thickness, -thickness), (thickness, -thickness),
                       (thickness, thickness), (-thickness, thickness)):
            ring.append(bm.verts.new((cx + nx * dx, cy + ny * dx, dz)))
        rings.append(ring)
    for s in range(segments):
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((rings[s][k], rings[s][j], rings[s + 1][j],
                          rings[s + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    return bm


def sack(a, *, radius=0.20, height=0.46, origin=(0, 0, 0), mat="Burlap",
         tied=True, slump=0.0, seed_scale=1.0):
    """A filled sack: lumpy lathe profile with a cinched neck."""
    ox, oy, oz = origin
    prof = [
        (radius * 0.82, 0.0),
        (radius * (1.02 + a.j(0.05)), height * 0.16),
        (radius * (1.00 + a.j(0.05)), height * 0.40),
        (radius * (0.92 + a.j(0.05)), height * 0.62),
        (radius * (0.66 + a.j(0.04)), height * 0.80),
        (radius * 0.30, height * 0.90),
        (radius * 0.20, height),
    ]
    a.lathe(prof, mat, loc=(ox, oy, oz), segments=11, close_bottom=True,
            close_top=True, rot=(0, 0, a.rng.uniform(0, TAU)), smooth=False,
            jitter=0.075)
    if tied:
        a.tube(radius * 0.36, 0.045, 0.018, "Rope",
               loc=(ox, oy, oz + height * 0.87), segments=10, detail=True)
        for k in range(3):
            ang = TAU * k / 3 + a.j(0.4)
            a.box((radius * 0.34, 0.05, radius * 0.30), mat,
                  loc=(ox + math.cos(ang) * radius * 0.16,
                       oy + math.sin(ang) * radius * 0.16,
                       oz + height * 1.00),
                  rot=(a.j(R(14)), R(22), ang), bevel=0.012, detail=True)


def clay_pot(a, *, radius=0.16, height=0.28, origin=(0, 0, 0), mat="Clay_Pot"):
    ox, oy, oz = origin
    a.lathe([(radius * 0.62, 0.0), (radius * 0.70, 0.02),
             (radius, height * 0.42), (radius * 0.88, height * 0.80),
             (radius * 0.92, height * 0.94), (radius * 1.02, height)],
            mat, loc=(ox, oy, oz), segments=16, close_bottom=True)


def basket(a, *, radius=0.19, height=0.20, origin=(0, 0, 0), mat="Rope",
           weave=9, handle=True):
    ox, oy, oz = origin
    a.lathe([(radius * 0.68, 0.0), (radius * 0.74, 0.02), (radius, height)],
            "Wood_Light", loc=(ox, oy, oz), segments=14, close_bottom=True)
    for i in range(weave):
        f = (i + 0.5) / weave
        rr = radius * (0.70 + 0.30 * f) + 0.010
        a.tube(rr, 0.022, 0.011, mat, loc=(ox, oy, oz + height * f),
               segments=14, detail=True)
    if handle:
        a.add(_arc_bm(radius * 1.0, 0.013, R(170), 8), mat,
              loc=(ox, oy, oz + height * 0.98), rot=(0, R(-90), 0),
              detail=True)


# ================================================================ wheels ====

def wheel(a, *, radius=0.34, width=0.09, spokes=8, origin=(0, 0, 0),
          rot=(0, 0, 0), mat="Wood_Light", tyre_mat="Metal_Iron",
          hub_mat="Wood_Dark", detail=False):
    """Spoked cart wheel: felloe ring, iron tyre, hub and turned spokes.

    Authored in the XY plane (rolling around Z); pass rot to stand it up.
    """
    a.merge(_wheel_sub(radius, width, spokes, mat, tyre_mat, hub_mat),
            loc=origin, rot=rot, detail=detail)


def _wheel_sub(radius, width, spokes, mat, tyre_mat, hub_mat):
    from . import core
    sub = core.Asset("wheel", seed=int(radius * 10000) + spokes)
    seg = max(12, spokes * 2)
    sub.tube(radius * 0.90, width, radius * 0.13, mat, segments=seg)
    sub.tube(radius, width * 0.62, radius * 0.055, tyre_mat, segments=seg)
    sub.cyl(radius * 0.20, width * 1.5, hub_mat, segments=10, bevel=0.006)
    sub.cyl(radius * 0.10, width * 1.75, "Metal_Iron", segments=8, bevel=0.004)
    for i in range(spokes):
        ang = TAU * i / spokes
        sl = radius * 0.72
        sub.box((radius * 0.055, sl, width * 0.55), mat,
                loc=(math.cos(ang + R(90)) * -sl / 2 * 0 + math.cos(ang) * sl / 2,
                     math.sin(ang) * sl / 2, 0),
                rot=(0, 0, ang + R(90)), bevel=0.005)
    return sub


def axle(a, *, length, radius=0.045, origin=(0, 0, 0), mat="Wood_Dark",
         rot=(0, R(90), 0)):
    a.cyl(radius, length, mat, loc=origin, rot=rot, segments=10, bevel=0.006)


# ================================================================ handles ===

def handle(a, *, length, radius=0.023, origin=(0, 0, 0), rot=(0, 0, 0),
           mat="Wood_Light", grip=False, taper=0.86):
    a.cyl(radius, length, mat, loc=origin, rot=rot, segments=9, bevel=0.005,
          radius_top=radius * taper)
    if grip:
        a.tube(radius * 1.22, length * 0.16, radius * 0.28, "Wood_Dark",
               loc=origin, rot=rot, segments=9, detail=True)


def ferrule(a, *, radius, length=0.05, origin=(0, 0, 0), rot=(0, 0, 0),
            mat="Metal_Iron"):
    a.tube(radius * 1.14, length, radius * 0.22, mat, loc=origin, rot=rot,
           segments=10, detail=True)


# =============================================================== foliage ====

def foliage_mass(a, *, radius, origin=(0, 0, 0), blobs=5, spread=0.42,
                 flatten=0.72, mats=("Leaf_Green", "Leaf_Green_Light"),
                 subdiv=1, detail=False):
    """Stylized canopy: several faceted, flattened blobs at varied heights.

    Faceted (flat-shaded) low-subdivision icospheres read as painted leaf
    clusters under the game's directional key light; a single smooth sphere
    reads as plastic.
    """
    ox, oy, oz = origin
    for i in range(blobs):
        ang = TAU * (i / blobs) + a.j(0.6)
        dist = radius * spread * (0.30 + 0.70 * (i % 3) / 2.0)
        # Blobs must overlap generously: at this radius a gap between two of
        # them reads as a hole in the canopy, not as depth.
        r = radius * a.rng.uniform(0.74, 1.00)
        a.ico(r, mats[i % len(mats)],
              loc=(ox + math.cos(ang) * dist,
                   oy + math.sin(ang) * dist,
                   oz + a.rng.uniform(-0.12, 0.20) * radius),
              subdiv=subdiv, smooth=False,
              scale=(1.0 + a.j(0.10), 1.0 + a.j(0.10), flatten + a.j(0.06)),
              rot=(a.j(0.3), a.j(0.3), a.rng.uniform(0, TAU)), detail=detail)


def branch(a, *, start, length, yaw, pitch, radius, mat="Bark_Oak", taper=0.5):
    """One tapered branch segment; returns its end point for chaining."""
    sx, sy, sz = start
    dx = math.cos(pitch) * math.cos(yaw) * length
    dy = math.cos(pitch) * math.sin(yaw) * length
    dz = math.sin(pitch) * length
    mid = (sx + dx / 2, sy + dy / 2, sz + dz / 2)
    a.cyl(radius, length, mat, loc=mid, rot=(0, R(90) - pitch, yaw),
          segments=7, bevel=0.0, radius_top=radius * taper)
    return (sx + dx, sy + dy, sz + dz)


def trunk(a, *, radius, height, origin=(0, 0, 0), mat="Bark_Oak", flare=1.55,
          segments=9, lean=0.0, taper=0.55):
    ox, oy, oz = origin
    prof = [
        (radius * flare, 0.0),
        (radius * 1.10, height * 0.10),
        (radius * 1.00, height * 0.35),
        (radius * (0.72 + taper * 0.1), height * 0.70),
        (radius * taper, height),
    ]
    a.lathe(prof, mat, loc=(ox, oy, oz), segments=segments, smooth=False)
    return (ox + math.sin(lean) * height, oy, oz + height)


def grass_tuft(a, *, origin=(0, 0, 0), blades=7, height=0.30,
               mat="Grass_Moss", spread=0.13):
    """Blades are kept at or above spec.MIN_DETAIL; thinner ones vanish
    entirely at the game's orthographic camera distance."""
    ox, oy, oz = origin
    for i in range(blades):
        ang = TAU * i / blades + a.j(0.5)
        h = height * a.rng.uniform(0.65, 1.20)
        a.box((max(0.032, spec.MIN_DETAIL * 1.6), 0.012, h), mat,
              loc=(ox + math.cos(ang) * spread * a.rng.uniform(0.2, 1.0),
                   oy + math.sin(ang) * spread * a.rng.uniform(0.2, 1.0),
                   oz + h / 2),
              rot=(a.j(R(26)), a.j(R(26)), ang), bevel=0.0, detail=True)


def rock_form(a, *, radius, origin=(0, 0, 0), mat="Stone_Grey", subdiv=1,
              squash=0.68, facets=True, seedy=0.26):
    """A faceted boulder that always sits exactly on the ground.

    The deformed sphere is flattened on its underside and then shifted so its
    lowest vertex is at Z=0 in its own space; `origin` is therefore the ground
    contact point, not the centre. Without the shift a rock authored around
    its centre sinks into the terrain.
    """
    import bmesh
    from mathutils import Vector
    from . import core
    bm = core.icosphere(radius, subdiv, smooth=False)
    for v in bm.verts:
        n = v.co.normalized()
        s = 1.0 + a.rng.uniform(-seedy, seedy)
        v.co = Vector((n.x * radius * s, n.y * radius * s,
                       n.z * radius * s * squash))
    # Cut the buried half flat so the rock reads as bedded into the ground.
    for v in bm.verts:
        if v.co.z < 0:
            v.co.z *= 0.30
    min_z = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= min_z
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    a.add(bm, mat, loc=origin, rot=(0, 0, a.rng.uniform(0, TAU)))


# =============================================================== fabric =====

def canopy(a, *, width, depth, origin=(0, 0, 0), mat="Cloth_Red",
           sag=0.09, ribs=5, thickness=0.022, scallop=True,
           scallop_mat=None):
    """A market awning: sagging panel plus a scalloped valance."""
    ox, oy, oz = origin
    for i in range(ribs):
        f = (i + 0.5) / ribs
        y = oy - depth / 2 + depth * f
        drop = math.sin(math.pi * f) * sag
        a.box((width, depth / ribs * 1.06, thickness), mat,
              loc=(ox, y, oz - drop), rot=(a.j(R(1.5)), 0, 0), bevel=0.008)
    if scallop:
        m = scallop_mat or mat
        n = max(3, int(width / 0.26))
        cw = width / n
        for i in range(n):
            x = ox - width / 2 + cw * (i + 0.5)
            a.prism([(-cw * 0.46, 0), (cw * 0.46, 0), (0, -0.16)], thickness,
                    m, loc=(x, oy - depth / 2, oz - sag * 0.15),
                    axis="Y", bevel=0.006, detail=True)


def cloth_drape(a, *, width, height, origin=(0, 0, 0), mat="Cloth_Linen",
                folds=5, thickness=0.02, rot=(0, 0, 0)):
    ox, oy, oz = origin
    fw = width / folds
    for i in range(folds):
        x = -width / 2 + fw * (i + 0.5)
        d = math.sin(i * 2.4) * 0.034 + (i % 2) * 0.006
        a.box((fw * 1.04, thickness, height), mat,
              loc=(ox + x, oy + d, oz + height / 2), rot=rot, bevel=0.010)


# ================================================================ signage ===

def sign_board(a, *, width, height, origin=(0, 0, 0), mat="Wood_Light",
               frame_mat="Wood_Dark", rot=(0, 0, 0), planks=3,
               thickness=0.05):
    ox, oy, oz = origin
    pw = height / planks
    for i in range(planks):
        a.box((width, thickness, pw * 0.95), mat,
              loc=(ox, oy, oz - height / 2 + pw * (i + 0.5)), rot=rot,
              bevel=0.008)
    for sx in (-1, 1):
        a.box((0.05, thickness * 1.3, height * 1.04), frame_mat,
              loc=(ox + sx * (width / 2 - 0.03), oy, oz), rot=rot,
              bevel=0.006, detail=True)


def lantern_head(a, *, origin=(0, 0, 0), size=0.16, mat="Metal_Iron",
                 glass="Glass_Warm", glow="Lamp_Glow"):
    ox, oy, oz = origin
    h = size * 1.35
    a.taper(size * 0.92, size * 0.92, size * 0.72, size * 0.72, size * 0.10,
            mat, loc=(ox, oy, oz))
    a.merge(_lantern_cage(size, h), loc=(ox, oy, oz + h / 2 + 0.02),
            detail=True)
    a.box((size * 0.62, size * 0.62, h * 0.82), glass,
          loc=(ox, oy, oz + h / 2 + 0.02), bevel=0.006)
    a.sphere(size * 0.20, glow, loc=(ox, oy, oz + h * 0.42), segments=10,
             rings=6, detail=True)
    a.taper(size * 1.06, size * 1.06, size * 0.34, size * 0.34, size * 0.34,
            mat, loc=(ox, oy, oz + h + size * 0.19))
    a.add(_arc_bm(size * 0.30, 0.010, R(180), 7), mat,
          loc=(ox, oy, oz + h + size * 0.36), rot=(0, R(-90), 0), detail=True)


def _lantern_cage(size, h):
    from . import core
    sub = core.Asset("cage", seed=int(size * 1000))
    # Kept at or above spec.MIN_DETAIL: thinner bars are invisible at the game
    # camera distance and cannot hold a chamfer.
    t = max(size * 0.135, spec.MIN_DETAIL)
    for sx in (-1, 1):
        for sy in (-1, 1):
            sub.box((t, t, h), "Metal_Iron",
                    loc=(sx * size * 0.40, sy * size * 0.40, 0), bevel=t * 0.22)
    for z in (-h / 2 + t / 2, h / 2 - t / 2):
        for sx in (-1, 1):
            sub.box((size * 0.88, t, t), "Metal_Iron",
                    loc=(0, sx * size * 0.40, z), bevel=t * 0.20)
            sub.box((t, size * 0.88, t), "Metal_Iron",
                    loc=(sx * size * 0.40, 0, z), bevel=t * 0.20)
    return sub
