class_name RiftToolAim
extends RefCounted
## The rift tool's aim (split out of RiftTool in A4.5): the pointer or the
## pad reticle onto terrain, plates and pieces (through what the housing
## cutaway hides; on the locked plane while the level lock is on), setting
## the tool's target column, level, structure and pipette target.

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

## Target under the mouse, or the controller reticle around the player.
## Stable across levels (user feedback 2026-09-26: the selection flickered
## between two levels): a hit on a wall or edge is pushed a little into the
## ground, so it belongs to the column that owns that face; while a stroke is
## drawn the pointer is projected onto the horizontal plane of the stroke's
## start level instead, so the drawn cells never jump. A4.5: rays meet
## terrain and structures alike (a plate top is a surface like the ground)
## and pass through what the housing cutaway hides; with the level lock the
## pointer always lies on the locked plane.
func update() -> void:
	var feet: Vector3 = tool.app.player.global_position
	# Graben digs from the aimed spot's own floor: no locked plane.
	var locked := tool.level_lock and tool.terrain_mode() and not tool.digging()
	var drawing := tool.using and tool.terrain_mode()
	var plane := float(tool.lock_level if locked and not drawing else tool.base_level)*TerrainEdits.STEP_METRES
	var mask := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
	# Graben aims at cliff and cave walls too (their own layer, no rails).
	if tool.digging(): mask |= PhysicsLayers.CLIFFS
	if tool.pad:
		var point := pad_spot(feet)
		if locked or drawing:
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
		_aim_hit(seen if not seen.is_empty() else drop)
		return
	var mouse: Vector2 = held_at if pointer==Pointer.HELD and held_at is Vector2 else tool.get_viewport().get_mouse_position()
	if not _pointer_aims(mouse):
		_aim_none()
		return
	var from: Vector3 = tool.app.camera.project_ray_origin(mouse)
	var along: Vector3 = tool.app.camera.project_ray_normal(mouse)
	if (locked or drawing) and absf(along.y)>0.01:
		var on_plane: Variant = Plane(Vector3.UP,plane).intersects_ray(from,along)
		if on_plane!=null:
			_aim_plane(on_plane)
			return
	_aim_hit(_ray(from,along*200.0,mask))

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

## A physics ray that passes through geometry the housing cutaway hides or
## the depth view dithers.
func _ray(from: Vector3, motion: Vector3, mask: int) -> Dictionary:
	var view: StructurePresenter = tool.world.structure_view
	var space := tool.get_world_3d().direct_space_state
	var start := from
	var end := from+motion
	var direction := motion.normalized()
	for _pass in range(8):
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,mask))
		if hit.is_empty() or view==null: return hit
		var structure := (hit.collider as Node).has_meta("structure_chunk")
		if not view.cutaway.hides(hit.position,structure) and not view.depth_view.hides(hit.position): return hit
		start = (hit.position as Vector3)+direction*0.02
	return {}

func _aim_none() -> void:
	tool.digger.clear()
	tool.target_column = null
	tool.target_structure = {}
	tool.pointed = {}

## The pointer on the locked or stroke plane (no structure targets there,
## except an echo to take).
func _aim_plane(point: Vector3) -> void:
	tool.target_point = point
	tool.target_column = TerrainEdits.column_at(point.x,point.z)
	if tool.using: return
	# The locked plane inside a tunnel is no target of the works on the
	# land's top either (they would change the ground above it, unseen).
	if tool.world.ground.roofed(point+Vector3.UP*RiftTool.AIM_INSET):
		_aim_none()
		return
	tool.target_level = tool.lock_level
	tool.target_structure = _echo_near(tool.target_column) if tool.current_mode()=="dissolve" else {}
	tool.pointed = {}

func _aim_hit(hit: Dictionary) -> void:
	if not hit.is_empty() and (hit.collider as Node).has_meta("structure_chunk"):
		# Graben digs ground only (no building inside a tunnel yet).
		if tool.digging(): _aim_none()
		else: _aim_structure(hit)
		return
	if hit.is_empty() or not _ground(hit.collider as Node):
		_aim_none()
		return
	var point: Vector3 = hit.position
	var inside := point-(hit.normal as Vector3)*RiftTool.AIM_INSET
	tool.target_structure = {}
	tool.pointed = {}
	# Graben aims into the ground: walls, tunnels, open ground (RiftToolDig).
	if tool.digging():
		tool.digger.aim_hit(point,hit.normal)
		return
	# A tunnel's floor, wall or ceiling is no target of the works on the
	# land's top (they would change the ground above it, unseen).
	if tool.world.ground.roofed(point+(hit.normal as Vector3)*RiftTool.AIM_INSET):
		_aim_none()
		return
	tool.target_point = point
	tool.target_column = TerrainEdits.column_at(inside.x,inside.z)
	tool.target_level = tool.world.authority.height(tool.target_column)
	tool.target_structure = _echo_near(tool.target_column) if tool.current_mode()=="dissolve" else {}
	tool.pointed = {}

## True for a chunk's ground body or its cliff walls (a child body).
static func _ground(collider: Node) -> bool:
	if collider==null: return false
	if collider.has_meta("chunk_key"): return true
	return collider.get_collision_layer()&PhysicsLayers.CLIFFS!=0 and collider.get_parent()!=null and collider.get_parent().has_meta("chunk_key") if collider is CollisionObject3D else false

## True while Shift / pad LB is held: Dissolve takes a plate's whole group.
func whole() -> bool:
	return Input.is_action_pressed("tool_whole")

## A ray hit on the structure layer: a top face is the level strokes and
## pieces start on (a side face: the top of what stands there); a piece is
## the dissolve target, a plate only while Shift / LB asks for its whole
## group (else Dissolve takes plate steps like terrain, A4.5).
func _aim_structure(hit: Dictionary) -> void:
	var point: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	var inside := point-normal*RiftTool.AIM_INSET
	tool.target_point = point
	tool.target_column = TerrainEdits.column_at(inside.x,inside.z)
	var found := _structure_at(point,normal)
	tool.pointed = found
	if found.has("plate") and not (tool.current_mode()=="dissolve" and whole()): found = {}
	tool.target_structure = found if tool.current_mode()=="dissolve" else {}
	if normal.y>0.7: tool.target_level = roundi(point.y/TerrainEdits.STEP_METRES)
	else: tool.target_level = int(tool.world.builds.surface(tool.target_column,floori(inside.y/TerrainEdits.STEP_METRES)+1).top)

## The structure a structure-layer ray hit belongs to ({piece}/{plate, group}).
func _structure_at(point: Vector3, normal: Vector3) -> Dictionary:
	var inside := point-normal*RiftTool.AIM_INSET
	var column := TerrainEdits.column_at(inside.x,inside.z)
	var step := floori(inside.y/TerrainEdits.STEP_METRES)
	var layer := tool.world.structures
	for dy in range(-1,2):
		for dx in range(-1,2):
			for value: Dictionary in layer.pieces_at(column+Vector2i(dx,dy)):
				var span := StructureLayer.piece_span(value,column+Vector2i(dx,dy))
				if (dx==0 and dy==0 or value.kind=="core") and step>=span.x-1 and step<=maxi(span.y,span.x+2): return {"piece":value.id}
	for bottom: int in layer.plate_levels(column):
		var slab := layer.plate(column,bottom)
		if step>=bottom-1 and step<=bottom+slab.y: return {"plate":Vector3i(column.x,bottom,column.y),"group":slab.z}
	return {}

## An echo lying on or next to the cursor column (no collider of its own).
func _echo_near(column: Vector2i) -> Dictionary:
	for dy in range(-1,2):
		for dx in range(-1,2):
			for value: Dictionary in tool.world.structures.pieces_at(column+Vector2i(dx,dy)):
				if value.kind=="echo": return {"piece":value.id}
	return {}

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
