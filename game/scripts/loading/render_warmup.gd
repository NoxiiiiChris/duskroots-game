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
## The world's materials are its shader files and the looks the engine
## generates a shader for (GeneratedLooks: every StandardMaterial3D, sprite
## and label). A look that is in neither still compiles on sight.
##
## A program belongs to the conditions it is drawn under (2026-10-13: a
## walk compiled 77 programs although every file had been "drawn" here). So
## the stage draws as the world's window does: where that draws a scaled 3D
## picture (RenderResolution), the engine tonemaps in its post step and the
## shaders take other programs, and the stage is scaled too; when the window
## changes between the two, every material is drawn once more. And a
## material counts as drawn only when a frame has really been drawn since
## it was shown: a process frame can pass without a draw (a window that is
## changing its mode or screen, a hidden one). A window that draws nothing
## does not hold a load (DrawnFrames): what counted then is drawn once more
## as soon as the window draws again.
##
## The screens' canvas shaders are drawn too (2026-10-14, the user's word:
## a screen's first draw compiled its program in play, 12.7 ms for two): each
## canvas_item shader file and the engine's own canvas program, one a drawn
## frame, on the UI's own canvas (a layer of the window's root, just below
## the space backdrop, which covers the window opaquely while the title, the
## world list and a load show) and in every kind of command the screens use,
## each of which takes its own program. The canvas stage draws only while the
## backdrop covers it; the 3D picture's scale does not concern it.

## Every spatial shader below these folders is a world shader.
const SHADER_FOLDERS: Array[String] = ["res://scripts/world","res://art/shaders"]
## Every canvas_item shader below these folders is a screen's shader
## (test_load_job refuses a shader file the warm-up does not draw).
const CANVAS_FOLDERS: Array[String] = ["res://art/shaders","res://art/vendor"]
const SHADER_EXTENSION := "gdshader"
## The canvas stage's layer, just below the backdrop's; its subject's size,
## its nine-patch's texture and margin (px).
const CANVAS_LAYER := SpaceBackdrop.LAYER-1
const CANVAS_PIXELS := 8.0
const PATCH_PIXELS := 4
const PATCH_MARGIN := 1
## The entry of the engine's own canvas program (no material).
const DEFAULT_CANVAS := "the engine's own canvas program"
## What makes the canvas renderer take a program the canvas stage does not
## draw: clip_children and CanvasGroup an internal shader of their own, 2D
## lights, particles and meshes other specializations (Codex, read k1 of
## 2026-10-15; none of them in the game today). test_load_job refuses each in
## the game's scripts and scenes until CanvasSubject draws it.
const CANVAS_UNDRAWN: Array[String] = ["clip_children","CanvasGroup","BackBufferCopy","PointLight2D","DirectionalLight2D","LightOccluder2D",
	"GPUParticles2D","CPUParticles2D","MeshInstance2D","MultiMeshInstance2D","draw_mesh(","draw_multimesh("]
## Shaders the world draws through a MultiMesh (their own program variant).
## The look probe's dust and rain (visual-finish.md §16.11) are MultiMeshes too.
const INSTANCED: Array[String] = ["res://scripts/world/cover/ground_cover.gdshader","res://art/shaders/world/dr_world_pixel_particles.gdshader",
	"res://art/shaders/probe/dr_probe_dust.gdshader","res://art/shaders/probe/dr_probe_rain.gdshader","res://art/shaders/probe/dr_probe_ember.gdshader"]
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

## {name, material, instanced} in drawing order.
var entries: Array[Dictionary] = []
var drawn := 0
var _viewport: SubViewport
var _lamp: OmniLight3D
var _subject: Node3D
var _pass := 0
var _kept: Array[Resource] = []
## The frames that count as draws; a test gives its own sources.
var frames := DrawnFrames.new()
## The drawn frames counted when the subject's draw was asked for.
var _asked_at := NOT_ASKED
## Whether a material counted while the window drew nothing.
var _missed := false
## Whether the stage draws a scaled 3D picture, as the world's window does.
var _scaled := false
## The screens' canvas materials {name, material} in drawing order (the
## engine's own program's with no material), and how many were drawn.
var canvas_entries: Array[Dictionary] = []
var canvas_drawn := 0
## Whether the backdrop covers the canvas stage now (the app's; without it
## the stage counts as covered).
var covered := Callable()
var _canvas_layer: CanvasLayer
var _canvas_subject: CanvasSubject
var _canvas_asked_at := NOT_ASKED
var _canvas_missed := false
var _patch: StyleBoxTexture

## (done, total) for LocalLoadJob.
func counters() -> Vector2i:
	return Vector2i(drawn+canvas_drawn,entries.size()+canvas_entries.size())

func finished() -> bool:
	return drawn>=entries.size() and canvas_drawn>=canvas_entries.size()

func _ready() -> void:
	name = "RenderWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if entries.is_empty(): entries = collect()
	if canvas_entries.is_empty(): canvas_entries = collect_canvas()
	for entry: Dictionary in entries+canvas_entries:
		if entry.material!=null: _kept.append(entry.material)
	_build_stage()
	_build_canvas_stage()

## The world's materials: a ShaderMaterial per spatial shader file and the
## catalogue of the looks the engine generates a shader for.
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
	list.append_array(GeneratedLooks.entries())
	return list

## The screens' canvas materials: the engine's own program and a
## ShaderMaterial per canvas_item shader file.
static func collect_canvas() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"name":DEFAULT_CANVAS,"material":null}]
	for folder: String in CANVAS_FOLDERS:
		for path: String in _shader_files(folder):
			var shader := load(path) as Shader
			if shader==null or shader.get_mode()!=Shader.MODE_CANVAS_ITEM: continue
			var material := ShaderMaterial.new()
			material.shader = shader
			list.append({"name":path,"material":material})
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

## A layer of the window's root, below the backdrop: the UI's own canvas.
func _build_canvas_stage() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "WarmupCanvas"
	_canvas_layer.layer = CANVAS_LAYER
	add_child(_canvas_layer)
	var image := Image.create_empty(PATCH_PIXELS,PATCH_PIXELS,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_patch = StyleBoxTexture.new()
	_patch.texture = ImageTexture.create_from_image(image)
	_patch.set_texture_margin_all(PATCH_MARGIN)

func _process(_delta: float) -> void:
	_warm_canvas()
	if _subject==null and _world_scaled()!=_scaled:
		# The world's window changed between a full and a scaled 3D picture:
		# its shaders take other programs there, so all are drawn once more.
		_scaled = not _scaled
		_viewport.scaling_3d_scale = SCALED_STAGE if _scaled else 1.0
		drawn = 0
	elif _subject==null and _missed and not frames.idle():
		# The window draws again: what counted while it drew nothing is drawn now.
		_missed = false
		drawn = 0
	if drawn>=entries.size():
		_drop_subject()
		return
	if _subject==null:
		_show(entries[drawn])
		return
	# The subject is drawn once a frame has been drawn since it was asked for.
	if frames.count()<=_asked_at: return
	if frames.idle(): _missed = true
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

## Asks for the stage's next draw.
func _ask() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_asked_at = frames.count()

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

## The canvas stage's step: one material a drawn frame, only while the
## backdrop covers the stage (a subject is never seen over the world).
func _warm_canvas() -> void:
	if covered.is_valid() and not bool(covered.call()):
		# Uncovered while a subject waited for its draw: it is drawn later.
		_drop_canvas_subject()
		return
	if _canvas_subject==null and _canvas_missed and not frames.idle():
		# The window draws again: what counted while it drew nothing is drawn now.
		_canvas_missed = false
		canvas_drawn = 0
	if canvas_drawn>=canvas_entries.size():
		_drop_canvas_subject()
		return
	if _canvas_subject==null:
		_canvas_subject = CanvasSubject.new()
		_canvas_subject.patch = _patch
		_canvas_subject.material = canvas_entries[canvas_drawn].material
		_canvas_layer.add_child(_canvas_subject)
		_canvas_asked_at = frames.count()
		return
	# The subject is drawn once a frame has been drawn since it was shown.
	if frames.count()<=_canvas_asked_at: return
	if frames.idle(): _canvas_missed = true
	_drop_canvas_subject()
	canvas_drawn += 1

## The backdrop's visibility changed (the app connects it): a subject leaves
## the moment the cover goes, not at the next process step, so no frame ever
## shows it over the world.
func check_cover() -> void:
	if covered.is_valid() and not bool(covered.call()): _drop_canvas_subject()

func _drop_canvas_subject() -> void:
	if _canvas_subject==null: return
	_canvas_subject.visible = false
	_canvas_subject.queue_free()
	_canvas_subject = null

## Draws its material in every kind of command the screens use, each of
## which takes its own program in the GL Compatibility renderer: a rect
## (also a text's glyphs and a texture), a nine-patch (StyleBoxTexture), a
## polygon (StyleBoxFlat, circles, arcs, Line2D) and a primitive (a single
## line, thin or wide). Particles, meshes and MultiMeshes in 2D are no
## screen's yet (CANVAS_UNDRAWN): a screen that brings one adds its kind here.
class CanvasSubject extends Node2D:
	var patch: StyleBoxTexture

	func _draw() -> void:
		var side := RenderWarmup.CANVAS_PIXELS
		var square := Rect2(0.0,0.0,side,side)
		draw_rect(square,Color.WHITE)
		draw_style_box(patch,square)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(side,0.0),Vector2(0.0,side)]),Color.WHITE)
		draw_primitive(PackedVector2Array([Vector2.ZERO,Vector2(side,side)]),PackedColorArray([Color.WHITE,Color.WHITE]),PackedVector2Array())
