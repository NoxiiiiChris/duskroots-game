class_name GeneratedWorld
extends WorldRoot
## Streamed generated terrain around a focus point. The inherited bootstrap
## surface stays as the real fallback floor until spawn ground is verified.

signal fallback_activated
signal chunk_resident(key: String, coord: ChunkCoord)
signal chunk_evicted(key: String)
const START_DEADLINE_USEC := 10000000
const SPAWN_CLEARING_METRES := 5.0
## Extra glades kept free of props (e.g. the starter Moosling): [position, radius].
var prop_clearings: Array = []

var runtime: ChunkRuntimeCoordinator
var terrain: Dictionary = {}
var status := "LOADING"
var failure := ""
var focus := Vector3.ZERO
var started_usec := 0
var ready_msec := 0.0
var step_peak_ms := 0.0
var ready_spawn := Vector3.ZERO
var props := WorldPropCatalog.load_default()

func _ready() -> void:
	configure_substrate(ChunkRuntimeCoordinator.STREAMING)
	super._ready()
	started_usec = Time.get_ticks_usec()
	runtime = ChunkRuntimeCoordinator.new(chunk_manager)
	if not runtime.failed.is_empty(): fail(runtime.failed)

func spawn_point() -> Vector3:
	return ready_spawn if status=="READY" else super.spawn_point()

func play_bounds() -> Vector4:
	if status!="READY": return super.play_bounds()
	var limit := float(ChunkCoord.LIMIT)
	return Vector4(-limit,limit,-limit,limit)

func is_ready_for_play() -> bool:
	return status in ["READY","FAILED_FALLBACK"]

func set_focus(position: Vector3) -> void:
	focus = position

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
	for candidate: Dictionary in WorldPropScatter.candidates(runtime.seed,props,coord,SPAWN,SPAWN_CLEARING_METRES):
		if _in_clearing(candidate.x,candidate.z): continue
		var hit := terrain_ray(candidate.x,candidate.z)
		if hit.is_empty() or hit.collider!=body: continue
		# Children of the chunk body, so eviction frees them with their ground.
		body.add_child(WorldPropScatter.build(candidate,hit.position.y))

func _in_clearing(x: float, z: float) -> bool:
	for clearing: Array in prop_clearings:
		if Vector2(x-clearing[0].x,z-clearing[0].z).length()<float(clearing[1]): return true
	return false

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
