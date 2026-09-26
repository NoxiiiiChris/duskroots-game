class_name RiftTool
extends Node3D
## The rift tool (A2, alpha-plan §4.1, revised with the user 2026-09-25): one
## tool with five modes. In Shape and Dissolve the focus crystal hangs at the
## cursor, snapped to the 0.5 m column grid. Holding the use button draws a
## lasso on that grid; on release the drawn cells (a closed loop also fills its
## inside) are brought to a flat target level: the ground height where the
## stroke started plus N steps of 0.25 m (Shape only fills up to it, Dissolve
## only cuts down to it). Templates from the radial change what the stroke
## makes: free, stairs, ramp, level (both directions), wall, pillar. Fight
## swings a stepped element slash that replaces the punch. Element (A6) and
## Bind (A7) are locked. Every change is a TerrainEditAuthority intent;
## Dissolve and Fight cost rift energy (Shape is free until A3).
## Mouse: LMB use, RMB radial, 1-5 mode, [ ] (and the wheel while drawing)
## height, H soft/hard. Controller: RT use, LT radial, d-pad left/right mode,
## up/down height, right stick aims.

signal changed

const MODES := ["shape","dissolve","fight","element","bind"]
const LIVE := ["shape","dissolve","fight"]
const LOCKED_PHASE := {"element":"A6","bind":"A7"}
## Radial templates; later they also carry a material (A3) and buildings (A4).
const TEMPLATES := ["free","stairs","ramp","level","wall","pillar"]
const MIN_STEPS := 1
const MAX_STEPS := 16
const MAX_CELLS := TerrainEditAuthority.MAX_AREA
## Controller reticle radius (metres) around the player.
const PAD_REACH := 7.0
const PAD_DEADZONE := 0.2
## A full rift-energy pool dissolves about 150 column steps or lands about
## 80 slashes; it refills in 60 s (PlayerVitalsState).
const DISSOLVE_STEPS_PER_POOL := 150.0
const SLASHES_PER_POOL := 80.0
const FIGHT_COOLDOWN := 0.35
const FIGHT_REACH := 2.4
const FIGHT_ARC_COS := 0.34
const FIGHT_DAMAGE := 22.0
const MESSAGE_SECONDS := 1.6
## Height (m) the crystal floats above the ground point under the cursor.
const FOCUS_HOVER := 0.9

var app: Node
var world: GeneratedWorld
var mode := 0
var template := 0
var style := "hard"
var steps := 2
var using := false
var radial_open := false
var target_point := Vector3.ZERO
var target_column: Variant = null
## The stroke: grid cells in drawing order and the ground level it started at.
var path: Array[Vector2i] = []
var base_level := 0
var element := ""
var message := ""
var last_result: Dictionary = {}
var _message_time := 0.0
var _cooldown := 0.0
var _serial := 0
var _pad := false
var focus: Node3D
var beam: MeshInstance3D
var preview: MeshInstance3D

func configure(owner_app: Node) -> void:
	app = owner_app
	world = app.world_root
	top_level = true
	world.authority.cost_check = _charge
	element = str(app.player.element)
	focus = RiftFx.make_focus(element)
	focus.top_level = true
	add_child(focus)
	beam = RiftFx.make_beam(element)
	beam.top_level = true
	beam.hide()
	add_child(beam)
	preview = MeshInstance3D.new()
	preview.name = "StrokePreview"
	preview.top_level = true
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	preview.material_override = material
	preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(preview)

func current_mode() -> String:
	return MODES[mode]

func current_template() -> String:
	return TEMPLATES[template]

func terrain_mode() -> bool:
	return current_mode()=="shape" or current_mode()=="dissolve"

func _active() -> bool:
	return app!=null and app.started and not app.menu_open and app.player!=null and is_instance_valid(app.player) \
		and world!=null and world.status=="READY"

func _input(event: InputEvent) -> void:
	if not _active(): return
	if event is InputEventMouseMotion: _pad = false
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value)>0.3: _pad = true
	var handled := true
	if event.is_action_pressed("tool_radial"):
		radial_open = true
	elif event.is_action_released("tool_radial"):
		radial_open = false
		if app.tool_hud!=null: apply_radial(app.tool_hud.radial_choice())
	elif event.is_action_pressed("tool_use"):
		_begin()
	elif event.is_action_released("tool_use"):
		_end()
	elif event.is_action_pressed("tool_mode_next"):
		set_mode(posmod(mode+1,MODES.size()))
	elif event.is_action_pressed("tool_mode_prev"):
		set_mode(posmod(mode-1,MODES.size()))
	elif event.is_action_pressed("tool_size_up"):
		adjust_steps(1)
	elif event.is_action_pressed("tool_size_down"):
		adjust_steps(-1)
	elif event.is_action_pressed("tool_style"):
		toggle_style()
	elif using and event is InputEventMouseButton and event.pressed \
			and (event.button_index==MOUSE_BUTTON_WHEEL_UP or event.button_index==MOUSE_BUTTON_WHEEL_DOWN):
		# While a stroke is drawn the wheel picks its height instead of zooming.
		adjust_steps(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
	else:
		handled = false
		for index in range(MODES.size()):
			if event.is_action_pressed("tool_mode_%d" % (index+1)):
				set_mode(index)
				handled = true
	if handled: get_viewport().set_input_as_handled()

func set_mode(index: int) -> void:
	_cancel()
	mode = clampi(index,0,MODES.size()-1)
	changed.emit()

func set_template(index: int) -> void:
	template = clampi(index,0,TEMPLATES.size()-1)
	changed.emit()

func toggle_style() -> void:
	style = "hard" if style=="soft" else "soft"
	changed.emit()

func adjust_steps(amount: int) -> void:
	steps = clampi(steps+amount,MIN_STEPS,MAX_STEPS)
	changed.emit()

## Radial choice: a template name (RiftToolHud.OPTIONS).
func apply_radial(choice: String) -> void:
	var index := TEMPLATES.find(choice)
	if index>=0: set_template(index)

func _cancel() -> void:
	using = false
	path.clear()

func _begin() -> void:
	match current_mode():
		"fight":
			_slash()
		"shape","dissolve":
			if target_column==null: return
			using = true
			path.clear()
			path.append(target_column)
			base_level = world.authority.height(target_column)
		_:
			_say(DuskrootLocale.t("TOOL_LOCKED") % LOCKED_PHASE.get(current_mode(),""))

func _end() -> void:
	if using and not path.is_empty():
		var targets := plan()
		if not targets.is_empty():
			var fit := "level" if current_template()=="level" else ("fill" if current_mode()=="shape" else "cut")
			var look := style
			if current_template()=="ramp": look = "soft"
			elif current_template() in ["stairs","wall","pillar"]: look = "hard"
			_submit(targets,fit,look)
	_cancel()

## Extends the stroke to `column` along a grid line (no gaps between cells).
func _extend(column: Vector2i) -> void:
	if path.is_empty() or path[-1]==column or path.size()>=MAX_CELLS: return
	var from: Vector2i = path[-1]
	var delta := column-from
	var count := maxi(absi(delta.x),absi(delta.y))
	for i in range(1,count+1):
		var cell := from+Vector2i(roundi(float(delta.x)*i/count),roundi(float(delta.y)*i/count))
		if cell!=path[-1]: path.append(cell)

## A stroke is closed when it ends next to where it started.
func closed() -> bool:
	if path.size()<6: return false
	var gap: Vector2i = path[-1]-path[0]
	return maxi(absi(gap.x),absi(gap.y))<=1

## Cells the stroke covers: the line, plus its inside when it is closed.
func stroke_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if path.is_empty(): return result
	if current_template()=="pillar":
		result.append(path[0])
		return result
	var seen := {}
	for cell: Vector2i in path:
		if not seen.has(cell):
			seen[cell] = true
			result.append(cell)
	if current_template()=="wall" or not closed(): return result
	var low := path[0]
	var high := path[0]
	for cell: Vector2i in path:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var cell := Vector2i(x,y)
			if not seen.has(cell) and _inside(Vector2(x,y)):
				seen[cell] = true
				result.append(cell)
				if result.size()>=MAX_CELLS: return result
	return result

## Even-odd test of a cell against the stroke polygon.
func _inside(point: Vector2) -> bool:
	var inside := false
	var count := path.size()
	for i in range(count):
		var a := Vector2(path[i])
		var b := Vector2(path[(i+1)%count])
		if (a.y>point.y)!=(b.y>point.y) and point.x<(b.x-a.x)*(point.y-a.y)/(b.y-a.y)+a.x:
			inside = not inside
	return inside

## Target heights of the stroke: [[x, z, height], ...].
func plan() -> Array:
	var cells := stroke_cells()
	var sign := 1 if current_mode()=="shape" else -1
	var targets := []
	if current_template() in ["stairs","ramp"]:
		# Rises from where the stroke started toward its farthest cell.
		var start := Vector2(path[0])
		var far := start
		for cell: Vector2i in cells:
			if Vector2(cell).distance_squared_to(start)>far.distance_squared_to(start): far = Vector2(cell)
		var axis := far-start
		var length := maxf(axis.length(),1.0)
		for cell: Vector2i in cells:
			var t := clampf((Vector2(cell)-start).dot(axis)/(length*length),0.0,1.0)
			var rise := roundi(t*steps) if current_template()=="ramp" else floori(t*(steps+0.999))
			targets.append([cell.x,cell.y,base_level+sign*clampi(rise,0,steps)])
		return targets
	var top := base_level+sign*steps
	for cell: Vector2i in cells: targets.append([cell.x,cell.y,top])
	return targets

func _submit(targets: Array, fit: String, look: String) -> void:
	_serial += 1
	var first: Array = targets[0]
	var intent := {"intent_id":"local:tool:%d:%d" % [Time.get_ticks_msec(),_serial],"actor":"local","op":"set",
		"center":[int(first[0]),int(first[1])],"size":1,"style":look,"base_revision":world.authority.revision(),
		"targets":targets,"fit":fit}
	last_result = world.submit_edit(intent)
	if not last_result.ok: _say(reason_text(str(last_result.reason)))

static func reason_text(reason: String) -> String:
	var key: String = {"energy":"TOOL_NO_ENERGY","blocked_prop":"TOOL_BLOCKED_PROP","occupied":"TOOL_OCCUPIED","range":"TOOL_RANGE",
		"bounds":"TOOL_BOUNDS","area":"TOOL_AREA"}.get(reason,"")
	return DuskrootLocale.t(key) if not key.is_empty() else ""

## TerrainEditAuthority cost hook: every removed column step costs rift
## energy; raising is free until the matter memory (A3).
func _charge(_intent: Dictionary, planned: Dictionary) -> String:
	var removed := 0
	for column: Vector2i in planned:
		removed += maxi(0,world.authority.height(column)-int(planned[column]))
	if removed==0: return ""
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	if vitals==null: return "energy"
	var cost := float(removed)*vitals.rift_energy_max/DISSOLVE_STEPS_PER_POOL
	return "" if app.session.world.spend_rift_energy("local",cost) else "energy"

func _slash() -> void:
	if _cooldown>0.0: return
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	if vitals==null or not app.session.world.spend_rift_energy("local",vitals.rift_energy_max/SLASHES_PER_POOL):
		_say(DuskrootLocale.t("TOOL_NO_ENERGY"))
		return
	var feet: Vector3 = app.player.global_position
	var toward := target_point-feet
	toward.y = 0.0
	if toward.length_squared()<0.01: toward = Vector3(1,0,0)
	var slash := RiftFx.make_slash(element,feet+Vector3.UP*0.55,toward)
	slash.top_level = true
	world.add_child(slash)
	if app.mobs!=null: app.mobs.hit_arc(feet,toward,FIGHT_REACH,FIGHT_ARC_COS,FIGHT_DAMAGE)
	_cooldown = FIGHT_COOLDOWN

func _say(text: String) -> void:
	if text.is_empty(): return
	message = text
	_message_time = MESSAGE_SECONDS

func _process(delta: float) -> void:
	if app==null or world==null: return
	var active := _active()
	visible = active
	if not active:
		_cancel()
		return
	_cooldown = maxf(0.0,_cooldown-delta)
	_message_time = maxf(0.0,_message_time-delta)
	if _message_time<=0.0: message = ""
	if str(app.player.element)!=element:
		element = str(app.player.element)
		RiftFx.recolor_focus(focus,element)
		var fresh := RiftFx.make_beam(element)
		beam.material_override = fresh.material_override
		fresh.free()
	_aim()
	if using and target_column!=null: _extend(target_column)
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	var time := Time.get_ticks_msec()/1000.0
	var hand := feet+right*0.75+Vector3.UP*(1.05+0.06*sin(time*2.2))
	if terrain_mode() and target_column!=null:
		# The crystal hangs exactly on the cursor: pulled from the ground hit
		# back along the camera ray, so it floats but projects onto the pointer.
		var toward_camera: Vector3 = app.camera.global_transform.basis.z
		var lift := FOCUS_HOVER+0.04*sin(time*2.2)
		focus.global_position = target_point+toward_camera*(lift/maxf(0.2,toward_camera.y))
	else:
		focus.global_position = hand
	(focus.get_node("Orbit") as Node3D).rotation.y = time*1.6
	(focus.get_node("Crystal") as Node3D).rotation.y = time*0.7
	beam.visible = using and terrain_mode()
	if beam.visible: RiftFx.update_beam(beam,hand,focus.global_position)
	_update_preview()

## Target under the mouse, or the controller reticle around the player.
func _aim() -> void:
	var feet: Vector3 = app.player.global_position
	var point := feet
	if _pad:
		var stick := Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))
		var right: Vector3 = app.camera.global_transform.basis.x
		var down: Vector3 = -app.camera.global_transform.basis.z
		right = Vector3(right.x,0.0,right.z).normalized()
		down = Vector3(down.x,0.0,down.z).normalized()
		if stick.length()<PAD_DEADZONE:
			var facing: Vector3 = app.player.movement_vector(OctantFacing.screen_vector(app.player.facing),false)
			point = feet+facing.normalized()*2.0
		else:
			point = feet+(right*stick.x-down*stick.y)*PAD_REACH*minf(1.0,stick.length())
		var hit := world.terrain_ray(point.x,point.z,app.player.get_rid())
		if not hit.is_empty(): point = hit.position
	else:
		var mouse := get_viewport().get_mouse_position()
		var from: Vector3 = app.camera.project_ray_origin(mouse)
		var query := PhysicsRayQueryParameters3D.create(from,from+app.camera.project_ray_normal(mouse)*200.0,PhysicsLayers.GROUND)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or not (hit.collider as Node).has_meta("chunk_key"):
			target_column = null
			return
		point = hit.position
	target_point = point
	target_column = TerrainEdits.column_at(point.x,point.z)

## Pixel-grid preview: the cursor cell, or the stroke's cells drawn as flat
## squares at their target level (gold border, light fill).
func _update_preview() -> void:
	if not terrain_mode() or target_column==null:
		preview.hide()
		return
	var targets := []
	if using and not path.is_empty():
		targets = plan()
	else:
		var column: Vector2i = target_column
		targets = [[column.x,column.y,world.authority.height(column)]]
	var inside := {}
	for entry: Array in targets: inside[Vector2i(entry[0],entry[1])] = true
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var fill := Color(0.88,0.78,0.51,0.28)
	var edge := Color(0.88,0.78,0.51,0.95)
	var w := 0.05
	var size := TerrainEdits.COLUMN_METRES
	for entry: Array in targets:
		var column := Vector2i(entry[0],entry[1])
		var y := float(maxi(int(entry[2]),world.authority.height(column)))*TerrainEdits.STEP_METRES+0.03
		var low := Vector2(column)*size
		_quad(mesh,low,low+Vector2(size,size),y,fill)
		# One-texel gold border along the outline of the stroke.
		for side: Array in [[Vector2i(0,-1),Vector2(0,0),Vector2(size,w)],[Vector2i(0,1),Vector2(0,size-w),Vector2(size,size)],
				[Vector2i(-1,0),Vector2(0,0),Vector2(w,size)],[Vector2i(1,0),Vector2(size-w,0),Vector2(size,size)]]:
			if not inside.has(column+side[0]): _quad(mesh,low+side[1],low+side[2],y+0.005,edge)
	mesh.surface_end()
	preview.mesh = mesh
	preview.show()

static func _quad(mesh: ImmediateMesh, a: Vector2, b: Vector2, y: float, colour: Color) -> void:
	for point: Vector2 in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(Vector3(point.x,y,point.y))
