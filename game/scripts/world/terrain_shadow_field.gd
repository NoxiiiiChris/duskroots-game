class_name TerrainShadowField
extends RefCounted
## Keeps the resident chunks' shadow casting in step with the setting
## (TerrainShadowMesh.mode): a chunk whose mesh data has no walls yet
## (an edit swapped its mesh, or the setting changed) gets them from a worker.
## It also keeps the ground's heights for the foot shadow the edge cues draw
## behind edges facing away from the camera (`edges`, W3, 2026-10-23).

var world: GeneratedWorld
## Chunk key -> {task, out, data}: walls being built for that mesh data.
var _tasks := {}
var edges: TerrainEdgeHeights

func _init(owner: GeneratedWorld) -> void:
	world = owner
	edges = TerrainEdgeHeights.new(owner)

## Sets a chunk's casting after its mesh was built or swapped.
func refresh(key: String) -> void:
	var body: StaticBody3D = world.terrain.get(key)
	if body==null or TerrainShadowMesh.attach(body) or _tasks.has(key): return
	_start(key,body)

## A chunk that just joined the world: its mesh came with the walls of the
## step its worker read, and TerrainPresenter set its casting from them. When
## the setting changed while it was generated, those walls do not fit and
## refresh_all could not reach it yet: it gets its walls now (found by
## review, 2026-10-11).
func admitted(key: String) -> void:
	var body: StaticBody3D = world.terrain.get(key)
	if body==null or _tasks.has(key) or TerrainShadowMesh.fits(body.get_meta("mesh_data",{})): return
	_start(key,body)

func _start(key: String, body: StaticBody3D) -> void:
	var data: Dictionary = body.get_meta("mesh_data",{})
	var out := {}
	var slack := TerrainShadowMesh.tolerance()
	# The worker gets what it reads, never `data` itself (the main thread
	# lets its merged copy go, TerrainMeshData): the surfaces while a build
	# or swap holds them, else the pieces to merge.
	var surfaces: Dictionary = data.get("surfaces",{})
	var pieces: Dictionary = {} if data.has("surfaces") else data.get("pieces",{})
	_tasks[key] = {"out":out,"data":data,"slack":slack,"task":WorkerThreadPool.add_task(_build.bind(surfaces,pieces,slack,out))}

## Every resident chunk again (the setting changed).
func refresh_all() -> void:
	for key: String in world.terrain: refresh(key)

## Worker: the walls of `surfaces`, or of `pieces` merged here when a built
## body kept the pieces alone.
static func _build(surfaces: Dictionary, pieces: Dictionary, slack: float, out: Dictionary) -> void:
	if not pieces.is_empty(): surfaces = TerrainContourMesher.merge(pieces).surfaces
	out["shadow"] = TerrainShadowMesh.walls(surfaces,slack)

## Takes the finished walls and keeps the foot shadow's heights (each frame).
func collect() -> void:
	edges.collect()
	for key: String in _tasks.keys():
		var job: Dictionary = _tasks[key]
		if not WorkerThreadPool.is_task_completed(job.task): continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_tasks.erase(key)
		var body: StaticBody3D = world.terrain.get(key)
		if body==null: continue
		var data: Dictionary = body.get_meta("mesh_data",{})
		# Swapped again meanwhile: these walls belong to the old mesh.
		if is_same(data,job.data):
			data["shadow"] = job.out.shadow
			data["shadow_slack"] = job.slack
		# Again when the mesh or the setting changed while the worker ran.
		refresh(key)

func shut() -> void:
	for key: String in _tasks: WorkerThreadPool.wait_for_task_completion(_tasks[key].task)
	_tasks.clear()
	edges.shut()
