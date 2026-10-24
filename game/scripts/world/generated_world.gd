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
## The spawn anchor is known (SpawnSearch): streaming starts round it.
signal spawn_anchor_found
signal chunk_resident(key: String, coord: ChunkCoord)
signal chunk_evicted(key: String)
signal terrain_edited(result: Dictionary)
## An ore vein of this cave was mined (dissolved) by `actor`: `find` is its
## CaveFinds entry (key, ore, units, x, z, ...). Authority-side.
signal find_mined(find: Dictionary, actor: String)
## A4: an accepted structure intent (StructureAuthority result).
signal structures_changed(result: Dictionary)
const SPAWN_CLEARING_METRES := 5.0
## Where terrain_ray starts when it looks for the land's top (m).
const RAY_TOP := 50.0
## True while the loading screen still covers the ready world (A4.95): its
## main-thread jobs keep the loading budget until the reveal.
var behind_loading_screen := false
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
## The space this world is (A4.8 caves): "" the overworld, else the id of
## the rift whose cave `cave` lays out (set before _ready; WorldSpaces).
var space := ""
var cave: CaveLayout
## What the cave holds (finds, light islands, wall and thread spots); null
## in the overworld.
var finds: CaveFinds
## The edits and structures were handed in loaded (WorldSpaces).
var keeps_edits := false
## Out of the scene tree for a while: leaving the tree closes nothing.
var parked := false
var terrain: Dictionary = {}
var status := "LOADING"
var failure := ""
var focus := Vector3.ZERO
var started_usec := 0
var ready_msec := 0.0
var step_peak_ms := 0.0
## Diagnostics: the longest prop planning of one chunk (WorldPropField.place,
## in the physics tick, outside the job budget).
var place_peak_ms := 0.0
var place_peak_parts := {}
## Diagnostics for the measuring tools: the last streaming step (ms) and its
## slowest job [name, ms]; the time (ms) the physics ticks spent on chunks
## becoming resident, and the share of it in the chunk_resident listeners,
## both summed until a reader sets them back.
var last_step_ms := 0.0
var last_step_job: Array = ["",0.0]
var resident_ms := 0.0
var resident_listeners_ms := 0.0
var ready_spawn := Vector3.ZERO
## Nearest open, dry, level ground to the nominal spawn (terrain v2); the
## nominal spawn itself until its search on a worker is done (_settle_anchor).
var spawn_anchor := SPAWN
var spawn_search := SpawnSearch.new()
## What the spawn search found beside the anchor (SpawnSearch.also), by name.
var spawn_found := {}
var props := WorldPropCatalog.shared()
## The chunks' sun shadow casting, by the graphics setting.
var shadows := TerrainShadowField.new(self)
## Props and world finds of the resident chunks (A4.5 split).
var prop_field := WorldPropField.new()
var wind: WindParticles
var cover: GroundCoverField
var edits := TerrainEdits.new()
## A4.8 tunnels: the hollows under the ground, stored next to the edits.
var hollows := TerrainHollows.new()
var authority: TerrainEditAuthority
## The water the edits move (A4.8 water model, computed from the terrain)
## and the ground and liquid queries (WorldGround).
var water: TerrainWater
var ground: WorldGround
## A4 structure layer (pieces, plates, rift cores and plots), its authority
## and presentation; stored next to the terrain edits.
var structures := StructureLayer.new()
var builds: StructureAuthority
## A4.5 undo/redo of the players' own tool actions (session only).
var undo: WorldUndo
var structure_view: StructurePresenter
## The edit re-mesh pipeline (TerrainRebuilds); bound to this world in _ready.
var rebuilds := TerrainRebuilds.new()
## Chunks leaving: out of the tree at once, freed one a frame (ChunkDepartures).
var departures := ChunkDepartures.new()
## The chunk cache (plan item 3a): made in _ready unless given before (a
## cave gets its overworld's, WorldSpaces), so it lives as long as the
## overworld; null while ChunkCache.enabled is off.
var chunk_cache: ChunkCache
## Last edit rebuild: worker ms and submit-to-swap ms (diagnostics/tests).
var last_rebuild_ms: float:
	get: return rebuilds.last_rebuild_ms
var last_edit_latency_ms: float:
	get: return rebuilds.last_edit_latency_ms
## Split of the slowest frame so far: update/collect/jobs ms and slowest job.
var peak_parts := {}
## The waiting main-thread jobs and their frame budget (queue_job).
var jobs := WorldJobs.create(self)
func _ready() -> void:
	rebuilds.world = self
	configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	super._ready()
	started_usec = Time.get_ticks_usec()
	ground = WorldGround.create(self)
	runtime = ChunkRuntimeCoordinator.new(chunk_manager,seed_text)
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	if ChunkCache.enabled:
		if chunk_cache==null: chunk_cache = ChunkCache.new()
		runtime.cache = chunk_cache
	runtime.generator.forced_climate = stage_biome
	runtime.generator.cave = cave
	runtime.generator.cave_id = space
	if not edits_folder.is_empty() and not keeps_edits:
		var loaded := RegionCommit.recover(edits_folder)
		if loaded.ok: loaded = edits.load_folder(edits_folder)
		if loaded.ok: loaded = structures.load_folder(edits_folder)
		if loaded.ok: loaded = hollows.load_folder(edits_folder)
		if not loaded.ok:
			fail(loaded.message)
			return
	edits.revision = maxi(edits.revision,maxi(structures.revision,hollows.revision))
	rebuilds.index_edited_cells()
	runtime.edits = edits
	runtime.hollows = hollows
	prop_field.world = self
	# A cave's rock carries none of the overworld's props.
	if cave==null: runtime.prop_plan = WorldPropPlan.create(runtime.seed,props,runtime.generator)
	authority = TerrainEditAuthority.create(edits,TerrainNaturalField.create(runtime.generator))
	if cave!=null: authority.yield_cap = TerrainEditAuthority.CAVE_YIELD_STEPS
	authority.blocked = prop_field.blocks
	authority.prop_keys = prop_field.keys_on
	authority.prop_info = prop_field.prop_info
	authority.hollows = hollows
	# Hollows and ground are separate files: a pair that does not fit (a save
	# cut short between them) fails closed, nothing is repaired silently.
	var unfit := TerrainHollowOps.mismatch(authority)
	if not unfit.is_empty():
		fail(unfit)
		return
	builds = StructureAuthority.create(structures,authority)
	builds.prop_blocked = prop_field.blocks
	builds.underground = cave!=null
	if cave!=null:
		finds = CaveFinds.create(runtime.seed,cave)
		if finds!=null: builds.natural_lights = func() -> Array[Dictionary]: return finds.lights(edits)
	undo = WorldUndo.create(builds)
	authority.locked = builds.terrain_locked
	authority.guarded = builds.terrain_guarded
	authority.bears = builds.terrain_bears
	authority.ceiling = builds.terrain_ceiling
	water = TerrainWater.create(runtime.generator,authority.natural,edits)
	water.blocked = structures.blocks_ground
	water.blockers = structures.dam_columns
	authority.liquids = water
	water.solve_all()
	runtime.water = water
	structure_view = StructurePresenter.new()
	structure_view.name = "Structures"
	add_child(structure_view)
	structure_view.configure(self)
	wind = WindParticles.new()
	wind.name = "WindParticles"
	wind.configure(self,props)
	add_child(wind)
	cover = GroundCoverField.new()
	cover.name = "GroundCoverField"
	cover.configure(self)
	add_child(cover)
	if cave!=null: _settle_anchor(Vector3(cave.arrival.x,SPAWN.y,cave.arrival.y))
	# A developer start reads its anchor at once (AncientStage.prepare).
	elif is_stage() or not spawn_biome.is_empty(): _settle_anchor(TerrainSpots.near(runtime.generator,SPAWN))
	else: spawn_search.request(runtime.generator)

## Whether the spawn anchor is still searched for (SpawnSearch).
func anchor_pending() -> bool:
	return spawn_search.running()

## Takes the spawn anchor over; from here on the world streams round it.
func _settle_anchor(anchor: Vector3) -> void:
	spawn_anchor = anchor
	if not spawn_biome.is_empty():
		var found: Variant = ground.biome_point(spawn_biome,spawn_anchor)
		if found!=null: spawn_anchor = found
		# The dev search is not part of the measured start time.
		started_usec = Time.get_ticks_usec()
	focus = spawn_anchor
	spawn_anchor_found.emit()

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

## Work still open before the start area shows complete (LocalLoadJob,
## A4.95): edit rebuilds and the cover builds within `metres` of the spawn.
## Chunk admissions further out are streaming, not the start. The waiting
## jobs of the chunks in that reach count too (2026-10-11: their props and
## creatures were placed after the reveal).
func start_area_pending(metres: float) -> int:
	return rebuilds.dirty.size()+rebuilds.running.size()+rebuilds.swapping.size()+prop_field.plans_open()+jobs.within(spawn_anchor,metres)+cover.queued_within(Vector2(spawn_anchor.x,spawn_anchor.z),metres)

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
	departures.step()
	if status=="FAILED_FALLBACK": return
	if spawn_search.running():
		var found := spawn_search.poll()
		if found.is_empty(): return
		spawn_found = found
		_settle_anchor(found[SpawnSearch.ANCHOR])
	var before := Time.get_ticks_usec()
	for key: String in runtime.update(ChunkRuntimeCoordinator.coord_for_position(focus)):
		_detach(key)
	var updated := Time.get_ticks_usec()
	for row: Dictionary in runtime.collect():
		_admit(row)
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	rebuilds.collect()
	rebuilds.launch()
	shadows.collect()
	prop_field.collect()
	var collected := Time.get_ticks_usec()
	var slowest := jobs.run(before)
	var total := (Time.get_ticks_usec()-before)/1000.0
	last_step_ms = total
	last_step_job = slowest
	if total>step_peak_ms:
		step_peak_ms = total
		peak_parts = {"update":(updated-before)/1000.0,"collect":(collected-updated)/1000.0,"job":slowest}

## True when no job and no cover build is waiting (tests).
func jobs_idle() -> bool:
	return jobs.waiting.is_empty() and not cover.has_queued() and prop_field.plans_open()==0

## Queues a job of the chunk `chunk` (WorldJobs.queue). Evicting the chunk
## drops its waiting jobs (_detach).
func queue_job(name: String, chunk: String, job: Callable, first: bool = false) -> void:
	jobs.queue(name,chunk,job,first)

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
		body.set_meta("flows",row.get("flows",{}))
		body.set_meta(TerrainRifts.CLEARINGS_META,row.get("rifts",[]))
		if row.get("props")!=null: body.set_meta(WorldPropPlan.META,row.props)
		add_child(body)
		terrain[key] = body
		shadows.admitted(key)
		# Its structures build once its ground shows: their floors and walls
		# are part of its ground (_settled_chunk).
		if structure_view!=null:
			var at := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
			structure_view.admit(Vector2i(at.x,at.y),key)
		for part in range(TerrainPresenter.FLOOR_PARTS):
			queue_job("floor",key,func() -> void: TerrainPresenter.attach_floor(body,part))
		queue_job("sides",key,func() -> void:
			TerrainPresenter.attach_sides(body)
			body.set_meta("staging",false)
			body.set_meta("attached_frame",Engine.get_physics_frames())
			# Edits (or their water) changed while this chunk was generating:
			# re-mesh it.
			var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
			var now := runtime.windows(coord)
			if now.edits!=body.get_meta("edits") or now.water!=body.get_meta("flows"):
				rebuilds.mark_dirty(key,rebuilds.all_cells(coord))))

func _detach(key: String) -> void:
	# The chunk's waiting jobs go with it, plus what a dropped swap would have
	# cleared: run later they would get a freed body, and a "visual" job would
	# rebuild the gone chunk (then "Stale collision completion").
	jobs.drop(key)
	rebuilds.forget(key)
	prop_field.detach(key)
	cover.forget(key)
	if structure_view!=null: structure_view.evicted(key)
	if not terrain.has(key): return
	var body: StaticBody3D = terrain[key]
	terrain.erase(key)
	departures.leave(self,body)
	chunk_evicted.emit(key)

## The ground at x, z met from the height `from` down (the sky: the land's
## top; a body's head height: the floor it stands over, also in a tunnel).
func terrain_ray(x: float, z: float, actor: RID = RID(), from: float = RAY_TOP) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x,from,z),Vector3(x,MobFooting.RAY_FLOOR,z),1)
	query.exclude = [get_node("BootstrapSurface").get_rid(),actor] if actor.is_valid() else [get_node("BootstrapSurface").get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _physics_process(_delta: float) -> void:
	if status=="FAILED_FALLBACK": return
	var ticked := Time.get_ticks_usec()
	for key: String in runtime.pending.keys():
		if not terrain.has(key): continue
		var body: StaticBody3D = terrain[key]
		if not _settled_chunk(key,body): continue
		if Engine.get_physics_frames()<=int(body.get_meta("attached_frame"))+1: continue
		var coord: ChunkCoord = runtime.pending[key].coord
		var hit := terrain_ray(coord.x*16.0+8.0,coord.y*16.0+8.0)
		if hit.is_empty() or hit.collider!=body:
			fail("Collider not registered for "+key)
			return
		if not runtime.collision_ready(key,int(body.get_meta("token"))):
			fail("Stale collision completion")
			return
		# A cave's chunk gets its finds there, the overworld's its props.
		var planning := Time.get_ticks_usec()
		prop_field.place(body,coord)
		var placing := (Time.get_ticks_usec()-planning)/1000.0
		if placing>place_peak_ms:
			place_peak_ms = placing
			place_peak_parts = prop_field.last_parts
		cover.queue(body,coord)
		cover.queue_neighbours(coord)
		var listening := Time.get_ticks_usec()
		chunk_resident.emit(key,coord)
		resident_listeners_ms += (Time.get_ticks_usec()-listening)/1000.0
	resident_ms += (Time.get_ticks_usec()-ticked)/1000.0
	if status=="LOADING" and runtime.settled():
		status = "COLLISION_READY"
		ready_msec = (Time.get_ticks_usec()-started_usec)/1000.0

## Whether an admitted chunk is built in full and may become resident: its
## terrain's stages done and its structures (floors, walls) swapped in, so
## nothing walks it before its built ground is there.
func _settled_chunk(key: String, body: StaticBody3D) -> bool:
	if body.get_meta("staging",true): return false
	return structure_view==null or not structure_view.building(key)

## Semantic terrain cell (level, kind, dir, biome) under a resident point.
func cell_at(x: float, z: float) -> Dictionary:
	return chunk_cells(x,z).get(Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES)),{})

## The cells of the resident chunk holding x, z (its own plus the ring).
func chunk_cells(x: float, z: float) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	return terrain[key].get_meta("cells",{}) if terrain.has(key) else {}

## Whether a 2 m cell holds an edited column.
func edited_cell(at: Vector2i) -> bool:
	return rebuilds.edited_cells.has(at)

## Ground and liquid queries (WorldGround).
func is_open_ground(x: float, z: float) -> bool:
	return ground.is_open_ground(x,z)

func open_spot_near(x: float, z: float, rings: int = 3) -> Dictionary:
	return ground.open_spot_near(x,z,rings)

func pool_at(x: float, z: float, margin: float = 0.0) -> Dictionary:
	return ground.pool_at(x,z,margin)

## How the ground under `position` is crossed and its water surface (WorldGait).
func gait_at(position: Vector3) -> String:
	return WorldGait.at(self,position)

func water_level_at(position: Vector3) -> float:
	return WorldGait.water_level(self,position)

func lava_at(position: Vector3) -> bool:
	return ground.lava_at(position)

func lava_cell(x: float, z: float) -> bool:
	return ground.lava_cell(x,z)

## Resident ground under a world position (streaming may lag behind sprinting).
func has_ground(position: Vector3) -> bool:
	if status!="READY": return true
	return chunk_manager.can_traverse(ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(position)))

# --- Terrain edits -----------------------------------------------------------

## Validates and applies one edit intent (see TerrainEditAuthority) and
## schedules the re-mesh of every cell it can reach.
func submit_edit(intent: Dictionary) -> Dictionary:
	return _edit(intent,false)

## An edit by the world itself (host code only: a heavy blow's dent;
## TerrainEditAuthority.submit_as_world).
func submit_world_edit(intent: Dictionary) -> Dictionary:
	return _edit(intent,true)

func _edit(intent: Dictionary, by_world: bool) -> Dictionary:
	if authority==null or status!="READY": return {"ok":false,"reason":"not_ready","revision":-1,"changed":[]}
	var result := authority.submit_as_world(intent) if by_world else authority.submit(intent)
	if result.ok:
		for key: String in result.get("removed_props",[]): prop_field.drop(key)
		rebuilds.schedule(result.changed,result.flowed,result.hollowed)
		terrain_edited.emit(result)
		_mined(result.get("removed_props",[]),str(result.get("actor","")))
	return result

## True while the chunk `key` waits for or runs a re-mesh (props an undo
## brings back wait for the new ground).
## Tells who listens which of the removed props were this cave's ore veins.
func _mined(keys: Array, actor: String) -> void:
	if finds==null: return
	for key: Variant in keys:
		var find := finds.by_key(str(key))
		if not find.is_empty(): find_mined.emit(find,actor)

## The finds of this cave that still stand ([] in the overworld).
func finds_left() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return finds.left(edits) if finds!=null else none

func remeshing(key: String) -> bool:
	return rebuilds.remeshing(key)

## True while an edit is still being re-meshed or swapped in.
func edits_settled() -> bool:
	return rebuilds.settled()

## A4.5: validates and applies an undo/redo intent (WorldUndo) and brings
## the terrain, structures and props it touched up to date.
func submit_undo(intent: Dictionary) -> Dictionary:
	if undo==null or status!="READY": return WorldUndo.reject("not_ready")
	var result := undo.submit(intent)
	if not result.ok: return result
	for key: String in result.removed_props: prop_field.drop(key)
	rebuilds.schedule(result.changed,result.flowed,result.hollowed)
	prop_field.queue_regrow(result.regrow)
	_mined(result.removed_props,str(intent.get("actor","")))
	if not (result.chunks as Array).is_empty(): structures_changed.emit({"chunks":result.chunks})
	return result

## Validates and applies one structure intent (StructureAuthority).
func submit_structure(intent: Dictionary) -> Dictionary:
	if builds==null or status!="READY": return StructureAuthority.reject("not_ready")
	var result := builds.submit(intent)
	if result.ok:
		rebuilds.schedule([],result.flowed)
		structures_changed.emit(result)
	return result

## Writes changed edit and structure regions (with every save). {ok, message}
func flush_edits() -> Dictionary:
	if edits_folder.is_empty(): return {"ok":true,"message":""}
	return RegionCommit.save(edits_folder,[edits,structures,hollows])

## Drops unsaved edits and re-reads the saved ones ("load last save").
func reload_edits() -> Dictionary:
	if edits_folder.is_empty():
		edits.chunks.clear()
		edits.revision = 0
		hollows.clear()
	else:
		var loaded := RegionCommit.recover(edits_folder)
		if loaded.ok: loaded = edits.load_folder(edits_folder)
		if loaded.ok: loaded = structures.load_folder(edits_folder)
		if loaded.ok: loaded = hollows.load_folder(edits_folder)
		if loaded.ok and authority!=null:
			var unfit := TerrainHollowOps.mismatch(authority)
			if not unfit.is_empty(): loaded = {"ok":false,"message":unfit}
		if not loaded.ok: return loaded
	if edits_folder.is_empty(): structures.load_folder("")
	if undo!=null: undo.clear()
	edits.revision = maxi(edits.revision,maxi(structures.revision,hollows.revision))
	if structure_view!=null: structure_view.rebuild_all()
	rebuilds.index_edited_cells()
	water.solve_all()
	# A load animates nothing, in a rebuild already under way either.
	rebuilds.clear_water_moves()
	for key: String in terrain:
		rebuilds.mark_dirty(key,rebuilds.all_cells(ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)))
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
	for key: String in rebuilds.running:
		_wait(rebuilds.running[key])
	rebuilds.reset()
	jobs.clear()
	prop_field.shut()
	if cover!=null: cover.clear_queue()
	departures.drain()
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
	if not parked: shut()

## Ends the world's workers and streaming (leaving the tree, or freed parked).
func shut() -> void:
	departures.drain()
	spawn_search.shut()
	for key: String in rebuilds.running:
		_wait(rebuilds.running[key])
	rebuilds.running.clear()
	shadows.shut()
	prop_field.shut()
	if cover!=null: cover.clear_queue()
	if builds!=null: builds.release()
	if runtime!=null and runtime.failed.is_empty(): runtime.abort("World closed",true)
