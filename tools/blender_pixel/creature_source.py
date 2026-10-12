"""Source models of self-modelled creatures (runs inside Blender).

A creature without a Meshy GLB (user 2026-10-09: the cave creatures and the
elementals are modelled by hand, no triangle limit, efficiently) is built from
parts in source metres, facing -Y, each part with a look (a procedural colour)
and the guide bone it follows. `Source.export` bakes the looks into one base
colour texture and writes a GLB with a guide armature, so the shared creature
kit (`creature_master.py`) imports it exactly like a Meshy source: mesh
`Mesh0`, joints `<bone>.head` / `.tail`, one vertex group per guide bone.

    Blender --background --factory-startup --python tools/blender_pixel/characters/<id>/source_model.py

Parts are the prop kit's small bmeshes (`props/model_kit.py`: blob, limb,
lathe, crystal) and the ones here (`ellipsoid`, `pixel_plates`, `spike`), with
`shape` to sculpt them and `facet` to keep hard edges (the creature kit shades
every face smooth).

Looks are flat tones, never gradients: the toon light carries the shading and
the pixel post snaps every lit tone to the palette, so a look picks its tones
from character.json "ramps" and draws shapes with them (plates, seams, bands;
`ramp_palette.py` proves that every tone stays on its ramp under the light).
A look is a function (node tree, object-space position) -> colour socket,
built from the helpers below: masks are 0/1 sockets (`less`, `seams`,
`cell_pick`, `dots`, `oval`, `stripes`, `along`, `facing`, `both_of`, `either`, `invert`),
`pick` chooses between two tones.
"""
from __future__ import annotations

import hashlib
import math
import sys
from pathlib import Path
from typing import Callable

import bmesh
import bpy
from mathutils import Vector

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS / "props"))
import model_kit  # noqa: E402
from master_common import srgb_to_linear  # noqa: E402

MESH_NAME = "Mesh0"
ARMATURE_NAME = "SourceArmature"
# What the kit's importer finds beside the mesh (character.json source_model "drop_objects"): the guide
# armature and the glTF importer's bone shape.
DROP_OBJECTS = ["Icosphere", ARMATURE_NAME]
FACET_ANGLE = math.radians(28.0)   # edges sharper than this stay hard on a faceted part
SPIKE_POINT = 0.12                 # a spike's radius at its tip, as a share of its base radius
BAKE_MARGIN_PX = 6
UV_ISLAND_MARGIN = 0.002
UV_ANGLE = math.radians(66.0)

Socket = bpy.types.NodeSocket
Look = Callable[[bpy.types.NodeTree, Socket], Socket]
Tone = tuple[int, int, int]


# ---------------------------------------------------------------- parts
def shape(part: bmesh.types.BMesh, move: Callable[[Vector], Vector]) -> bmesh.types.BMesh:
    """Sculpts a part: every vertex goes where `move` puts it."""
    for v in part.verts:
        v.co = move(v.co.copy())
    return part


def facet(part: bmesh.types.BMesh, angle: float = FACET_ANGLE) -> bmesh.types.BMesh:
    """Splits the edges sharper than `angle`, so the part keeps its facets under smooth shading."""
    part.normal_update()
    sharp = [e for e in part.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > angle]
    if sharp:
        bmesh.ops.split_edges(part, edges=sharp)
    return part


def mirrored(part: bmesh.types.BMesh) -> bmesh.types.BMesh:
    """The part's copy on the other side (x -> -x)."""
    other = part.copy()
    for v in other.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(other, faces=other.faces[:])
    return other


def ellipsoid(centre, radii, detail: int = 3) -> bmesh.types.BMesh:
    """A smooth body: an icosphere of `detail` subdivisions scaled to `radii` round `centre`."""
    part = bmesh.new()
    bmesh.ops.create_icosphere(part, subdivisions=detail, radius=1.0)
    return shape(part, lambda p: Vector((centre[0] + p.x * radii[0], centre[1] + p.y * radii[1],
                                         centre[2] + p.z * radii[2])))


def pixel_plates(rows: list[str], origin, across, down, pixel: float, thickness: float,
                 columns: range | None = None) -> dict[str, bmesh.types.BMesh]:
    """A flat part drawn as pixel art (a wing, a feathered antenna): one square per character of
    `rows` that is no space, `pixel` metres wide, the first row's first character at `origin`, the
    columns running along `across` and the rows along `down` (unit vectors). Returns one part per
    character (its squares, both faces, and their rim), so each can wear its own flat tone; `columns`
    keeps only those columns (a wing split at a fold line). Seen face on at the game's texel size the
    drawing lands pixel for pixel."""
    across, down = Vector(across).normalized(), Vector(down).normalized()
    normal = across.cross(down).normalized() * (thickness * 0.5)
    origin = Vector(origin)
    filled = {(x, y): mark for y, row in enumerate(rows) for x, mark in enumerate(row)
              if mark != " " and (columns is None or x in columns)}
    parts: dict[str, bmesh.types.BMesh] = {}
    for (x, y), mark in filled.items():
        part = parts.setdefault(mark, bmesh.new())
        corners = [origin + across * ((x + dx) * pixel) + down * ((y + dy) * pixel) for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
        part.faces.new([part.verts.new(c + normal) for c in corners])
        part.faces.new([part.verts.new(c - normal) for c in reversed(corners)])
        for k, (dx, dy) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
            if (x + dx, y + dy) not in filled:      # an open side: close the rim
                a, b = corners[k], corners[(k + 1) % 4]
                part.faces.new([part.verts.new(c) for c in (a + normal, a - normal, b - normal, b + normal)])
    return parts


def spike(base, tip, radius: float, rnd, sides: int = 5) -> bmesh.types.BMesh:
    """A faceted spike from `base` to `tip` (tooth, claw, fang)."""
    return facet(model_kit.limb([tuple(base), tuple(tip)], [radius, radius * SPIKE_POINT], rnd, sides, 0.0))


def pressed(floor: float, share: float) -> Callable[[Vector], Vector]:
    """For `shape`: presses everything below the height `floor` flat to `share` of its depth."""
    def move(p: Vector) -> Vector:
        if p.z < floor:
            p.z = floor - (floor - p.z) * share
        return p
    return move


# ---------------------------------------------------------------- looks
def tone(nt: bpy.types.NodeTree, rgb: Tone) -> Socket:
    node = nt.nodes.new("ShaderNodeRGB")
    node.outputs[0].default_value = tuple(srgb_to_linear(c) for c in rgb) + (1.0,)
    return node.outputs[0]


def pick(nt: bpy.types.NodeTree, mask: Socket, off, on) -> Socket:
    """`off` where the mask is 0, `on` where it is 1 (sockets or sRGB 0-255 tones)."""
    node = nt.nodes.new("ShaderNodeMix")
    node.data_type = "RGBA"
    nt.links.new(mask, node.inputs["Factor"])
    for slot, value in ((6, off), (7, on)):
        nt.links.new(value if isinstance(value, bpy.types.NodeSocket) else tone(nt, value), node.inputs[slot])
    return node.outputs[2]


def _math(nt: bpy.types.NodeTree, operation: str, a, b=None) -> Socket:
    node = nt.nodes.new("ShaderNodeMath")
    node.operation = operation
    for slot, value in ((0, a), (1, b)):
        if isinstance(value, bpy.types.NodeSocket):
            nt.links.new(value, node.inputs[slot])
        elif value is not None:
            node.inputs[slot].default_value = value
    return node.outputs[0]


def less(nt: bpy.types.NodeTree, value: Socket, limit: float) -> Socket:
    """The mask of everything where `value` is below `limit`."""
    return _math(nt, "LESS_THAN", value, limit)


def both_of(nt: bpy.types.NodeTree, a: Socket, b: Socket) -> Socket:
    return _math(nt, "MINIMUM", a, b)


def either(nt: bpy.types.NodeTree, a: Socket, b: Socket) -> Socket:
    return _math(nt, "MAXIMUM", a, b)


def invert(nt: bpy.types.NodeTree, mask: Socket) -> Socket:
    return _math(nt, "SUBTRACT", 1.0, mask)


def axis(nt: bpy.types.NodeTree, at: Socket, index: int, absolute: bool = False) -> Socket:
    """One coordinate of the position (0 x, 1 y, 2 z); `absolute` for a look mirrored about that axis."""
    node = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(at, node.inputs[0])
    return _math(nt, "ABSOLUTE", node.outputs[index]) if absolute else node.outputs[index]


def along(nt: bpy.types.NodeTree, at: Socket, way: tuple) -> Socket:
    """The position measured along the direction `way` (metres): a tilted coordinate for layers and bands."""
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(at, dot.inputs[0])
    dot.inputs[1].default_value = tuple(Vector(way).normalized())
    return dot.outputs["Value"]


def oval(nt: bpy.types.NodeTree, at: Socket, centre: tuple, radii: tuple, mirror_x: bool = False) -> Socket:
    """The mask of an oval mark: inside the ellipsoid of `radii` round `centre`; with `mirror_x` also
    its mirror image on the other side."""
    total = None
    for index in range(3):
        offset = _math(nt, "SUBTRACT", axis(nt, at, index, absolute=mirror_x and index == 0), centre[index])
        share = _math(nt, "DIVIDE", offset, radii[index])
        square = _math(nt, "MULTIPLY", share, share)
        total = square if total is None else _math(nt, "ADD", total, square)
    return less(nt, total, 1.0)


def stripes(nt: bpy.types.NodeTree, value: Socket, per_metre: float, share: float) -> Socket:
    """The mask of bands across a coordinate: `per_metre` of them, each `share` of its spacing wide."""
    return less(nt, _math(nt, "FRACT", _math(nt, "MULTIPLY", value, per_metre)), share)


def moved(nt: bpy.types.NodeTree, at: Socket, offset: tuple) -> Socket:
    """The position `offset` metres on: a pattern looked up there lies shifted the other way."""
    node = nt.nodes.new("ShaderNodeVectorMath")
    node.operation = "ADD"
    nt.links.new(at, node.inputs[0])
    node.inputs[1].default_value = offset
    return node.outputs[0]


def direction(nt: bpy.types.NodeTree, at: Socket, centre: tuple) -> Socket:
    """The unit vector from `centre` to the position: where on a round body a point lies."""
    offset = nt.nodes.new("ShaderNodeVectorMath")
    offset.operation = "SUBTRACT"
    nt.links.new(at, offset.inputs[0])
    offset.inputs[1].default_value = centre
    unit = nt.nodes.new("ShaderNodeVectorMath")
    unit.operation = "NORMALIZE"
    nt.links.new(offset.outputs[0], unit.inputs[0])
    return unit.outputs[0]


def facing(nt: bpy.types.NodeTree, way: Socket, toward: tuple, angle: float) -> Socket:
    """The mask of a round patch: where the unit vector `way` lies within `angle` (radians) of `toward`."""
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(way, dot.inputs[0])
    dot.inputs[1].default_value = tuple(Vector(toward).normalized())
    return _math(nt, "GREATER_THAN", dot.outputs["Value"], math.cos(angle))


def _cells(nt: bpy.types.NodeTree, at: Socket, scale: float, feature: str) -> bpy.types.Node:
    node = nt.nodes.new("ShaderNodeTexVoronoi")
    node.feature = feature
    node.inputs["Scale"].default_value = scale
    nt.links.new(at, node.inputs["Vector"])
    return node


def seams(nt: bpy.types.NodeTree, at: Socket, scale: float, width: float) -> Socket:
    """The joints between plates: cells of about 1 / `scale` metres, joints `width` metres wide."""
    return less(nt, _cells(nt, at, scale, "DISTANCE_TO_EDGE").outputs["Distance"], width * scale * 0.5)


def cell_pick(nt: bpy.types.NodeTree, at: Socket, scale: float, share: float) -> Socket:
    """Whole plates of the same cells as `seams`: the mask of a random `share` of them."""
    colour = _cells(nt, at, scale, "F1").outputs["Color"]
    node = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(colour, node.inputs[0])
    return less(nt, node.outputs["Red"], share)


def dots(nt: bpy.types.NodeTree, at: Socket, scale: float, size: float, share: float) -> Socket:
    """Scattered round flecks (pores, bristles' sheen): in a random `share` of cells of about
    1 / `scale` metres, a dot `size` metres across at the cell's middle."""
    node = _cells(nt, at, scale, "F1")
    split = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(node.outputs["Color"], split.inputs[0])
    return both_of(nt, less(nt, node.outputs["Distance"], size * scale * 0.5), less(nt, split.outputs["Red"], share))


# ---------------------------------------------------------------- source
class Source:
    """One creature's source model: parts, looks and guide bones, exported as a GLB."""

    def __init__(self) -> None:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.bm = bmesh.new()
        self.group = self.bm.verts.layers.int.new("bone")
        self.slots: list[str] = []
        self.bones: dict[str, tuple[Vector, Vector, str | None]] = {}

    def bone(self, name: str, head, tail, parent: str | None = None) -> None:
        self.bones[name] = (Vector(head), Vector(tail), parent)

    def add(self, part: bmesh.types.BMesh, look: str, bone: str) -> None:
        """Takes a part over: its faces wear `look` and follow `bone`."""
        if bone not in self.bones:
            raise ValueError(f"part for unknown bone {bone}")
        if look not in self.slots:
            self.slots.append(look)
        slot, index = self.slots.index(look), list(self.bones).index(bone)
        made: dict = {}
        for face in part.faces:
            for v in face.verts:
                if v not in made:
                    made[v] = self.bm.verts.new(v.co)
                    made[v][self.group] = index
            self.bm.faces.new([made[v] for v in face.verts]).material_index = slot
        part.free()

    def pair(self, part: bmesh.types.BMesh, look: str, bone: str) -> None:
        """A part on the left (+x, bone `<bone>.L`) and its mirror image on the right."""
        other = mirrored(part)
        self.add(part, look, bone + ".L")
        self.add(other, look, bone + ".R")

    def both(self, part: bmesh.types.BMesh, look: str, bone: str) -> None:
        """A part and its mirror image on one bone (eyes on a head)."""
        other = mirrored(part)
        self.add(part, look, bone)
        self.add(other, look, bone)

    def _mesh(self) -> bpy.types.Object:
        mesh = bpy.data.meshes.new(MESH_NAME)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        indices = [v[self.group] for v in self.bm.verts]
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(MESH_NAME, mesh)
        self.scene.collection.objects.link(obj)
        groups = [obj.vertex_groups.new(name=name) for name in self.bones]
        for vertex, index in enumerate(indices):
            groups[index].add([vertex], 1.0, "REPLACE")
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        return obj

    def _bake(self, obj: bpy.types.Object, looks: dict[str, Look], size: int) -> None:
        image = bpy.data.images.new("base", size, size, alpha=False)
        for name in self.slots:
            mat = bpy.data.materials.new(name)
            mat.use_nodes = True
            nt = mat.node_tree
            nt.nodes.clear()
            at = nt.nodes.new("ShaderNodeTexCoord").outputs["Object"]
            emit = nt.nodes.new("ShaderNodeEmission")
            nt.links.new(looks[name](nt, at), emit.inputs["Color"])
            nt.links.new(emit.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
            target = nt.nodes.new("ShaderNodeTexImage")
            target.image = image
            nt.nodes.active = target
            obj.data.materials.append(mat)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=UV_ANGLE, island_margin=UV_ISLAND_MARGIN)
        bpy.ops.object.mode_set(mode="OBJECT")
        self.scene.render.engine = "CYCLES"
        self.scene.cycles.device = "CPU"
        self.scene.cycles.samples = 1
        self.scene.render.bake.margin = BAKE_MARGIN_PX
        bpy.ops.object.bake(type="EMIT")
        image.file_format = "PNG"
        image.pack()   # the GLB embeds it; no texture file beside the source
        obj.data.materials.clear()
        mat = bpy.data.materials.new("baked")
        mat.use_nodes = True
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        obj.data.materials.append(mat)
        for polygon in obj.data.polygons:
            polygon.material_index = 0

    def _armature(self, obj: bpy.types.Object) -> None:
        arm = bpy.data.objects.new(ARMATURE_NAME, bpy.data.armatures.new(ARMATURE_NAME))
        self.scene.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        for name, (head, tail, parent) in self.bones.items():
            bone = arm.data.edit_bones.new(name)
            bone.head, bone.tail = head, tail
            if parent is not None:
                bone.parent = arm.data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.parent = arm
        obj.modifiers.new("Armature", "ARMATURE").object = arm

    def export(self, looks: dict[str, Look], glb: Path, texture_size: int) -> dict:
        """Bakes, writes the GLB and returns what character.json `source_model` needs."""
        missing = sorted(set(self.slots) - set(looks))
        if missing:
            raise ValueError(f"parts wear unknown looks: {missing}")
        obj = self._mesh()
        self._bake(obj, looks, texture_size)
        glb.parent.mkdir(parents=True, exist_ok=True)
        self._armature(obj)
        bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB")
        points = [v.co for v in obj.data.vertices]
        return {"sha256": hashlib.sha256(glb.read_bytes()).hexdigest(), "triangles": len(obj.data.polygons),
                "size_m": [round(max(p[i] for p in points) - min(p[i] for p in points), 3) for i in range(3)]}
