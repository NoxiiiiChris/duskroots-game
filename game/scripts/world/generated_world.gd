class_name GeneratedWorld
extends WorldRoot
## Streamed generated terrain around a focus point. The inherited bootstrap
## surface stays as the real fallback floor until spawn ground is verified.

signal fallback_activated
signal chunk_resident(key: String, coord: ChunkCoord)
signal chunk_evicted(key: String)
const START_DEADLINE_USEC := 10000000
const SPAWN_CLEARING_METRES := 5.0
## Wading speed factor on shallow water cells.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Extra glades kept free of props (e.g. the starter Moosling): [position, radius].
var prop_clearings: Array = []

var runtime: ChunkRuntimeCoordinator
## Canonical decimal world seed (WorldDescriptor.seed); set before _ready.
var seed_text := "1"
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

func _ready() -> void:
	configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	super._ready()
	started_usec = Time.get_ticks_usec()
	runtime = ChunkRuntimeCoordinator.new(chunk_manager,seed_text)
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	spawn_anchor = runtime.generator.open_point_near(SPAWN)
	focus = spawn_anchor
	wind = WindParticles.new()
	wind.name = "WindParticles"
	wind.configure(self,props)
	add_child(wind)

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
	for row: Dictionary in runtime.collect():
		var body := TerrainPresenter.build(row)
		if body==null:
			fail("Terrain border or geometry mismatch")
			return
		body.set_meta("token",row.token)
		body.set_meta("attached_frame",Engine.get_physics_frames())
		add_child(body)
		terrain[row.request.chunk_key] = body
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	step_peak_ms = maxf(step_peak_ms,(Time.get_ticks_usec()-before)/1000.0)

func _detach(key: String) -> void:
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
		chunk_resident.emit(key,coord)
	if status=="LOADING" and runtime.settled():
		status = "COLLISION_READY"
		ready_msec = (Time.get_ticks_usec()-started_usec)/1000.0

func _place_props(body: StaticBody3D, coord: ChunkCoord) -> void:
	for candidate: Dictionary in WorldPropScatter.candidates(runtime.seed,props,coord,spawn_anchor,SPAWN_CLEARING_METRES,_prop_biome,_spacing_biome):
		if _in_clearing(candidate.x,candidate.z) or not is_open_ground(candidate.x,candidate.z): continue
		var hit := terrain_ray(candidate.x,candidate.z)
		if hit.is_empty() or hit.collider!=body: continue
		# Children of the chunk body, so eviction frees them with their ground.
		var prop := WorldPropScatter.build(candidate,hit.position.y)
		var leaves := TreeLeafEmitter.create(candidate.prop,props,str(cell_at(candidate.x,candidate.z).get("biome","")),candidate.x,candidate.z)
		if leaves!=null: prop.add_child(leaves)
		body.add_child(prop)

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

## Dry, flat ground away from cliff edges and water (props, mob spawns).
func is_open_ground(x: float, z: float) -> bool:
	var cells := _chunk_cells(x,z)
	var at := Vector2i(floori(x/2.0),floori(z/2.0))
	var cell: Dictionary = cells.get(at,{})
	if cell.is_empty() or cell.kind!="ground" or cell.biome=="beach": return false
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
	if cell_at(position.x,position.z).get("kind","")=="water_shallow": return SHALLOW_SPEED
	# Wading through a pond slows a little less than a lake shore.
	return POND_SPEED if _pool_at(position.x,position.z).get("kind","")=="pond" else 1.0

## Resident ground under a world position (streaming may lag behind sprinting).
func has_ground(position: Vector3) -> bool:
	if status!="READY": return true
	return chunk_manager.can_traverse(ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(position)))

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

func _exit_tree() -> void:
	if runtime!=null and runtime.failed.is_empty(): runtime.abort("World closed")
