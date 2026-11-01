class_name SpellArcPreview
extends RefCounted
## The dotted way of a thrown spell to its predicted impact (bolt v2; spells
## improvement plan, user 2026-10-21: the aim preview shows a dotted arc to
## the impact): square dots DOT_M wide every DOT_SPACING_M along the
## predicted way (SpellQueries.bolt_way's points), from DOT_START_M past the
## hand to DOT_END_M short of its end (the impact ring stands there), in the
## element's mid tone, its edge tone while the spell cools down. One mesh,
## rebuilt only when the way changes (dr_fx_aim_arc spreads each dot's quad
## toward the camera). Presentation only.

const SHADER := preload("res://art/shaders/fx/dr_fx_aim_arc.gdshader")
## The way between two dots, the way kept free at the hand and at the end,
## and a dot's side (m; three pixels of the 900 px view at the camera's
## default size of 21 m).
const DOT_SPACING_M := 0.3
const DOT_START_M := 0.4
const DOT_END_M := 0.3
const DOT_M := 0.07
## A dot's quad: its corners' UV (dr_fx_aim_arc spreads them), two triangles.
const CORNERS: Array[Vector2] = [Vector2(0.0,0.0),Vector2(1.0,0.0),Vector2(1.0,1.0),Vector2(0.0,1.0)]
const TRIANGLES: Array[int] = [0,1,2,0,2,3]

var node: MeshInstance3D
var _mesh: ArrayMesh
var _path := PackedVector3Array()
var _tone := Color(0.0,0.0,0.0,0.0)

## Shows the dots along `path` in `world`, in `element`'s tones (dimmer
## while `ready` is short of whole); a way of fewer than two points shows none.
func show_on(world: Node3D, path: PackedVector3Array, element: String, ready: float = 1.0) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree() or path.size()<2:
		clear()
		return
	if is_instance_valid(node) and node.get_parent()!=world: clear()
	if not is_instance_valid(node):
		node = MeshInstance3D.new()
		_mesh = ArrayMesh.new()
		node.mesh = _mesh
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter("dot_m",DOT_M)
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.top_level = true
		world.add_child(node)
		_path = PackedVector3Array()
		_tone = Color(0.0,0.0,0.0,0.0)
	var look := RiftFx.style(element)
	var tone: Color = look.mid if ready>=1.0 else look.edge
	if tone!=_tone:
		(node.material_override as ShaderMaterial).set_shader_parameter("colour",tone)
		_tone = tone
	if path!=_path:
		_rebuild(path)
		_path = path
	node.visible = true

## Where the dots of `path` lie: every DOT_SPACING_M of its way from
## DOT_START_M on, up to DOT_END_M short of its end.
static func dots(path: PackedVector3Array) -> PackedVector3Array:
	var at := PackedVector3Array()
	var length := 0.0
	for index in range(1,path.size()): length += path[index].distance_to(path[index-1])
	var next := DOT_START_M
	var walked := 0.0
	for index in range(1,path.size()):
		var piece := path[index].distance_to(path[index-1])
		while next<=walked+piece and next<=length-DOT_END_M:
			at.append(path[index-1].lerp(path[index],(next-walked)/piece) if piece>0.0 else path[index])
			next += DOT_SPACING_M
		walked += piece
	return at

func _rebuild(path: PackedVector3Array) -> void:
	_mesh.clear_surfaces()
	var at := dots(path)
	if at.is_empty(): return
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for index in range(at.size()):
		for corner: Vector2 in CORNERS:
			vertices.append(at[index])
			uvs.append(corner)
		for vertex: int in TRIANGLES: indices.append(index*CORNERS.size()+vertex)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# The quads spread round their centres on screen: keep them from being culled at the edges.
	node.custom_aabb = _mesh.get_aabb().grow(DOT_M)

## Hiding retires the mesh; a caster owns none while it aims at nothing.
func clear() -> void:
	if is_instance_valid(node):
		node.visible = false
		node.queue_free()
	node = null
	_mesh = null
	_path = PackedVector3Array()
	_tone = Color(0.0,0.0,0.0,0.0)
