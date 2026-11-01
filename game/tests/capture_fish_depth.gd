extends SceneTree
## Fish depth look review (fish F5, review tool, not a test): the real game
## on a seed, at noon and at night, a twin of the game's camera on a row of
## fish held still (their minds off) in the nearest lake at least ROW_DEPTH
## deep along ROW_CELLS cells, at depths from just under the surface down
## past FishLook.LIMIT_M; the glowing ones lit at night (FishLook; the
## picked look of 2026-10-26: the variants it was picked from are in the
## history of claude/fish-f2). With `--bank` the night only, on a row of
## glowing kinds in water BANK_DEPTH steps deep right before a dry bank
## (what a light shows is the ground, plants and bodies near it; open water
## takes none).
## Usage: Godot --path game --script res://tests/capture_fish_depth.gd -- [--seed=<digits>] [--zoom=<camera size>] [--bank]
## Writes artifacts/fish-depth/[bank_]look_<day|night>.png and prints where
## the row lies and its lights.

const CaptureStart := preload("res://tests/capture_start.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const DEFAULT_ZOOM := 4.0
const NOON := 720
const NIGHT := 1320
const SETTLE_FRAMES := 240
const LOOK_FRAMES := 30
## The row: its kinds and depths (m under the surface), the space between
## two fish (m), the cells of deep water it needs along screen right, how
## deep (steps) and how far round the start it is looked for (cells).
const ROW := [["fish_rudd",0.15],["fish_trout",0.45],["fish_lantern",0.8],["fish_perch",1.1],["fish_grayling",1.5],["fish_carp",1.9]]
const ROW_SPACING := 0.7
const ROW_CELLS := 3
const ROW_DEPTH := 9
const SEARCH := 160
## The player stands this far off the row along screen right, out of the
## picture (its waterline, its ring and its tool too); the camera frames
## the row.
const AWAY_M := 10.0
## The bank's row: glowing kinds and one that does not glow, shallow; how
## deep its water is at least (steps) and the dry bank BANK_GAP cells from
## it toward the camera.
const BANK_ROW := [["fish_rudd",0.2],["fish_trout",0.3],["fish_lantern",0.45],["fish_grayling",0.35],["fish_veil",0.5]]
const BANK_DEPTH := 5
const BANK_GAP := 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var zoom := DEFAULT_ZOOM
	var bank := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--zoom="): zoom = float(argument.trim_prefix("--zoom="))
		elif argument=="--bank": bank = true
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/fish-depth")
	DirAccess.make_dir_recursive_absolute(directory)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("FISH DEPTH: seed %s: world fell back" % seed_text)
		quit(1)
		return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	var world: GeneratedWorld = app.world_root
	var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
	var lake := _deep_row(world,app.player.global_position,right,BANK_DEPTH if bank else ROW_DEPTH,BANK_GAP if bank else 0)
	if not lake.is_finite():
		print("FISH DEPTH: no lake %d steps deep along %d cells within %d cells" % [ROW_DEPTH,ROW_CELLS,SEARCH])
		quit(1)
		return
	await CoverSpot.go(self,app,lake+right*AWAY_M)
	app.zoom_target = zoom
	app.camera.size = zoom
	# Only the water and its fish: no HUD layer, no figure.
	for layer: Node in app.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).hide()
	# The wild fish and mobs keep out of the picture.
	app.mobs.fishes.process_mode = Node.PROCESS_MODE_DISABLED
	app.mobs.fishes.visible = false
	var spawner := FishSpawner.new()
	spawner.player = app.player
	world.add_child(spawner)
	var held := _row(spawner,lake,right,BANK_ROW if bank else ROW)
	print("FISH DEPTH: row of %d at %s, the player at %s" % [held.size(),lake,app.player.global_position])
	for night: bool in ([true] if bank else [false,true]):
		app.session.world.state.minute = NIGHT if night else NOON
		for i in range(SETTLE_FRAMES if night else LOOK_FRAMES):
			_hold(held)
			await process_frame
		await _shot(app,lake,"%s/%slook_%s.png" % [directory,"bank_" if bank else "","night" if night else "day"])
	var lit := []
	for fish: Variant in held:
		if not is_instance_valid(fish): continue
		var look := (fish as Fish).look
		if look!=null and look.light!=null: lit.append("%s %s %.2f/%.1f m" % [(fish as Fish).kind,"on" if look.light.visible else "off",look.light.light_energy,look.light.omni_range])
	print("FISH DEPTH: captured; lights at night: %s" % ", ".join(lit))
	quit(0)

## The middle of the first row of ROW_CELLS cells along `right` (one cell
## apart) whose water is `depth` steps deep, nearest `from`, with dry ground
## `gap` cells from each toward the camera (0: none asked for); its y the
## surface (not finite: none).
static func _deep_row(world: GeneratedWorld, from: Vector3, right: Vector3, depth: int, gap: int) -> Vector3:
	var generator := world.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var metres := generator.cell_metres()
	var origin := Vector2i(floori(from.x/metres),floori(from.z/metres))
	var step := Vector2i(roundi(right.x),roundi(right.z))
	if step==Vector2i.ZERO: step = Vector2i(1,0)
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
	var near := Vector2i(roundi(toward.x),roundi(toward.z))
	for ring in range(SEARCH):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var cell := origin+Vector2i(dx,dy)
				var deep := true
				for k in range(ROW_CELLS):
					var at := cell+step*k
					deep = deep and field.is_water(at.x,at.y) and not field.frozen(at.x,at.y) and field.water_table(at.x,at.y)-field.terrain_level(at.x,at.y)>=depth
					if gap>0:
						var dry := at+near*(gap+1)
						deep = deep and not field.is_water(dry.x,dry.y) and field.stream(dry.x,dry.y)==0
				if not deep: continue
				var middle := (Vector2(cell+step*(ROW_CELLS/2))+Vector2(0.5,0.5))*metres
				return Vector3(middle.x,float(field.water_table(cell.x,cell.y))*TerracedWorldGenerator.STEP_METRES,middle.y)
	return Vector3(INF,INF,INF)

## The row of fish `row` round `middle` along `right`, each at its depth.
func _row(spawner: FishSpawner, middle: Vector3, right: Vector3, row: Array) -> Array:
	var held := []
	for index in range(row.size()):
		var kind := str(row[index][0])
		var at := middle+right*ROW_SPACING*(float(index)-float(row.size()-1)*0.5)
		var group := {"id":"fish@review:%d" % index,"kind":kind,"form":str((Fish.traits_of(kind).forms as Array)[0]),
			"members":[{"spawn_id":"fish@review:%d:0" % index,"x":at.x,"z":at.z,"size":1.0}]}
		var came := spawner.spawn_group("review",group)
		if came.is_empty():
			print("FISH DEPTH: %s did not come at %s" % [kind,at])
			continue
		var fish: Fish = came[0]
		fish.mind = null
		fish.wanted_way = Vector3.ZERO
		fish.wanted_mode = FishSwim.HOVER
		fish.wanted_height = middle.y-float(row[index][1])
		fish.turn_to(OctantFacing.from_world(right,fish.facing))
		held.append(fish)
	return held

## Each fish at its height, still.
func _hold(held: Array) -> void:
	for fish: Variant in held:
		if not is_instance_valid(fish): continue
		var body := fish as Fish
		body.global_position.y = body.wanted_height
		body.velocity = Vector3.ZERO

## A shot through a twin of the game's camera moved onto the row (the
## game's own frames the player).
func _shot(app: Node, row: Vector3, path: String) -> void:
	var game: Camera3D = app.camera
	var twin := game.duplicate() as Camera3D
	game.get_parent().add_child(twin)
	twin.global_transform = game.global_transform.translated(row-app.focus)
	twin.size = game.size
	twin.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	game.make_current()
	twin.queue_free()
