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
## Wading speed factor on shallow water cells.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Main-thread job budget per frame while playing / while loading.
const FRAME_BUDGET_USEC := 3000
const LOADING_BUDGET_USEC := 12000
## Edit rebuilds running on workers at once.
const MAX_REBUILDS := 4
## Props narrower than this still block edits under their foot.
const MIN_PROP_RADIUS := 0.25
## Extra glades kept free of props (e.g. the starter Moosling): [position, radius].
var prop_clearings: Array = []

var runtime: ChunkRuntimeCoordinator
## Canonical decimal world seed (WorldDescriptor.seed); set before _ready.
var seed_text := "1"
## World folder's edit directory; empty: edits are not persisted (test worlds).
var edits_folder := ""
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
var wind: WindParticles
var cover: GroundCoverField
var edits := TerrainEdits.new()
var authority: TerrainEditAuthority
## A4 structure layer (pieces, plates, rift cores and plots), its authority
## and presentation; stored next to the terrain edits.
var structures := StructureLayer.new()
var builds: StructureAuthority
var structure_view: StructurePresenter
## Last edit rebuild: worker ms and submit-to-swap ms (diagnostics/tests).
var last_rebuild_ms := 0.0
var last_edit_latency_ms := 0.0
## Split of the slowest frame so far: update/collect/jobs ms and slowest job.
var peak_parts := {}
var _job_names: Array[String] = []
var _jobs: Array[Callable] = []
## Ground cover builds waiting for a frame without other jobs, per chunk
## quadrant ("key|quadrant" -> [body, origin, quadrant]): below terrain,
## collision and props (the start area settles first), and merged (a
## quadrant queued again before it is built is built once).
var _cover_queue := {}
var _dirty := {}
var _rebuilds := {}
var _edited_cells := {}
var _prop_columns := {}
var _chunk_props := {}
## Dissolvable props and rift remnants (A3): key -> {key, node, prop, chunk,
## columns, remnant}; column -> keys standing on it; chunk key -> keys.
var _props_by_key := {}
var _column_keys := {}
var _chunk_keys := {}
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
	if not edits_folder.is_empty():
		var loaded := edits.load_folder(edits_folder)
		if loaded.ok: loaded = structures.load_folder(edits_folder)
		if not loaded.ok:
			fail(loaded.message)
			return
	edits.revision = maxi(edits.revision,structures.revision)
	_index_edited_cells()
	runtime.edits = edits
	authority = TerrainEditAuthority.create(edits,TerrainNaturalField.create(runtime.generator))
	authority.blocked = _prop_blocks
	authority.prop_keys = func(column: Vector2i) -> Array: return _column_keys.get(column,[])
	authority.prop_info = prop_info
	builds = StructureAuthority.create(structures,authority)
	builds.prop_blocked = _prop_blocks
	authority.locked = builds.terrain_locked
	authority.ceiling = builds.terrain_ceiling
	structure_view = StructurePresenter.new()
	structure_view.name = "Structures"
	add_child(structure_view)
	structure_view.configure(self)
	spawn_anchor = runtime.generator.open_point_near(SPAWN)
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
	focus = position

func set_night_factor(value: float) -> void:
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
	while not _jobs.is_empty() or not _cover_queue.is_empty():
		var job: Callable
		var name := "cover"
		if not _jobs.is_empty():
			job = _jobs.pop_front()
			name = _job_names.pop_front()
		else:
			var id: String = _cover_queue.keys()[0]
			job = _cover_job.bindv(_cover_queue[id])
			_cover_queue.erase(id)
		var started := Time.get_ticks_usec()
		job.call()
		var ms := (Time.get_ticks_usec()-started)/1000.0
		if ms>float(slowest[1]): slowest = [name,ms]
		if status=="FAILED_FALLBACK" or Time.get_ticks_usec()-since>=budget: break
	return slowest

## True when no job and no cover build is waiting (tests).
func jobs_idle() -> bool:
	return _jobs.is_empty() and _cover_queue.is_empty()

func _queue(name: String, job: Callable, first: bool = false) -> void:
	if first:
		_jobs.push_front(job)
		_job_names.push_front(name)
	else:
		_jobs.append(job)
		_job_names.append(name)

## Chunk admission in stages over separate jobs: visual, floor collision
## (one per quadrant), step/cliff collision. Only a fully staged body takes part in
## the collision-ready check.
func _admit(row: Dictionary) -> void:
	var key: String = row.request.chunk_key
	_queue("visual",func() -> void:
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
			_queue("floor",func() -> void:
				if terrain.get(key)==body: TerrainPresenter.attach_floor(body,part))
		_queue("sides",func() -> void:
			if terrain.get(key)!=body: return
			TerrainPresenter.attach_sides(body)
			body.set_meta("staging",false)
			body.set_meta("attached_frame",Engine.get_physics_frames())
			# Edits made while this chunk was generating: re-mesh it.
			var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
			if edits.window(Vector2i(coord.x,coord.y),ChunkRuntimeCoordinator.EDIT_MARGIN)!=body.get_meta("edits"):
				_mark_dirty(key,_all_cells(coord))))

func _detach(key: String) -> void:
	_dirty.erase(key)
	for column: Vector2i in _chunk_props.get(key,[]):
		var count: int = _prop_columns.get(column,0)-1
		if count<=0: _prop_columns.erase(column)
		else: _prop_columns[column] = count
	_chunk_props.erase(key)
	for prop_key: String in _chunk_keys.get(key,[]): _forget_prop(prop_key)
	_chunk_keys.erase(key)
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
		_place_props(body,coord)
		_queue_cover(body,coord)
		_queue_neighbour_cover(coord)
		chunk_resident.emit(key,coord)
	if status=="LOADING" and runtime.settled():
		status = "COLLISION_READY"
		ready_msec = (Time.get_ticks_usec()-started_usec)/1000.0

## Props go through the job queue one by one (ray + node per prop).
func _place_props(body: StaticBody3D, coord: ChunkCoord) -> void:
	var key: String = body.get_meta("chunk_key")
	_chunk_props[key] = []
	_chunk_keys[key] = []
	var chunk := Vector2i(coord.x,coord.y)
	for candidate: Dictionary in WorldPropScatter.candidates(runtime.seed,props,coord,spawn_anchor,SPAWN_CLEARING_METRES,_prop_biome,_spacing_biome):
		_queue("prop",func() -> void:
			if terrain.get(key)!=body: return
			# Dissolved props never regrow (A3).
			if edits.is_removed(chunk,str(candidate.key)): return
			if _in_clearing(candidate.x,candidate.z) or not is_open_ground(candidate.x,candidate.z): return
			var hit := terrain_ray(candidate.x,candidate.z)
			if hit.is_empty() or hit.collider!=body: return
			# Children of the chunk body, so eviction frees them with their ground.
			var prop := WorldPropScatter.build(candidate,hit.position.y)
			var leaves := TreeLeafEmitter.create(candidate.prop,props,str(cell_at(candidate.x,candidate.z).get("biome","")),candidate.x,candidate.z)
			if leaves!=null: prop.add_child(leaves)
			body.add_child(prop)
			var claimed := _claim_prop_columns(key,candidate)
			if not MaterialRegistry.prop_yield(candidate.prop).is_empty():
				if claimed.is_empty(): claimed.append(TerrainEdits.column_at(candidate.x,candidate.z))
				_register_prop(key,{"key":str(candidate.key),"node":prop,"prop":candidate.prop,"chunk":chunk,"columns":claimed,"remnant":{}}))
	var remnant := WorldRemnants.candidate(runtime.seed,coord)
	if not remnant.is_empty() and not edits.is_removed(chunk,remnant.key):
		_queue("remnant",func() -> void:
			if terrain.get(key)!=body: return
			if _in_clearing(remnant.x,remnant.z) or not is_open_ground(remnant.x,remnant.z): return
			var hit := terrain_ray(remnant.x,remnant.z)
			if hit.is_empty() or hit.collider!=body: return
			remnant["ancient"] = WorldRemnants.ancient_for(str(cell_at(remnant.x,remnant.z).get("biome","")))
			var node := RiftFx.make_remnant(remnant.kind,int(remnant.seed),str(AncientRegistry.data(remnant.ancient).get("force","")))
			node.position = hit.position-body.global_position
			node.set_meta("remnant_key",remnant.key)
			body.add_child(node)
			_register_prop(key,{"key":remnant.key,"node":node,"prop":{},"chunk":chunk,
				"columns":[TerrainEdits.column_at(remnant.x,remnant.z)],"remnant":remnant}))
	# Ancient trace sites: only once their pipeline art is in the catalogue.
	var trace := WorldRemnants.trace_candidate(runtime.seed,coord,_spacing_biome)
	if not trace.is_empty() and not props.by_id(trace.prop_id).is_empty() and not edits.is_removed(chunk,trace.key):
		_queue("trace",func() -> void:
			if terrain.get(key)!=body: return
			if _in_clearing(trace.x,trace.z) or not is_open_ground(trace.x,trace.z): return
			var hit := terrain_ray(trace.x,trace.z)
			if hit.is_empty() or hit.collider!=body: return
			var prop: Dictionary = props.by_id(trace.prop_id)
			var node := WorldPropScatter.build({"prop":prop,"x":trace.x,"z":trace.z,"flip":false,"key":trace.key,
				"biome":str(cell_at(trace.x,trace.z).get("biome",""))},hit.position.y)
			var sprite_height: float = float(prop.pixel_size)*float((prop.texture as Texture2D).get_height())
			AncientTrace.attach(node,str(trace.ancient),sprite_height)
			body.add_child(node))

## Standing ground cover (GroundCover), one build per chunk quadrant after
## the props (tufts skip the ground under solid props), in _cover_queue.
## Rebuilt after an edit: each quadrant's new cover replaces the old one in
## the same job, so the grass never blinks out (user 2026-09-28: no visible
## reloading).
func _queue_cover(body: StaticBody3D, coord: ChunkCoord, quadrants: Array = [0,1,2,3]) -> void:
	var key: String = body.get_meta("chunk_key")
	var half := 8.0
	for quadrant: int in quadrants:
		var origin := Vector2(coord.x*16.0+(quadrant%2)*half,coord.y*16.0+(quadrant/2)*half)
		_cover_queue["%s|%d" % [key,quadrant]] = [body,origin,quadrant]

func _cover_job(body: StaticBody3D, origin: Vector2, quadrant: int) -> void:
	if not is_instance_valid(body) or terrain.get(str(body.get_meta("chunk_key")))!=body: return
	var node := GroundCover.build(self,body,origin,8.0)
	var old := body.get_node_or_null(GroundCover.NAME+str(quadrant))
	if old!=null:
		body.remove_child(old)
		old.queue_free()
	if node!=null:
		node.name = GroundCover.NAME+str(quadrant)
		body.add_child(node)

## A chunk's new props shape the cover next door too (stands cross chunk
## borders): the resident neighbours' quadrants along the shared border are
## rebuilt after this chunk's props.
func _queue_neighbour_cover(coord: ChunkCoord) -> void:
	for dy in range(-1,2):
		for dx in range(-1,2):
			if dx==0 and dy==0: continue
			var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(coord.x+dx,coord.y+dy))
			if not terrain.has(key): continue
			var body: StaticBody3D = terrain[key]
			if body.get_meta("staging",true): continue
			# Quadrant (qx, qy) of the neighbour borders this chunk when it
			# lies on the side facing it.
			var quadrants: Array = []
			for quadrant in range(4):
				var qx := quadrant%2
				var qy := quadrant/2
				if (dx==0 or qx==(0 if dx>0 else 1)) and (dy==0 or qy==(0 if dy>0 else 1)): quadrants.append(quadrant)
			_queue_cover(body,ChunkCoord.create(coord.x+dx,coord.y+dy),quadrants)

## Solid props block edits on the columns under their foot (returned).
func _claim_prop_columns(key: String, candidate: Dictionary) -> Array:
	var claimed := []
	var prop: Dictionary = candidate.prop
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	var radius := maxf(float(prop.get("collision_radius",0.0)),footprint.length()*0.5)
	if radius<=0.0: return claimed
	radius = maxf(radius,MIN_PROP_RADIUS)
	var centre := Vector2(candidate.x,candidate.z)
	var low := TerrainEdits.column_at(centre.x-radius,centre.y-radius)
	var high := TerrainEdits.column_at(centre.x+radius,centre.y+radius)
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var corner := Vector2(x,y)*TerrainEdits.COLUMN_METRES
			var nearest := Vector2(clampf(centre.x,corner.x,corner.x+TerrainEdits.COLUMN_METRES),clampf(centre.y,corner.y,corner.y+TerrainEdits.COLUMN_METRES))
			if nearest.distance_to(centre)>=radius: continue
			var column := Vector2i(x,y)
			_prop_columns[column] = int(_prop_columns.get(column,0))+1
			_chunk_props[key].append(column)
			claimed.append(column)
	return claimed

func _register_prop(chunk_key: String, entry: Dictionary) -> void:
	_props_by_key[entry.key] = entry
	_chunk_keys[chunk_key].append(entry.key)
	for column: Vector2i in entry.columns:
		if not _column_keys.has(column): _column_keys[column] = []
		_column_keys[column].append(entry.key)

func _forget_prop(key: String) -> void:
	var entry: Dictionary = _props_by_key.get(key,{})
	if entry.is_empty(): return
	_props_by_key.erase(key)
	for column: Vector2i in entry.columns:
		var keys: Array = _column_keys.get(column,[])
		keys.erase(key)
		if keys.is_empty(): _column_keys.erase(column)

## A dissolved prop/remnant leaves the world: node, blocked columns, index.
func _drop_prop(key: String) -> void:
	var entry: Dictionary = _props_by_key.get(key,{})
	if entry.is_empty(): return
	_forget_prop(key)
	var node: Node = entry.node
	if is_instance_valid(node):
		var owner_key: String = node.get_parent().get_meta("chunk_key","") if node.get_parent()!=null else ""
		var claimed: Array = _chunk_props.get(owner_key,[])
		if not entry.prop.is_empty():
			for column: Vector2i in entry.columns:
				if not claimed.has(column): continue
				claimed.erase(column)
				var count: int = _prop_columns.get(column,0)-1
				if count<=0: _prop_columns.erase(column)
				else: _prop_columns[column] = count
		node.queue_free()
	var chunk_key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(entry.chunk.x,entry.chunk.y))
	(_chunk_keys.get(chunk_key,[]) as Array).erase(key)

## Keys of dissolvable props/remnants standing on any of `columns` (A3).
func props_on(columns: Array) -> Array[String]:
	var result: Array[String] = []
	for column: Variant in columns:
		for key: String in _column_keys.get(column,[]):
			if not key in result: result.append(key)
	return result

## Authority view of a dissolvable prop or remnant (TerrainEditAuthority.prop_info).
func prop_info(key: String) -> Dictionary:
	var entry: Dictionary = _props_by_key.get(key,{})
	if entry.is_empty() or not is_instance_valid(entry.node) or edits.is_removed(entry.chunk,key): return {}
	var node: Node3D = entry.node
	return {"key":key,"chunk":entry.chunk,"position":node.global_position,"columns":entry.columns,
		"yield":MaterialRegistry.prop_yield(entry.prop),"find":entry.remnant}

func _prop_blocks(column: Vector2i) -> bool:
	return _prop_columns.has(column)

## Biome for prop scatter; empty (skip) where props must not stand.
func _prop_biome(x: float, z: float) -> String:
	return str(cell_at(x,z).get("biome","")) if is_open_ground(x,z) else ""

## Biome from the deterministic terrain field alone (no chunk residency), so
## prop spacing against neighbouring chunks never depends on load order.
var _spacing_field: TerracedWorldGenerator.Field
func _spacing_biome(x: float, z: float) -> String:
	# One cached field (noise setup is costly); dropped when its memo grows large.
	if _spacing_field==null or _spacing_field.heights.size()>60000:
		_spacing_field = TerracedWorldGenerator.Field.new(runtime.generator)
	var cell: Dictionary = _spacing_field.cell(floori(x/2.0),floori(z/2.0))
	return str(cell.get("biome","")) if cell.get("kind","")=="ground" and cell.get("biome","")!="beach" else ""

func _in_clearing(x: float, z: float) -> bool:
	for clearing: Array in prop_clearings:
		if Vector2(x-clearing[0].x,z-clearing[0].z).length()<float(clearing[1]): return true
	return false

## Semantic terrain cell (level, kind, dir, biome) under a resident point.
func cell_at(x: float, z: float) -> Dictionary:
	return _chunk_cells(x,z).get(Vector2i(floori(x/2.0),floori(z/2.0)),{})

func _chunk_cells(x: float, z: float) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	return terrain[key].get_meta("cells",{}) if terrain.has(key) else {}

## Dry, flat, unedited ground away from cliff edges and water (props, mob spawns).
func is_open_ground(x: float, z: float) -> bool:
	var cells := _chunk_cells(x,z)
	var at := Vector2i(floori(x/2.0),floori(z/2.0))
	var cell: Dictionary = cells.get(at,{})
	if cell.is_empty() or cell.kind!="ground" or cell.biome=="beach": return false
	if _edited_cells.has(at): return false
	if not _pool_at(x,z,0.4).is_empty(): return false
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
func _pool_at(x: float, z: float, margin: float = 0.0) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	if not terrain.has(key): return {}
	for pool: Dictionary in terrain[key].get_meta("pools",[]):
		if TerracedWorldGenerator.pool_distance(pool,x,z)*float(pool.radius)<margin: return pool
	return {}

func speed_scale_at(position: Vector3) -> float:
	var column := TerrainEdits.column_at(position.x,position.z)
	if edits.has_column(column):
		# Edited ground: flooded columns wade like a shallow shore.
		var value := edits.column(column)
		return SHALLOW_SPEED if value.z!=TerrainEdits.NO_WATER and value.z>value.x else 1.0
	if cell_at(position.x,position.z).get("kind","")=="water_shallow": return SHALLOW_SPEED
	# Wading through a pond slows a little less than a lake shore.
	return POND_SPEED if _pool_at(position.x,position.z).get("kind","")=="pond" else 1.0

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
		for key: String in result.get("removed_props",[]): _drop_prop(key)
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
		var body: StaticBody3D = job.body
		if terrain.get(key)!=body: continue
		last_rebuild_ms = (Time.get_ticks_usec()-int(job.started))/1000.0
		if job.group:
			var pieces: Dictionary = (job.previous as Dictionary).duplicate()
			for index in range((job.only as Array).size()): pieces[job.only[index]] = job.into[index]
			var merged := TerrainContourMesher.merge(pieces)
			merged["pieces"] = pieces
			merged["ring"] = job.ring
			job["out"] = {"mesh":merged}
		_swapping[key] = true
		_queue("swap",func() -> void:
			_swapping.erase(key)
			if terrain.get(key)!=body: return
			TerrainPresenter.swap(body,job.out.mesh,job.window,job.only)
			body.set_meta("edits",job.window)
			_hide_cover_props(body)
			_queue_cover(body,ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD))
			if _edit_started.has(key):
				last_edit_latency_ms = (Time.get_ticks_usec()-int(_edit_started[key]))/1000.0
				_edit_started.erase(key),true)

## Non-solid cover plants on edited columns disappear with the old ground.
func _hide_cover_props(body: StaticBody3D) -> void:
	for child: Node in body.get_children():
		if not child.has_meta("prop_id") or not child is Node3D: continue
		var node := child as Node3D
		if edits.has_column(TerrainEdits.column_at(node.position.x,node.position.z)): node.hide()

func _index_edited_cells() -> void:
	_edited_cells.clear()
	for owner: Vector2i in edits.chunks:
		for local: Vector2i in edits.chunks[owner].columns:
			var column: Vector2i = owner*TerrainEdits.CHUNK_COLUMNS+local
			_edited_cells[Vector2i(floori(column.x/4.0),floori(column.y/4.0))] = true

## True while an edit is still being re-meshed or swapped in.
func edits_settled() -> bool:
	return _dirty.is_empty() and _rebuilds.is_empty() and _swapping.is_empty() and _edit_started.is_empty()

## Validates and applies one structure intent (StructureAuthority).
func submit_structure(intent: Dictionary) -> Dictionary:
	if builds==null or status!="READY": return StructureAuthority._reject("not_ready")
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
	_jobs.clear()
	_job_names.clear()
	_cover_queue.clear()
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
