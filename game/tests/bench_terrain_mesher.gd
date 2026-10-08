extends SceneTree
## Contour mesher benchmark (A4.7 review tool, not a test; headless): per
## seed, the 5 x 5 chunks around the nearest tall mountain cliff and around
## the nearest lowland cliff meshed from the generator ring as the streaming
## worker does, then a 1 m pit dug at each cliff re-meshed cell by cell as an
## edit rebuild does. Prints the mean and worst ms per chunk, the per-cell
## rebuild ms, the wall time of all chunks meshed in parallel on the worker
## pool (high priority), and a fingerprint of every vertex, normal, colour,
## UV and collision face: a mesher refactor must keep the fingerprints
## exactly. Times are the best of PASSES runs after a warm-up.
## Usage: Godot --headless --path game --script res://tests/bench_terrain_mesher.gd -- [seed,seed,...]

const DEFAULT_SEEDS := ["1"]
const CHUNK_RADIUS := 2
const RING := 3
const TALL_STEPS := 16
const LOW_STEPS := Vector2i(6,14)
const LOWLANDS := ["grass","grove","forest"]
const SEARCH_CELLS := 180
## The pit: columns within DIG_ALONG metres along the wall and DIG_OUT
## metres out from it (low side positive), dug DIG_STEPS below the foot.
const DIG_ALONG := 1.25
const DIG_OUT := Vector2(-0.4,1.5)
const DIG_STEPS := -4
const PASSES := 3

var _jobs := []
var _seed := 0

func _initialize() -> void:
	var seeds: Array = DEFAULT_SEEDS
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"): seeds = argument.split(",")
	for seed_text: String in seeds:
		var generator := TracedGenerator.create(seed_text)
		var anchor := TerrainSpots.near(generator,WorldRoot.SPAWN)
		for tall: bool in [true,false]:
			var spot: Variant = _find(generator,anchor,tall)
			var name := "tall" if tall else "lowland"
			if spot==null:
				print("seed %s %s: no spot" % [seed_text,name])
				continue
			_bench(seed_text,name,generator,spot)
	quit(0)

class TracedGenerator:
	static func create(seed_text: String) -> TerracedWorldGenerator:
		return TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

func _bench(seed_text: String, name: String, generator: TerracedWorldGenerator, spot: Dictionary) -> void:
	var centre := ChunkRuntimeCoordinator.coord_for_position(Vector3(spot.wall.x,0.0,spot.wall.y))
	var seed := generator.edge_seed()
	var times := []
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	var rings := {}
	_jobs.clear()
	_seed = seed
	for dy in range(-CHUNK_RADIUS,CHUNK_RADIUS+1):
		for dx in range(-CHUNK_RADIUS,CHUNK_RADIUS+1):
			var coord := ChunkCoord.create(centre.x+dx,centre.y+dy)
			var ring := generator.cells_around(coord,RING)
			rings[Vector2i(coord.x,coord.y)] = ring
			_jobs.append([ring,coord])
			var data := TerrainContourMesher.mesh(ring,coord.x*8,coord.y*8,seed)
			var best := INF
			for i in range(PASSES):
				var started := Time.get_ticks_usec()
				TerrainContourMesher.mesh(ring,coord.x*8,coord.y*8,seed)
				best = minf(best,(Time.get_ticks_usec()-started)/1000.0)
			times.append(best)
			_digest(hashing,data.pieces)
	var parallel := INF
	for i in range(PASSES):
		var started := Time.get_ticks_usec()
		var group := WorkerThreadPool.add_group_task(_mesh_job,_jobs.size(),-1,true)
		WorkerThreadPool.wait_for_group_task_completion(group)
		parallel = minf(parallel,(Time.get_ticks_usec()-started)/1000.0)
	var total := 0.0
	var worst := 0.0
	for ms: float in times:
		total += ms
		worst = maxf(worst,ms)
	print("seed %s %s: %d chunks, mean %.0f ms, worst %.0f ms, all in parallel %.0f ms (%.1fx), fingerprint %s" % [seed_text,name,times.size(),total/times.size(),worst,
		parallel,total/parallel,hashing.finish().hex_encode().substr(0,16)])
	# The pit, applied through the real authority, re-meshed per reached cell.
	var edits := TerrainEdits.new()
	var authority := TerrainEditAuthority.create(edits,TerrainNaturalField.create(generator))
	var wall: Vector2 = spot.wall
	authority.actor_position = func(_actor: String) -> Variant: return Vector3(wall.x,0.0,wall.y)
	var targets := _pit(spot)
	var result := authority.submit({"intent_id":"bench","actor":"bench","op":"set","center":[targets[0][0],targets[0][1]],"size":1,
		"style":"hard","base_revision":0,"targets":targets,"fit":"cut"})
	var cells := TerrainContourMesher.reach_cells(result.changed)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var cell_times := []
	var keys := cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	for at: Vector2i in keys:
		var chunk := Vector2i(floori(at.x/8.0),floori(at.y/8.0))
		var ring: Dictionary = rings.get(chunk,generator.cells_around(ChunkCoord.create(chunk.x,chunk.y),RING))
		var window := edits.window(chunk,ChunkRuntimeCoordinator.EDIT_MARGIN)
		var data := TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,seed,window,[at])
		var best := INF
		for i in range(PASSES):
			var started := Time.get_ticks_usec()
			TerrainContourMesher.mesh(ring,chunk.x*8,chunk.y*8,seed,window,[at])
			best = minf(best,(Time.get_ticks_usec()-started)/1000.0)
		cell_times.append(best)
		_digest(digest,data.pieces)
	var sum := 0.0
	var slowest := 0.0
	for ms: float in cell_times:
		sum += ms
		slowest = maxf(slowest,ms)
	print("seed %s %s pit: %s, %d columns, %d cells, per cell mean %.1f ms, worst %.1f ms, serial %.0f ms, fingerprint %s" % [seed_text,name,result.ok,
		(result.changed as Array).size(),keys.size(),sum/maxf(cell_times.size(),1.0),slowest,sum,digest.finish().hex_encode().substr(0,16)])

func _mesh_job(index: int) -> void:
	var job: Array = _jobs[index]
	var coord: ChunkCoord = job[1]
	TerrainContourMesher.mesh(job[0],coord.x*8,coord.y*8,_seed)

## Every array of every piece, in cell order.
static func _digest(hashing: HashingContext, pieces: Dictionary) -> void:
	var keys := pieces.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
	for at: Vector2i in keys:
		var piece: Dictionary = pieces[at]
		for faces: String in ["floor","steps","walls"]: _feed(hashing,(piece[faces] as PackedVector3Array).to_byte_array())
		for rails: PackedVector3Array in piece.rails: _feed(hashing,rails.to_byte_array())
		var names: Array = piece.surfaces.keys()
		names.sort()
		for key: String in names:
			_feed(hashing,key.to_utf8_buffer())
			var surface: Dictionary = piece.surfaces[key]
			for array: String in ["vertices","normals","colors","uvs","uv2s"]: _feed(hashing,var_to_bytes(surface[array]))

## HashingContext refuses empty input.
static func _feed(hashing: HashingContext, bytes: PackedByteArray) -> void:
	if not bytes.is_empty(): hashing.update(bytes)

static func _pit(spot: Dictionary) -> Array:
	var wall: Vector2 = spot.wall
	var out: Vector2 = spot.out
	var along := Vector2(-out.y,out.x)
	var level := int(spot.low)+DIG_STEPS
	var targets := []
	var low := TerrainEdits.column_at(wall.x-3.0,wall.y-3.0)
	var high := TerrainEdits.column_at(wall.x+3.0,wall.y+3.0)
	for z in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var offset := (Vector2(x,z)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES-wall
			if absf(offset.dot(along))<=DIG_ALONG and offset.dot(out)>=DIG_OUT.x and offset.dot(out)<=DIG_OUT.y: targets.append([x,z,level])
	return targets

## Nearest cell with a straight wall toward east or south: a tall mountain
## cliff or a lowland cliff; {wall, out, low, high} or null.
static func _find(generator: TerracedWorldGenerator, around: Vector3, tall: bool) -> Variant:
	var field := TerracedWorldGenerator.Field.new(generator)
	var centre := Vector2i(floori(around.x/TerrainPresenter.CELL_METRES),floori(around.z/TerrainPresenter.CELL_METRES))
	for ring in range(2,SEARCH_CELLS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				var info := field.cell(at.x,at.y)
				if info.kind!="ground" or (not tall and not LOWLANDS.has(str(info.biome))): continue
				for side: Vector2i in [Vector2i(1,0),Vector2i(0,1)]:
					var low := field.cell(at.x+side.x,at.y+side.y)
					var drop := int(info.level)-int(low.level)
					var fits := drop>=TALL_STEPS if tall else (drop>=LOW_STEPS.x and drop<=LOW_STEPS.y)
					if fits and low.kind=="ground":
						return {"wall":(Vector2(at)+Vector2(0.5,0.5)+Vector2(side)*0.5)*TerrainPresenter.CELL_METRES,"out":Vector2(side),
							"low":int(low.level),"high":int(info.level)}
	return null
