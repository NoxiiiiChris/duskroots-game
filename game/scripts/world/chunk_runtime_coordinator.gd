class_name ChunkRuntimeCoordinator
extends RefCounted
## Streams generated chunks around a moving center. Generation runs on the
## WorkerThreadPool (TerracedWorldGenerator is pure data); admission and
## lifecycle stay on the main thread through ChunkManager.

## Generation identity profile. Changing it changes every chunk hash and the
## golden fixtures, so streaming radii live in STREAMING instead.
const PROFILE := {"version":1,"chunk_cells":8,"cell_metres":2.0,"max_surfaces":1,
	"active_radius":1,"unload_radius":2,"max_live_chunks":9,"jobs_per_frame":1,"local_cell_limit":256}
const STREAMING := {"version":1,"chunk_cells":8,"cell_metres":2.0,"max_surfaces":1,
	"active_radius":2,"unload_radius":3,"max_live_chunks":49,"jobs_per_frame":2,"local_cell_limit":256}
const WORLD := "overworld"
const CHUNK_METRES := 16.0
## Main-thread admission (validation + mesh build) costs ~4 ms per chunk.
const COLLECT_PER_FRAME := 1
## Edit columns handed to a chunk's mesher: its own plus this margin (covers
## the neighbour cell ring and the mesher's EDIT_REACH).
const EDIT_MARGIN := 8

var generation_config := WorldGenerationConfig.from_data(PROFILE)
var config: WorldGenerationConfig
var manager: ChunkManager
var seed: WorldSeed
var generator: TerracedWorldGenerator
## Player terrain edits and their water (owned by the world); null means
## none.
var edits: TerrainEdits
var water: TerrainWater
## The hollows under the ground (A4.8 tunnels); null means none.
var hollows: TerrainHollows
var center: ChunkCoord
var residents: Dictionary = {}   # key -> ChunkCoord, collision verified
var pending: Dictionary = {}     # key -> {coord, token}, attached, awaiting collision
var jobs: Dictionary = {}        # key -> {coord, token, task, out}
var generated := 0
var failed := ""
var peak_ms := 0.0
var _backlog := true
## Plans each chunk's scatter props and ruins on its generation task (set by the world
## that scatters props; null: the rows carry no plan).
var prop_plan: WorldPropPlan
## Tasks of chunks released before their mesh arrived, until they end.
var _dropped: Array[int] = []
## The chunk cache this runtime asks and fills (ChunkCache, plan item 3a;
## null: none). Set by the world before the first update.
var cache: ChunkCache

func _init(owner_manager: ChunkManager, seed_text: String = "1") -> void:
	manager = owner_manager
	seed = WorldSeed.create(seed_text)
	config = manager.config if manager!=null else null
	if seed==null or config==null or not config.valid() or generation_config==null:
		failed = "Invalid streaming configuration"
		return
	generator = TerracedWorldGenerator.create(seed,generation_config,WORLD)
	if generator==null:
		failed = "Generator rejected"

static func coord_for_position(position: Vector3) -> ChunkCoord:
	return ChunkCoord.create(floori(position.x/CHUNK_METRES),floori(position.z/CHUNK_METRES))

static func key_for(coord: ChunkCoord) -> String:
	return WORLD+"/"+coord.key()

## The key of the chunk holding `x`, `z`: key_for(coord_for_position) of
## Vector3(x, 0, z), the same string, kept per chunk coordinate (fish
## performance, user 2026-10-29: making it was most of a cell's lookup,
## GeneratedWorld.cell_at); at most KEY_MEMORY kept, then begun anew.
const KEY_MEMORY := 4096
## The developer switch that makes every key anew (a reading's comparison).
const MEMO_OFF_SWITCH := "--no-key-memo"
static var memo := not (MEMO_OFF_SWITCH in OS.get_cmdline_user_args())
static var _keys := {}
static var _kept_keys := 0

static func key_at(x: float, z: float) -> String:
	var at := Vector3(x,0.0,z)
	if not memo: return key_for(coord_for_position(at))
	var column := floori(at.x/CHUNK_METRES)
	var row := floori(at.z/CHUNK_METRES)
	var held_row: Variant = _keys.get(column)
	if held_row!=null:
		var held: Variant = (held_row as Dictionary).get(row)
		if held!=null: return held
	var key := key_for(coord_for_position(at))
	if _kept_keys>=KEY_MEMORY:
		_keys.clear()
		_kept_keys = 0
		held_row = null
	if held_row==null:
		held_row = {}
		_keys[column] = held_row
	(held_row as Dictionary)[row] = key
	_kept_keys += 1
	return key

## Recenters the target set. Returns keys the owner must detach (evicted).
func update(new_center: ChunkCoord) -> Array[String]:
	var evicted: Array[String] = []
	if not failed.is_empty() or new_center==null: return evicted
	if center!=null and center.key()==new_center.key() and not _backlog: return evicted
	center = new_center
	var live := residents.duplicate()
	for key: String in pending: live[key] = pending[key].coord
	for key: String in jobs: live[key] = jobs[key].coord
	var plan := ChunkStreamingPlan.create(config,WORLD,center,live)
	if plan==null:
		abort("Streaming plan rejected")
		return evicted
	var data: Dictionary = plan.as_data()
	for key: String in data.evict_keys:
		release(key)
		evicted.append(key)
	var budget: int = config.get_value("jobs_per_frame")
	# Nearest chunks first so the ground under the player is ready earliest.
	var requests: Array = data.request_keys.duplicate()
	requests.sort_custom(func(a: String, b: String) -> bool: return _distance(a)<_distance(b))
	_backlog = false
	for key: String in requests:
		if jobs.has(key): continue
		if jobs.size()>=budget*2:
			_backlog = true
			break
		var coord := ChunkStreamingPlan._coord_from_key(key,WORLD)
		var token := manager.request(WORLD,coord)
		if token==0:
			abort("Manager capacity or token exhausted")
			return evicted
		var out := {}
		var window := windows(coord)
		var cached := cache.take(ChunkCache.key_of(generator.identity(),key)) if cache!=null else PackedByteArray()
		var task := WorkerThreadPool.add_task(_generate.bind(generator,generation_config,coord,out,window,config,TerrainShadowMesh.tolerance(),prop_plan,cached,cache!=null))
		jobs[key] = {"coord":coord,"token":token,"task":task,"out":out,"edits":window.edits,"flows":window.water}
	return evicted

## The windows a chunk's mesher reads, fresh dictionaries for a worker:
## {edits: TerrainEdits.window with the water model's pools merged in as
## flood water, water: TerrainWater.window}. Where the chunk has hollows the
## water window also carries them (TerrainContourMesher.HOLLOWS:
## TerrainHollows.window), so they travel and compare with it.
func windows(coord: ChunkCoord) -> Dictionary:
	var at := Vector2i(coord.x,coord.y)
	var flows := water.window(at,EDIT_MARGIN) if water!=null else {"columns":{},"dry":{},"meets":{}}
	var hollow := hollows.window(at,EDIT_MARGIN) if hollows!=null else {}
	if not hollow.is_empty():
		flows[TerrainContourMesher.HOLLOWS] = hollow
		if generator.cave!=null: flows[TerrainContourMesher.UNDERGROUND] = true
	var window := edits.window(at,EDIT_MARGIN) if edits!=null else {}
	return {"edits":TerrainWater.merge_pools(window,flows),"water":flows}

func _distance(key: String) -> int:
	var coord := ChunkStreamingPlan._coord_from_key(key,WORLD)
	return maxi(absi(coord.x-center.x),absi(coord.y-center.y))

## `windows`: see windows() (empty: no edits). `slack`: the terrain shadow
## step's (TerrainShadowMesh.tolerance, read when the task is made; negative:
## no walls). `planner`: plans the chunk's scatter props here (null: none).
## `cached`: the chunk's ChunkCache blob (empty: none), used in place of the
## mesher only when it fits this task (ChunkCache.refusal); `caching`: a
## fresh mesher run leaves its blob in out[ChunkCache.BLOB].
static func _generate(source: TerracedWorldGenerator, settings: WorldGenerationConfig, coord: ChunkCoord, out: Dictionary, windows: Dictionary = {}, accept: WorldGenerationConfig = null, slack: float = -1.0, planner: WorldPropPlan = null, cached: PackedByteArray = PackedByteArray(), caching: bool = false) -> void:
	var started := Time.get_ticks_usec()
	var chunk := source.generate(coord)
	var borders := {}
	for side: String in ["west","east","north","south"]:
		borders[side] = source.border(coord,side)
	out["chunk"] = chunk
	out["borders"] = borders
	out["water"] = TerrainShore.distances(source,coord)
	out["pools"] = TerrainPools.of(source,coord)
	# Nothing grows or stands on a rift's tear (a cave's rock has no rifts).
	out["rifts"] = source.rift_sites().clearings(source,coord) if source.cave==null and source.rift_sites()!=null else []
	# Contoured terrace/shore geometry is pure data: build it off the main thread.
	var size := 8
	var ring := source.cells_around(coord,3)
	var mesh := {}
	if not cached.is_empty():
		# The mesh is merge(pieces) (TerrainContourMesher.mesh), so a fitting
		# entry gives exactly what the mesher would.
		var entry := ChunkCache.unpack(cached)
		var refused := ChunkCache.refusal(entry,coord,size,ring,windows)
		out[ChunkCache.STATUS] = ChunkCache.HIT if refused.is_empty() else ChunkCache.REFUSED+refused
		if refused.is_empty():
			mesh = TerrainContourMesher.merge(entry.pieces)
			mesh["pieces"] = entry.pieces
			if slack>=0.0 and entry.shadow_slack==slack:
				mesh["shadow"] = entry.shadow
				mesh["shadow_slack"] = slack
	if mesh.is_empty(): mesh = TerrainContourMesher.mesh(ring,coord.x*size,coord.y*size,source.edge_seed(),windows.get("edits",{}),[],windows.get("water",{}))
	out["mesh"] = mesh
	# Kept with the chunk: edit rebuilds re-mesh cells from it on many workers.
	mesh["ring"] = ring
	# A setting changed meanwhile is caught by TerrainShadowField.admitted.
	if slack>=0.0 and not mesh.has("shadow"):
		mesh["shadow"] = TerrainShadowMesh.walls(mesh.surfaces,slack)
		mesh["shadow_slack"] = slack
	if caching and out.get(ChunkCache.STATUS)!=ChunkCache.HIT:
		var blob := ChunkCache.pack(ChunkCache.entry_of(coord,windows,mesh))
		if blob.is_empty(): out[ChunkCache.STATUS] = ChunkCache.UNPACKABLE
		else: out[ChunkCache.BLOB] = blob
	# The scatter's plan reads the seed, the catalogue and the natural terrain
	# alone; the live tests follow when the chunk is resident (WorldPropPlan).
	if planner!=null: out["props"] = planner.plan(coord,ring)
	# Snapshot and hash are pure and expensive; keep them off the main thread.
	out["snapshot"] = WorldGenerationResultBatch.snapshot(chunk,settings) if chunk!=null else {}
	out["hash"] = chunk.base_hash(settings) if chunk!=null else ""
	# The manager's admission check, done here instead of on the main thread.
	if accept!=null and chunk!=null:
		out["accept_valid"] = chunk.valid(accept)
		out["accept_hash"] = chunk.base_hash(accept)
	out["ms"] = (Time.get_ticks_usec()-started)/1000.0

## Completed, admitted rows ready for presentation (at most jobs_per_frame).
func collect() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not failed.is_empty(): return rows
	_reap()
	# Strictly nearest first: a farther chunk that finished early waits for the
	# ground nearer the player (a few ms at most).
	var order: Array = jobs.keys()
	if center!=null: order.sort_custom(func(a: String, b: String) -> bool: return _distance(a)<_distance(b))
	for key: String in order:
		if rows.size()>=COLLECT_PER_FRAME: break
		var job: Dictionary = jobs[key]
		if not WorkerThreadPool.is_task_completed(job.task): break
		WorkerThreadPool.wait_for_task_completion(job.task)
		jobs.erase(key)
		_backlog = true
		var chunk: WorldChunkState = job.out.get("chunk")
		var accepted := manager.accept_verified(chunk,job.token,bool(job.out.get("accept_valid",false)),str(job.out.get("accept_hash",""))) if job.out.has("accept_hash") else manager.accept_data(chunk,job.token)
		if chunk==null or chunk.generation_identity!=generator.identity() or not accepted:
			abort("Generated chunk rejected: "+key)
			return []
		if cache!=null: cache.settle(ChunkCache.key_of(generator.identity(),key),job.out,true)
		generated += 1
		peak_ms = maxf(peak_ms,float(job.out.ms))
		pending[key] = {"coord":job.coord,"token":job.token}
		rows.append({"request":{"chunk_key":key},"token":job.token,
			"chunk":job.out.snapshot,"borders":job.out.borders,"water":job.out.get("water",PackedFloat32Array()),"pools":job.out.get("pools",[]),"rifts":job.out.get("rifts",[]),"props":job.out.get("props"),"mesh":job.out.get("mesh",{}),"chunk_hash":job.out.hash,"edits":job.edits,"flows":job.flows})
	return rows

## Worker (one call per cell, run as a group task over all cores): meshes
## one 2 m cell with the chunk's generator ring and `window` edits.
## Group-task worker: `index` comes first because the pool passes it before
## the bound arguments.
static func rebuild_cell(index: int, ring: Dictionary, coord: ChunkCoord, seed: int, window: Dictionary, flows: Dictionary, cells: Array, into: Array) -> void:
	var fresh := TerrainContourMesher.mesh(ring,coord.x*8,coord.y*8,seed,window,[cells[index]],flows)
	# Each job fills only its own pre-made dictionary (thread safe).
	(into[index] as Dictionary).merge(fresh.pieces.get(cells[index],{}))

## Worker: re-meshes the `only` cells of a chunk with `window` edits and
## merges them into the chunk's previous per-cell pieces.
static func rebuild(source: TerracedWorldGenerator, coord: ChunkCoord, window: Dictionary, flows: Dictionary, only: Array, previous: Dictionary, out: Dictionary) -> void:
	var started := Time.get_ticks_usec()
	var ring := source.cells_around(coord,3)
	var fresh := TerrainContourMesher.mesh(ring,coord.x*8,coord.y*8,source.edge_seed(),window,only,flows)
	var pieces := previous.duplicate()
	for at: Vector2i in fresh.pieces: pieces[at] = fresh.pieces[at]
	var merged := TerrainContourMesher.merge(pieces)
	merged["pieces"] = pieces
	merged["ring"] = ring
	out["mesh"] = merged
	out["ms"] = (Time.get_ticks_usec()-started)/1000.0

func collision_ready(key: String, token: int) -> bool:
	if not failed.is_empty() or not pending.has(key) or pending[key].token!=token: return false
	if not manager.mark_collision_ready(key,token): return false
	residents[key] = pending[key].coord
	pending.erase(key)
	return true

## True once every chunk within active radius of the center is resident.
## [resident, required] chunks of the active area that settled() waits for.
func settle_progress() -> Vector2i:
	var radius: int = config.get_value("active_radius") if config!=null else 0
	var total := (radius*2+1)*(radius*2+1)
	if center==null: return Vector2i(0,total)
	var done := 0
	for x in range(center.x-radius,center.x+radius+1):
		for y in range(center.y-radius,center.y+radius+1):
			if residents.has(key_for(ChunkCoord.create(x,y))): done += 1
	return Vector2i(done,total)

func settled() -> bool:
	if center==null or not failed.is_empty(): return false
	var radius: int = config.get_value("active_radius")
	for x in range(center.x-radius,center.x+radius+1):
		for y in range(center.y-radius,center.y+radius+1):
			if not residents.has(key_for(ChunkCoord.create(x,y))): return false
	return true

func release(key: String) -> void:
	if cache!=null: cache.release(ChunkCache.key_of(generator.identity(),key))
	var token := 0
	if residents.has(key):
		token = manager_token(key)
		residents.erase(key)
	elif pending.has(key):
		token = pending[key].token
		pending.erase(key)
	elif jobs.has(key):
		token = jobs[key].token
		# The worker only writes its own dictionary: its result is dropped
		# when it arrives (_reap), never waited for in a frame.
		_dropped.append(jobs[key].task)
		jobs.erase(key)
	if token!=0: manager.cancel(key,token)

## Ends the released tasks that are done (every started task is waited for).
func _reap() -> void:
	for index in range(_dropped.size()-1,-1,-1):
		if not WorkerThreadPool.is_task_completed(_dropped[index]): continue
		WorkerThreadPool.wait_for_task_completion(_dropped[index])
		_dropped.remove_at(index)

func manager_token(key: String) -> int:
	return manager.token_for(key)

## Ends the streaming: `closing` (the world leaves) keeps its cached chunks
## for a later visit, a failure drops them.
func abort(reason: String, closing: bool = false) -> void:
	if cache!=null and generator!=null:
		var identity := generator.identity()
		if not closing: cache.drop(identity)
		else:
			for key: String in residents.keys()+pending.keys()+jobs.keys(): cache.release(ChunkCache.key_of(identity,key))
	failed = reason
	for task: int in _dropped: WorkerThreadPool.wait_for_task_completion(task)
	_dropped.clear()
	for key: String in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[key].task)
	for key: String in residents.keys()+pending.keys()+jobs.keys():
		var token := manager_token(key)
		if token!=0: manager.cancel(key,token)
	jobs.clear()
	pending.clear()
	residents.clear()
