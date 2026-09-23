class_name GeneratedWorld
extends WorldRoot
## Isolated nine-chunk technical world. The base bootstrap stays a real fallback.

var runtime: ChunkRuntimeCoordinator
var terrain: Dictionary = {}
var status := "LOADING"
var failure := ""
var started_usec := 0
var ready_msec := 0.0
var step_peak_ms := 0.0
var baseline_memory := 0
var memory_delta := 0
var ready_spawn := Vector3.ZERO

func _ready() -> void:
	configure_substrate(ChunkRuntimeCoordinator.PROFILE)
	super._ready()
	started_usec = Time.get_ticks_usec()
	baseline_memory = int(Performance.get_monitor(Performance.MEMORY_STATIC))
	runtime = ChunkRuntimeCoordinator.new(chunk_manager)

func _process(_delta: float) -> void:
	if status!="LOADING": return
	if Time.get_ticks_usec()-started_usec>10000000:
		fail("Start deadline exceeded")
		return
	var before := Time.get_ticks_usec()
	var job := runtime.next()
	if not runtime.failed.is_empty():
		fail(runtime.failed)
		return
	if not job.is_empty():
		var body := TerrainPresenter.build(job.row)
		if body==null:
			fail("Terrain border or geometry mismatch")
			return
		body.set_meta("token",job.token)
		body.set_meta("run",job.run)
		body.set_meta("attached_frame",Engine.get_physics_frames())
		add_child(body)
		terrain[job.row.request.chunk_key] = body
	step_peak_ms = maxf(step_peak_ms,(Time.get_ticks_usec()-before)/1000.0)
	memory_delta = maxi(memory_delta,int(Performance.get_monitor(Performance.MEMORY_STATIC))-baseline_memory)

func terrain_ray(x: float, z: float, actor: RID = RID()) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x,5,z),Vector3(x,-4,z),1)
	query.exclude = [get_node("BootstrapSurface").get_rid(),actor] if actor.is_valid() else [get_node("BootstrapSurface").get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _physics_process(_delta: float) -> void:
	if status!="LOADING": return
	for key: String in runtime.pending.keys():
		if not terrain.has(key): continue
		var body: StaticBody3D = terrain[key]
		if Engine.get_physics_frames()<=int(body.get_meta("attached_frame"))+1: continue
		var coord: ChunkCoord = runtime.pending[key].coord
		var hit := terrain_ray(coord.x*16.0+8.0,coord.y*16.0+8.0)
		if hit.is_empty() or hit.collider!=body:
			fail("Collider not registered for "+key)
			return
		if not runtime.collision_ready(key,int(body.get_meta("token")),int(body.get_meta("run"))):
			fail("Stale collision completion")
			return
	if runtime.residents.size()==9:
		status = "COLLISION_READY"
		ready_msec = (Time.get_ticks_usec()-started_usec)/1000.0

func prepare_spawn(player: CharacterBody3D) -> bool:
	if status!="COLLISION_READY": return false
	var hit := terrain_ray(0.0,4.0,player.get_rid())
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
	failure = reason
	status = "FAILED_FALLBACK"
	if runtime!=null: runtime.abort(reason)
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

func _exit_tree() -> void:
	if runtime!=null: runtime.abort("Slice closed")
