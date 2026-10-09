extends SceneTree
## Cave stage (A4.8 cave mockups, not a test): an underground space built as
## terrain cells and meshed by the real contour mesher and terrain presenter
## under the game's camera, in the cave view the user chose (2026-10-01):
## the rock mass is hidden above CUT_METRES over the player's floor, black
## beyond the passages, near-black with only lights showing.
##   --style=cave     a natural cave: an upper chamber (0 m) with a crystal
##                    niche, a passage stepping down to a lower chamber
##                    (-2 m) with a cave lake; crystals and fungi glow
##   --style=dungeon  a built dungeon in the same space and view: straight
##                    rooms and corridors of stone brick (hard edits with
##                    built layers), stairs down to a lower hall, blue flame
##                    torches on the walls
##   --light=black|dark|soft  how dark the cave is beyond its lights and
##                    how far the player's light reaches; dim: a cold
##                    ambient so the whole layout reads (the discovery mockup)
##   --lamp=glow|cone the player's light: a glow round the figure, or a
##                    cone ahead of it with a small glow
##   --finds          placeholder finds in the upper chamber: ore veins in
##                    the walls, a glowing plant and a hint sign
## The arrival rift (the entrance seen from inside, RiftMock) lies on the
## floor beside the player's first stand. Crystals, fungi and torches are
## placeholder shapes (the cave props come later).
## Usage: Godot --path game --script res://tests/capture_cave_stage.gd -- [--style=cave|dungeon] [--light=dark|dim] [--tag=<name>]
## Writes artifacts/cave-mockups/<tag>_<style>_<light>_<shot>.png (1280x800).

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const RiftMock := preload("res://tests/rift_mock.gd")
const VIEWPORT := Vector2i(1280,800)
const CHUNKS := 3
const SEED := 1
## The rock mass's top (steps) and where the cave view cuts the walls (m
## above the player's floor).
const ROCK_STEPS := 12
const CUT_METRES := 1.5
const ROCK_BIOME := "stone"
## The cave's open ground: centre (m), radius (m), floor level (steps);
## later ones win. The passage is a chain of discs stepping down.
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
## The dungeon's halls and corridors: [x, z, width, depth (m), floor level
## (steps)]; the stairs step down one level per column toward +z.
const HALLS := [[8,8,11,9,0],[25,7,9,8,0],[19,11,6,2,0],[28,15,3,7,0],[22,26,16,11,-8]]
const STAIRS := {"x":28.0,"z":22.0,"width":3.0,"columns":8}
const BRICK := "stone_brick"
## Brick laid under a hall's floor (steps) and the walls' thickness (columns).
const FLOOR_BRICK := 4
const WALL_COLUMNS := 2
## Lights: crystals (cyan) and fungi (green) of the cave and the dungeon's
## torches (blue flame), with their positions (m, y above their floor), the
## player's lamp (warm).
const CRYSTALS := [Vector3(24.5,0.0,10.0),Vector3(23.0,0.0,12.0),Vector3(38.5,-2.0,29.5)]
const FUNGI := [Vector3(12.0,0.0,19.0),Vector3(30.0,-2.0,36.5),Vector3(31.0,-1.5,27.5)]
const TORCHES := [Vector3(8.4,0.9,10.0),Vector3(13.5,0.9,8.4),Vector3(18.6,0.9,15.0),Vector3(25.4,0.9,9.0),Vector3(31.0,0.9,7.4),Vector3(33.6,0.9,13.0),
	Vector3(22.4,-1.1,29.0),Vector3(30.0,-1.1,26.4),Vector3(37.6,-1.1,31.0),Vector3(28.0,-1.1,36.6)]
const CRYSTAL_COLOUR := Color(0.35,0.95,1.0)
const FUNGUS_COLOUR := Color(0.55,1.0,0.4)
const TORCH_COLOUR := Color(0.32,0.62,1.0)
const LAMP_COLOUR := Color(1.0,0.78,0.5)
const CRYSTAL_RANGE := 6.0
const FUNGUS_RANGE := 3.5
const TORCH_RANGE := 5.5
const LAMP_RANGE := 7.0
const LIGHT_ENERGY := 1.6
## Ambient per light variant (colour, energy) and the background.
const AMBIENTS := {"black":[Color.BLACK,0.0],"dark":[Color("0d1018"),0.06],"soft":[Color("3a4560"),0.16],"dim":[Color("5a6780"),0.35]}
## The player's light reach per light variant (m); the cone's reach, angle
## (degrees), aim and the small glow left round the figure.
const LAMP_RANGES := {"black":4.5,"dark":7.0,"soft":9.5,"dim":7.0}
const CONE_RANGE := 12.0
const CONE_ANGLE := 26.0
const CONE_AIM := Vector3(1.0,-0.12,-0.45)
const CONE_GLOW_RANGE := 2.6
## Placeholder finds: ore veins [position, colour], a glowing plant, a sign.
const ORES := [[Vector3(9.4,0.7,12.0),Color("c9783a")],[Vector3(11.2,0.7,9.6),Color("8f8f9c")],[Vector3(19.0,0.7,9.4),Color("d8dce6")],[Vector3(21.3,0.7,14.0),Color("8a5ad0")]]
const PLANT := Vector3(17.5,0.0,19.5)
const PLANT_COLOUR := Color(0.95,0.55,1.0)
const SIGN := Vector3(12.5,0.0,18.5)
const BACKGROUND := Color("050608")
## The arrival rift per style (RiftMock) and how dark the stage counts for
## its light (0 day .. 1 night).
const ARRIVALS := {
	"cave":{"origin":Vector3(13.0,0.0,13.5),"along":Vector3(-1.0,0.0,-0.8),"normal":Vector3.UP,"size":Vector2(2.3,0.75),"seed":0.31},
	"dungeon":{"origin":Vector3(12.0,0.0,11.5),"along":Vector3(-1.0,0.0,-0.8),"normal":Vector3.UP,"size":Vector2(2.3,0.75),"seed":0.31},
}
const RIFT_NIGHT := 1.0
## Shots per style: player position (m), camera zoom.
const SHOTS := {
	"cave":{"upper":{"at":Vector3(16,0,15.5),"zoom":18.0},"lower":{"at":Vector3(32,-2,31),"zoom":18.0},"whole":{"at":Vector3(24,-1,24),"zoom":30.0}},
	"dungeon":{"upper":{"at":Vector3(15,0,13),"zoom":18.0},"lower":{"at":Vector3(29,-2,31),"zoom":18.0},"whole":{"at":Vector3(24,-1,22),"zoom":30.0}},
}
const SETTLE_FRAMES := 12

var app: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var style := "cave"
	var light := "dark"
	var tag := "stage"
	var lamp_kind := "glow"
	var finds := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--style="): style = argument.trim_prefix("--style=")
		elif argument.begins_with("--light="): light = argument.trim_prefix("--light=")
		elif argument.begins_with("--tag="): tag = argument.trim_prefix("--tag=")
		elif argument.begins_with("--lamp="): lamp_kind = argument.trim_prefix("--lamp=")
		elif argument=="--finds": finds = true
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
	var dungeon := style=="dungeon"
	_build(stage,_cells(not dungeon),_halls() if dungeon else null)
	if dungeon:
		for spot: Vector3 in TORCHES: _glow(stage,spot,TORCH_COLOUR,TORCH_RANGE,true)
	else:
		for spot: Vector3 in CRYSTALS: _glow(stage,spot,CRYSTAL_COLOUR,CRYSTAL_RANGE,true)
		for spot: Vector3 in FUNGI: _glow(stage,spot,FUNGUS_COLOUR,FUNGUS_RANGE,false)
	var arrival: Dictionary = ARRIVALS[style]
	RiftMock.cover(stage,RiftMock.material([arrival],RiftMock.LOOK_DEPTH))
	RiftMock.set_night(RiftMock.lights(stage,[arrival]),RIFT_NIGHT)
	var player: CharacterBody3D = PlayerScript.new()
	stage.add_child(player)
	player.set_physics_process(false)
	player.controls_enabled = false
	var lamp := OmniLight3D.new()
	lamp.light_color = LAMP_COLOUR
	lamp.omni_range = float(LAMP_RANGES.get(light,LAMP_RANGE))
	if lamp_kind=="cone":
		lamp.omni_range = CONE_GLOW_RANGE
		var cone := SpotLight3D.new()
		cone.light_color = LAMP_COLOUR
		cone.spot_range = CONE_RANGE
		cone.spot_angle = CONE_ANGLE
		cone.light_energy = LIGHT_ENERGY*1.6
		cone.position = Vector3(0.0,1.2,0.0)
		player.add_child(cone)
		cone.look_at_from_position(Vector3(0.0,1.2,0.0),Vector3(0.0,1.2,0.0)+CONE_AIM)
	if finds: _finds(stage)
	lamp.light_energy = LIGHT_ENERGY
	lamp.position = Vector3(0.0,1.2,0.0)
	player.add_child(lamp)
	app.apply_atmosphere(1.0)
	app.sun.light_energy = 0.0
	var ambient: Array = AMBIENTS.get(light,AMBIENTS.dark)
	app.environment_settings.background_color = BACKGROUND
	app.environment_settings.ambient_light_color = ambient[0]
	app.environment_settings.ambient_light_energy = float(ambient[1])
	var directory := ProjectSettings.globalize_path("res://../artifacts/cave-mockups")
	DirAccess.make_dir_recursive_absolute(directory)
	var shots: Dictionary = SHOTS[style]
	for name: String in shots:
		var shot: Dictionary = shots[name]
		player.position = shot.at
		_cut(float((shot.at as Vector3).y))
		app.focus = shot.at
		app.place_camera()
		app.camera.size = float(shot.zoom)
		for i in range(SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%s_%s_%s.png" % [directory,tag,style,light,name]
		root.get_texture().get_image().save_png(path)
		print("Captured ",path)
	_cut(NAN)
	quit(0)

## Rock everywhere; with `carved` the cave's rooms cut out and the lake in
## the lower chamber (the dungeon's halls are edits, _halls).
func _cells(carved: bool) -> Dictionary:
	var cells := {}
	var side := CHUNKS*8
	for y in range(side):
		for x in range(side):
			var centre := (Vector2(x,y)+Vector2(0.5,0.5))*TerrainPresenter.CELL_METRES
			var cell := {"x":x,"y":y,"level":ROCK_STEPS,"kind":"ground","biome":ROCK_BIOME}
			if carved:
				for room: Dictionary in ROOMS:
					if centre.distance_to(room.centre)<float(room.radius): cell.level = int(room.level)
				if centre.distance_to(LAKE.centre)<float(LAKE.radius):
					cell = {"x":x,"y":y,"level":int(LAKE.bed),"kind":"water_shallow","biome":"water","climate":ROCK_BIOME,"water":int(LAKE.water)}
			cells[Vector2i(x,y)] = cell
	return cells

## The dungeon as hard edits: every hall's columns cut to its floor and laid
## with brick, the stairs between them, and brick walls round all of it.
func _halls() -> TerrainEdits:
	var floors := {}
	for hall: Array in HALLS:
		var low := TerrainEdits.column_at(float(hall[0]),float(hall[1]))
		var high := TerrainEdits.column_at(float(hall[0])+float(hall[2]),float(hall[1])+float(hall[3]))
		for z in range(low.y,high.y):
			for x in range(low.x,high.x): floors[Vector2i(x,z)] = int(hall[4])
	var top := TerrainEdits.column_at(float(STAIRS.x),float(STAIRS.z))
	for step in range(int(STAIRS.columns)):
		for x in range(int(float(STAIRS.width)/TerrainEdits.COLUMN_METRES)): floors[top+Vector2i(x,step)] = -step-1
	var edits := TerrainEdits.new()
	var brick := MaterialRegistry.index_of(BRICK)
	for column: Vector2i in floors:
		edits.set_column(column,Vector3i(int(floors[column]),TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
		edits.set_layers(column,PackedByteArray([brick,FLOOR_BRICK]),1)
		for z in range(-WALL_COLUMNS,WALL_COLUMNS+1):
			for x in range(-WALL_COLUMNS,WALL_COLUMNS+1):
				var wall := column+Vector2i(x,z)
				if floors.has(wall) or edits.has_column(wall): continue
				edits.set_column(wall,Vector3i(ROCK_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
				edits.set_layers(wall,PackedByteArray([brick,ROCK_STEPS-TerrainEdits.MIN_HEIGHT]),1)
	return edits

func _build(stage: Node3D, cells: Dictionary, edits: TerrainEdits) -> void:
	var depths := PackedFloat32Array()
	depths.resize(81)
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var window := {} if edits==null else edits.window(Vector2i(cx,cy),ChunkRuntimeCoordinator.EDIT_MARGIN)
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED,window)
			var visual := MeshInstance3D.new()
			visual.mesh = TerrainPresenter.array_mesh(data,cells,depths,cx*8,cy*8)
			stage.add_child(visual)

## Placeholder finds of the upper chamber.
func _finds(stage: Node3D) -> void:
	for ore: Array in ORES:
		for lump in range(4):
			var shape := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.28,0.22,0.28)*(1.0+0.3*float(lump%2))
			shape.mesh = box
			var look := StandardMaterial3D.new()
			look.albedo_color = ore[1]
			look.emission_enabled = true
			look.emission = ore[1]
			look.emission_energy_multiplier = 0.35
			shape.material_override = look
			shape.position = (ore[0] as Vector3)+Vector3(0.32*float(lump%2)-0.16,0.3*float(lump/2)-0.2,0.22*float(lump%3)-0.2)
			shape.rotation = Vector3(0.4*lump,0.7*lump,0.0)
			stage.add_child(shape)
	_glow(stage,PLANT,PLANT_COLOUR,3.0,false)
	var post := MeshInstance3D.new()
	var board := BoxMesh.new()
	board.size = Vector3(0.6,0.4,0.06)
	post.mesh = board
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("b98a4a")
	post.material_override = wood
	post.position = SIGN+Vector3(0.0,0.75,0.0)
	post.rotation = Vector3(0.0,PI*0.25,0.0)
	stage.add_child(post)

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

## The cave view: everything above CUT_METRES over `floor` (m) is hidden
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
