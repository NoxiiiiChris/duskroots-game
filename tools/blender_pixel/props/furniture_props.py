"""A4.5 furniture in the binding C+ prop look (user 2026-09-29: first batch
bed, table, chair, lamp; four rotations; stills for approval first).

    python3 tools/blender_pixel/props/furniture_props.py build [--post-only] [--only bed,chair]

Models: built here in Blender from boxes, prisms and octahedra after the
approved A4.5 mockup look B (local, gitignored: `artifacts/a45-mockups/
a45_furniture_looks.png`, bed look B after `a45_bed_looks.png`) at the game's
footprints (`StructureLayer.KINDS` sizes, mirrored in PIECES and checked by
`FurnitureSprites` through the manifest's `size`): metres, the piece's
local frame a (across) x l (along) x h, the bed's headboard at l = 0. Their
16 px patterns (`source/tex/`, 32 px/m like the game's MaterialLooks) are
written here: boards with seams only (MaterialLooks planks palettes), flat
linen, blanket and brass, so the C+ post draws clean cloth and planks. Exported as `art/blender/props/furniture/source/furniture_split.glb`
(+ `.json` with sizes), one object per piece.

Render: `world_props.py`'s Blender pass (same camera, sun, passes and 24 px/m)
with the model turned to each placement rotation r (StructureLayer.DIRS: the
along axis points +x, +z, -x, -z in the game) and 45 deg for the game's iso
camera; the pivot is the footprint centre. Post: `world_props.stylise` (C+),
outline and crop; the rift crystal and the lamp shade keep glow ramps.

Writes the review files `build/props/furniture/<piece>_r<r>.png` (+ `_n.png`)
and `sheet_furniture.png` (native size and 4x), and the runtime sprites
`game/assets/runtime/structures/furniture/<piece>_r<r>.png` (+ `_n.png`
normal map with view depth in alpha, `_glow.png` mask of the glowing pixels)
with the manifest `furniture.json` read by `FurnitureSprites` (batch 1
approved by the user 2026-09-29). `--post-only` reuses the renders.
"""
from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import world_props as wp  # noqa: E402

REPO = wp.REPO
SOURCE = REPO / "art/blender/props/furniture/source"
GLB = SOURCE / "furniture_split.glb"
BUILD = REPO / "build/props/furniture"
TEX_METRES = 0.5          # one 16 px pattern per 0.5 m (MaterialLooks.PATTERN_METRES)
ROTATIONS = 4
CAMERA_YAW = -45.0        # the game camera looks from +x/+z
# Placement rotation r turns the local a axis to StructureLayer's across
# direction; in Blender (x, -z_game) that is -90 deg per step from r = 3.
ROT_YAW = {0: -90.0, 1: 180.0, 2: 90.0, 3: 0.0}
# Piece -> footprint in columns (StructureLayer.KINDS size) and glow zone.
PIECES = {"bed": {"size": (2, 3), "glow": "rift"}, "table": {"size": (2, 2), "glow": None},
          "chair": {"size": (1, 1), "glow": None}, "lamp": {"size": (1, 1), "glow": "warm"}}
COLUMN = 0.5
# Bed (user 2026-09-29): it stands on its posts; the mattress top is where
# the approved lie-down and sleep clips put the sleeper.
BED_CLEARANCE = 0.2
BED_FRAME = 0.08
BED_DRAPE = 0.08
MATTRESS_TOP = 0.35
# Floor lamp height (user 2026-09-29; StructureLayer.KINDS lamp height).
LAMP_HEIGHT = 1.5
RIFT = (63, 201, 184)
WARM = (255, 204, 128)
SHEET_SCALE = 4
RUNTIME = REPO / "game/assets/runtime/structures/furniture"
RES_ROOT = "res://assets/runtime/structures/furniture"
PATTERN_PX = 16
# Boards 0.25 m wide with 2 px seams: finer seams (MaterialLooks' 4 px
# boards) fall below one sprite pixel at 24 px/m and vanish.
BOARD_PX = 8
SEAM_PX = 2
# Pattern colours: planks as MaterialLooks (dark, mid, light), flat materials
# after the approved bed look B.
PLANKS = {"planks": [(96, 62, 34), (146, 98, 56), (178, 128, 74)],
          "dark_planks": [(40, 26, 20), (72, 48, 34), (98, 68, 48)]}
FLAT = {"sheet_white": (214, 218, 226), "blanket_teal": (44, 104, 128), "brass": (200, 150, 66),
        "wood_warm_dark": (92, 50, 34)}


# --------------------------------------------------------------------------
# Blender side: the models

def blender_models(only: list[str]) -> None:
    import bmesh
    import bpy

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    materials: dict = {}

    def material(name: str):
        """A pattern texture (tex/<name>.png) or a flat glow colour."""
        if name in materials:
            return materials[name]
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
        bsdf.inputs["Roughness"].default_value = 1.0
        if name in ("rift", "warm"):
            rgb = RIFT if name == "rift" else WARM
            bsdf.inputs["Base Color"].default_value = tuple((c / 255.0) ** 2.2 for c in rgb) + (1.0,)
        else:
            image = m.node_tree.nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(str(SOURCE / "tex" / f"{name}.png"))
            image.interpolation = "Closest"
            m.node_tree.links.new(image.outputs["Color"], bsdf.inputs["Base Color"])
        materials[name] = m
        return m

    class Piece:
        def __init__(self, name: str):
            self.name = name
            self.bm = bmesh.new()
            self.uv = self.bm.loops.layers.uv.new("UVMap")
            self.slots: list[str] = []

        def _slot(self, mat: str) -> int:
            if mat not in self.slots:
                self.slots.append(mat)
            return self.slots.index(mat)

        def _faces(self, verts: list, faces: list, mat: str) -> None:
            vs = [self.bm.verts.new(v) for v in verts]
            slot = self._slot(mat)
            for f in faces:
                face = self.bm.faces.new([vs[i] for i in f])
                face.material_index = slot

        def box(self, a0, l0, h0, a1, l1, h1, mat):
            if a1 <= a0 or l1 <= l0 or h1 <= h0:
                return
            v = [(x, y, z) for z in (h0, h1) for y in (l0, l1) for x in (a0, a1)]
            self._faces(v, [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)], mat)

        def poly(self, pts, h0, h1, mat):
            n = len(pts)
            v = [(x, y, h0) for x, y in pts] + [(x, y, h1) for x, y in pts]
            f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
            f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
            self._faces(v, f, mat)

        def prism(self, a, l, radius, h0, h1, sides, mat, top_radius=None):
            top = radius if top_radius is None else top_radius
            v = []
            for i in range(sides):
                ang = 2 * math.pi * (i + 0.5) / sides
                v.append((a + radius * math.cos(ang), l + radius * math.sin(ang), h0))
                v.append((a + top * math.cos(ang), l + top * math.sin(ang), h1))
            f = [(2 * i, 2 * ((i + 1) % sides), 2 * ((i + 1) % sides) + 1, 2 * i + 1) for i in range(sides)]
            f += [tuple(2 * i for i in reversed(range(sides))), tuple(2 * i + 1 for i in range(sides))]
            self._faces(v, f, mat)

        def octa(self, a, l, h, size, mat, stretch=1.6, spin=0.3):
            tall = size * stretch
            v = [(a, l, h + tall), (a, l, h - tall)]
            v += [(a + size * math.cos(spin + math.pi / 2 * i), l + size * math.sin(spin + math.pi / 2 * i), h)
                  for i in range(4)]
            f = [(0, 2 + i, 2 + (i + 1) % 4) for i in range(4)] + [(1, 2 + (i + 1) % 4, 2 + i) for i in range(4)]
            self._faces(v, f, mat)

        def finish(self):
            # Box-projected UVs: one pattern per TEX_METRES on the face's plane.
            self.bm.normal_update()
            for face in self.bm.faces:
                n = face.normal
                axis = max(range(3), key=lambda i: abs(n[i]))
                keep = [i for i in range(3) if i != axis]
                for loop in face.loops:
                    co = loop.vert.co
                    loop[self.uv].uv = (co[keep[0]] / TEX_METRES, co[keep[1]] / TEX_METRES)
            mesh = bpy.data.meshes.new(self.name)
            self.bm.to_mesh(mesh)
            self.bm.free()
            for mat in self.slots:
                mesh.materials.append(material(mat))
            obj = bpy.data.objects.new(self.name, mesh)
            scene.collection.objects.link(obj)
            return obj

    def rrect(a0, l0, a1, l1, r, seg=3):
        pts = []
        for ca, cl, start in ((a1 - r, l0 + r, -90), (a1 - r, l1 - r, 0), (a0 + r, l1 - r, 90), (a0 + r, l0 + r, 180)):
            for i in range(seg + 1):
                ang = math.radians(start + 90 * i / seg)
                pts.append((ca + r * math.cos(ang), cl + r * math.sin(ang)))
        return pts

    def bed(p: Piece):
        # Look B (user 2026-09-28): dark plank frame, teal blanket over the
        # foot two thirds, white sheet turned over it, rounded pillow, round
        # stepped headboard between capped posts, bronze band, rift crystal.
        # It stands on its four posts (user 2026-09-29: legs missing, too
        # flat on the floor): frame, headboard and footboard float
        # BED_CLEARANCE above the floor, the mattress top stays at
        # MATTRESS_TOP (the approved lie-down and sleep clips).
        w, length = 1.0, 1.5
        lift, top = BED_CLEARANCE, MATTRESS_TOP
        frame, dark, sheet, blanket = "dark_planks", "wood_warm_dark", "sheet_white", "blanket_teal"
        p.box(0, 0, lift, w, length, lift + BED_FRAME, frame)
        p.box(0.05, 0.05, lift + BED_FRAME, w - 0.05, length - 0.05, top, sheet)
        foot = length - 0.95
        drape = top - BED_DRAPE
        p.box(0.02, foot, top, w - 0.02, length - 0.02, top + 0.05, blanket)
        p.box(0, foot, drape, 0.03, length - 0.02, top + 0.05, blanket)
        p.box(w - 0.03, foot, drape, w, length - 0.02, top + 0.05, blanket)
        p.box(0.02, length - 0.03, drape, w - 0.02, length, top + 0.05, blanket)
        p.box(0.02, foot - 0.07, top, w - 0.02, foot + 0.07, top + 0.08, sheet)
        p.poly(rrect(0.16, 0.08, w - 0.16, 0.46, 0.08), top, top + 0.12, sheet)
        l0, l1 = -0.06, 0.04
        for a0, a1, h0, h1 in ((0, w, lift, 0.66), (0.08, w - 0.08, 0.66, 0.76),
                               (0.2, w - 0.2, 0.76, 0.83), (0.34, w - 0.34, 0.83, 0.87)):
            p.box(a0, l0, h0, a1, l1, h1, frame)
        # Head posts with round caps and foot posts: the bed's four legs.
        for a in (-0.04, w - 0.08):
            p.box(a, l0 - 0.02, 0, a + 0.12, l1 + 0.02, 0.72, dark)
            p.prism(a + 0.06, (l0 + l1) / 2, 0.075, 0.72, 0.8, 8, frame, 0.05)
        p.box(0, length - 0.02, lift, w, length + 0.06, 0.42, frame)
        for a in (-0.04, w - 0.08):
            p.box(a, length - 0.04, 0, a + 0.12, length + 0.08, 0.48, dark)
        p.box(0.08, l0 - 0.01, 0.58, w - 0.08, l1 + 0.01, 0.62, "brass")
        p.octa(w / 2, l1 + 0.03, 0.72, 0.06, "rift", stretch=1.5)

    def table(p: Piece):
        # Plank top with a small overhang, dark apron and legs.
        w = 1.0
        p.box(0.0, 0.0, 0.66, w, w, 0.75, "planks")
        p.box(0.08, 0.08, 0.58, w - 0.08, 0.12, 0.66, "dark_planks")
        p.box(0.08, w - 0.12, 0.58, w - 0.08, w - 0.08, 0.66, "dark_planks")
        p.box(0.08, 0.12, 0.58, 0.12, w - 0.12, 0.66, "dark_planks")
        p.box(w - 0.12, 0.12, 0.58, w - 0.08, w - 0.12, 0.66, "dark_planks")
        for a, l in ((0.06, 0.06), (w - 0.15, 0.06), (0.06, w - 0.15), (w - 0.15, w - 0.15)):
            p.box(a, l, 0, a + 0.09, l + 0.09, 0.66, "dark_planks")

    def chair(p: Piece):
        # Plank seat, dark legs, back of two posts with two rails at l = 0.
        p.box(0.04, 0.04, 0.42, 0.46, 0.46, 0.5, "planks")
        for a, l in ((0.05, 0.05), (0.37, 0.05), (0.05, 0.37), (0.37, 0.37)):
            p.box(a, l, 0, a + 0.08, l + 0.08, 0.42, "dark_planks")
        for a in (0.05, 0.37):
            p.box(a, 0.05, 0.5, a + 0.08, 0.13, 1.0, "dark_planks")
        p.box(0.05, 0.05, 0.9, 0.45, 0.13, 0.98, "planks")
        p.box(0.13, 0.07, 0.68, 0.37, 0.11, 0.74, "planks")

    def lamp(p: Piece):
        # Floor lamp (user 2026-09-29: LAMP_HEIGHT, it stands on the floor
        # as its own piece): brass foot, dark wooden pole, warm glowing shade
        # between brass rims, brass finial.
        c = COLUMN / 2
        shade = LAMP_HEIGHT - 0.36
        p.prism(c, c, 0.13, 0.0, 0.04, 8, "brass", 0.11)
        p.prism(c, c, 0.05, 0.04, 0.1, 8, "brass", 0.035)
        p.prism(c, c, 0.028, 0.1, shade + 0.02, 6, "dark_planks")
        p.prism(c, c, 0.19, shade, shade + 0.03, 8, "brass", 0.185)
        p.prism(c, c, 0.18, shade + 0.02, shade + 0.28, 8, "warm", 0.11)
        p.prism(c, c, 0.115, shade + 0.27, shade + 0.3, 8, "brass", 0.11)
        p.prism(c, c, 0.035, shade + 0.3, LAMP_HEIGHT, 6, "brass", 0.015)

    builders = {"bed": bed, "table": table, "chair": chair, "lamp": lamp}
    index = []
    for name in only:
        piece = Piece(f"furniture_{name}")
        builders[name](piece)
        obj = piece.finish()
        points = [obj.matrix_world @ v.co for v in obj.data.vertices]
        index.append({"id": obj.name, "size": [round(max(p[i] for p in points) - min(p[i] for p in points), 3)
                                              for i in range(3)],
                      "height": round(max(p.z for p in points), 3)})
    SOURCE.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB")
    (SOURCE / "furniture_split.json").write_text(json.dumps({"objects": index}, indent=2) + "\n")
    print("exported", GLB, [e["id"] for e in index])


# --------------------------------------------------------------------------
# System Python: patterns, jobs, render, post, review sheet

def write_textures() -> None:
    from PIL import Image
    (SOURCE / "tex").mkdir(parents=True, exist_ok=True)
    for name, (dark, mid, light) in PLANKS.items():
        image = Image.new("RGB", (PATTERN_PX, PATTERN_PX), mid)
        for y in range(PATTERN_PX):
            for x in range(PATTERN_PX):
                # Boards along u with staggered butt joints (MaterialLooks).
                if y % BOARD_PX >= BOARD_PX - SEAM_PX or (x + (y // BOARD_PX) * 6) % PATTERN_PX == 0:
                    image.putpixel((x, y), dark)
                elif y % BOARD_PX == 0:
                    image.putpixel((x, y), light)
        image.save(SOURCE / "tex" / f"{name}.png")
    for name, colour in FLAT.items():
        Image.new("RGB", (PATTERN_PX, PATTERN_PX), colour).save(SOURCE / "tex" / f"{name}.png")


def jobs_for(only: list[str]) -> list[dict]:
    index = {e["id"]: e for e in json.loads((SOURCE / "furniture_split.json").read_text())["objects"]}
    jobs = []
    for name in only:
        size = PIECES[name]["size"]
        entry = index[f"furniture_{name}"]
        for rot in range(ROTATIONS):
            jobs.append({"set": "furniture", "source": str(GLB.relative_to(REPO)), "object": entry["id"],
                         "render_name": f"{name}_r{rot}", "category": "furniture", "height": entry["height"],
                         "yaw_deg": ROT_YAW[rot] + CAMERA_YAW, "pivot": [size[0] * COLUMN / 2, size[1] * COLUMN / 2],
                         "piece": name, "rot": rot})
    return jobs


def post(jobs: list[dict]) -> dict:
    from PIL import Image
    meta = json.loads((BUILD / "render.json").read_text())
    built = {}
    for job in jobs:
        name = job["render_name"]
        info = meta[name]
        px = wp.load_passes(name, info["size"], BUILD)
        art, _ = wp.stylise(px, info["size"], info["depth_m"], None, name, "furniture",
                            PIECES[job["piece"]]["glow"], job["height"])
        foot = {p for p, v in px.items() if v["height"] * job["height"] < wp.FOOT_M}
        final, normal, _, box = wp.outline_and_crop(art, px, set(), foot)
        final.save(BUILD / f"{name}.png")
        normal.save(BUILD / f"{name}_n.png")
        glow = PIECES[job["piece"]]["glow"]
        mask = None
        if glow:
            mask = Image.new("L", art.size, 0)
            for p, v in px.items():
                if wp.glow_zone(v["albedo"], glow):
                    mask.putpixel(p, 255)
            mask = mask.crop(box)
        built[name] = {"image": final, "normal": normal, "glow": mask, "job": job,
                       "anchor": [round(info["anchor"][0] - box[0], 1), round(info["anchor"][1] - box[1], 1)],
                       "depth": wp.depth_fields(px, info, job["height"])}
        print("built", name, final.size)
    return built


def sheet(built: dict, only: list[str]) -> Path:
    """One row per piece: the four rotations at native size, then at 4x."""
    from PIL import Image, ImageDraw
    floor = (58, 40, 30, 255)
    pad = 8
    rows = []
    for name in only:
        images = [built[f"{name}_r{r}"]["image"] for r in range(ROTATIONS)]
        native_w = sum(im.width for im in images) + pad * (ROTATIONS + 1)
        big_w = sum(im.width * SHEET_SCALE for im in images) + pad * (ROTATIONS + 1)
        h = max(im.height for im in images) * SHEET_SCALE + pad * 2 + 14
        row = Image.new("RGBA", (native_w + big_w, h), floor)
        draw = ImageDraw.Draw(row)
        draw.text((pad, 2), name, fill=(235, 230, 210))
        x = pad
        for r, im in enumerate(images):
            row.alpha_composite(im, (x, h - pad - im.height))
            x += im.width + pad
        for r, im in enumerate(images):
            big = im.resize((im.width * SHEET_SCALE, im.height * SHEET_SCALE), Image.NEAREST)
            row.alpha_composite(big, (x, h - pad - big.height))
            draw.text((x, 2), f"r{r}", fill=(235, 230, 210))
            x += big.width + pad
        rows.append(row)
    result = Image.new("RGBA", (max(r.width for r in rows), sum(r.height for r in rows)), floor)
    y = 0
    for row in rows:
        result.alpha_composite(row, (0, y))
        y += row.height
    path = BUILD / "sheet_furniture.png"
    result.save(path)
    return path


def export(built: dict) -> Path:
    """Runtime sprites and the manifest; pieces of earlier batches stay."""
    RUNTIME.mkdir(parents=True, exist_ok=True)
    path = RUNTIME / "furniture.json"
    manifest = json.loads(path.read_text()) if path.exists() else {"pieces": {}}
    manifest.update({"tool": "tools/blender_pixel/props/furniture_props.py", "look": "C+ (user 2026-09-27)",
                     "px_per_metre": wp.PX_PER_METRE, "source": str(GLB.relative_to(REPO)),
                     "source_sha256": wp.sha256(GLB)})
    rows: dict = {}
    for name in sorted(built):
        entry = built[name]
        job = entry["job"]
        entry["image"].save(RUNTIME / f"{name}.png")
        entry["normal"].save(RUNTIME / f"{name}_n.png")
        row = {"rot": job["rot"], "size": list(PIECES[job["piece"]]["size"]),
               "texture": f"{RES_ROOT}/{name}.png", "normal_texture": f"{RES_ROOT}/{name}_n.png",
               "anchor_px": entry["anchor"], "size_px": list(entry["image"].size), "height_m": job["height"],
               "depth_m": entry["depth"]["depth_m"], "depth_origin_m": entry["depth"]["depth_origin_m"],
               "sha256": wp.sha256(RUNTIME / f"{name}.png")}
        if entry["glow"] is not None:
            entry["glow"].save(RUNTIME / f"{name}_glow.png")
            row["glow_mask"] = f"{RES_ROOT}/{name}_glow.png"
        rows.setdefault(job["piece"], []).append(row)
    for piece, rotations in rows.items():
        manifest["pieces"][piece] = sorted(rotations, key=lambda r: r["rot"])
    path.write_text(json.dumps(manifest, indent=2) + "\n")
    return path


def main() -> None:
    if "--blender-models" in sys.argv:
        blender_models(sys.argv[sys.argv.index("--") + 2].split(","))
        return
    if len(sys.argv) < 2 or sys.argv[1] != "build":
        raise SystemExit("usage: furniture_props.py build [--post-only] [--only bed,chair]")
    only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(PIECES)
    BUILD.mkdir(parents=True, exist_ok=True)
    if "--post-only" not in sys.argv:
        write_textures()
        # The source always holds every piece; --only limits the renders.
        subprocess.run([wp.BLENDER, "--background", "--factory-startup", "--python", __file__, "--",
                        "--blender-models", ",".join(PIECES)], check=True)
    jobs = jobs_for(only)
    if "--post-only" not in sys.argv:
        job_file = BUILD / "jobs.json"
        job_file.write_text(json.dumps(jobs))
        subprocess.run([wp.BLENDER, "--background", "--factory-startup", "--python", wp.__file__, "--", "--blender",
                        str(job_file), str(BUILD)], check=True)
    built = post(jobs)
    print("sheet", sheet(built, only))
    print("manifest", export(built))


if __name__ == "__main__":
    main()
