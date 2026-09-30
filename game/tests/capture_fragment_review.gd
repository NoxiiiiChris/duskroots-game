extends SceneTree
## Fragment mobs in-game review (not a test): the real app and streamed world.
## Finds the nearest lava lake and lava fall of the ash fields (lava traces
## of TerrainStreams), a snow chunk planned for an Eisschnepfe and a stone
## chunk planned for a Kiesel-Molch, stands the player there and photographs
## noon and night; at the lava lake it checks the systems:
## fragment spawns, lava damage + burn (HUD row), flame immunity and the drop
## of a defeated Glutkaefer. Prints REPORT lines.
## Usage: Godot --path game --script res://tests/capture_fragment_review.gd -- [seed] [--only=ash]
## Writes artifacts/fragment-review/<shot>.png (1280x720).

## Chunk rings searched around the spawn.
const SEARCH_CHUNKS := 48
const CAMERA_SIZE := 12.0
const BOOT_FRAMES := 1800
const RESIDENT_FRAMES := 1800
const SETTLE_FRAMES := 240
const PROGRESS_FRAMES := 300
## Physics frames after a stand, render frames before a shot.
const STAND_FRAMES := 20
const SHOT_FRAMES := 45
## The player hovers this high while the target chunks stream in (m).
const HOVER_METRES := 60.0
const LAVA_SECONDS := 1.0
## Lava search: stream regions searched around the spawn, the rings (cells)
## south of a site where a dry stand point may lie (down-screen, so the lava
## lies above the player, not behind the HUD), and the level drop (steps) of
## a lava fall worth a shot (one that flows south, toward the camera, so its
## curtain faces it).
const SEARCH_REGIONS := 12
const SHORE_CELLS := Vector2i(2,6)
const FALL_STEPS := 8
const NEAR_METRES := 40.0
const SHOTS := {"noon":720,"night":1380}

var app: Node
var world: GeneratedWorld
var authority: DuskrootWorld
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := ""
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="): only = argument.trim_prefix("--only=")
		elif not argument.begins_with("--"): seed_text = argument
	root.size = Vector2i(1280,720)
	# A covered window is throttled by macOS; keep it in front.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/fragment-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not seed_text.is_empty(): app.developer_seed = seed_text
	app.begin()
	for i in range(BOOT_FRAMES):
		await process_frame
		if app.world_ready: break
	app.begin()
	world = app.mobs.world
	authority = app.session.world
	app.session.time_frozen = true
	app.zoom_target = CAMERA_SIZE
	app.camera.size = CAMERA_SIZE
	var generator: TerracedWorldGenerator = world.runtime.generator
	var world_seed: WorldSeed = world.runtime.seed
	var start := ChunkRuntimeCoordinator.coord_for_position(world.spawn_anchor)
	print("REPORT seed=",world.seed_text," spawn=",world.spawn_anchor)
	var sites := _lava_sites(generator)
	if not sites.has("lake"): print("REPORT no lava lake within ",SEARCH_REGIONS," stream regions")
	else: await _lava_site(sites.lake)
	if not sites.has("fall"): print("REPORT no lava fall within ",SEARCH_REGIONS," stream regions")
	else:
		print("REPORT lava fall at ",sites.fall.centre," drop ",sites.fall.drop," steps")
		await _go(sites.fall.shore)
		for shot: String in SHOTS: await _shot("lavafall_"+shot,SHOTS[shot])
	for kind: String in ([] if only=="ash" else ["eisschnepfe","kieselmolch"]):
		var biome: String = FragmentSpawner.KINDS[kind].biome
		var spot := _find(start,func(coord: ChunkCoord) -> Dictionary:
			var plan := FragmentSpawner.plan(world_seed,coord,kind)
			if plan.is_empty(): return {}
			var first: Dictionary = plan[0]
			var cell := generator.cell(floori(float(first.x)/TerrainPresenter.CELL_METRES),floori(float(first.z)/TerrainPresenter.CELL_METRES))
			return first if str(cell.get("biome",""))==biome else {})
		if spot.is_empty():
			print("REPORT no ",kind," site within ",SEARCH_CHUNKS," chunks")
			continue
		await _go(Vector3(float(spot.x)+2.5,0.0,float(spot.z)+2.5))
		_census(kind)
		for shot: String in SHOTS: await _shot(kind+"_"+shot,SHOTS[shot])
	quit()

## The first chunk (rings around `start`) for which `probe` returns a non-empty
## Dictionary; that Dictionary, or {}.
func _find(start: ChunkCoord, probe: Callable) -> Dictionary:
	for ring in range(SEARCH_CHUNKS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var found: Dictionary = probe.call(ChunkCoord.create(start.x+dx,start.y+dy))
				if not found.is_empty(): return found
	return {}

## The nearest lava lake (a lava trace's end) and lava fall (a drop of
## FALL_STEPS along a lava trace), each {centre, shore, drop}, by rings of
## stream regions around the spawn.
func _lava_sites(generator: TerracedWorldGenerator) -> Dictionary:
	var streams := generator.stream_network()
	var field := TerracedWorldGenerator.Field.new(generator)
	var metres := TerrainPresenter.CELL_METRES
	var home := Vector2i(floori(world.spawn_anchor.x/metres/TerrainStreams.REGION_CELLS),floori(world.spawn_anchor.z/metres/TerrainStreams.REGION_CELLS))
	var result := {}
	for ring in range(SEARCH_REGIONS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var cells := streams.trace(generator,home+Vector2i(dx,dy),true)
				if cells.is_empty(): continue
				if not result.has("lake"):
					var lake := _site(field,cells[-1],0)
					if not lake.is_empty(): result.lake = lake
				for i in range(1,cells.size()):
					if result.has("fall"): break
					var drop := field.terrain_level(cells[i-1].x,cells[i-1].y)-field.terrain_level(cells[i].x,cells[i].y)
					if drop>=FALL_STEPS and cells[i].y>cells[i-1].y:
						var fall := _site(field,cells[i],drop)
						if not fall.is_empty(): result.fall = fall
				if result.has("lake") and result.has("fall"): return result
	return result

## A site at cell `at` with a dry, streamless stand point south of it, or {}.
func _site(field: TerracedWorldGenerator.Field, at: Vector2i, drop: int) -> Dictionary:
	var metres := TerrainPresenter.CELL_METRES
	for ring in range(SHORE_CELLS.x,SHORE_CELLS.y+1):
		for dx in range(-ring,ring+1):
			var cell := field.cell(at.x+dx,at.y+ring)
			if str(cell.kind)!="ground" or cell.has("stream"): continue
			return {"centre":Vector3((at.x+0.5)*metres,0.0,(at.y+0.5)*metres),"shore":Vector3((at.x+dx+0.5)*metres,0.0,(at.y+ring+0.5)*metres),"drop":drop}
	return {}

func _lava_site(site: Dictionary) -> void:
	var centre: Vector3 = site.centre
	print("REPORT lava at ",centre," shore ",site.shore)
	await _go(site.shore)
	_census("glutkaefer")
	for shot: String in SHOTS: await _shot("ash_"+shot,SHOTS[shot])
	authority.state.minute = SHOTS.noon
	# Into the lake: 25/s plus a burn that outlasts the step out.
	var vitals := authority.player_vitals("local")
	var before := vitals.health
	await _stand(centre)
	var ground_y: float = app.player.global_position.y
	print("REPORT lava_at(centre)=",world.lava_at(app.player.global_position)," above=",world.lava_at(app.player.global_position+Vector3.UP*1.0))
	for i in range(roundi(LAVA_SECONDS*Engine.physics_ticks_per_second)): await physics_frame
	print("REPORT lava 1 s: health ",snappedf(before,0.1)," -> ",snappedf(vitals.health,0.1)," burn=",authority.player_effects("local").has("burn")," y=",snappedf(ground_y,0.01))
	await _shot("lava_hud",SHOTS.noon)
	await _stand(site.shore)
	# Flame immunity and a defeated beetle's drop.
	var beetle: Glutkaefer = null
	for mob: FragmentMob in app.mobs.fragments.mobs.values():
		if mob is Glutkaefer and mob.alive(): beetle = mob
	if beetle==null:
		print("REPORT no live Glutkaefer to test")
		return
	var memory: MatterMemory = authority.matters["local"]
	var basalt := memory.amount("basalt")
	var shard := memory.amount("glimmer_shard")
	print("REPORT flame hit dealt=",beetle.take_hit(10.0,app.player.global_position,"flame")," health=",beetle.entity.health)
	var id := ""
	for key: String in app.mobs.fragments.mobs:
		if app.mobs.fragments.mobs[key]==beetle: id = key
	beetle.take_hit(10000.0,app.player.global_position,"")
	for i in range(roundi((FragmentMob.CORPSE_SECONDS+0.5)*Engine.physics_ticks_per_second)): await physics_frame
	print("REPORT defeat: removed=",not app.mobs.fragments.mobs.has(id)," basalt +",memory.amount("basalt")-basalt,
		" glimmer_shard +",memory.amount("glimmer_shard")-shard," respawn_at=",app.mobs.defeated_until.get(id,-1)," generation=",app.mobs.spawn_generation.get(id,0))

## Hovers above `point` until its chunk is resident, then stands on it.
func _go(point: Vector3) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(point))
	var hover := Vector3(point.x,HOVER_METRES,point.z)
	for i in range(RESIDENT_FRAMES):
		# The app returns a player on unloaded ground to its last safe spot:
		# the hover point is that spot while the target streams in.
		app.last_safe_position = hover
		app.player.global_position = hover
		app.player.velocity = Vector3.ZERO
		await process_frame
		if world.runtime.residents.has(key) and world.terrain.has(key): break
		if i%PROGRESS_FRAMES==0: print("  streaming ",key," residents=",world.runtime.residents.size())
	await _stand(point)
	for i in range(SETTLE_FRAMES): await physics_frame

func _stand(point: Vector3) -> void:
	var hit: Dictionary = world.terrain_ray(point.x,point.z,app.player.get_rid())
	var spot: Vector3 = (hit.position if not hit.is_empty() else point)+Vector3.UP*0.05
	app.last_safe_position = spot
	app.player.global_position = spot
	app.player.velocity = Vector3.ZERO
	for i in range(STAND_FRAMES): await physics_frame

func _census(kind: String) -> void:
	var counts := {}
	var sizes: Array[String] = []
	for mob: FragmentMob in app.mobs.fragments.mobs.values():
		if not is_instance_valid(mob): continue
		if mob.global_position.distance_to(app.player.global_position)>NEAR_METRES: continue
		counts[mob.entity.archetype_id] = int(counts.get(mob.entity.archetype_id,0))+1
		sizes.append("%s %.2f" % [mob.entity.archetype_id.left(4),mob.size_factor])
	print("REPORT at ",kind," site ",app.player.global_position.snappedf(0.1)," biome=",world.cell_at(app.player.global_position.x,app.player.global_position.z).get("biome","?"),
		" fragments within ",NEAR_METRES," m: ",counts," sizes: ",", ".join(sizes))

func _shot(name: String, minute: int) -> void:
	authority.state.minute = minute
	for i in range(SHOT_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	var path := directory+"/"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)
