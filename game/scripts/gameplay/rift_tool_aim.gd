class_name RiftToolAim
extends RefCounted
## The rift tool's aim (split out of RiftTool in A4.5): the pointer or the
## pad reticle onto terrain, cliffs, plates and pieces (through what the
## housing cutaway and the depth view hide), read into the face anchor the
## tool places on and breaks (FaceAnchor, A4.8 part 8: a hollow's floor,
## walls and ceiling are faces too) and the tool's target column and level.

## Where the mouse aim comes from. LIVE: the real pointer while it lies in
## the focused game window (user 2026-10-10: a pointer outside the window or
## over another application aims at nothing, so no reach ring or cell outline
## appears for it). HELD: the pointer wherever it is (review captures that
## steer it in a window without focus). PARKED: never (captures of the world
## itself).
enum Pointer {LIVE, HELD, PARKED}
## How far a pad reticle's ray looks down for what the player stands on (m).
const PAD_DROP_M := 200.0

var tool: RiftTool
var pointer := Pointer.LIVE
## A fixed screen point for the HELD pointer (review captures that steer the
## tool in a window the real pointer may cross); null: the pointer's own.
var held_at: Variant = null
## A fixed right stick for the pad reticle (review captures and tests that
## steer it without a pad); null: the pad's own.
var held_stick: Variant = null
## The one query every ray of the aim reuses (package 8 H6: no query object
## built per ray and frame).
var _query := PhysicsRayQueryParameters3D.new()
## The last hit read into a face anchor and the world's revisions then
## (structures, terrain): the same hit on an unchanged world names the same
## anchor, so a still pointer skips FaceAnchor's search of the columns.
var _hit_point := Vector3.INF
var _hit_normal := Vector3.ZERO
var _hit_owner := ""
var _hit_revisions := Vector2i(-1,-1)
var _hit_face: FaceAnchor = null

## Target under the mouse, or the controller reticle around the player.
## Stable across levels (user feedback 2026-09-26: the selection flickered
## between two levels): a hit on a wall or edge is pushed a little into the
## ground, so it belongs to the column that owns that face; while a stroke is
## drawn the pointer is projected onto the horizontal plane of the stroke's
## start step instead, so the drawn cells never jump. A4.5: rays meet
## terrain and structures alike and pass through what the housing cutaway
## hides.
func update() -> void:
	var feet: Vector3 = tool.app.player.global_position
	var drawing := tool.using and tool.terrain_mode()
	var plane := float(tool.base_level)*TerrainEdits.STEP_METRES
	var mask := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
	# Bauen and Graben aim at cliff and cave walls too (their own layer, no rails).
	if tool.terrain_mode(): mask |= PhysicsLayers.CLIFFS
	if tool.pad:
		var point := pad_spot(feet)
		if drawing:
			_aim_plane(Vector3(point.x,plane,point.z))
			return
		# The reticle drops onto the highest surface below head height (the
		# floor or roof the player stands on), then what the camera sees in
		# front of that spot is the target (a structure between them).
		var drop := _ray(Vector3(point.x,feet.y+RiftTool.PAD_HEAD,point.z),Vector3.DOWN*PAD_DROP_M,mask)
		var under: Variant = _dropped(point,drop)
		if under==null:
			_aim_none()
			return
		point = under
		var eye: Vector3 = tool.app.camera.global_position
		var seen := _ray(eye,point-eye+(point-eye).normalized()*0.1,mask)
		if seen.is_empty(): _aim_hit(drop,Vector3.DOWN)
		else: _aim_hit(seen,point-eye)
		return
	var mouse: Vector2 = held_at if pointer==Pointer.HELD and held_at is Vector2 else tool.get_viewport().get_mouse_position()
	if not _pointer_aims(mouse):
		_aim_none()
		return
	var from: Vector3 = tool.app.camera.project_ray_origin(mouse)
	var along: Vector3 = tool.app.camera.project_ray_normal(mouse)
	if drawing and absf(along.y)>0.01:
		var on_plane: Variant = Plane(Vector3.UP,plane).intersects_ray(from,along)
		if on_plane!=null:
			_aim_plane(on_plane)
			return
	_aim_hit(_ray(from,along*200.0,mask),along)

## True while the pointer at `mouse` (viewport coordinates) aims the tool.
## Without a real display (headless runs) there is no pointer to lose.
func _pointer_aims(mouse: Vector2) -> bool:
	if pointer!=Pointer.LIVE or not DisplaySettingsAdapter.has_display(): return pointer!=Pointer.PARKED
	return pointer_in_window(tool.get_window().has_focus(),mouse,tool.get_viewport().get_visible_rect())

## The pad reticle's spot round the player's `feet` now: out along the right
## stick (`held_stick` when set) up to RiftTool.PAD_REACH, else two metres the
## way the player faces.
func pad_spot(feet: Vector3) -> Vector3:
	var stick: Vector2 = held_stick if held_stick is Vector2 else Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))
	if stick.length()<RiftTool.PAD_DEADZONE:
		var facing: Vector3 = tool.app.player.movement_vector(OctantFacing.screen_vector(tool.app.player.facing),false)
		return feet+facing.normalized()*2.0
	var right: Vector3 = tool.app.camera.global_transform.basis.x
	var down: Vector3 = -tool.app.camera.global_transform.basis.z
	right = Vector3(right.x,0.0,right.z).normalized()
	down = Vector3(down.x,0.0,down.z).normalized()
	return feet+(right*stick.x-down*stick.y)*RiftTool.PAD_REACH*minf(1.0,stick.length())

## Where a pad reticle at `point` lies on what the player stands on: where
## `drop` (its ray down from head height) met it, else the terrain there;
## null over nothing.
func _dropped(point: Vector3, drop: Dictionary) -> Variant:
	if not drop.is_empty(): return drop.position
	var ground := tool.world.terrain_ray(point.x,point.z,tool.app.player.get_rid())
	return null if ground.is_empty() else ground.position

## The LIVE rule: the window has the focus and the pointer lies in its view.
static func pointer_in_window(focused: bool, mouse: Vector2, view: Rect2) -> bool:
	return focused and view.has_point(mouse)

## A physics ray that passes through geometry the housing cutaway or the
## depth view hides.
func _ray(from: Vector3, motion: Vector3, mask: int) -> Dictionary:
	var view: StructurePresenter = tool.world.structure_view
	var space := tool.get_world_3d().direct_space_state
	var start := from
	var end := from+motion
	var direction := motion.normalized()
	_query.collision_mask = mask
	_query.to = end
	for _pass in range(8):
		_query.from = start
		var hit := space.intersect_ray(_query)
		if hit.is_empty() or view==null: return hit
		var structure := (hit.collider as Node).has_meta("structure_chunk")
		if not view.cutaway.hides(hit.position,structure) and not view.depth_view.hides(hit.position): return hit
		start = (hit.position as Vector3)+direction*0.02
	return {}

func _aim_none() -> void:
	tool.digger.clear()
	tool.target_column = null
	tool.anchor = null

## The pointer on the stroke's plane while a row or a corridor is drawn.
func _aim_plane(point: Vector3) -> void:
	tool.target_point = point
	tool.target_column = TerrainEdits.column_at(point.x,point.z)

## A ray hit along `direction` (its normal read by `facing`).
func _aim_hit(hit: Dictionary, direction: Vector3) -> void:
	if hit.is_empty() or not (hit.collider is CollisionObject3D):
		_aim_none()
		return
	var normal := facing(hit.normal,direction)
	var collider := hit.collider as CollisionObject3D
	var owner := ""
	if collider.has_meta("structure_chunk"):
		# Graben digs ground only.
		if tool.digging():
			_aim_none()
			return
		# Pieces share the chunk's body on the layer PIECES, plates have one
		# of their own (StructureChunkBuild).
		owner = FaceAnchor.PIECE if collider.get_collision_layer()&PhysicsLayers.PIECES!=0 else FaceAnchor.PLATE
	elif _ground(collider):
		# Graben aims into the ground: walls, tunnels, open ground (RiftToolDig).
		if tool.digging():
			tool.anchor = null
			tool.digger.aim_hit(hit.position,normal)
			return
		owner = FaceAnchor.GROUND
	else:
		_aim_none()
		return
	var face := _face_of(hit.position,normal,owner)
	if face==null:
		_aim_none()
		return
	tool.anchor = face
	tool.target_point = hit.position
	tool.target_column = face.air_column
	# A block's cell starts on the face (under a ceiling it hangs from it);
	# a piece's level is the air cell's, the authority finds the floor.
	tool.target_level = face.place_bottom(BuildCatalogue.form(tool.entry).x if BuildCatalogue.is_cell(tool.entry) else 0)

## The face anchor of a hit (FaceAnchor.of_hit), the last one again for the
## same hit on an unchanged world.
func _face_of(point: Vector3, normal: Vector3, owner: String) -> FaceAnchor:
	var revisions := Vector2i(tool.world.builds.revision(),tool.world.authority.revision())
	if point==_hit_point and normal==_hit_normal and owner==_hit_owner and revisions==_hit_revisions: return _hit_face
	_hit_point = point
	_hit_normal = normal
	_hit_owner = owner
	_hit_revisions = revisions
	_hit_face = FaceAnchor.of_hit(tool.world.builds.space,point,normal,owner)
	return _hit_face

## A hit's normal as seen from a ray along `direction`: a face met from
## behind (a hollow's or a cave wall's collision wound toward the rock, found
## 2026-10-26) turns its normal against the ray, so the face is read from the
## side the ray came from.
static func facing(normal: Vector3, direction: Vector3) -> Vector3:
	return -normal if normal.dot(direction)>0.0 else normal

## True for a chunk's ground body or its cliff walls (a child body).
static func _ground(collider: Node) -> bool:
	if collider==null: return false
	if collider.has_meta("chunk_key"): return true
	return collider.get_collision_layer()&PhysicsLayers.CLIFFS!=0 and collider.get_parent()!=null and collider.get_parent().has_meta("chunk_key") if collider is CollisionObject3D else false

## The ray `_ray` for whoever aims through what the player sees (CombatAim:
## an attack's target, spells improvement plan 2026-10-21).
func ray(from: Vector3, motion: Vector3, mask: int) -> Dictionary:
	return _ray(from,motion,mask)

## Where the aim lies on screen now, also where the build aim finds no target
## (a tunnel's floor) and before the build aim follows it this frame (Codex
## 2026-10-23), for CombatAim: the mouse (`held_at` for a held pointer) by the
## same rule as `update`, null when it aims at nothing (outside the focused
## window, parked); with the pad its reticle where `update` drops it, null
## over nothing.
func pointer_screen() -> Variant:
	if tool.pad:
		var feet: Vector3 = tool.app.player.global_position
		var point := pad_spot(feet)
		var under: Variant = _dropped(point,_ray(Vector3(point.x,feet.y+RiftTool.PAD_HEAD,point.z),Vector3.DOWN*PAD_DROP_M,PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES))
		return tool.app.camera.unproject_position(under) if under is Vector3 else null
	var mouse: Vector2 = held_at if pointer==Pointer.HELD and held_at is Vector2 else tool.get_viewport().get_mouse_position()
	return mouse if _pointer_aims(mouse) else null
