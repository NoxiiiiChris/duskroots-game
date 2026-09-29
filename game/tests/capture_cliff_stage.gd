extends SceneTree
## Cliff stage (A4.7 review tool, not a test): synthetic terrain with natural
## cliffs of several heights, round so every wall orientation shows, meshed
## by the real contour mesher and terrain presenter under the game's camera,
## sun and atmosphere (the App scene without a world: seconds per run), with
## the player at the foot for scale.
##   lowland   a 2.5 m grass mesa
##   low       a 1 m grass edge (walk-up rock)
##   mountain  a 6 m stone tier under a 12 m snow tier
##   desert    a 2.5 m desert mesa on sand
## Usage: Godot --path game --script res://tests/capture_cliff_stage.gd -- [shot,shot,...] [--tag=<name>] [--night]
## Writes artifacts/cliff-stage/<tag>_<shot>.png (1280x800).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const VIEWPORT := Vector2i(1280,800)
## Stage size in chunks of 8 x 8 cells (2 m); features keep clear of its rim.
const CHUNKS := 3
const SEED := 1
## Features: centre (m), radius (m), level (0.25 m steps), biome; later ones
## win. Ground: level 0, grass.
const FEATURES := [
	{"centre":Vector2(14,12),"radius":9.0,"level":0,"biome":"desert"},
	{"centre":Vector2(14,12),"radius":5.0,"level":10,"biome":"desert"},
	{"centre":Vector2(12,32),"radius":7.0,"level":10,"biome":"grass"},
	{"centre":Vector2(32,16),"radius":9.0,"level":24,"biome":"stone"},
	{"centre":Vector2(33,14),"radius":5.0,"level":48,"biome":"snow"},
	{"centre":Vector2(31,37),"radius":5.0,"level":4,"biome":"grass"},
]
## Shots: camera focus (feature index), zoom; the player stands STAND_OFF
## metres out on the camera side of that feature's wall.
const SHOTS := {"lowland":{"feature":2,"zoom":21.0},"low":{"feature":5,"zoom":21.0},"mountain":{"feature":3,"zoom":24.0},
	"desert":{"feature":1,"zoom":21.0}}
const STAND_OFF := 1.2
const SETTLE_FRAMES := 12
const DAY := 0.0
const NIGHT := 1.0

var app: Node
var player: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shots: Array = SHOTS.keys()
	var tag := "cliffs"
	var night := DAY
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument=="--night": night = NIGHT
		elif not argument.begins_with("--"): shots = Array(argument.split(","))
	root.size = VIEWPORT
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.backdrop.hide()
	app.ui_layer.hide()
	var stage := Node3D.new()
	stage.name = "CliffStage"
	app.add_child(stage)
	var started := Time.get_ticks_msec()
	_build_terrain(stage)
	print("Cliff stage meshed in %d ms" % (Time.get_ticks_msec()-started))
	player = PlayerScript.new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.controls_enabled = false
	app.apply_atmosphere(night)
	player.set_night_glow_factor(night)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cliff-stage")
	DirAccess.make_dir_recursive_absolute(directory)
	for name: String in shots:
		if not SHOTS.has(name): continue
		var shot: Dictionary = SHOTS[name]
		var feature: Dictionary = FEATURES[int(shot.feature)]
		var centre := Vector3(feature.centre.x,0.0,feature.centre.y)
		var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
		player.position = centre+toward*(float(feature.radius)+STAND_OFF)
		app.focus = centre+toward*float(feature.radius)*0.5
		app.place_camera()
		app.camera.size = float(shot.zoom)
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s.png" % [directory,tag,name]
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	quit(0)

## Cells of the whole stage, one chunk mesh each (every chunk sees all cells,
## so the seams agree as in the game).
func _build_terrain(stage: Node3D) -> void:
	var cells := {}
	var side := CHUNKS*8
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
			var cell := {"level":0,"kind":"ground","biome":"grass","dir":"","rise":0}
			for feature: Dictionary in FEATURES:
				if centre.distance_to(feature.centre)<float(feature.radius):
					cell.level = int(feature.level)
					cell.biome = str(feature.biome)
			cells[Vector2i(x,y)] = cell
	var depths := PackedFloat32Array()
	depths.resize(81)
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED)
			var visual := MeshInstance3D.new()
			visual.name = "Chunk_%d_%d" % [cx,cy]
			visual.mesh = TerrainPresenter.array_mesh(data,cells,depths,cx*8,cy*8)
			stage.add_child(visual)
