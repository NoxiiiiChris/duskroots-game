class_name TerrainDevBrush
extends Node3D
## Developer terrain brush for phase A1 (debug builds only; replaced by the
## rift tool in A2). B toggles it; while on, the left mouse button raises and
## the right one lowers the ground under the cursor by 0.25 m (hold to keep
## painting), [ and ] change the size (1-8 columns), H switches soft/hard.
## It only sends intents to the world's TerrainEditAuthority, like a remote
## client would.

const PAINT_INTERVAL := 0.12
const MIN_SIZE := 1
const MAX_SIZE := 8

var app: Node
var active := false
var size := 3
var style := "soft"
var _painting := ""
var _cooldown := 0.0
var _sequence := 0
var _marker: MeshInstance3D
var _label: Label3D
var last_result: Dictionary = {}

func configure(owner_app: Node) -> void:
	app = owner_app
	_marker = MeshInstance3D.new()
	_marker.name = "BrushMarker"
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.88,0.78,0.51,0.45)
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_marker.material_override = material
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.top_level = true
	_marker.hide()
	add_child(_marker)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 28
	_label.pixel_size = 0.01
	_label.top_level = true
	_label.hide()
	add_child(_label)

func _input(event: InputEvent) -> void:
	if app==null or not app.started or app.menu_open: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				active = not active
				_painting = ""
				_marker.visible = active
				_label.visible = active
				get_viewport().set_input_as_handled()
				return
			KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
				if active:
					size = clampi(size+(1 if event.keycode==KEY_BRACKETRIGHT else -1),MIN_SIZE,MAX_SIZE)
					get_viewport().set_input_as_handled()
				return
			KEY_H:
				if active:
					style = "hard" if style=="soft" else "soft"
					get_viewport().set_input_as_handled()
				return
	if not active or not event is InputEventMouseButton: return
	var button := (event as InputEventMouseButton).button_index
	if button!=MOUSE_BUTTON_LEFT and button!=MOUSE_BUTTON_RIGHT: return
	get_viewport().set_input_as_handled()
	if event.pressed:
		_painting = "raise" if button==MOUSE_BUTTON_LEFT else "lower"
		_cooldown = 0.0
	else:
		_painting = ""

func _process(delta: float) -> void:
	if not active or app==null or app.world_root==null: return
	var target: Variant = _cursor_column()
	_update_marker(target)
	if _painting.is_empty() or target==null: return
	_cooldown -= delta
	if _cooldown>0.0: return
	_cooldown = PAINT_INTERVAL
	_sequence += 1
	var world: GeneratedWorld = app.world_root
	last_result = world.submit_edit({"intent_id":"local:dev:%d:%d" % [Time.get_ticks_msec(),_sequence],"actor":"local",
		"op":_painting,"center":[(target as Vector2i).x,(target as Vector2i).y],"size":size,"style":style,
		"base_revision":world.authority.revision()})

## Column under the mouse cursor (terrain ray), or null.
func _cursor_column() -> Variant:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera==null: return null
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var query := PhysicsRayQueryParameters3D.create(from,from+camera.project_ray_normal(mouse)*200.0,PhysicsLayers.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not (hit.collider as Node).has_meta("chunk_key"): return null
	return TerrainEdits.column_at(hit.position.x-hit.normal.x*0.01,hit.position.z-hit.normal.z*0.01)

func _update_marker(target: Variant) -> void:
	if target==null:
		_marker.hide()
		return
	var world: GeneratedWorld = app.world_root
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for column: Vector2i in TerrainEditAuthority.brush(target,size):
		var y := float(world.authority.height(column))*TerrainEdits.STEP_METRES+0.03
		var low := Vector2(column)*TerrainEdits.COLUMN_METRES+Vector2(0.04,0.04)
		var high := low+Vector2(TerrainEdits.COLUMN_METRES-0.08,TerrainEdits.COLUMN_METRES-0.08)
		for point: Vector2 in [low,Vector2(high.x,low.y),high,low,high,Vector2(low.x,high.y)]:
			mesh.surface_add_vertex(Vector3(point.x,y,point.y))
	mesh.surface_end()
	_marker.mesh = mesh
	_marker.show()
	var centre := (Vector2(target)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	_label.position = Vector3(centre.x,float(world.authority.height(target))*TerrainEdits.STEP_METRES+1.2,centre.y)
	var reason: String = last_result.get("reason","")
	_label.text = "%s %d%s" % [style,size,"" if reason.is_empty() else "  ("+reason+")"]
	_label.show()
