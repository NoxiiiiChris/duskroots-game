extends SceneTree
## What planning a chunk's creatures costs (performance review tool, not a
## test; user 2026-10-26: a hitch at every chunk crossing): the director's
## plan of each chunk (MobDirector.chunk_plan, read by the ring ahead,
## KindsAhead, and again at residency) timed part by part over the chunks
## round seed 1's start, then the ring ahead laid while the streaming centre
## walks chunk by chunk (KindsAhead.follow: its time each step).
## Headless: Godot --headless --path game --script res://tests/bench_chunk_plan.gd -- [--seed=<digits>]

const DEFAULT_SEED := "1"
## Chunk rings round the start whose plans are timed; the centre's walk.
const PLAN_RINGS := 5
const WALK_CHUNKS := 12
## The costliest chunks whose water scan is taken apart.
const SLOW_CHUNKS := 5

## Seed 1's world without its tree (test_kinds_ahead.gd's).
class PlanWorld extends GeneratedWorld:
	func cell_at(x: float, z: float) -> Dictionary:
		return runtime.generator.cell(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
	var world := PlanWorld.new()
	world.configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	world.runtime = ChunkRuntimeCoordinator.new(world.chunk_manager,seed_text)
	world.authority = TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(world.runtime.generator))
	var director := MobDirector.new()
	director.world = world
	director.fragments.configure(director)
	director.fishes.configure(director)
	var seed: WorldSeed = world.runtime.seed
	var parts := {"moosling":[],"fadenfuchs":[],"slime site":[],"fish":[]}
	for kind: String in FragmentSpawner.KINDS: parts["fragment "+kind] = []
	parts["whole plan"] = []
	for x in range(-PLAN_RINGS,PLAN_RINGS+1):
		for y in range(-PLAN_RINGS,PLAN_RINGS+1):
			var coord := ChunkCoord.create(x,y)
			var key := ChunkRuntimeCoordinator.key_for(coord)
			var from := Time.get_ticks_usec()
			director.moosling_for(seed,coord,director.starter_position())
			parts.moosling.append(Time.get_ticks_usec()-from)
			from = Time.get_ticks_usec()
			director.fadenfuchs_for(seed,coord)
			parts.fadenfuchs.append(Time.get_ticks_usec()-from)
			from = Time.get_ticks_usec()
			SlimeHabitat.site(seed,coord)
			parts["slime site"].append(Time.get_ticks_usec()-from)
			for kind: String in FragmentSpawner.KINDS:
				from = Time.get_ticks_usec()
				director.fragments.plans(coord,kind)
				parts["fragment "+kind].append(Time.get_ticks_usec()-from)
			from = Time.get_ticks_usec()
			FishHabitat.plan(world.runtime.generator,coord)
			parts.fish.append(Time.get_ticks_usec()-from)
			from = Time.get_ticks_usec()
			director.chunk_plan(key,coord)
			parts["whole plan"].append(Time.get_ticks_usec()-from)
	print("BENCH PLAN: %d chunks round the start (ms a chunk: mean, max)" % (parts.fish as Array).size())
	for part: String in parts:
		var times: Array = parts[part]
		var total := 0
		var most := 0
		for usec: int in times:
			total += usec
			most = maxi(most,usec)
		print("BENCH PLAN: %s %.3f, %.3f" % [part,float(total)/1000.0/float(times.size()),float(most)/1000.0])
	# The costliest chunks' water scan, query by query (FishHabitat.water_of's).
	var slow: Array = []
	for x in range(-PLAN_RINGS,PLAN_RINGS+1):
		for y in range(-PLAN_RINGS,PLAN_RINGS+1):
			var coord := ChunkCoord.create(x,y)
			var from := Time.get_ticks_usec()
			FishHabitat._plan(world.runtime.generator,coord)
			slow.append([Time.get_ticks_usec()-from,coord])
	slow.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0])>int(b[0]))
	for entry: Array in slow.slice(0,SLOW_CHUNKS):
		print("BENCH PLAN: chunk %s fish plan %.1f ms; water scan %s" % [(entry[1] as ChunkCoord).key(),float(entry[0])/1000.0,_water_parts(world.runtime.generator,entry[1])])
	# The ring ahead while the centre walks chunk by chunk (as the world's streaming centre moves).
	var steps: Array[float] = []
	var frames: Array[float] = []
	for step in range(WALK_CHUNKS):
		world.runtime.center = ChunkCoord.create(step,0)
		var from := Time.get_ticks_usec()
		director.ahead.follow()
		steps.append(float(Time.get_ticks_usec()-from)/1000.0)
		# The frames until the next step plan what still waits (KindsAhead.budget_usec).
		while director.ahead.pending()>0:
			from = Time.get_ticks_usec()
			director.ahead.follow()
			frames.append(float(Time.get_ticks_usec()-from)/1000.0)
	print("BENCH PLAN: the ring ahead laid on each step (ms): %s" % [steps.map(func(ms: float) -> String: return "%.1f" % ms)])
	var worst := 0.0
	for ms: float in frames: worst = maxf(worst,ms)
	print("BENCH PLAN: the frames after the steps planned the rest: %d frames, the longest %.1f ms" % [frames.size(),worst])
	director.ahead.clear()
	for part: Node in [director.frame_loader,director.fragments,director.fishes]:
		if part.get_parent()==null: part.free()
	director.free()
	quit(0)

## FishHabitat.water_of over `coord`'s cells on a fresh field, each query
## timed (ms) and the water cells counted.
func _water_parts(generator: TerracedWorldGenerator, coord: ChunkCoord) -> String:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cells := generator.chunk_cells()
	var spent := {"is_water":0,"frozen":0,"is_deep":0,"special":0,"current":0,"stream":0,"stream_info":0,"climate":0}
	var water := 0
	for gy in range(coord.y*cells,(coord.y+1)*cells):
		for gx in range(coord.x*cells,(coord.x+1)*cells):
			var from := Time.get_ticks_usec()
			var wet := field.is_water(gx,gy)
			spent.is_water += Time.get_ticks_usec()-from
			if wet:
				water += 1
				from = Time.get_ticks_usec()
				field.frozen(gx,gy)
				spent.frozen += Time.get_ticks_usec()-from
				from = Time.get_ticks_usec()
				field.is_deep(gx,gy)
				spent.is_deep += Time.get_ticks_usec()-from
				from = Time.get_ticks_usec()
				FishHabitat._special(field,gx,gy)
				spent.special += Time.get_ticks_usec()-from
				from = Time.get_ticks_usec()
				TerrainRivers.current(field,gx,gy)
				spent.current += Time.get_ticks_usec()-from
			else:
				from = Time.get_ticks_usec()
				var stream := field.stream(gx,gy)
				spent.stream += Time.get_ticks_usec()-from
				if stream>0:
					from = Time.get_ticks_usec()
					field.stream_info(gx,gy)
					spent.stream_info += Time.get_ticks_usec()-from
			from = Time.get_ticks_usec()
			field.climate(gx,gy)
			spent.climate += Time.get_ticks_usec()-from
	var parts := PackedStringArray(["%d water cells" % water])
	for part: String in spent: parts.append("%s %.1f" % [part,float(spent[part])/1000.0])
	return ", ".join(parts)
