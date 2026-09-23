"""Parametric building modules.

Each function writes one kit module into an Asset at a given origin. The very
same functions are used twice: `build_modules.py` exports them as standalone
snap-together kit pieces, and `build_buildings.py` composes finished buildings
from them. There is deliberately no second implementation of a wall.

Module local space (walls):
    X  -width/2 .. +width/2   (centred, tiles on the 2 m grid)
    Y  -T/2 .. +T/2           (wall centreline; the exterior face is -Y)
    Z  0 .. height            (ground pivot)
"""

from __future__ import annotations

import math

from . import kit, spec

R = math.radians


# ------------------------------------------------------------- openings ----

def panel_rects(width, height, opening=None):
    """Split a wall panel into solid rectangles around an opening.

    opening = (centre_x, sill_z, opening_w, opening_h) or None.
    Returns [(cx, cz, w, h), ...] in the wall's local XZ plane.
    """
    if not opening:
        return [(0.0, height / 2, width, height)]
    ox, oz, ow, oh = opening
    left = ox - ow / 2 + width / 2
    right = width / 2 - (ox + ow / 2)
    out = []
    if left > 0.02:
        out.append((-width / 2 + left / 2, height / 2, left, height))
    if right > 0.02:
        out.append((width / 2 - right / 2, height / 2, right, height))
    if oz > 0.02:
        out.append((ox, oz / 2, ow, oz))
    top = height - (oz + oh)
    if top > 0.02:
        out.append((ox, oz + oh + top / 2, ow, top))
    return out


def opening_reveal(a, *, opening, thickness, origin=(0, 0, 0), mat="Wood_Dark",
                   jamb=0.07):
    """Line an opening with jambs, a head and a sill so it never reads hollow."""
    ox0, oy, oz0 = origin
    ox, oz, ow, oh = opening
    t = thickness * 1.02
    for sx in (-1, 1):
        a.box((jamb, t, oh + jamb), mat,
              loc=(ox0 + ox + sx * (ow / 2 + jamb / 2), oy,
                   oz0 + oz + oh / 2), bevel=spec.BEVEL_FINE)
    # Sunk 12 mm into the panel above so the head soffit is not coplanar
    # with it.
    a.box((ow + jamb * 2, t, jamb), mat,
          loc=(ox0 + ox, oy, oz0 + oz + oh + jamb / 2 - 0.012),
          bevel=spec.BEVEL_FINE)
    if oz > 0.02:
        a.box((ow + jamb * 2.4, t * 1.5, 0.055), "Stone_Warm",
              loc=(ox0 + ox, oy, oz0 + oz - 0.02), bevel=0.010)


# ----------------------------------------------------------------- walls ----

def wall_plaster(a, *, origin=(0, 0, 0), width=spec.MOD_W, height=spec.WALL_H,
                 thickness=spec.WALL_T, opening=None, frame=True,
                 plaster="Plaster_Cream", timber="Wood_Dark", studs=2):
    """Half-timbered plaster wall: plaster infill inside an exposed frame."""
    ox, oy, oz = origin
    for cx, cz, w, h in panel_rects(width, height, opening):
        a.box((w, thickness, h), plaster, loc=(ox + cx, oy, oz + cz),
              bevel=spec.BEVEL_FINE)
    if opening:
        opening_reveal(a, opening=opening, thickness=thickness,
                       origin=origin, mat=timber)
    if frame:
        fy = oy - thickness / 2 - 0.035
        kit.timber_frame(a, width=width, height=height, thickness=0.13,
                         depth=0.09, mat=timber, origin=(ox, fy, oz),
                         braces=not opening, mid_rail=opening is None)
        if studs and not opening:
            kit.stud_row(a, width=width, height=height - 0.26, count=studs,
                         thickness=0.09, depth=0.085, mat=timber,
                         origin=(ox, fy, oz + 0.13))
        # A thinner mirrored frame on the interior face keeps both sides legible.
        kit.timber_frame(a, width=width, height=height, thickness=0.11,
                         depth=0.07, mat=timber,
                         origin=(ox, oy + thickness / 2 + 0.028, oz),
                         braces=False, mid_rail=False)


def wall_plank(a, *, origin=(0, 0, 0), width=spec.MOD_W, height=spec.WALL_H,
               thickness=0.10, opening=None, tones=None, battens=True,
               rails=True, rail_mat="Wood_Dark", paint=None):
    """Board-and-batten wall for barns, sheds and stables."""
    ox, oy, oz = origin
    tones = tones or (("Wood_Warm", "Wood_Light", "Wood_Weathered", "Wood_Warm")
                      if paint is None else (paint, paint, paint))
    for cx, cz, w, h in panel_rects(width, height, opening):
        kit.plank_panel(a, width=w, height=h, thickness=thickness,
                        tones=tones, origin=(ox + cx, oy, oz + cz - h / 2),
                        plank_w=0.24, ledger=False, gap=0.010)
    if opening:
        opening_reveal(a, opening=opening, thickness=thickness * 1.6,
                       origin=origin, mat=rail_mat, jamb=0.08)
    if rails:
        for zf in (0.06, 0.52, 0.955):
            a.box((width, thickness * 1.5, 0.11), rail_mat,
                  loc=(ox, oy + thickness * 0.75, oz + height * zf),
                  bevel=spec.BEVEL_FINE, detail=True)
    if battens:
        n = max(2, int(width / 0.48))
        for i in range(n):          # left seam only: tiling yields one per joint
            x = -width / 2 + width * i / n
            if opening:
                oxx, ozz, ow, oh = opening
                if abs(x - oxx) < ow / 2 + 0.04:
                    continue
            a.box((0.07, thickness * 1.1, height * 0.98), rail_mat,
                  loc=(ox + x, oy - thickness * 0.7, oz + height / 2),
                  bevel=0.006, detail=True)


def wall_stone(a, *, origin=(0, 0, 0), width=spec.MOD_W, height=spec.WALL_H,
               thickness=spec.WALL_T, opening=None, mat="Stone_Grey",
               capstone=True, inner=True):
    """Coursed stone wall. `inner=False` drops the interior face for closed
    buildings, where it is never seen and only costs triangles."""
    ox, oy, oz = origin
    # The capstone sits on top, so the panel stops short of the full height;
    # otherwise both share a top plane at Z=height and z-fight.
    drop = 0.055 if capstone else 0.0
    for cx, cz, w, h in panel_rects(width, height, opening):
        hh = h - drop if abs((cz + h / 2) - height) < 1e-4 else h
        ccz = cz - (h - hh) / 2
        a.box((w, thickness * 0.72, hh), "Stone_Dark",
              loc=(ox + cx, oy, oz + ccz), bevel=spec.BEVEL_FINE)
        kit.stone_course(a, width=w, height=hh, depth=thickness * 0.62,
                         origin=(ox + cx, oy - thickness * 0.34,
                                 oz + ccz - hh / 2),
                         course_h=0.28, mat=mat)
        if inner:
            kit.stone_course(a, width=w, height=hh, depth=thickness * 0.5,
                             origin=(ox + cx, oy + thickness * 0.36,
                                     oz + ccz - hh / 2),
                             course_h=0.30, mat=mat)
    if opening:
        opening_reveal(a, opening=opening, thickness=thickness,
                       origin=origin, mat="Stone_Warm", jamb=0.09)
    if capstone:
        a.box((width, thickness * 1.16, 0.09), "Stone_Warm",
              loc=(ox, oy, oz + height - 0.045), bevel=0.014)


def corner_post(a, *, origin=(0, 0, 0), height=spec.WALL_H, section=spec.POST,
                mat="Wood_Dark", cap=True):
    ox, oy, oz = origin
    # Starts on top of its stone pad, not sharing a bottom plane with it.
    base = 0.03 if cap else 0.0
    a.box((section, section, height - base), mat,
          loc=(ox, oy, oz + base + (height - base) / 2), bevel=spec.BEVEL_STD)
    if cap:
        a.box((section * 1.35, section * 1.35, 0.07), mat,
              loc=(ox, oy, oz + height + 0.02), bevel=0.010, detail=True)
        a.box((section * 1.25, section * 1.25, 0.06), "Stone_Warm",
              loc=(ox, oy, oz + 0.03), bevel=0.010, detail=True)


# ------------------------------------------------------------- joinery ------

def beam_post(a, *, origin=(0, 0, 0), height=spec.WALL_H, section=spec.BEAM,
              mat="Wood_Dark", braces=True, base_stone=True):
    ox, oy, oz = origin
    base = 0.05 if base_stone else 0.0
    a.box((section, section, height - base), mat,
          loc=(ox, oy, oz + base + (height - base) / 2), bevel=spec.BEVEL_STD)
    if base_stone:
        a.box((section * 1.8, section * 1.8, 0.10), "Stone_Grey",
              loc=(ox, oy, oz + 0.05), bevel=0.014)
    if braces:
        bl = 0.46
        for sx in (-1, 1):
            a.box((section * 0.72, section * 0.72, bl), mat,
                  loc=(ox + sx * bl * 0.30, oy, oz + height - bl * 0.34),
                  rot=(0, sx * R(45), 0), bevel=0.008, detail=True)


def beam_cross(a, *, origin=(0, 0, 0), length=spec.MOD_W, section=spec.BEAM,
               mat="Wood_Dark", pegs=True):
    ox, oy, oz = origin
    a.box((length, section, section), mat, loc=(ox, oy, oz + section / 2),
          bevel=spec.BEVEL_STD)
    if pegs:
        kit.peg_row(a, count=2, spacing=length * 0.72,
                    origin=(ox, oy - section / 2, oz + section / 2),
                    radius=0.018, depth=section * 1.1)


# -------------------------------------------------------------- openings ----

def door_leaf(a, *, origin=(0, 0, 0), width=spec.DOOR_W, height=spec.DOOR_H,
              mat=None, tones=None, brace="Z", hardware=True,
              frame_mat="Wood_Dark", thickness=spec.DOOR_T):
    """A plank door with ledger/brace joinery, hinges and a latch."""
    ox, oy, oz = origin
    tones = tones or ("Wood_Warm", "Wood_Light", "Wood_Warm", "Wood_Weathered")
    kit.plank_panel(a, width=width, height=height, thickness=thickness,
                    mat=mat, tones=tones, origin=(ox, oy, oz), plank_w=0.19,
                    ledger=False, gap=0.008)
    for zf in (0.12, 0.88):
        a.box((width * 0.96, thickness * 0.9, 0.11), frame_mat,
              loc=(ox, oy - thickness * 0.9, oz + height * zf),
              bevel=0.008, detail=True)
    if brace == "Z":
        d = math.hypot(width * 0.9, height * 0.72)
        a.box((d, thickness * 0.8, 0.09), frame_mat,
              loc=(ox, oy - thickness * 0.9, oz + height * 0.5),
              rot=(0, -math.atan2(height * 0.72, width * 0.9), 0),
              bevel=0.008, detail=True)
    if hardware:
        for zf in (0.14, 0.86):
            kit.hinge(a, origin=(ox - width / 2 + 0.02, oy - thickness * 1.4,
                                 oz + height * zf), length=width * 0.34)
        kit.latch(a, origin=(ox + width * 0.34, oy - thickness * 1.5,
                             oz + height * 0.50))


def door_barn(a, *, origin=(0, 0, 0), width=2.6, height=3.0, gap=0.04,
              mat=None, paint=None):
    """Double barn doors, each leaf braced and hung on strap hinges."""
    ox, oy, oz = origin
    lw = (width - gap) / 2
    tones = (paint, paint, paint) if paint else None
    for sx in (-1, 1):
        door_leaf(a, origin=(ox + sx * (lw / 2 + gap / 2), oy, oz),
                  width=lw, height=height, tones=tones, mat=mat,
                  thickness=0.07)


def window_unit(a, *, origin=(0, 0, 0), width=spec.WIN_W, height=spec.WIN_H,
                frame_mat="Wood_Dark", glass="Glass_Warm", shutters=True,
                shutter_mat="Wood_Painted_Blue", mullions=True, depth=0.10,
                box_flowers=False):
    """Glazed window with frame, mullions and optional shutters.

    Authored so its origin sits on the sill centre; place it in a wall opening.
    """
    ox, oy, oz = origin
    t = 0.055
    a.box((width - 0.008, depth * 0.55, t), frame_mat,
          loc=(ox, oy, oz + t / 2), bevel=0.008)
    a.box((width - 0.008, depth * 0.55, t), frame_mat,
          loc=(ox, oy, oz + height - t / 2), bevel=0.008)
    for sx in (-1, 1):
        a.box((t, depth * 0.55, height), frame_mat,
              loc=(ox + sx * (width / 2 - t / 2), oy, oz + height / 2),
              bevel=0.008)
    a.box((width - t * 2, 0.018, height - t * 2), glass,
          loc=(ox, oy, oz + height / 2), bevel=0.004)
    if mullions:
        a.box((0.030, 0.030, height - t * 2), frame_mat,
              loc=(ox, oy - 0.014, oz + height / 2), bevel=0.004, detail=True)
        a.box((width - t * 2, 0.030, 0.030), frame_mat,
              loc=(ox, oy - 0.014, oz + height * 0.52), bevel=0.004, detail=True)
    if shutters:
        sw = width / 2 + 0.02
        for sx in (-1, 1):
            sx_pos = ox + sx * (width / 2 + sw / 2 + 0.006)
            kit.plank_panel(a, width=sw, height=height * 1.02,
                            thickness=0.035, mat=shutter_mat,
                            origin=(sx_pos, oy - depth * 0.42, oz - height * 0.01),
                            plank_w=0.14, ledger=False, gap=0.006)
            for zf in (0.16, 0.84):
                a.box((sw * 0.94, 0.03, 0.055), "Wood_Dark",
                      loc=(sx_pos, oy - depth * 0.42 - 0.028,
                           oz + height * zf), bevel=0.006, detail=True)
            kit.hinge(a, origin=(ox + sx * (width / 2 + sw - 0.02),
                                 oy - depth * 0.52, oz + height * 0.5),
                      length=0.14, flip=-sx)
    if box_flowers:
        a.box((width * 0.96, 0.20, 0.16), "Wood_Warm",
              loc=(ox, oy - depth * 0.55, oz - 0.09), bevel=0.012)
        for i in range(5):
            a.ico(0.075, "Leaf_Green_Light" if i % 2 else "Fruit_Red",
                  loc=(ox - width * 0.36 + width * 0.18 * i,
                       oy - depth * 0.55 + a.j(0.03), oz - 0.01),
                  subdiv=1, scale=(1.1, 1.0, 0.75), detail=True)


# ---------------------------------------------------------------- roofing ---

def roof_slope(a, *, origin=(0, 0, 0), width=spec.MOD_W, run=2.2,
               pitch_deg=spec.ROOF_PITCH, cover="shingle", side=1,
               rafters=True, deck_mat="Wood_Dark", fascia=True):
    """One roof slope module. Origin sits on the eave line, ground pivot Z=0."""
    ox, oy, oz = origin
    ang = R(pitch_deg)
    roof_deck = 0.075
    kit.roof_plane(a, width=width, run=run, origin=(ox, oy, oz),
                   pitch_deg=pitch_deg, thickness=roof_deck, mat=deck_mat,
                   side=side)
    top = (ox, oy + side * run * math.cos(ang) * 0.0, oz + roof_deck * 0.55)
    if cover == "shingle":
        kit.shingle_field(a, width=width, run=run, origin=top,
                          pitch_deg=pitch_deg, side=side)
    elif cover == "thatch":
        kit.thatch_field(a, width=width, run=run, origin=top,
                         pitch_deg=pitch_deg, side=side)
    elif cover == "tile":
        kit.shingle_field(a, width=width, run=run, origin=top,
                          pitch_deg=pitch_deg, side=side, course=0.28,
                          tile_w=0.26, mat="Roof_Terracotta",
                          tones=("Roof_Terracotta", "Brick_Terracotta",
                                 "Roof_Terracotta"))
    if rafters:
        n = max(2, int(width / 0.62))
        for i in range(n):          # left seam only, same rule as wall battens
            x = ox - width / 2 + width * i / n
            a.box((0.075, run, 0.085), "Wood_Dark",
                  loc=(x, oy + side * run / 2 * math.cos(ang),
                       oz + run / 2 * math.sin(ang) - 0.07),
                  rot=(side * ang, 0, 0), bevel=0.006, detail=True)
    if fascia:
        a.box((width, 0.06, 0.15), "Wood_Dark",
              loc=(ox, oy - side * 0.045, oz - 0.045), bevel=0.008, detail=True)


def roof_ridge(a, *, origin=(0, 0, 0), width=spec.MOD_W, height=0.16,
               mat="Roof_Shingle", depth=0.36):
    kit.ridge_cap(a, width=width, height=height, origin=origin, mat=mat,
                  depth=depth)


def gable(a, *, origin=(0, 0, 0), width=4.0, pitch_deg=spec.ROOF_PITCH,
          thickness=0.16, mat="Plaster_Cream", timber="Wood_Dark",
          vent=True, boards=False):
    """Gable infill triangle with a purlin, bargeboards and an optional vent."""
    ox, oy, oz = origin
    # The triangle starts just above the plate: a shared bottom plane at Z=0
    # z-fights on the module's underside.
    peak = kit.gable_wall(a, width=width, height=0, pitch_deg=pitch_deg,
                          thickness=thickness, origin=(ox, oy, oz + 0.035),
                          mat=mat if not boards else "Wood_Warm")
    if boards:
        n = int(peak / 0.20)
        for i in range(n):
            z = oz + peak * (i + 0.5) / n
            w = width * (1 - (i + 0.5) / n) * 0.96
            a.box((w, thickness * 1.05, peak / n * 0.92),
                  ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
                  loc=(ox, oy, z), bevel=0.006, detail=True)
    kit.bargeboard(a, width=width, pitch_deg=pitch_deg,
                   origin=(ox, oy - thickness / 2 - 0.03, oz), mat=timber)
    a.box((width, thickness * 1.2, 0.13), timber, loc=(ox, oy, oz + 0.065),
          bevel=0.010)
    if vent:
        a.cyl(0.19, thickness * 1.3, timber, loc=(ox, oy, oz + peak * 0.52),
              rot=(R(90), 0, 0), segments=12, bevel=0.010, detail=True)
        a.cyl(0.145, thickness * 1.5, "Wood_Dark",
              loc=(ox, oy, oz + peak * 0.52), rot=(R(90), 0, 0), segments=12,
              bevel=0.006, detail=True)
    return peak


def chimney(a, *, origin=(0, 0, 0), height=1.5, section=0.55,
            mat="Stone_Grey", cap=True, pot=True):
    ox, oy, oz = origin
    a.box((section, section, height), "Stone_Dark",
          loc=(ox, oy, oz + height / 2), bevel=spec.BEVEL_STD)
    for sy, dy in ((1, section / 2), (-1, -section / 2)):
        kit.stone_course(a, width=section, height=height, depth=0.09,
                         origin=(ox, oy + dy, oz), course_h=0.20, mat=mat)
    for sx, dx in ((1, section / 2), (-1, -section / 2)):
        kit.stone_course(a, width=section, height=height, depth=0.09,
                         origin=(ox + dx, oy, oz), course_h=0.20, mat=mat,
                         axis="Y")
    if cap:
        a.box((section * 1.3, section * 1.3, 0.10), "Stone_Warm",
              loc=(ox, oy, oz + height + 0.05), bevel=0.014)
    if pot:
        a.cyl(section * 0.24, 0.30, "Brick_Terracotta",
              loc=(ox, oy, oz + height + 0.24), segments=10, bevel=0.012,
              radius_top=section * 0.21)


# -------------------------------------------------------------- platforms ---

def deck(a, *, origin=(0, 0, 0), width=spec.MOD_W, depth=1.6, height=0.30,
         mat=None, joists=True, skirt=True):
    """Raised plank deck / porch platform."""
    ox, oy, oz = origin
    n = max(3, int(depth / 0.22))
    step = depth / n
    for i in range(n):
        y = oy - depth / 2 + step * (i + 0.5)
        a.box((width, step * 0.93, 0.05), mat or
              ("Wood_Warm", "Wood_Light", "Wood_Weathered")[i % 3],
              loc=(ox, y, oz + height - 0.025), bevel=0.008)
    if joists:
        for sx in (-1, 0, 1):
            a.box((0.10, depth, height - 0.05), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.08), oy, oz + (height - 0.05) / 2),
                  bevel=0.008, detail=True)
    if skirt:
        # Stands 1 cm proud of the joist ends rather than flush with them.
        a.box((width, 0.06, height - 0.05), "Wood_Dark",
              loc=(ox, oy - depth / 2 - 0.01, oz + (height - 0.05) / 2),
              bevel=0.008, detail=True)


def stair(a, *, origin=(0, 0, 0), width=1.1, steps=4, rise=0.17, run=0.30,
          mat="Wood_Warm", stringer_mat="Wood_Dark", rail=False):
    ox, oy, oz = origin
    for i in range(steps):
        # Alternating width: consecutive treads overlap at the nosing, so an
        # identical width would put their side faces in one plane.
        tw = width - (0.014 if i % 2 else 0.0)
        a.box((tw, run * 1.06, 0.055), mat,
              loc=(ox, oy - run * i, oz + rise * (i + 1) - 0.027),
              bevel=0.008)
        a.box((width * 0.94, 0.045, rise - 0.055), "Wood_Dark",
              loc=(ox, oy - run * i - run / 2, oz + rise * (i + 0.5) - 0.03),
              bevel=0.005, detail=True)
    for sx in (-1, 1):
        d = math.hypot(run * steps, rise * steps)
        # Treads climb toward -Y, so the stringer must too: a +X rotation
        # here tilts it the opposite way and crosses through the treads.
        a.box((0.07, d, 0.16), stringer_mat,
              loc=(ox + sx * (width / 2 + 0.035),
                   oy - run * steps / 2 + run / 2, oz + rise * steps / 2),
              rot=(-math.atan2(rise * steps, run * steps), 0, 0),
              bevel=0.008, detail=True)
    if rail:
        for sx in (-1, 1):
            for i in (0, steps):
                a.box((0.06, 0.06, 0.85), stringer_mat,
                      loc=(ox + sx * (width / 2 + 0.03), oy - run * i + run / 2,
                           oz + rise * i + 0.42), bevel=0.006, detail=True)
            d = math.hypot(run * steps, rise * steps)
            a.box((0.05, d, 0.06), stringer_mat,
                  loc=(ox + sx * (width / 2 + 0.03),
                       oy - run * steps / 2 + run / 2,
                       oz + rise * steps / 2 + 0.85),
                  rot=(-math.atan2(rise * steps, run * steps), 0, 0),
                  bevel=0.006, detail=True)


def awning(a, *, origin=(0, 0, 0), width=spec.MOD_W, depth=1.1, height=2.3,
           mat="Wood_Warm", posts=True, cover="shingle"):
    """Lean-to awning over a door or market front."""
    ox, oy, oz = origin
    ang = R(22)
    a.box((width, depth, 0.06), mat,
          loc=(ox, oy - depth / 2, oz + height - depth / 2 * math.tan(ang)),
          rot=(ang, 0, 0), bevel=0.008)
    if cover == "shingle":
        kit.shingle_field(a, width=width, run=depth, pitch_deg=-22,
                          origin=(ox, oy, oz + height + 0.03), side=-1,
                          course=0.22, tile_w=0.28)
    for sx in (-1, 1):
        a.box((0.09, depth, 0.09), "Wood_Dark",
              loc=(ox + sx * (width / 2 - 0.05), oy - depth / 2,
                   oz + height - depth / 2 * math.tan(ang) - 0.06),
              rot=(ang, 0, 0), bevel=0.006, detail=True)
    if posts:
        for sx in (-1, 1):
            ph = oz + height - depth * math.tan(ang)
            a.box((0.13, 0.13, ph), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.06), oy - depth + 0.06, ph / 2),
                  bevel=0.008)
            a.box((0.07, 0.34, 0.34), "Wood_Dark",
                  loc=(ox + sx * (width / 2 - 0.06), oy - depth + 0.24,
                       ph - 0.20), rot=(R(45), 0, 0), bevel=0.006, detail=True)


def balcony(a, *, origin=(0, 0, 0), width=spec.MOD_W, depth=0.85,
            rail_h=0.90, mat="Wood_Warm"):
    ox, oy, oz = origin
    deck(a, origin=(ox, oy - depth / 2, oz - 0.12), width=width, depth=depth,
         height=0.12, joists=False, skirt=True)
    for sx in (-1, 1):
        a.box((0.08, 0.08, rail_h), "Wood_Dark",
              loc=(ox + sx * (width / 2 - 0.05), oy - depth + 0.05,
                   oz + rail_h / 2), bevel=0.006)
    a.box((width, 0.07, 0.07), "Wood_Dark",
          loc=(ox, oy - depth + 0.05, oz + rail_h), bevel=0.006)
    n = max(3, int(width / 0.26))
    for i in range(n):
        x = ox - width / 2 + width * (i + 0.5) / n
        a.box((0.045, 0.045, rail_h - 0.07), "Wood_Warm",
              loc=(x, oy - depth + 0.05, oz + (rail_h - 0.07) / 2),
              bevel=0.004, detail=True)
    for sx in (-1, 1):
        a.box((0.07, 0.55, 0.07), "Wood_Dark",
              loc=(ox + sx * (width / 2 - 0.05), oy - depth * 0.55, oz - 0.32),
              rot=(R(-42), 0, 0), bevel=0.006, detail=True)
