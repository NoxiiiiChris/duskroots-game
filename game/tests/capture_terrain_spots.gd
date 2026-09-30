extends SceneTree
## Terrain spike captures (A4.7 review tool, not a test): per seed, the real
## game at noon beside the nearest tall mountain cliff and the nearest
## lowland cliff whose face looks at the camera (the low side lies east or
## south), found in the generator's cells around the spawn.
## Usage: Godot --path game --script res://tests/capture_terrain_spots.gd -- [seed,seed,...] [--ground]
## Writes artifacts/terrain-spots/seed_<seed>_<spot>.png (1280x800).

const DEFAULT_SEEDS := ["1","2","3"]
## Level drops (0.25 m steps) of a tall mountain cliff and a lowland cliff.
const TALL_STEPS := 16
const LOW_STEPS := Vector2i(6,14)
const LOWLANDS := ["grass","grove","forest"]
## Search radius around the spawn (cells).
const SEARCH_CELLS := 180
## The player stands this far out on the low side of the wall (m).
const STAND_OFF := 5.0
## Hops toward a spot: length, lift above the ground (m), physics frames each.
const HOP_METRES := 10.0
const HOP_LIFT := 2.0
const HOP_FRAMES := 30
## Frames to wait for the world to become ready, then to settle a shot.
const READY_FRAMES := 1200
const SETTLE_FRAMES := 360
const SHOTS := [{"name":"tall","zoom":21.0},{"name":"tall_wide","zoom":24.0},{"name":"lowland","zoom":21.0}]
## `--ground`: shots of bare ground in open land (A4.7): the nearest large
## patch of a biome (its centre and the cells around it share it), and a
## swamp bank on open water.
const GROUND_SHOTS := [{"name":"forest","zoom":21.0},{"name":"grass","zoom":21.0},{"name":"snow","zoom":21.0},
	{"name":"stone","zoom":21.0},{"name":"desert","zoom":21.0},{"name":"swamp","zoom":21.0}]
const PATCH_CELLS := 3
const NOON := 720

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var ground := false
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--ground": ground = true
		elif not argument.begins_with("--"): seeds = argument.split(",")
	root.size = Vector2i(1280,800)
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/terrain-spots")
	DirAccess.make_dir_recursive_absolute(directory)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	for seed_text: String in seeds:
		app.developer_seed = seed_text
		app.open_world(null)
		for i in range(READY_FRAMES):
			await process_frame
			if app.world_ready: break
		app.begin()
		app.session.time_frozen = true
		app.session.world.state.minute = NOON
		app.player.controls_enabled = false
		var generator: TerracedWorldGenerator = app.world_root.runtime.generator
		var spawn: Vector3 = app.player.position
		var spots := {}
		if ground:
			for shot: Dictionary in GROUND_SHOTS: spots[shot.name] = _find_biome(generator,spawn,str(shot.name))
		else:
			spots = {"tall":_find(generator,spawn,true),"lowland":_find(generator,spawn,false)}
		for shot: Dictionary in (GROUND_SHOTS if ground else SHOTS):
			var spot: Variant = spots.get(str(shot.name).get_slice("_",0))
			if spot==null:
				print("seed %s: no %s spot within %d m" % [seed_text,shot.name,roundi(SEARCH_CELLS*TerrainPresenter.CELL_METRES)])
				continue
			await _go(app,spot)
			app.zoom_target = float(shot.zoom)
			app.camera.size = float(shot.zoom)
			for i in range(SETTLE_FRAMES): await process_frame
			await RenderingServer.frame_post_draw
			var path: String = "%s/seed_%s_%s.png" % [directory,seed_text,shot.name]
			root.get_texture().get_image().save_png(path)
			print("Captured ",path," at ",spot)
	quit(0)

## Nearest cell (ring search) with a wall toward east or south: tall (mountain)
## or a lowland cliff; returns where the player stands, or null.
func _find(generator: TerracedWorldGenerator, around: Vector3, tall: bool) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	for ring in range(2,SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.cell(at.x,at.y)
				if info.kind!="ground": continue
				if not tall and not LOWLANDS.has(str(info.biome)): continue
				for side: Vector2i in [Vector2i(1,0),Vector2i(0,1)]:
					var low := field.cell(at.x+side.x,at.y+side.y)
					var drop := int(info.level)-int(low.level)
					var fits := drop>=TALL_STEPS if tall else (drop>=LOW_STEPS.x and drop<=LOW_STEPS.y)
					if not fits or low.kind!="ground": continue
					var wall := (Vector2(at)+Vector2(0.5,0.5)+Vector2(side)*0.5)*cell_metres
					var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
					var stand := wall+Vector2(toward.x,toward.z)*STAND_OFF
					return Vector3(stand.x,float(low.level)*TerracedWorldGenerator.STEP_METRES,stand.y)
	return null

## Nearest cell (ring search) inside a patch of `biome` (PATCH_CELLS around
## it the same biome and level; the swamp one beside open water); or null.
func _find_biome(generator: TerracedWorldGenerator, around: Vector3, biome: String) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	for ring in range(2,SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.cell(at.x,at.y)
				if info.kind!="ground" or info.biome!=biome: continue
				if biome=="swamp":
					if field.bank(at.x,at.y): return Vector3((at.x+0.5)*cell_metres,float(info.level)*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*cell_metres)
					continue
				var patch := true
				for py in range(-PATCH_CELLS,PATCH_CELLS+1):
					for px in range(-PATCH_CELLS,PATCH_CELLS+1):
						var other := field.cell(at.x+px,at.y+py)
						if other.biome!=biome or other.level!=info.level: patch = false
				if patch: return Vector3((at.x+0.5)*cell_metres,float(info.level)*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*cell_metres)
	return null

## Hops the player there in steps so streaming keeps the ground resident.
func _go(app: Node, target: Vector3) -> void:
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(Vector3(target.x,app.player.position.y,target.z),HOP_METRES)
		next.y = maxf(target.y,app.player.position.y)+HOP_LIFT
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		app.focus = next
		for i in range(HOP_FRAMES): await physics_frame
