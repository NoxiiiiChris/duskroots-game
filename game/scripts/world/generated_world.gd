class_name GeneratedWorld
extends WorldRoot
## Streamed generated terrain around a focus point. The inherited bootstrap
## surface stays as the real fallback floor until spawn ground is verified.
##
## Main-thread work (chunk admission in stages, prop placement, edit swaps)
## runs through one job queue with a per-frame time budget, so streaming and
## edits never stall a frame (alpha-plan §3.1: stable 60 fps). Player terrain
## edits go through `submit_edit` (TerrainEditAuthority); affected cells are
## re-meshed on workers and swapped in atomically.

signal fallback_activated
signal chunk_resident(key: String, coord: ChunkCoord)
signal chunk_evicted(key: String)
signal terrain_edited(result: Dictionary)
## A4: an accepted structure intent (StructureAuthority result).
signal structures_changed(result: Dictionary)
const START_DEADLINE_USEC := 10000000
const SPAWN_CLEARING_METRES := 5.0
## biome_point: search rings, open neighbourhood and view line (cells).
const BIOME_SEARCH_CELLS := 250
const BIOME_FINE_RINGS := 24
const BIOME_COARSE_STEP := 4
const BIOME_CLEAR_CELLS := 3
const BIOME_VIEW_CELLS := 10
## Steps the open neighbourhood may rise or fall (terrain v6 swamps have no
## wholly level 7x7 patch).
const BIOME_CLEAR_STEPS := 1
## Wading speed factor on shallow water cells.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Main-thread job budget per frame while playing / while loading.
const FRAME_BUDGET_USEC := 3000
const LOADING_BUDGET_USEC := 12000
## Edit rebuilds running on workers at once.
const MAX_REBUILDS := 4
var runtime: ChunkRuntimeCoordinator
## Canonical decimal world seed (WorldDescriptor.seed); set before _ready.
var seed_text := "1"
## World folder's edit directory; empty: edits are not persisted (test worlds).
var edits_folder := ""
## Developer/test start (App --spawn-biome=<biome>): spawn on the nearest
## open ground of this biome that the camera sees; "" = the normal spawn.
var spawn_biome := ""
## Test stage (App developer_stage, AncientStage; user 2026-09-30): the
## generator makes this climate biome everywhere, streaming stays on the stage
## centre (the spawn anchor) and the player within stage_half_m of it.
var stage_biome := ""
var stage_half_m := 0.0
var terrain: Dictionary = {}
var status := "LOADING"
var failure := ""
var focus := Vector3.ZERO
var started_usec := 0
var ready_msec := 0.0
var step_peak_ms := 0.0
var ready_spawn := Vector3.ZERO
## Nearest open, dry, level ground to the nominal spawn (terrain v2).
var spawn_anchor := SPAWN
var props := WorldPropCatalog.load_default()
## Props and world finds of the resident chunks (A4.5 split).
var prop_field := WorldPropField.new()
var wind: WindParticles
var cover: GroundCoverField
var edits := TerrainEdits.new()
var authority: TerrainEditAuthority
## A4 structure layer (pieces, plates, rift cores and plots), its authority
## and presentation; stored next to the terrain edits.
var structures := StructureLayer.new()
var builds: StructureAuthority
## A4.5 undo/redo of the players' own tool actions (session only).
var undo: WorldUndo
var structure_view: StructurePresenter
## Last edit rebuild: worker ms and submit-to-swap ms (diagnostics/tests).
var last_rebuild_ms := 0.0
var last_edit_latency_ms := 0.0
## Split of the slowest frame so far: update/collect/jobs ms and slowest job.
var peak_parts := {}
## Waiting main-thread jobs in run order: {name, chunk, job} (queue_job).
var _jobs: Array[Dictionary] = []
var _dirty := {}
var _rebuilds := {}
var _edited_cells := {}
var _edit_started := {}
## Chunks whose rebuilt mesh waits in the job queue: their next rebuild must
## start from the swapped-in pieces, so it waits too.
var _swapping := {}
func _ready() -> void:
	configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	super._ready()
	started_usec = Time.get_ticks_usec()
	runtime = ChunkRuntimeCoordinator.new(chunk_manager,seed_text)
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	runtime.generator.forced_climate = stage_biome
	if not edits_folder.is_empty():
		var loaded := edits.load_folder(edits_folder)
		if loaded.ok: loaded = structures.load_folder(edits_folder)
		if not loaded.ok:
			fail(loaded.message)
			return
	edits.revision = maxi(edits.revision,structures.revision)
	_index_edited_cells()
	runtime.edits = edits
	prop_field.world = self
	authority = TerrainEditAuthority.create(edits,TerrainNaturalField.create(runtime.generator))
	authority.blocked = prop_field.blocks
	authority.prop_keys = prop_field.keys_on
	authority.prop_info = prop_field.prop_info
	builds = StructureAuthority.create(structures,authority)
	builds.prop_blocked = prop_field.blocks
	undo = WorldUndo.create(builds)
	authority.locked = builds.terrain_locked
	authority.ceiling = builds.terrain_ceiling
	structure_view = StructurePresenter.new()
	structure_view.name = "Structures"
	add_child(structure_view)
	structure_view.configure(self)
	spawn_anchor = TerrainSpots.near(runtime.generator,SPAWN)
	if not spawn_biome.is_empty():
		var anchor: Variant = biome_point(spawn_biome,spawn_anchor)
		if anchor!=null: spawn_anchor = anchor
		# The dev search is not part of the start's deadline.
		started_usec = Time.get_ticks_usec()
	focus = spawn_anchor
	wind = WindParticles.new()
	wind.name = "WindParticles"
	wind.configure(self,props)
	add_child(wind)
	cover = GroundCoverField.new()
	cover.name = "GroundCoverField"
	cover.configure(self)
	add_child(cover)

func spawn_point() -> Vector3:
	if status=="READY": return ready_spawn
	# While loading, park over the terrain-aware anchor so streaming starts there.
	if status!="FAILED_FALLBACK": return Vector3(spawn_anchor.x,SPAWN.y,spawn_anchor.z)
	return super.spawn_point()

func play_bounds() -> Vector4:
	if status!="READY": return super.play_bounds()
	if is_stage(): return Vector4(spawn_anchor.x-stage_half_m,spawn_anchor.x+stage_half_m,spawn_anchor.z-stage_half_m,spawn_anchor.z+stage_half_m)
	var limit := float(ChunkCoord.LIMIT)
	return Vector4(-limit,limit,-limit,limit)

## Measured start-area progress: chunks with verified collision out of the
## chunks the start area requires (no timed estimates).
func load_progress() -> Dictionary:
	if runtime==null: return {"done":0,"total":1,"status":status}
	var progress := runtime.settle_progress()
	return {"done":progress.x,"total":progress.y,"status":status}

func is_ready_for_play() -> bool:
	return status in ["READY","FAILED_FALLBACK"]

func set_focus(position: Vector3) -> void:
	# A stage streams only the chunks round its centre.
	if not is_stage(): focus = position

func is_stage() -> bool:
	return not stage_biome.is_empty()

## 0 by day .. 1 at night (lights of furniture follow it, A4.5).
var night_factor := 0.0

func set_night_factor(value: float) -> void:
	night_factor = value
	if wind!=null: wind.set_night_factor(value)

func prepare_spawn_for(player: CharacterBody3D) -> void:
	if status=="COLLISION_READY": prepare_spawn(player)

func _process(_delta: float) -> void:
	if status=="FAILED_FALLBACK": return
	if status=="LOADING" and Time.get_ticks_usec()-started_usec>START_DEADLINE_USEC:
		fail("Start deadline exceeded")
		return
	var before := Time.get_ticks_usec()
	for key: String in runtime.update(ChunkRuntimeCoordinator.coord_for_position(focus)):
		_detach(key)
	var updated := Time.get_ticks_usec()
	for row: Dictionary in runtime.collect():
		_admit(row)
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	_collect_rebuilds()
	_launch_rebuilds()
	var collected := Time.get_ticks_usec()
	var slowest := _run_jobs(before)
	var total := (Time.get_ticks_usec()-before)/1000.0
	if total>step_peak_ms:
		step_peak_ms = total
		peak_parts = {"update":(updated-before)/1000.0,"collect":(collected-updated)/1000.0,"job":slowest}

## Runs queued main-thread jobs until the frame budget is spent (at least
## one). Returns the slowest job as [name, ms] for diagnostics.
func _run_jobs(since: int) -> Array:
	var budget := FRAME_BUDGET_USEC if status=="READY" else LOADING_BUDGET_USEC
	var slowest := ["",0.0]
	# Ground cover builds only run once the world is READY (measured
	# 2026-09-29: ~0.4 s of a 3.4 s start, quadrants built twice while the
	# neighbours load) and then only in frames without other jobs (terrain,
	# collision and props settle first); the nearest quadrant comes first.
	var covers := status=="READY"
	while not _jobs.is_empty() or (covers and cover.has_queued()):
		var entry: Dictionary = _jobs.pop_front() if not _jobs.is_empty() else {"name":"cover","job":cover.next_build()}
		var job: Callable = entry.job
		var started := Time.get_ticks_usec()
		job.call()
		var ms := (Time.get_ticks_usec()-started)/1000.0
		if ms>float(slowest[1]): slowest = [entry.name,ms]
		if status=="FAILED_FALLBACK" or Time.get_ticks_usec()-since>=budget: break
	return slowest

## True when no job and no cover build is waiting (tests).
func jobs_idle() -> bool:
	return _jobs.is_empty() and not cover.has_queued()

## Queues a job of the chunk `chunk` (its key); `first` runs it before the
## waiting ones (edit swaps). Evicting the chunk drops its waiting jobs
## (_detach), so a job only ever runs while its chunk is still admitted.
func queue_job(name: String, chunk: String, job: Callable, first: bool = false) -> void:
	_jobs.insert(0 if first else _jobs.size(),{"name":name,"chunk":chunk,"job":job})

## Chunk admission in stages over separate jobs: visual, floor collision
## (one per quadrant), step/cliff collision. Only a fully staged body takes part in
## the collision-ready check.
func _admit(row: Dictionary) -> void:
	var key: String = row.request.chunk_key
	queue_job("visual",key,func() -> void:
		var body := TerrainPresenter.build_visual(row)
		if body==null:
			fail("Terrain border or geometry mismatch")
			return
		body.set_meta("token",row.token)
		body.set_meta("staging",true)
		body.set_meta("edits",row.get("edits",{}))
		add_child(body)
		terrain[key] = body
		for part in range(TerrainPresenter.FLOOR_PARTS):
			queue_job("floor",key,func() -> void: TerrainPresenter.attach_floor(body,part))
		queue_job("sides",key,func() -> void:
			TerrainPresenter.attach_sides(body)
			body.set_meta("staging",false)
			body.set_meta("attached_frame",Engine.get_physics_frames())
			# Edits made while this chunk was generating: re-mesh it.
			var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
			if edits.window(Vector2i(coord.x,coord.y),ChunkRuntimeCoordinator.EDIT_MARGIN)!=body.get_meta("edits"):
				_mark_dirty(key,_all_cells(coord))))

func _detach(key: String) -> void:
	# The chunk's waiting jobs go with it, plus what a dropped swap would have
	# cleared: run later they would get a freed body, and a "visual" job would
	# rebuild the gone chunk (then "Stale collision completion").
	_jobs = _jobs.filter(func(entry: Dictionary) -> bool: return entry.chunk!=key)
	_swapping.erase(key)
	_edit_started.erase(key)
	_dirty.erase(key)
	prop_field.detach(key)
	cover.forget(key)
	if not terrain.has(key): return
	var body: StaticBody3D = terrain[key]
	terrain.erase(key)
	body.queue_free()
	chunk_evicted.emit(key)

func terrain_ray(x: float, z: float, actor: RID = RID()) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x,50,z),Vector3(x,-50,z),1)
	query.exclude = [get_node("BootstrapSurface").get_rid(),actor] if actor.is_valid() else [get_node("BootstrapSurface").get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _physics_process(_delta: float) -> void:
	if status=="FAILED_FALLBACK": return
	for key: String in runtime.pending.keys():
		if not terrain.has(key): continue
		var body: StaticBody3D = terrain[key]
		if body.get_meta("staging",true): continue
		if Engine.get_physics_frames()<=int(body.get_meta("attached_frame"))+1: continue
		var coord: ChunkCoord = runtime.pending[key].coord
		var hit := terrain_ray(coord.x*16.0+8.0,coord.y*16.0+8.0)
		if hit.is_empty() or hit.collider!=body:
			fail("Collider not registered for "+key)
			return
		if not runtime.collision_ready(key,int(body.get_meta("token"))):
			fail("Stale collision completion")
			return
		prop_field.place(body,coord)
		cover.queue(body,coord)
		cover.queue_neighbours(coord)
		chunk_resident.emit(key,coord)
	if status=="LOADING" and runtime.settled():
		status = "COLLISION_READY"
		ready_msec = (Time.get_ticks_usec()-started_usec)/1000.0

## Semantic terrain cell (level, kind, dir, biome) under a resident point.
func cell_at(x: float, z: float) -> Dictionary:
	return _chunk_cells(x,z).get(Vector2i(floori(x/2.0),floori(z/2.0)),{})

func _chunk_cells(x: float, z: float) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	return terrain[key].get_meta("cells",{}) if terrain.has(key) else {}

## Nearest cell of `biome` (ring search from `around`: every ring up to
## BIOME_FINE_RINGS, then every BIOME_COARSE_STEP-th, BIOME_SEARCH_CELLS
## rings) whose BIOME_CLEAR_CELLS neighbourhood is the same biome's ground on
## one level and that no higher ground hides from the camera
## (BIOME_VIEW_CELLS toward the screen's bottom): its centre, or null (also
## for a biome the generator does not make). Cheap tests first: the cached
## climate and level, the full cell only for a candidate.
func biome_point(biome: String, around: Vector3) -> Variant:
	if not biome in TerracedWorldGenerator.BIOMES: return null
	var field := TerracedWorldGenerator.Field.new(runtime.generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
	var ring := 0
	while ring<BIOME_SEARCH_CELLS:
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if field.climate(at.x,at.y)!=biome: continue
				if _biome_spot(field,at,biome,toward): return Vector3((at.x+0.5)*cell_metres,float(field.level(at.x,at.y))*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*cell_metres)
		ring += 1 if ring<BIOME_FINE_RINGS else BIOME_COARSE_STEP
	return null

func _biome_spot(field: TerracedWorldGenerator.Field, at: Vector2i, biome: String, toward: Vector3) -> bool:
	var level := field.level(at.x,at.y)
	for j in range(-BIOME_CLEAR_CELLS,BIOME_CLEAR_CELLS+1):
		for i in range(-BIOME_CLEAR_CELLS,BIOME_CLEAR_CELLS+1):
			if field.climate(at.x+i,at.y+j)!=biome or absi(field.level(at.x+i,at.y+j)-level)>BIOME_CLEAR_STEPS: return false
	for k in range(1,BIOME_VIEW_CELLS+1):
		if field.level(at.x+roundi(toward.x*k),at.y+roundi(toward.z*k))>level: return false
	var info := field.cell(at.x,at.y)
	return info.kind=="ground" and str(info.biome)==biome

## Dry, flat, unedited ground away from cliff edges and water (props, mob spawns).
func is_open_ground(x: float, z: float) -> bool:
	var cells := _chunk_cells(x,z)
	var at := Vector2i(floori(x/2.0),floori(z/2.0))
	var cell: Dictionary = cells.get(at,{})
	# Stream beds (water or lava) are no open ground either.
	if cell.is_empty() or cell.kind!="ground" or cell.biome=="beach" or cell.has("stream"): return false
	if _edited_cells.has(at): return false
	if not pool_at(x,z,0.4).is_empty(): return false
	for step: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
		var other: Dictionary = cells.get(at+step,{})
		if other.is_empty() or other.kind!="ground" or other.level!=cell.level: return false
	return true

## Nearest open cell centre to (x, z) within `rings` cells, in the same
## resident chunk data; empty when none (deterministic ring order).
func open_spot_near(x: float, z: float, rings: int = 3) -> Dictionary:
	var cx := floori(x/2.0)
	var cz := floori(z/2.0)
	if is_open_ground(x,z): return {"x":x,"z":z}
	for ring in range(1,rings+1):
		for dz in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dz))!=ring: continue
				var px := (cx+dx)*2.0+1.0
				var pz := (cz+dz)*2.0+1.0
				if is_open_ground(px,pz): return {"x":px,"z":pz}
	return {}

## Pond or puddle whose rounded outline (plus margin, in metres) covers x, z.
func pool_at(x: float, z: float, margin: float = 0.0) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	if not terrain.has(key): return {}
	for pool: Dictionary in terrain[key].get_meta("pools",[]):
		if TerrainPools.distance(pool,x,z)*float(pool.radius)<margin: return pool
	return {}

func speed_scale_at(position: Vector3) -> float:
	var column := TerrainEdits.column_at(position.x,position.z)
	if edits.has_column(column):
		# Edited ground: flooded columns wade like a shallow shore.
		var value := edits.column(column)
		return SHALLOW_SPEED if value.z!=TerrainEdits.NO_WATER and value.z>value.x else 1.0
	# A stream at lake level holds the lake's water but wades like a stream
	# (it never slowed; Field.holds_lake).
	var cell := cell_at(position.x,position.z)
	if cell.get("kind","")=="water_shallow" and not (cell.has("stream") and str(cell.get("biome",""))!="water"): return SHALLOW_SPEED
	# Wading through lava or a pond slows a little less than a lake shore.
	if TerrainAsh.live_lava(self,cell): return POND_SPEED
	return POND_SPEED if pool_at(position.x,position.z).get("kind","")=="pond" else 1.0

## Inside lava (fragment mobs, TerrainAsh.burns).
func lava_at(position: Vector3) -> bool:
	return TerrainAsh.burns(self,cell_at(position.x,position.z),position.y)

## Lava ground at x, z at any height (creatures that burn keep out of it).
func lava_cell(x: float, z: float) -> bool:
	return TerrainAsh.live_lava(self,cell_at(x,z))

## Resident ground under a world position (streaming may lag behind sprinting).
func has_ground(position: Vector3) -> bool:
	if status!="READY": return true
	return chunk_manager.can_traverse(ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(position)))

# --- Terrain edits -----------------------------------------------------------

## Validates and applies one edit intent (see TerrainEditAuthority) and
## schedules the re-mesh of every cell it can reach.
func submit_edit(intent: Dictionary) -> Dictionary:
	if authority==null or status!="READY": return {"ok":false,"reason":"not_ready","revision":-1,"changed":[],"flooded":0}
	var result := authority.submit(intent)
	if result.ok:
		for key: String in result.get("removed_props",[]): prop_field.drop(key)
		_schedule(result.changed)
		terrain_edited.emit(result)
	return result

func _schedule(changed: Array) -> void:
	var now := Time.get_ticks_usec()
	for at: Vector2i in TerrainContourMesher.reach_cells(changed):
		var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(floori(at.x/8.0),floori(at.y/8.0)))
		# Chunks not resident yet get the edits when they generate.
		if not terrain.has(key): continue
		_mark_dirty(key,{at:true})
		if not _edit_started.has(key): _edit_started[key] = now
	for column: Vector2i in changed:
		_edited_cells[Vector2i(floori(column.x/4.0),floori(column.y/4.0))] = true

func _mark_dirty(key: String, cells: Dictionary) -> void:
	if not _dirty.has(key): _dirty[key] = {}
	_dirty[key].merge(cells)

func _all_cells(coord: ChunkCoord) -> Dictionary:
	var result := {}
	for y in range(8):
		for x in range(8): result[Vector2i(coord.x*8+x,coord.y*8+y)] = true
	return result

func _launch_rebuilds() -> void:
	for key: String in _dirty.keys():
		if _rebuilds.size()>=MAX_REBUILDS: return
		if _rebuilds.has(key) or _swapping.has(key) or not terrain.has(key): continue
		var body: StaticBody3D = terrain[key]
		if body.get_meta("staging",true): continue
		var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
		var window := edits.window(Vector2i(coord.x,coord.y),ChunkRuntimeCoordinator.EDIT_MARGIN)
		var previous: Dictionary = (body.get_meta("mesh_data") as Dictionary).get("pieces",{})
		var only: Array = _dirty[key].keys()
		var ring: Dictionary = (body.get_meta("mesh_data") as Dictionary).get("ring",{})
		_dirty.erase(key)
		if previous.is_empty() or ring.is_empty():
			# Without cached pieces or ring the whole chunk is rebuilt at once.
			var out := {}
			var task := WorkerThreadPool.add_task(ChunkRuntimeCoordinator.rebuild.bind(runtime.generator,coord,window,[],previous,out))
			_rebuilds[key] = {"task":task,"group":false,"out":out,"body":body,"window":window,"only":[],"started":Time.get_ticks_usec()}
			continue
		# One worker job per dirty cell, spread over every core.
		var into := []
		for i in range(only.size()): into.append({})
		var group := WorkerThreadPool.add_group_task(ChunkRuntimeCoordinator.rebuild_cell.bind(ring,coord,runtime.generator.edge_seed(),window,only,into),only.size())
		_rebuilds[key] = {"task":group,"group":true,"into":into,"previous":previous,"ring":ring,"body":body,"window":window,"only":only,"started":Time.get_ticks_usec()}

func _collect_rebuilds() -> void:
	for key: String in _rebuilds.keys():
		var job: Dictionary = _rebuilds[key]
		if job.group:
			if not WorkerThreadPool.is_group_task_completed(job.task): continue
			WorkerThreadPool.wait_for_group_task_completion(job.task)
		else:
			if not WorkerThreadPool.is_task_completed(job.task): continue
			WorkerThreadPool.wait_for_task_completion(job.task)
		_rebuilds.erase(key)
		# The chunk was evicted while its worker ran (its body may be freed).
		if not is_instance_valid(job.body) or terrain.get(key)!=job.body: continue
		var body: StaticBody3D = job.body
		last_rebuild_ms = (Time.get_ticks_usec()-int(job.started))/1000.0
		if job.group:
			var pieces: Dictionary = (job.previous as Dictionary).duplicate()
			for index in range((job.only as Array).size()): pieces[job.only[index]] = job.into[index]
			var merged := TerrainContourMesher.merge(pieces)
			merged["pieces"] = pieces
			merged["ring"] = job.ring
			job["out"] = {"mesh":merged}
		_swapping[key] = true
		queue_job("swap",key,func() -> void:
			_swapping.erase(key)
			TerrainPresenter.swap(body,job.out.mesh,job.window,job.only)
			body.set_meta("edits",job.window)
			prop_field.hide_cover(body)
			if not _dirty.has(key) and not _rebuilds.has(key): prop_field.regrow(key,body)
			cover.queue(body,ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD))
			if _edit_started.has(key):
				last_edit_latency_ms = (Time.get_ticks_usec()-int(_edit_started[key]))/1000.0
				_edit_started.erase(key),true)

func _index_edited_cells() -> void:
	_edited_cells.clear()
	for owner: Vector2i in edits.chunks:
		for local: Vector2i in edits.chunks[owner].columns:
			var column: Vector2i = owner*TerrainEdits.CHUNK_COLUMNS+local
			_edited_cells[Vector2i(floori(column.x/4.0),floori(column.y/4.0))] = true

## True while the chunk `key` waits for or runs a re-mesh (props an undo
## brings back wait for the new ground).
func remeshing(key: String) -> bool:
	return _dirty.has(key) or _rebuilds.has(key) or _swapping.has(key)

## True while an edit is still being re-meshed or swapped in.
func edits_settled() -> bool:
	return _dirty.is_empty() and _rebuilds.is_empty() and _swapping.is_empty() and _edit_started.is_empty()

## A4.5: validates and applies an undo/redo intent (WorldUndo) and brings
## the terrain, structures and props it touched up to date.
func submit_undo(intent: Dictionary) -> Dictionary:
	if undo==null or status!="READY": return WorldUndo.reject("not_ready")
	var result := undo.submit(intent)
	if not result.ok: return result
	for key: String in result.removed_props: prop_field.drop(key)
	_schedule(result.changed)
	prop_field.queue_regrow(result.regrow)
	if not (result.chunks as Array).is_empty(): structures_changed.emit({"chunks":result.chunks})
	return result

## Validates and applies one structure intent (StructureAuthority).
func submit_structure(intent: Dictionary) -> Dictionary:
	if builds==null or status!="READY": return StructureAuthority.reject("not_ready")
	var result := builds.submit(intent)
	if result.ok: structures_changed.emit(result)
	return result

## Writes changed edit and structure regions (with every save). {ok, message}
func flush_edits() -> Dictionary:
	if edits_folder.is_empty(): return {"ok":true,"message":""}
	var result := edits.flush(edits_folder)
	return structures.flush(edits_folder) if result.ok else result

## Drops unsaved edits and re-reads the saved ones ("load last save").
func reload_edits() -> Dictionary:
	if edits_folder.is_empty():
		edits.chunks.clear()
		edits.revision = 0
	else:
		var loaded := edits.load_folder(edits_folder)
		if loaded.ok: loaded = structures.load_folder(edits_folder)
		if not loaded.ok: return loaded
	if edits_folder.is_empty(): structures.load_folder("")
	if undo!=null: undo.clear()
	edits.revision = maxi(edits.revision,structures.revision)
	if structure_view!=null: structure_view.rebuild_all()
	_index_edited_cells()
	for key: String in terrain:
		_mark_dirty(key,_all_cells(ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)))
	return {"ok":true,"message":""}

func prepare_spawn(player: CharacterBody3D) -> bool:
	if status!="COLLISION_READY": return false
	var hit := terrain_ray(focus.x,focus.z,player.get_rid())
	if hit.is_empty() or not hit.collider.has_meta("chunk_key") or not chunk_manager.can_traverse(hit.collider.get_meta("chunk_key")):
		fail("No admitted spawn ground")
		return false
	if hit.normal.dot(Vector3.UP)<cos(player.floor_max_angle):
		fail("Spawn ground exceeds player floor angle")
		return false
	ready_spawn = hit.position+Vector3(0,0.1,0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY,ready_spawn+Vector3(0,0.8,0))
	query.margin = 0.02
	query.collision_mask = 1
	query.exclude = [player.get_rid(),get_node("BootstrapSurface").get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		fail("Spawn capsule is obstructed")
		return false
	# All real terrain colliders are registered before removing fallback collision.
	var floor_body: StaticBody3D = get_node("BootstrapSurface")
	floor_body.collision_layer = 0
	floor_body.collision_mask = 0
	floor_body.hide()
	status = "READY"
	return true

func fail(reason: String) -> void:
	push_warning("Generated world fell back to bootstrap surface: "+reason)
	failure = reason
	status = "FAILED_FALLBACK"
	if runtime!=null and runtime.failed.is_empty(): runtime.abort(reason)
	for key: String in _rebuilds:
		_wait(_rebuilds[key])
	_rebuilds.clear()
	_dirty.clear()
	_swapping.clear()
	_edit_started.clear()
	_jobs.clear()
	cover.clear_queue()
	for body: StaticBody3D in terrain.values():
		body.collision_layer = 0
		body.collision_mask = 0
		body.hide()
		body.queue_free()
	terrain.clear()
	var floor_body: StaticBody3D = get_node("BootstrapSurface")
	floor_body.collision_layer = 1
	floor_body.collision_mask = 1
	floor_body.show()
	fallback_activated.emit()

## Waits for a rebuild job: per-cell jobs are group tasks.
static func _wait(job: Dictionary) -> void:
	if job.group: WorkerThreadPool.wait_for_group_task_completion(job.task)
	else: WorkerThreadPool.wait_for_task_completion(job.task)

func _exit_tree() -> void:
	for key: String in _rebuilds:
		_wait(_rebuilds[key])
	_rebuilds.clear()
	if runtime!=null and runtime.failed.is_empty(): runtime.abort("World closed")
