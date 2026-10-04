extends SceneTree
## Cave stage (A4.8 cave mockups, not a test): a stepped cave built as
## terrain cells and meshed by the real contour mesher and terrain presenter
## under the game's camera: an upper chamber (0 m) with a crystal niche, a
## passage stepping down to a lower chamber (-2 m) with a cave lake. The
## rock mass stands CUT_STEPS above the upper floor. Mockup variants for the
## user's cave view (user 2026-09-30: an own cave view, the surface hidden):
##   --view=caps   the rock mass as dark flat caps at the cut height
##   --view=void   the rock mass hidden above CUT_METRES over the player's
##                 floor (its walls cut there), black beyond the passages
##   --light=dark  near-black ambient: only the player's light, crystals and
##                 fungi light the cave
##   --light=dim   a cold dim ambient so the whole layout reads
## Crystals and fungi are placeholder shapes (the cave props come later).
## Usage: Godot --path game --script res://tests/capture_cave_stage.gd -- [--view=caps|void] [--light=dark|dim] [--tag=<name>]
## Writes artifacts/cave-stage/<tag>_<view>_<light>_<shot>.png (1280x800).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const VIEWPORT := Vector2i(1280,800)
const CHUNKS := 3
const SEED := 1
## The rock mass's top (steps) and where the void view cuts the walls (m
## above the player's floor).
const ROCK_STEPS := 12
const CUT_METRES := 1.5
const ROCK_BIOME := "stone"
## Open ground: centre (m), radius (m), floor level (steps); later ones
## win. The passage is a chain of discs stepping down.
const ROOMS := [
	{"centre":Vector2(15,15),"radius":7.0,"level":0},
	{"centre":Vector2(24,11),"radius":3.0,"level":0},
	{"centre":Vector2(20,20),"radius":2.0,"level":0},
	{"centre":Vector2(23,23),"radius":2.0,"level":-2},
	{"centre":Vector2(26,26),"radius":2.0,"level":-4},
	{"centre":Vector2(29,28),"radius":2.0,"level":-6},
	{"centre":Vector2(34,33),"radius":8.0,"level":-8},
]
## The cave lake: centre, radius, bed (steps) and its water level.
const LAKE := {"centre":Vector2(37,36),"radius":4.0,"bed":-14,"water":-9}
## Lights: crystals (cyan) and fungi (green) with their positions (m, y
## above their floor), the player's lamp (warm).
const CRYSTALS := [Vector3(24.5,0.0,10.0),Vector3(23.0,0.0,12.0),Vector3(38.5,-2.0,29.5)]
const FUNGI := [Vector3(12.0,0.0,19.0),Vector3(30.0,-2.0,36.5),Vector3(31.0,-1.5,27.5)]
const CRYSTAL_COLOUR := Color(0.35,0.95,1.0)
const FUNGUS_COLOUR := Color(0.55,1.0,0.4)
const LAMP_COLOUR := Color(1.0,0.78,0.5)
const CRYSTAL_RANGE := 6.0
const FUNGUS_RANGE := 3.5
const LAMP_RANGE := 7.0
const LIGHT_ENERGY := 1.6
## Ambient per light variant (colour, energy) and the background.
const AMBIENTS := {"dark":[Color("0d1018"),0.06],"dim":[Color("5a6780"),0.35]}
const BACKGROUND := Color("050608")
## Shots: player position (m), camera zoom.
const SHOTS := {"upper":{"at":Vector3(15,0,17),"zoom":18.0},"lower":{"at":Vector3(32,-2,31),"zoom":18.0},"whole":{"at":Vector3(24,-1,24),"zoom":30.0}}
const SETTLE_FRAMES := 12

var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var view := "caps"
	var light := "dark"
	var tag := "cave"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--view="): view = argument.trim_prefix("--view=")
		elif argument.begins_with("--light="): light = argument.trim_prefix("--light=")
		elif argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	var stage := Node3D.new()
	stage.name = "CaveStage"
	app.add_child(stage)
	var cells := _cells()
	_build(stage,cells)
	for spot: Vector3 in CRYSTALS: _glow(stage,spot,CRYSTAL_COLOUR,CRYSTAL_RANGE,true)
	for spot: Vector3 in FUNGI: _glow(stage,spot,FUNGUS_COLOUR,FUNGUS_RANGE,false)
	var player: CharacterBody3D = PlayerScript.new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.controls_enabled = false
	var lamp := OmniLight3D.new()
	lamp.light_color = LAMP_COLOUR
	lamp.omni_range = LAMP_RANGE
	lamp.light_energy = LIGHT_ENERGY
	lamp.position = Vector3(0.0,1.2,0.0)
	player.add_child(lamp)
	app.apply_atmosphere(1.0)
	app.sun.light_energy = 0.0
	var ambient: Array = AMBIENTS.get(light,AMBIENTS.dark)
	app.environment_settings.background_color = BACKGROUND
	app.environment_settings.ambient_light_color = ambient[0]
	app.environment_settings.ambient_light_energy = float(ambient[1])
	var directory := ProjectSettings.globalize_path("res://../artifacts/cave-stage")
	DirAccess.make_dir_recursive_absolute(directory)
	for name: String in SHOTS:
		var shot: Dictionary = SHOTS[name]
		player.position = shot.at
		if view=="void": _cut(float((shot.at as Vector3).y))
		app.focus = shot.at
		app.place_camera()
		app.camera.size = float(shot.zoom)
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s_%s_%s.png" % [directory,tag,view,light,name]
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	_cut(NAN)
	quit(0)

## Rock everywhere, the rooms carved out, the lake in the lower chamber.
func _cells() -> Dictionary:
	var cells := {}
	var side := CHUNKS*8
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
			var cell := {"x":x,"y":y,"level":ROCK_STEPS,"kind":"ground","biome":ROCK_BIOME}
			for room: Dictionary in ROOMS:
				if centre.distance_to(room.centre)<float(room.radius): cell.level = int(room.level)
			if centre.distance_to(LAKE.centre)<float(LAKE.radius):
				cell = {"x":x,"y":y,"level":int(LAKE.bed),"kind":"water_shallow","biome":"water","climate":ROCK_BIOME,"water":int(LAKE.water)}
			cells[Vector2i(x,y)] = cell
	return cells

func _build(stage: Node3D, cells: Dictionary) -> void:
	var depths := PackedFloat32Array()
	depths.resize(81)
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED)
			var visual := MeshInstance3D.new()
			visual.mesh = TerrainPresenter.array_mesh(data,cells,depths,cx*8,cy*8)
			stage.add_child(visual)

## A placeholder glow: a small emissive shape and its light.
func _glow(stage: Node3D, spot: Vector3, colour: Color, reach: float, crystal: bool) -> void:
	var shape := MeshInstance3D.new()
	if crystal:
		var prism := PrismMesh.new()
		prism.size = Vector3(0.35,0.9,0.35)
		shape.mesh = prism
	else:
		var cap := SphereMesh.new()
		cap.radius = 0.22
		cap.height = 0.25
		shape.mesh = cap
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	material.emission_energy_multiplier = 2.0
	shape.material_override = material
	shape.position = spot+Vector3(0.0,0.45 if crystal else 0.12,0.0)
	stage.add_child(shape)
	var light := OmniLight3D.new()
	light.light_color = colour
	light.omni_range = reach
	light.light_energy = LIGHT_ENERGY
	light.position = spot+Vector3(0.0,0.8,0.0)
	stage.add_child(light)

## The void view: everything above CUT_METRES over `floor` (m) is hidden
## (the housing cutaway's shader globals over the whole stage); NAN: off.
func _cut(floor: float) -> void:
	if is_nan(floor):
		RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4.ZERO)
		return
	var span := float(CHUNKS*8)*TerrainPresenter.CELL_METRES
	RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4(-1.0,-1.0,span+1.0,span+1.0))
	RenderingServer.global_shader_parameter_set("cutaway_floor",floor+CUT_METRES-1.0)
	RenderingServer.global_shader_parameter_set("cutaway_near_row",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("cutaway_near_col",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("cutaway_outer",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("cutaway_fade",Vector4.ZERO)
