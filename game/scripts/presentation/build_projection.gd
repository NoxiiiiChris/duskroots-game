class_name BuildProjection
extends RefCounted
## The rift tool's cell projection in Bauen (A4.8 part 8 package 8, user
## 2026-10-27: on every material it shows plainly which part is placed on or
## broken; on a cliff exactly as on a block, cleanly turned with the face):
## the aimed face's square on its own plane (dr_world_build_projection, a box
## over the cell), over the cell's own drawn rock and behind what stands
## before it; in rift teal where a block is placed, warm amber where one
## breaks, red where the tool refuses.
## One node, made on first use under the tool's preview (so it goes with the
## tool's own visibility: a menu or panel hides it with the tool, Codex
## 2026-10-27); its material is made once and its uniforms and transform
## change only when the cell, the face or the state does.

const SHADER := preload("res://art/shaders/world/dr_world_build_projection.gdshader")

enum State {PLACE, BREAK, REFUSED}

## A refusal's dark edge: its red this much darkened.
const REFUSED_EDGE_DARKEN := 0.6
## How far a cliff's drawn rock reaches out of its column (m: TerrainCliffRock's
## deepest block and its lean): rock that far over or under a face's or a
## ghost's cells counts as theirs, never hiding them (user 2026-10-27: as on
## a block, no ghost cut by the drawn rock).
const RELIEF := TerrainCliffRock.DEPTH_MAX+TerrainCliffRock.LEAN
## The box's growth round the cells (m), so the plane on their edge stays
## inside it.
const ALONG_MARGIN := 0.01
## World texels (TerrainTexel, 32 a metre).
const TEXEL := 1.0/TerrainCliffRelief.TEXELS
## The space round cells whose drawn surface counts as theirs (own_box).
const OWN_MARGIN := Vector3(TEXEL,RELIEF,TEXEL)

var box: MeshInstance3D
## The box last set (world), its face's plane and state.
var _cell := AABB()
var _plane := Vector4.ZERO
var _state := -1

## Outlines `anchor`'s face in `state`: its cell's square on the face's own
## plane, as on a block (user 2026-10-27); the node lives under `parent`
## (the tool's preview). Pieces have no cell: hidden.
func show_anchor(parent: Node3D, anchor: FaceAnchor, state: int) -> void:
	if anchor==null or anchor.owner==FaceAnchor.PIECE or not is_instance_valid(parent) or not parent.is_inside_tree():
		hide()
		return
	var size := TerrainEdits.COLUMN_METRES
	var step := TerrainEdits.STEP_METRES
	# Placing on a side face marks where the block touches: the cell right
	# behind its air cell (the aimed rock, or beside it where the air cell
	# lies diagonally before a slanted wall's corner; the same plane).
	var at := anchor.column
	if anchor.face==FaceAnchor.Face.SIDE and state!=State.BREAK: at = anchor.air_column-StructureLayer.DIRS[anchor.side]
	var height := maxf(float(anchor.band.y-anchor.band.x),1.0)*step
	var cell := AABB(Vector3(at.x*size,anchor.band.x*step,at.y*size),Vector3(size,height,size))
	# The cell before the face: beside a side face, over a top, under a ceiling.
	var before := AABB(Vector3(anchor.air_column.x*size,anchor.band.x*step,anchor.air_column.y*size),Vector3(size,height,size))
	if anchor.face==FaceAnchor.Face.UP: before.position.y = cell.end.y
	elif anchor.face==FaceAnchor.Face.DOWN: before.position.y = cell.position.y-height
	var axis := 1
	var plane_at := level(anchor)
	if anchor.face==FaceAnchor.Face.SIDE:
		axis = 0 if face_normal(anchor).x!=0.0 else 2
		plane_at = plane(anchor)
	var outer := cell.merge(before).grow(ALONG_MARGIN)
	var on_plane := outer.get_center()
	on_plane[axis] = plane_at
	outer = outer.expand(on_plane)
	if is_instance_valid(box) and box.get_parent()!=parent:
		box.queue_free()
		box = null
	if not is_instance_valid(box): box = _node(parent)
	var key := Vector4(axis,plane_at,0.0,0.0)
	if outer!=_cell or key!=_plane:
		box.global_transform = Transform3D(Basis.from_scale(outer.size),outer.get_center())
		var look := box.material_override as ShaderMaterial
		look.set_shader_parameter("cell_low",cell.position)
		look.set_shader_parameter("cell_high",cell.end)
		look.set_shader_parameter("face_axis",axis)
		look.set_shader_parameter("face_plane",plane_at)
		# The face's own cells: the cell and the one before it (its drawn
		# rock reaches into that), and the rock round them (own_box).
		var own := own_box(cell.merge(before))
		look.set_shader_parameter("own_low",own.position)
		look.set_shader_parameter("own_high",own.end)
		_cell = outer
		_plane = key
	if state!=_state:
		var colours := looks(state)
		(box.material_override as ShaderMaterial).set_shader_parameter("line_colour",colours[0])
		(box.material_override as ShaderMaterial).set_shader_parameter("edge_colour",colours[1])
		_state = state
	box.visible = true

## A top's or a ceiling's plane (m, its height): on the ground the hit on it
## (the drawn top, within the contour's slack of the stored step) or the
## stored step a riser's hit was read as; on a plate its stored face.
static func level(anchor: FaceAnchor) -> float:
	if anchor.owner==FaceAnchor.GROUND and absf(anchor.normal.y)>FaceAnchor.WALL_NORMAL_Y: return anchor.point.y
	return float(anchor.band.y if anchor.face==FaceAnchor.Face.UP else anchor.band.x)*TerrainEdits.STEP_METRES

## The space whose drawn surface counts as `cells`' own: them, a texel
## round, and RELIEF over and under them in their own columns (a cliff's
## rock leaning over the cell from the bands above, look sweep 2026-10-27).
## What stands beside them, a block before them, still hides them.
static func own_box(cells: AABB) -> AABB:
	return AABB(cells.position-OWN_MARGIN,cells.size+OWN_MARGIN*2.0)

## A side face's outward normal along its axis (StructureLayer.DIRS).
static func face_normal(anchor: FaceAnchor) -> Vector3:
	var out: Vector2i = StructureLayer.DIRS[anchor.side]
	return Vector3(out.x,0.0,out.y)

## A side face's plane: its coordinate (m) on the axis it looks along, the
## column's edge toward the air (where a block placed on it touches).
static func plane(anchor: FaceAnchor) -> float:
	var out: Vector2i = StructureLayer.DIRS[anchor.side]
	if out.x!=0: return float(anchor.column.x+(1 if out.x>0 else 0))*TerrainEdits.COLUMN_METRES
	return float(anchor.column.y+(1 if out.y>0 else 0))*TerrainEdits.COLUMN_METRES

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
	_plane = Vector4.ZERO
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
	_plane = Vector4.ZERO
	_state = -1
	return node
