class_name RenderWarmup
extends Node
## Draws the world's shaders once in a small hidden SubViewport (A4.95), from
## the title on. The GL Compatibility renderer compiles a shader the first
## time it is drawn, which stutters when a material first comes into view;
## after this pass the programs exist before a world is revealed.
##
## One material per step, each drawn twice (under the sun alone and with a
## lamp beside it, the two light set-ups a world has), on a quad or, for the
## shaders the world draws instanced, on a MultiMesh. The shaders stay
## referenced here for the app's life: a freed shader loses its programs.
## What only shows in play (a first lamp, a rare particle) still compiles in
## the frames LocalLoadJob draws behind the loading screen, or on sight.
##
## A program belongs to the conditions it is drawn under (2026-10-13: a
## walk compiled 77 programs although every file had been "drawn" here). So
## the stage draws as the world's window does: where that draws a scaled 3D
## picture (RenderResolution), the engine tonemaps in its post step and the
## shaders take other programs, and the stage is scaled too; when the window
## changes between the two, every material is drawn once more. And a
## material counts as drawn only when a frame has really been drawn since
## it was shown: a process frame can pass without a draw (a window that is
## changing its mode or screen, a hidden one).

## Every spatial shader below these folders is a world shader.
const SHADER_FOLDERS: Array[String] = ["res://scripts/world","res://art/shaders"]
const SHADER_EXTENSION := "gdshader"
## Shaders the world draws through a MultiMesh (their own program variant).
const INSTANCED: Array[String] = ["res://scripts/world/cover/ground_cover.gdshader"]
## One key per StandardMaterial3D variant of the structure looks: unshaded,
## alpha, flat lit and textured.
const STRUCTURE_KEYS: Array[String] = ["outline","glass","flat:808080","ntop:%s"]
const VIEW_PIXELS := 64
## Draws per material: without and with the lamp.
const PASSES := 2
const CAMERA_DISTANCE := 3.0
const CAMERA_SIZE := 2.0
const SUN_DEGREES := Vector3(-55,-90,0)
const LAMP_OFFSET := Vector3(0.6,0.4,0.8)
## The stage's 3D scale while the world's window draws a scaled 3D picture
## (any scale below 1 takes the engine's scaled path).
const SCALED_STAGE := 0.5
const NOT_ASKED := -1
## A window that draws nothing for this many process frames (minimised,
## covered) does not hold the load up: the subject then counts undrawn.
const UNDRAWN_LIMIT := 240

## {name, material, instanced} in drawing order.
var entries: Array[Dictionary] = []
var drawn := 0
var _viewport: SubViewport
var _lamp: OmniLight3D
var _subject: Node3D
var _pass := 0
var _kept: Array[Resource] = []
## The frames counted (_frames) when the subject's draw was asked for.
var _asked_at := NOT_ASKED
var _asked_process := 0
## Whether the stage draws a scaled 3D picture, as the world's window does.
var _scaled := false

## (done, total) for LocalLoadJob.
func counters() -> Vector2i:
	return Vector2i(drawn,entries.size())

func finished() -> bool:
	return drawn>=entries.size()

func _ready() -> void:
	name = "RenderWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if entries.is_empty(): entries = collect()
	for entry: Dictionary in entries: _kept.append(entry.material)
	_build_stage()

## The world's materials: a ShaderMaterial per spatial shader file and the
## structure looks' StandardMaterial3D variants.
static func collect() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for folder: String in SHADER_FOLDERS:
		for path: String in _shader_files(folder):
			var shader := load(path) as Shader
			if shader==null or shader.get_mode()!=Shader.MODE_SPATIAL: continue
			var material := ShaderMaterial.new()
			material.shader = shader
			list.append({"name":path,"material":material,"instanced":path in INSTANCED})
			if path in TerrainCastShaders.SOURCES:
				# The form the ground takes while something is cut away.
				var cut := ShaderMaterial.new()
				cut.shader = TerrainCastShaders.twin(shader)
				list.append({"name":path+" (cut in the shadow passes)","material":cut,"instanced":false})
	for key: String in STRUCTURE_KEYS:
		var full := key % TerrainPresenter.TOP_SETS[0] if key.contains("%s") else key
		list.append({"name":"structure:"+full,"material":StructureLooks.material(full),"instanced":false})
	return list

static func _shader_files(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension()==SHADER_EXTENSION: found.append(folder+"/"+file)
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_shader_files(folder+"/"+sub))
	found.sort()
	return found

func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "WarmupView"
	_viewport.size = Vector2i(VIEW_PIXELS,VIEW_PIXELS)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CAMERA_SIZE
	camera.position = Vector3(0,0,CAMERA_DISTANCE)
	_viewport.add_child(camera)
	camera.current = true
	# The world's light set-up: one shadowed sun, lamps without shadows.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = SUN_DEGREES
	sun.shadow_enabled = true
	_viewport.add_child(sun)
	_lamp = OmniLight3D.new()
	_lamp.position = LAMP_OFFSET
	_lamp.visible = false
	_viewport.add_child(_lamp)

func _process(_delta: float) -> void:
	if _subject==null and _world_scaled()!=_scaled:
		# The world's window changed between a full and a scaled 3D picture:
		# its shaders take other programs there, so all are drawn once more.
		_scaled = not _scaled
		_viewport.scaling_3d_scale = SCALED_STAGE if _scaled else 1.0
		drawn = 0
	if finished():
		_drop_subject()
		return
	if _subject==null:
		_show(entries[drawn])
		return
	# The subject is drawn once a frame has been drawn since it was asked for.
	if _frames()<=_asked_at and Engine.get_process_frames()-_asked_process<UNDRAWN_LIMIT: return
	_pass += 1
	if _pass<PASSES:
		_lamp.visible = true
		_ask()
		return
	_drop_subject()
	drawn += 1

## Whether the world's window draws its 3D picture scaled.
func _world_scaled() -> bool:
	return not is_equal_approx(get_tree().root.scaling_3d_scale,1.0)

## The frames that count as draws: the drawn ones, and the process frames in
## a run that draws nothing (a headless run, where nothing compiles either).
func _frames() -> int:
	return Engine.get_frames_drawn() if DisplaySettingsAdapter.has_display() else Engine.get_process_frames()

## Asks for the stage's next draw.
func _ask() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_asked_at = _frames()
	_asked_process = Engine.get_process_frames()

func _show(entry: Dictionary) -> void:
	var quad := QuadMesh.new()
	if entry.instanced:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.use_custom_data = true
		multi.mesh = quad
		multi.instance_count = 1
		multi.set_instance_transform(0,Transform3D.IDENTITY)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.material_override = entry.material
		_subject = instance
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = quad
		mesh.material_override = entry.material
		_subject = mesh
	_viewport.add_child(_subject)
	_pass = 0
	_lamp.visible = false
	_ask()

func _drop_subject() -> void:
	if _subject==null: return
	_subject.queue_free()
	_subject = null
