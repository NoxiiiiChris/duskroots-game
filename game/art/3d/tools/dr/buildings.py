"""Building composition: shells, roofs and porches assembled from kit modules.

A building never re-implements a wall. It instantiates the same
`dr.modules.wall_*` functions used by the standalone kit pieces into a
temporary sub-Asset and merges that under a transform, so a fix to a module
propagates to every building that uses it.
"""

from __future__ import annotations

import math

from . import core, kit, modules as M, spec

R = math.radians
_SEED = [0]


def sub(fn, **kw):
    """Build one module into a throwaway Asset so it can be merged rotated."""
    _SEED[0] += 1
    s = core.Asset(f"_sub{_SEED[0]}", seed=_SEED[0] * 977)
    fn(s, **kw)
    return s


# ------------------------------------------------------------------ shell ---

def wall_ring(a, *, cells_x, cells_y, wall_fn, height=spec.WALL_H,
              thickness=spec.WALL_T, z=0.0, front=None, back=None,
              left=None, right=None, wall_kw=None):
    """Place wall modules around a rectangular footprint.

    `front`/`back`/`left`/`right` are per-cell opening specs: a list with one
    entry per cell, each None or a dict of extra kwargs for the wall function
    (e.g. {"opening": (...)}). Missing lists default to plain walls.
    """
    wall_kw = dict(wall_kw or {})
    w = cells_x * spec.MOD_W
    d = cells_y * spec.MOD_W
    half_t = thickness / 2

    def run(count, per_cell, place, cell_w=spec.MOD_W):
        for i in range(count):
            extra = (per_cell[i] if per_cell and i < len(per_cell) else None) or {}
            if extra.get("skip"):
                continue
            kw = dict(wall_kw)
            kw.setdefault("width", cell_w)
            kw.update({k: v for k, v in extra.items() if k != "skip"})
            s = sub(wall_fn, height=height, thickness=thickness, **kw)
            loc, yaw = place(i)
            a.merge(s, loc=loc, rot=(0, 0, yaw))

    # Front and back walls own the corners and run the full width. The side
    # walls are therefore shortened by one wall thickness at each end so their
    # end faces finish inside the front/back walls instead of landing in the
    # same exterior plane - that shared plane is what made every building
    # corner z-fight.
    run(cells_x, front,
        lambda i: ((-w / 2 + spec.MOD_W * (i + 0.5), -d / 2 + half_t, z), 0.0))
    run(cells_x, back,
        lambda i: ((-w / 2 + spec.MOD_W * (i + 0.5), d / 2 - half_t, z), R(180)))

    span_y = d - thickness * 2
    mw = span_y / cells_y
    run(cells_y, left,
        lambda j: ((-w / 2 + half_t, -span_y / 2 + mw * (j + 0.5), z), R(-90)),
        cell_w=mw)
    run(cells_y, right,
        lambda j: ((w / 2 - half_t, -span_y / 2 + mw * (j + 0.5), z), R(90)),
        cell_w=mw)
    return w, d


def corners(a, *, width, depth, height=spec.WALL_H, z=0.0, inset=0.06,
            mat="Wood_Dark", cap=True):
    for sx in (-1, 1):
        for sy in (-1, 1):
            M.corner_post(a, origin=(sx * (width / 2 - inset),
                                     sy * (depth / 2 - inset), z),
                          height=height, mat=mat, cap=cap)


def plinth(a, *, width, depth, height=spec.FOUND_H, mat="Stone_Warm"):
    kit.foundation(a, width=width, depth=depth, height=height, mat=mat,
                   overhang=0.07)


# ------------------------------------------------------------------- roof ---

def gable_roof(a, *, width, depth, wall_top, pitch_deg=spec.ROOF_PITCH,
               cover="shingle", overhang=spec.ROOF_OVERHANG, ridge=True,
               gable_mat="Plaster_Cream", gable_boards=False, gable_vent=True,
               timber="Wood_Dark", purlins=True):
    """Symmetric gable roof with the ridge running along X.

    Returns (ridge_height, eave_height) in the building's local space.
    """
    ang = R(pitch_deg)
    half_d = depth / 2 + overhang
    run = half_d / math.cos(ang)
    slope_w = width + overhang * 2
    ridge_z = wall_top + half_d * math.tan(ang)

    for side in (-1, 1):
        # The module's eave sits at its own origin and climbs toward +Y*side,
        # so an eave placed at -side*half_d runs inward and meets at the ridge.
        s = sub(M.roof_slope, width=slope_w, run=run, pitch_deg=pitch_deg,
                cover=cover, side=side, rafters=True, fascia=True)
        a.merge(s, loc=(0, -side * half_d, wall_top))

    if ridge:
        M.roof_ridge(a, origin=(0, 0, ridge_z + 0.02), width=slope_w,
                     height=0.17,
                     mat="Roof_Terracotta" if cover == "tile" else
                         ("Thatch" if cover == "thatch" else "Roof_Shingle"))

    for sx in (-1, 1):
        g = sub(M.gable, width=depth, pitch_deg=pitch_deg, mat=gable_mat,
                boards=gable_boards, vent=gable_vent, timber=timber,
                thickness=0.16)
        a.merge(g, loc=(sx * (width / 2 - 0.08), 0, wall_top), rot=(0, 0, R(90)))

    if purlins:
        for f in (0.34, 0.68):
            z = wall_top + (ridge_z - wall_top) * f
            y = half_d * (1 - f)
            for sy in (-1, 1):
                a.box((width * 0.98, 0.10, 0.10), timber,
                      loc=(0, sy * y, z - 0.12), bevel=0.008, detail=True)
        a.box((width * 0.99, 0.13, 0.15), timber, loc=(0, 0, ridge_z - 0.14),
              bevel=0.010)
    return ridge_z, wall_top


def hip_dormer(a, *, origin=(0, 0, 0), width=1.2, height=0.95,
               pitch_deg=34, cover="shingle", mat="Plaster_Cream"):
    ox, oy, oz = origin
    a.box((width, 0.7, height), mat, loc=(ox, oy, oz + height / 2),
          bevel=spec.BEVEL_FINE)
    M.window_unit(a, origin=(ox, oy - 0.36, oz + 0.22), width=width * 0.62,
                  height=height * 0.55, shutters=False)
    for side in (-1, 1):
        s = sub(M.roof_slope, width=width + 0.24, run=0.55,
                pitch_deg=pitch_deg, cover=cover, side=side, rafters=False)
        a.merge(s, loc=(ox, oy + side * 0.34, oz + height), detail=True)


# ---------------------------------------------------------------- porches ---

def porch(a, *, origin=(0, 0, 0), width=2.0, depth=1.5, deck_h=0.30,
          posts=True, roof=True, rail=False, stairs=True):
    ox, oy, oz = origin
    M.deck(a, origin=(ox, oy - depth / 2, oz), width=width, depth=depth,
           height=deck_h)
    if stairs:
        M.stair(a, origin=(ox, oy - depth - 0.05, oz), width=width * 0.55,
                steps=2, rise=deck_h / 2, run=0.30)
    if posts:
        for sx in (-1, 1):
            a.box((0.11, 0.11, 2.25), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.09), oy - depth + 0.10,
                       oz + deck_h + 1.125), bevel=0.008)
            a.box((0.08, 0.40, 0.40), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.09), oy - depth + 0.30,
                       oz + deck_h + 2.05), rot=(R(45), 0, 0), bevel=0.006,
                  detail=True)
    if roof:
        M.awning(a, origin=(ox, oy, oz + deck_h), width=width + 0.30,
                 depth=depth + 0.20, height=2.30, posts=False)
    if rail:
        for sx in (-1, 1):
            a.box((0.06, depth * 0.8, 0.06), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.06), oy - depth / 2,
                       oz + deck_h + 0.85), bevel=0.005, detail=True)


def hoist_beam(a, *, origin=(0, 0, 0), length=1.1, mat="Wood_Dark"):
    """Projecting loft beam with a pulley - reads instantly as a working barn."""
    ox, oy, oz = origin
    a.box((0.14, length, 0.16), mat, loc=(ox, oy - length / 2, oz),
          bevel=0.010)
    a.box((0.10, 0.42, 0.42), mat, loc=(ox, oy - 0.24, oz - 0.24),
          rot=(R(-45), 0, 0), bevel=0.008, detail=True)
    a.cyl(0.075, 0.06, "Metal_Iron", loc=(ox, oy - length + 0.10, oz - 0.10),
          rot=(0, R(90), 0), segments=12, bevel=0.006, detail=True)
    kit.rope_line(a, start=(ox, oy - length + 0.10, oz - 0.16),
                  end=(ox, oy - length + 0.10, oz - 0.85), radius=0.014)
    a.cyl(0.055, 0.10, "Metal_Iron",
          loc=(ox, oy - length + 0.10, oz - 0.92), segments=8, bevel=0.005,
          detail=True)
