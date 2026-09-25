class_name RiftTool
extends Node3D
## The rift tool (A2, alpha-plan §4.1): one tool with five modes. Shape and
## Dissolve draw terrain edits (Line: hold and drag; Area: drag a rectangle
## (hard) or ellipse (soft) and release; Body: an area plus a height picked
## with the mouse wheel / d-pad before release). Fight swings an element slash
## that replaces the punch. Element (A6) and Bind (A7) are in the framework
## but still locked. Every terrain change is an intent to the world's
## TerrainEditAuthority; Dissolve and Fight cost rift energy through the
## world authority (Shape is free until the matter memory, A3).
## Mouse: left button uses, right button holds the brush radial, 1-5 pick a
## mode, [ ] size, H soft/hard. Controller: RT uses, LT holds the radial,
## d-pad left/right mode, up/down size (Body: height), right stick aims.

signal changed

const MODES := ["shape","dissolve","fight","element","bind"]
const LIVE := ["shape","dissolve","fight"]
const LOCKED_PHASE := {"element":"A6","bind":"A7"}
const FORMS := ["line","area","body"]
const MIN_SIZE := 1
const MAX_SIZE := 8
const PAINT_INTERVAL := 0.12
## Controller reticle radius (metres) around the player.
const PAD_REACH := 7.0
const PAD_DEADZONE := 0.2
## A full rift-energy pool dissolves about 150 column steps or lands about
## 40 slashes; it refills in 60 s (PlayerVitalsState).
const DISSOLVE_STEPS_PER_POOL := 150.0
const SLASHES_PER_POOL := 40.0
const FIGHT_COOLDOWN := 0.35
const FIGHT_REACH := 1.6
const FIGHT_ARC_COS := 0.34
const FIGHT_DAMAGE := 22.0
const MESSAGE_SECONDS := 1.6

var app: Node
var world: GeneratedWorld
var mode := 0
var form := 0
var size := 3
var style := "soft"
var body_steps := 2
var using := false
var radial_open := false
var target_point := Vector3.ZERO
var target_column: Variant = null
var anchor: Variant = null
var element := ""
var message := ""
var last_result: Dictionary = {}
var _message_time := 0.0
var _paint_timer := 0.0
var _cooldown := 0.0
var _serial := 0
var _pad := false
var focus: Node3D
var beam: MeshInstance3D
var preview: MeshInstance3D
var _preview_material: StandardMaterial3D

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
	preview.name = "BrushPreview"
	preview.top_level = true
	_preview_material = StandardMaterial3D.new()
	_preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_material.albedo_color = Color("e1c682")
	_preview_material.no_depth_test = true
	preview.material_override = _preview_material
	preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(preview)

func current_mode() -> String:
	return MODES[mode]

func current_form() -> String:
	return FORMS[form]

func live() -> bool:
	return current_mode() in LIVE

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
		_adjust(1)
	elif event.is_action_pressed("tool_size_down"):
		_adjust(-1)
	elif event.is_action_pressed("tool_style"):
		toggle_style()
	elif using and current_form()=="body" and event is InputEventMouseButton and event.pressed \
			and (event.button_index==MOUSE_BUTTON_WHEEL_UP or event.button_index==MOUSE_BUTTON_WHEEL_DOWN):
		# While a body is drawn the wheel picks its height instead of zooming.
		_adjust(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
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

func set_form(index: int) -> void:
	_cancel()
	form = clampi(index,0,FORMS.size()-1)
	changed.emit()

func toggle_style() -> void:
	style = "hard" if style=="soft" else "soft"
	changed.emit()

func _adjust(amount: int) -> void:
	if using and current_form()=="body":
		body_steps = clampi(body_steps+amount,1,TerrainEditAuthority.MAX_STEPS)
	else:
		size = clampi(size+amount,MIN_SIZE,MAX_SIZE)
	changed.emit()

## Radial choices (RiftToolHud.OPTIONS order).
func apply_radial(choice: String) -> void:
	match choice:
		"line": set_form(0)
		"area": set_form(1)
		"body": set_form(2)
		"style": toggle_style()
		"smaller": _adjust(-1)
		"larger": _adjust(1)

func _cancel() -> void:
	using = false
	anchor = null

func _begin() -> void:
	match current_mode():
		"fight":
			_slash()
		"shape","dissolve":
			if target_column==null: return
			using = true
			if current_form()=="line":
				_paint_timer = 0.0
			else:
				anchor = target_column
		_:
			_say(DuskrootLocale.t("TOOL_LOCKED") % LOCKED_PHASE.get(current_mode(),""))

func _end() -> void:
	if using and anchor!=null and target_column!=null and current_form()!="line":
		var extra := {"shape":"ellipse" if style=="soft" else "rect","to":[(target_column as Vector2i).x,(target_column as Vector2i).y],
			"steps":body_steps if current_form()=="body" else 1}
		_submit(anchor,extra)
	_cancel()

func _submit(center: Vector2i, extra: Dictionary = {}) -> void:
	_serial += 1
	var intent := {"intent_id":"local:tool:%d:%d" % [Time.get_ticks_msec(),_serial],"actor":"local",
		"op":"raise" if current_mode()=="shape" else "lower","center":[center.x,center.y],"size":size,"style":style,
		"base_revision":world.authority.revision()}
	intent.merge(extra)
	last_result = world.submit_edit(intent)
	if not last_result.ok: _say(reason_text(str(last_result.reason)))

static func reason_text(reason: String) -> String:
	var key: String = {"energy":"TOOL_NO_ENERGY","blocked_prop":"TOOL_BLOCKED_PROP","occupied":"TOOL_OCCUPIED","range":"TOOL_RANGE",
		"bounds":"TOOL_BOUNDS","area":"TOOL_AREA"}.get(reason,"")
	return DuskrootLocale.t(key) if not key.is_empty() else ""

## TerrainEditAuthority cost hook: Dissolve pays rift energy per removed
## column step; Shape is free until the matter memory (A3).
func _charge(intent: Dictionary, planned: Dictionary) -> String:
	if intent.op!="lower": return ""
	var steps := 0
	for column: Vector2i in planned:
		steps += maxi(0,world.authority.height(column)-int(planned[column]))
	var vitals: PlayerVitalsState = app.session.world.player_vitals("local")
	if vitals==null: return "energy"
	var cost := float(steps)*vitals.rift_energy_max/DISSOLVE_STEPS_PER_POOL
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
	var feet: Vector3 = app.player.global_position
	var right: Vector3 = app.camera.global_transform.basis.x
	right = Vector3(right.x,0.0,right.z).normalized()
	var time := Time.get_ticks_msec()/1000.0
	focus.global_position = feet+right*0.75+Vector3.UP*(1.05+0.06*sin(time*2.2))
	(focus.get_node("Orbit") as Node3D).rotation.y = time*1.6
	(focus.get_node("Crystal") as Node3D).rotation.y = time*0.7
	var terrain_mode := current_mode()=="shape" or current_mode()=="dissolve"
	beam.visible = using and terrain_mode
	if beam.visible: RiftFx.update_beam(beam,focus.global_position,target_point)
	_update_preview(terrain_mode)
	if using and terrain_mode and current_form()=="line" and target_column!=null:
		_paint_timer -= delta
		if _paint_timer<=0.0:
			_paint_timer = PAINT_INTERVAL
			_submit(target_column)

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

## Gold outline of the columns the next action touches.
func _update_preview(terrain_mode: bool) -> void:
	if not terrain_mode or target_column==null:
		preview.hide()
		return
	var columns: Array[Vector2i]
	if using and anchor!=null:
		columns = TerrainEditAuthority.area(anchor,target_column,style=="soft")
	else:
		columns = TerrainEditAuthority.brush(target_column,size)
	var inside := {}
	for column: Vector2i in columns: inside[column] = true
	var lines := PackedVector3Array()
	var sides := [[Vector2i(0,-1),Vector2(0,0),Vector2(1,0)],[Vector2i(1,0),Vector2(1,0),Vector2(1,1)],
		[Vector2i(0,1),Vector2(1,1),Vector2(0,1)],[Vector2i(-1,0),Vector2(0,1),Vector2(0,0)]]
	for column: Vector2i in columns:
		var y := float(world.authority.height(column))*TerrainEdits.STEP_METRES+0.03
		for side: Array in sides:
			if inside.has(column+side[0]): continue
			var a: Vector2 = (Vector2(column)+side[1])*TerrainEdits.COLUMN_METRES
			var b: Vector2 = (Vector2(column)+side[2])*TerrainEdits.COLUMN_METRES
			lines.append(Vector3(a.x,y,a.y))
			lines.append(Vector3(b.x,y,b.y))
	if lines.is_empty():
		preview.hide()
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for point: Vector3 in lines: mesh.surface_add_vertex(point)
	mesh.surface_end()
	preview.mesh = mesh
	preview.show()
