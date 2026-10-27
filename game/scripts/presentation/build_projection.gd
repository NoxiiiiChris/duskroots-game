class_name BuildProjection
extends RefCounted
## The rift tool's cell projection in Bauen (A4.8 part 8 package 8, user
## 2026-10-27: on every material it shows plainly which part is placed on or
## broken, projected like a spell's impact ring): the aimed face's cell
## outlined on the world's own drawn surface (dr_world_build_projection: a
## box rebuilding the surface from the depth texture), in rift teal where a
## block is placed, warm amber where one breaks, red where the tool refuses.
## One node, made on first use under the tool's preview (so it goes with the
## tool's own visibility: a menu or panel hides it with the tool, Codex
## 2026-10-27); its material is made once and its uniforms and transform
## change only when the cell, the face or the state does.

const SHADER := preload("res://art/shaders/world/dr_world_build_projection.gdshader")

enum State {PLACE, BREAK, REFUSED}

## A refusal's dark edge: its red this much darkened.
const REFUSED_EDGE_DARKEN := 0.6
## How far the drawn surface may stand off the cell along the face's axis
## (m): a cliff's rock out of its flat collision (TerrainCliffRock's deepest
## block and its lean), a top's contour within the anchor's slack.
const REACH_MARGIN := 0.1
const RELIEF_REACH := TerrainCliffRock.DEPTH_MAX+TerrainCliffRock.LEAN+REACH_MARGIN
const TOP_REACH := FaceAnchor.CONTOUR_SLACK*TerrainEdits.STEP_METRES+REACH_MARGIN
## The box's growth along the face (m), so a surface on the cell's edge
## stays inside it.
const ALONG_MARGIN := 0.01
## How much a surface must face the face's way: a top, a wall (its rock's
## facets lean).
const FACING_TOP := 0.6
const FACING_WALL := 0.35
## World texels (TerrainTexel, 32 a metre).
const TEXEL := 1.0/TerrainCliffRelief.TEXELS

var box: MeshInstance3D
var _cell := AABB()
var _axis := -1
var _state := -1

## Outlines `anchor`'s cell (its column and band) in `state`, on what the
## world draws there; the node lives under `parent` (the tool's preview).
## Pieces have no cell: hidden.
func show_anchor(parent: Node3D, anchor: FaceAnchor, state: int) -> void:
	if anchor==null or anchor.owner==FaceAnchor.PIECE or not is_instance_valid(parent) or not parent.is_inside_tree():
		hide()
		return
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	var low := Vector3(anchor.column.x*size,anchor.band.x*step,anchor.column.y*size)
	var cell := AABB(low,Vector3(size,maxf(float(anchor.band.y-anchor.band.x),1.0)*step,size))
	var axis := 1
	var normal := Vector3.UP if anchor.face==FaceAnchor.Face.UP else Vector3.DOWN
	if anchor.face==FaceAnchor.Face.SIDE:
		var out: Vector2i = StructureLayer.DIRS[anchor.side]
		axis = 0 if out.x!=0 else 2
		normal = Vector3(out.x,0.0,out.y)
	if is_instance_valid(box) and box.get_parent()!=parent:
		box.queue_free()
		box = null
	if not is_instance_valid(box): box = _node(parent)
	if cell!=_cell or axis!=_axis:
		var grow := Vector3.ONE*ALONG_MARGIN
		grow[axis] = TOP_REACH if axis==1 else RELIEF_REACH
		var outer := AABB(cell.position-grow,cell.size+grow*2.0)
		box.global_transform = Transform3D(Basis.from_scale(outer.size),outer.get_center())
		var look := box.material_override as ShaderMaterial
		look.set_shader_parameter("cell_low",cell.position)
		look.set_shader_parameter("cell_high",cell.end)
		look.set_shader_parameter("face_axis",axis)
		look.set_shader_parameter("face_normal",normal)
		look.set_shader_parameter("facing_min",FACING_TOP if axis==1 else FACING_WALL)
		_cell = cell
		_axis = axis
	if state!=_state:
		var colours := looks(state)
		(box.material_override as ShaderMaterial).set_shader_parameter("line_colour",colours[0])
		(box.material_override as ShaderMaterial).set_shader_parameter("edge_colour",colours[1])
		_state = state
	box.visible = true

## Line and dark edge of `state`: the rift's own tones (RiftFx, the neutral
## element) for placing, the sun's amber for breaking, the tool's refusal red.
static func looks(state: int) -> Array[Color]:
	match state:
		State.BREAK: return [RiftFx.style("sun").mid,RiftFx.style("sun").edge]
		State.REFUSED: return [RiftToolPreview.SHORT_TINT,RiftToolPreview.SHORT_TINT.darkened(REFUSED_EDGE_DARKEN)]
	return [RiftFx.style("").mid,RiftFx.style("").edge]

func hide() -> void:
	if is_instance_valid(box): box.visible = false

## The node goes (the tool put away).
func clear() -> void:
	if is_instance_valid(box): box.queue_free()
	box = null
	_cell = AABB()
	_axis = -1
	_state = -1

func _node(parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "BuildProjection"
	node.mesh = BoxMesh.new()
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter("texel",TEXEL)
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	parent.add_child(node)
	_cell = AABB()
	_axis = -1
	_state = -1
	return node
