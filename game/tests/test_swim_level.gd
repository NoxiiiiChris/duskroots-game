extends SceneTree
## The fish's reads made cheaper without a different answer (fish
## performance, user 2026-10-29; Documentation/plan/fish-manager.md):
##   * ChunkRuntimeCoordinator.key_at gives key_for(coord_for_position)'s
##     string for every place, at chunk edges too (a float a hair under an
##     edge is rounded as a Vector3 rounds it), kept or made anew;
##   * WorldRoot.swim_level_at on the real generated world equals the water
##     level unless lava (water_level_at, lava_at) at every point of a grid
##     round the start, at heights from under the bed to over the water:
##     water and dry ground met, with `--find-lava` lava ground too (the
##     player moved to the nearest lava the generator plans; a water level
##     over lava, a lava pool of the water model, is counted when met);
##     fails when a kind is missing or the grid was not read to its end
##     (nothing compared).
## Usage: Godot --path game --headless --script res://tests/test_swim_level.gd -- [--seed=<digits>] [--find-lava]
## (two runs: the lake world `--seed=7545589205182893680`, and `--seed=1
## --find-lava`).

const DEFAULT_SEED := "7545589205182893680"
const WAIT_MSEC := 180000
const SETTLE_FRAMES := 120
## The grid round the start (m), its step (m), the heights over the terrain
## at each point (m).
const REACH_M := 24.0
const STEP_M := 0.5
const HEIGHTS: Array[float] = [-2.5,-1.2,-0.4,0.0,0.3,1.0]
## Places for the keys: edges, a hair under them, far off, negative.
const KEY_PLACES: Array[Vector2] = [Vector2(15.9999999,0.0),Vector2(16.0,-0.0000001),Vector2(-16.0,-15.9999999),Vector2(-0.0000001,31.9999999),Vector2(123456.75,-98765.25),Vector2(0.0,0.0)]
const KEY_SAMPLES := 2000
const KEY_SPAN := 5000.0
## The search for lava: rings of generator cells round the start, every
## LAVA_STEP-th cell.
const LAVA_SWITCH := "--find-lava"
const LAVA_RINGS := 400
const LAVA_STEP := 2

const CoverSpot := preload("res://tests/cover_spot.gd")

var checks := 0
var failures := 0
## Whether the grid was read to its end.
var levels_read := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_check_keys()
	var seed_text := DEFAULT_SEED
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
	var lava := LAVA_SWITCH in OS.get_cmdline_user_args()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC: await process_frame
	var world := app.world_root as GeneratedWorld
	check(app.world_ready and world!=null and world.status=="READY" and world.authority!=null,"the world %s streams" % seed_text)
	if failures==0:
		app.begin()
		for frame in range(SETTLE_FRAMES): await process_frame
		var around: Vector3 = app.player.global_position
		if lava:
			var found := _lava_near(world,around)
			check(not is_nan(found.x),"lava is planned near the start of %s" % seed_text)
			if not is_nan(found.x):
				found.y = float(world.authority.height(TerrainEdits.column_at(found.x,found.z)))*TerrainEdits.STEP_METRES
				await CoverSpot.go(self,app,found)
				for frame in range(SETTLE_FRAMES): await process_frame
				around = found
		if failures==0: _check_levels(world,around,lava)
	check(levels_read or failures>0,"the grid was read to its end")
	print("SWIM LEVEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## key_at against key_for at edges and at random places, twice (kept).
func _check_keys() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29102026
	var places := KEY_PLACES.duplicate()
	for index in range(KEY_SAMPLES): places.append(Vector2(rng.randf_range(-KEY_SPAN,KEY_SPAN),rng.randf_range(-KEY_SPAN,KEY_SPAN)))
	var wrong := ""
	for round_index in range(2):
		for at: Vector2 in places:
			var want := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(at.x,0.0,at.y)))
			var got := ChunkRuntimeCoordinator.key_at(at.x,at.y)
			if got!=want: wrong = "%s: %s, not %s" % [at,got,want]
	check(wrong.is_empty(),"key_at is key_for's key, made and kept (%s)" % wrong)

## The middle of the nearest generator cell with lava round `from` (NAN
## for none within LAVA_RINGS).
func _lava_near(world: GeneratedWorld, from: Vector3) -> Vector3:
	var generator: TerracedWorldGenerator = world.runtime.generator
	var metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(from.x/metres),floori(from.z/metres))
	for ring in range(0,LAVA_RINGS,LAVA_STEP):
		for dy in range(-ring,ring+1,LAVA_STEP):
			for dx in range(-ring,ring+1,LAVA_STEP):
				if maxi(absi(dx),absi(dy))!=ring: continue
				if generator.cell(centre.x+dx,centre.y+dy).has("lava"): return Vector3((float(centre.x+dx)+0.5)*metres,0.0,(float(centre.y+dy)+0.5)*metres)
	return Vector3(NAN,NAN,NAN)

## swim_level_at against the water level unless lava over the grid.
func _check_levels(world: GeneratedWorld, around: Vector3, near_lava: bool) -> void:
	var counts := {"water":0,"water over lava":0,"dry":0,"lava ground":0}
	var wrong := ""
	var steps := int(REACH_M*2.0/STEP_M)
	for row in range(steps+1):
		for column in range(steps+1):
			var x := around.x-REACH_M+float(column)*STEP_M
			var z := around.z-REACH_M+float(row)*STEP_M
			var ground := float(world.authority.height(TerrainEdits.column_at(x,z)))*TerrainEdits.STEP_METRES
			for height: float in HEIGHTS:
				var at := Vector3(x,ground+height,z)
				var level := world.water_level_at(at)
				var burning := world.lava_at(at)
				var want := NAN if is_nan(level) or burning else level
				var got := world.swim_level_at(at)
				counts["dry" if is_nan(level) else ("water over lava" if burning else "water")] += 1
				if burning: counts["lava ground"] += 1
				if not (is_nan(want) and is_nan(got)) and want!=got: wrong = "%s: %s, not %s" % [at,got,want]
	print("SWIM LEVEL TESTS: %s" % counts)
	check(wrong.is_empty(),"swim_level_at is the water level unless lava at every point (%s)" % wrong)
	check(int(counts.dry)>0 and (int(counts.water)>0 or near_lava),"water and dry ground are met (%s)" % counts)
	check(int(counts["lava ground"])>0 or not near_lava,"lava ground is met (%s)" % counts)
	levels_read = true
