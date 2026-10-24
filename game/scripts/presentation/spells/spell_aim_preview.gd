class_name SpellAimPreview
extends RefCounted
## One small rune ring for a caster's predicted impact, under the build
## crystal floating over it (RiftTool; user 2026-10-18), on the surface the
## spell meets there (user 2026-10-24: projected right, on a wall where it
## meets one, cut at an edge instead of standing over it, no flicker):
##   * projected (dr_fx_aim_runes_decal): a box at the impact, its up axis
##     the surface's, the ring drawn on what lies in it and faces that way
##     and on what stands up from it (grass, cover), cut at an edge;
##   * seen through what covers it (dr_fx_aim_runes_ghost, drawn first): flat
##     on that face, plainly translucent (user 2026-10-21: no see-through
##     dithering), only in the sectors whose face a probe finds under them,
##     so past an edge nothing stands over either (cover in front of the ring
##     hides its projection as it hides the ground; Codex 2026-10-24).
## Both follow piece_discards at their place.

const SHADER := preload("res://art/shaders/fx/dr_fx_aim_runes_decal.gdshader")
const GHOST_SHADER := preload("res://art/shaders/fx/dr_fx_aim_runes_ghost.gdshader")

## Its own smaller ring and the box's width (m), and how far along the
## surface's normal the box reaches below the face (m: little, so a lower
## step past an edge stays bare) and above it (m: the grass and cover
## standing on it wear the ring).
const INNER_M := 0.18
const OUTER_M := 0.28
const QUAD_M := 0.64
const BELOW_M := 0.25
const ABOVE_M := 0.8
## The ghost's sectors round the ring (dr_fx_charge_runes' SECTORS_HELD),
## probed along the ring's outer edge at each sector's two ends and middle
## (so no part of it stands over an edge; Codex 2026-10-24), within BELOW_M
## of the face, for what holds a face there (what the spells stop on).
const SECTORS := 16
const PROBES_PER_SECTOR := 3
const PROBE_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
## Every sector held (no probe: no world to probe).
const ALL_HELD := (1<<SECTORS)-1

var quad: MeshInstance3D
var ghost: MeshInstance3D
var _element: String = ""
var _lit := -1
## Where its sectors were last probed (a ring that stays is not probed again).
var _probed := Transform3D()

## At `point` on a surface facing `normal`, in the cast element's tones,
## every segment lit when the spell may be cast; while it cools down the
## segments light up in turn by `ready` (its share cooled down; user
## 2026-10-21: the cooldown at the cursor). No full-charge flash.
func show_at(world: Node3D, point: Vector3, element: String, ready: float = 1.0, normal: Vector3 = Vector3.UP) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree() or not point.is_finite():
		clear()
		return
	if is_instance_valid(quad) and quad.get_parent()!=world: clear()
	var fresh: bool = not is_instance_valid(quad)
	if fresh:
		quad = _node(world,BoxMesh.new(),SHADER)
		var plane := PlaneMesh.new()
		plane.size = Vector2(QUAD_M,QUAD_M)
		ghost = _node(world,plane,GHOST_SHADER)
		# The ghost first, the projection over it where nothing covers it.
		(ghost.material_override as ShaderMaterial).render_priority = (quad.material_override as ShaderMaterial).render_priority-1
		_element = ""
		_lit = -1
		_probed = Transform3D(Basis.IDENTITY,Vector3.INF)
	if fresh or _element!=element:
		var look := RiftFx.style(element)
		for material: ShaderMaterial in _materials():
			for key: String in ["core","mid","edge"]: material.set_shader_parameter(key,look[key])
		_element = element
	var lit := lit_segments(ready)
	if lit!=_lit:
		for material: ShaderMaterial in _materials(): material.set_shader_parameter("lit",float(lit))
		_lit = lit
	var axes := face_axes(normal)
	quad.global_transform = Transform3D(box_basis(normal),point+axes.y*(ABOVE_M-BELOW_M)*0.5)
	var on_face := Transform3D(axes,point)
	ghost.global_transform = on_face
	if not on_face.is_equal_approx(_probed):
		var held := held_sectors(world.get_world_3d().direct_space_state,point,axes)
		(ghost.material_override as ShaderMaterial).set_shader_parameter("sectors_held",held)
		_probed = on_face

## The face's own axes for a surface facing `normal` (unit): its up axis the
## normal, its across axes kept level where they can be (on the ground the
## world's own, so the ring's first segment stays toward the top of the
## screen).
static func face_axes(normal: Vector3) -> Basis:
	var up := normal.normalized() if normal.length_squared()>0.000001 else Vector3.UP
	var side := Vector3.RIGHT if absf(up.dot(Vector3.UP))>0.999 else Vector3.UP.cross(up).normalized()
	return Basis(side,up,side.cross(up).normalized())

## The projection box's axes for a surface facing `normal`, scaled to the box.
static func box_basis(normal: Vector3) -> Basis:
	var axes := face_axes(normal)
	return Basis(axes.x*QUAD_M,axes.y*(BELOW_M+ABOVE_M),axes.z*QUAD_M)

## The sectors of a ring at `point` on the face with `axes` that have a face
## under their whole outer edge (a bit each, from the across axis toward the
## ahead axis), within BELOW_M of the face. ALL_HELD without a space to probe.
static func held_sectors(space: PhysicsDirectSpaceState3D, point: Vector3, axes: Basis) -> int:
	if space==null: return ALL_HELD
	var held := 0
	for sector in range(SECTORS):
		var whole := true
		for probe in range(PROBES_PER_SECTOR):
			var turn := (float(sector)+float(probe)/(PROBES_PER_SECTOR-1))/SECTORS*TAU
			var at := point+(axes.x*cos(turn)+axes.z*sin(turn))*OUTER_M
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at+axes.y*BELOW_M,at-axes.y*BELOW_M,PROBE_MASK)).is_empty():
				whole = false
				break
		if whole: held |= 1<<sector
	return held

## The segments lit at `ready` (0..1): all only once it is whole.
static func lit_segments(ready: float) -> int:
	return clampi(floori(clampf(ready,0.0,1.0)*LineSpellFx.RUNES),0,LineSpellFx.RUNES)

func _node(world: Node3D, mesh: Mesh, shader: Shader) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _ring_material(shader)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	world.add_child(node)
	return node

func _materials() -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	for node: MeshInstance3D in [quad,ghost]:
		if is_instance_valid(node): materials.append(node.material_override as ShaderMaterial)
	return materials

## A ring pass with `shader`: every segment lit, no full-charge flash.
func _ring_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("size",QUAD_M)
	material.set_shader_parameter("inner",INNER_M)
	material.set_shader_parameter("outer",OUTER_M)
	material.set_shader_parameter("texel",SpellBubbleMesh.SHIELD_TEXEL)
	material.set_shader_parameter("lit",float(LineSpellFx.RUNES))
	material.set_shader_parameter("full",0.0)
	material.set_shader_parameter("below_m",BELOW_M)
	material.set_shader_parameter("above_m",ABOVE_M)
	return material

## Hiding retires both nodes; a caster owns none while it aims at nothing.
func clear() -> void:
	for node: MeshInstance3D in [quad,ghost]:
		if is_instance_valid(node):
			node.visible = false
			node.queue_free()
	quad = null
	ghost = null
	_element = ""
	_lit = -1
