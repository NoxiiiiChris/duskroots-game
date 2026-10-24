extends SceneTree
## A built chunk keeps its contour mesher's pieces alone (TerrainMeshData,
## plan item 3b, the user's choice of 2026-10-18; measured: the merged copy
## held 3.9 of a resident chunk's 14.4 MB):
##   * on data: a body built from a worker's row keeps the pieces, the ring
##     and the shadow walls in the same dictionary, no merged copy and no
##     `faces`; its collision is the merged copy's; a stage run again on a
##     body without the copy merges it from the pieces (counted); the walls
##     a worker draws from the pieces are the walls of the merged surfaces;
##     a swap ends without the copy too;
##   * in a running world: every chunk round the spawn, a chunk an edit
##     swaps, and every chunk after a change of the shadow step keep no
##     merged copy, cast from walls that fit, and nothing made the copy again.
## Headless: Godot --headless --path game --script res://tests/test_resident_chunk_memory.gd

const CaptureStart := preload("res://tests/capture_start.gd")
const IDLE_MSEC := 180000
const SETTLE_FRAMES := 30
## The world's edit: a bowl this many steps deep over the columns this far
## round the first of these spots (m from the spawn, inside the resident
## area) where no prop stands in the way.
const DIG_STEPS := 2
const DIG_REACH := 1
const DIG_OFFSETS: Array[Vector3] = [Vector3(12,0,12),Vector3(-12,0,12),Vector3(12,0,-12),Vector3(-12,0,-12),
	Vector3(20,0,0),Vector3(0,0,20),Vector3(-20,0,0),Vector3(0,0,-20),Vector3(6,0,0),Vector3(0,0,6)]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else: print("ok   "+message)

func _faces(body: Node, path: String) -> PackedVector3Array:
	var node := body.get_node_or_null(path) as CollisionShape3D
	return (node.shape as ConcavePolygonShape3D).get_faces() if node!=null else PackedVector3Array()

## The faces of every collision shape a body holds, by node path.
func _shapes(body: StaticBody3D) -> Dictionary:
	var result := {}
	for node: Node in body.find_children("*","CollisionShape3D",true,false):
		result[str(body.get_path_to(node))] = (node.shape as ConcavePolygonShape3D).get_faces()
	return result

func _keeps_pieces_alone(data: Dictionary) -> bool:
	return not TerrainMeshData.MERGED.any(func(key: String) -> bool: return data.has(key)) \
		and data.get("pieces") is Dictionary and not (data.pieces as Dictionary).is_empty() and data.get("ring") is Dictionary

func _on_data() -> void:
	check(TerrainMeshData.enabled,"built bodies let the copy go (run without %s)" % TerrainMeshData.OFF_SWITCH)
	var mode := TerrainShadowMesh.mode
	TerrainShadowMesh.mode = TerrainShadowMesh.EFFICIENT
	var slack := TerrainShadowMesh.tolerance()
	var seed := WorldSeed.create("1")
	var settings := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	var generator := TerracedWorldGenerator.create(seed,settings,ChunkRuntimeCoordinator.WORLD)
	var coord := ChunkCoord.create(0,0)
	var out := {}
	ChunkRuntimeCoordinator._generate(generator,settings,coord,out,{},null,slack)
	var key := ChunkRuntimeCoordinator.key_for(coord)
	var row := {"request":{"chunk_key":key},"token":1,"chunk":out.snapshot,"borders":out.borders,"water":out.get("water",PackedFloat32Array()),
		"pools":out.get("pools",[]),"rifts":[],"mesh":out.mesh,"chunk_hash":out.hash,"edits":{},"flows":{}}
	var mesh: Dictionary = out.mesh
	var copy: Dictionary = mesh.duplicate()
	TerrainMeshData.remerged = 0
	var body := TerrainPresenter.build(row)
	root.add_child(body)
	var data: Dictionary = body.get_meta("mesh_data")
	check(is_same(data,mesh),"the body keeps the worker's own dictionary (the shadow field compares it)")
	check(_keeps_pieces_alone(data) and data.has("shadow") and data.has("shadow_slack"),"a built body keeps the pieces, the ring and the shadow walls, no merged copy")
	check(not body.has_meta("faces"),"and no floor faces of its own")
	var deep: PackedVector3Array = (copy.rails[CliffRails.CLOSED] as PackedVector3Array).duplicate()
	deep.append_array(TerrainPresenter._deep_lids(body.get_meta("cells"),coord.x*8,coord.y*8))
	check(_faces(body,"StepCollision")==copy.steps and _faces(body,"Cliffs/CliffCollision")==copy.walls
		and _faces(body,"DeepWater/DeepCollision")==deep,"its step, cliff and deep-water collision are the merged copy's, face for face")
	var rails_same := true
	for side in range(CliffRails.SIDES.size()):
		var faces: PackedVector3Array = copy.rails[side]
		if not faces.is_empty(): rails_same = rails_same and _faces(body,TerrainPresenter.RAIL_NODE+str(side)+"/RailCollision")==faces
	check(rails_same,"and so are its rails, side by side")
	var floors := true
	for part in range(TerrainPresenter.FLOOR_PARTS):
		floors = floors and _faces(body,TerrainPresenter.floor_part_name(part))==TerrainPresenter.floor_part(copy,part)
	check(floors,"its floor parts are the pieces' floor")
	check(TerrainMeshData.remerged==0,"building made no copy again")
	# A stage run again on a body without the copy: merged from the pieces.
	var again := StaticBody3D.new()
	again.set_meta("mesh_data",{"pieces":data.pieces,"ring":data.ring})
	again.set_meta("cells",body.get_meta("cells"))
	again.set_meta("chunk_key",key)
	TerrainPresenter.attach_sides(again)
	var sides := _shapes(body)
	for part in range(TerrainPresenter.FLOOR_PARTS): sides.erase(TerrainPresenter.floor_part_name(part))
	check(_shapes(again)==sides and TerrainMeshData.remerged==1,"a stage without the copy builds the same collision from the pieces, and is counted")
	check(_keeps_pieces_alone(again.get_meta("mesh_data")),"and leaves the copy it made behind")
	again.free()
	# The walls a worker draws from the pieces.
	var drawn := {}
	TerrainShadowField._build({},data.pieces,slack,drawn)
	check(drawn.shadow==TerrainShadowMesh.walls(copy.surfaces,slack) and drawn.shadow==data.shadow,"the walls drawn from the pieces are the merged surfaces' walls")
	# A swap with a rebuild's data (the same chunk, no edit) ends without the
	# copy, with the same collision.
	var built := _shapes(body)
	var rebuilt := {}
	ChunkRuntimeCoordinator.rebuild(generator,coord,{},{},[],data.pieces,rebuilt)
	var fresh: Dictionary = rebuilt.mesh
	TerrainPresenter.swap(body,fresh)
	await process_frame
	check(is_same(body.get_meta("mesh_data"),fresh) and _keeps_pieces_alone(fresh),"a swap ends without the copy")
	check(_shapes(body)==built and (body.get_node("GroundMesh") as MeshInstance3D).mesh.get_surface_count()>0,"and its mesh and every collision shape came from the swapped data, face for face")
	check(TerrainMeshData.remerged==1,"a swap made no copy again")
	body.free()
	TerrainShadowMesh.mode = mode

func _settled(world: GeneratedWorld) -> bool:
	return world.jobs_idle() and world.edits_settled() and world.shadows._tasks.is_empty()

## Waits until the world's jobs, edits and walls are done; false when they
## were not within IDLE_MSEC or started again in the settle frames.
func _idle(world: GeneratedWorld) -> bool:
	var waited := Time.get_ticks_msec()
	while not _settled(world) and Time.get_ticks_msec()-waited<IDLE_MSEC: await process_frame
	for frame in range(SETTLE_FRAMES): await process_frame
	return _settled(world)

## The staged chunks: [count, how many keep the pieces alone, how many cast from fitting walls].
func _resident(world: GeneratedWorld) -> Array[int]:
	var counts: Array[int] = [0,0,0]
	for key: String in world.terrain:
		var body: StaticBody3D = world.terrain[key]
		if body.get_meta("staging",true): continue
		var data: Dictionary = body.get_meta("mesh_data",{})
		counts[0] += 1
		if _keeps_pieces_alone(data): counts[1] += 1
		var walls := body.get_node_or_null(TerrainShadowMesh.NODE) as MeshInstance3D
		if TerrainShadowMesh.fits(data) and (TerrainShadowMesh.mode==TerrainShadowMesh.FULL or (walls!=null and walls.visible) or (data.shadow as PackedVector3Array).is_empty()):
			counts[2] += 1
	return counts

func _in_world() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = "1"
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		check(false,"the world is ready")
		return
	app.begin()
	var world: GeneratedWorld = app.world_root
	var mode := TerrainShadowMesh.mode
	if mode==TerrainShadowMesh.FULL:
		TerrainShadowMesh.mode = TerrainShadowMesh.EFFICIENT
		world.shadows.refresh_all()
	TerrainMeshData.remerged = 0
	check(await _idle(world),"the world round the spawn settles")
	var counts := _resident(world)
	check(counts[0]>0 and counts[1]==counts[0],"every chunk round the spawn keeps its pieces alone (%d of %d)" % [counts[1],counts[0]])
	check(counts[2]==counts[0],"and casts from walls that fit (%d of %d)" % [counts[2],counts[0]])
	# An edit swaps the chunks it reaches.
	var held := {}
	for key: String in world.terrain: held[key] = world.terrain[key].get_meta("mesh_data")
	var result := {}
	for index in range(DIG_OFFSETS.size()):
		var spot: Vector3 = world.spawn_anchor+DIG_OFFSETS[index]
		var centre := TerrainEdits.column_at(spot.x,spot.z)
		var targets := []
		for dz in range(-DIG_REACH,DIG_REACH+1):
			for dx in range(-DIG_REACH,DIG_REACH+1):
				var column := centre+Vector2i(dx,dz)
				targets.append([column.x,column.y,world.authority.height(column)-DIG_STEPS])
		result = world.submit_world_edit({"intent_id":"resident_memory_%d" % index,"actor":TerrainEditAuthority.WORLD_ACTOR,"op":"set",
			"center":[centre.x,centre.y],"size":1,"style":"soft","base_revision":world.authority.revision(),"targets":targets,"fit":"cut"})
		if result.ok: break
	check(bool(result.ok),"the world's edit is taken (%s)" % str(result.get("reason","")))
	# The resident chunks the edit reaches (TerrainRebuilds.schedule's own reach).
	var reached := {}
	var touched: Array = []
	for columns: String in ["changed","flowed","hollowed"]: touched.append_array(result.get(columns,[]))
	for at: Vector2i in TerrainContourMesher.reach_cells(touched):
		var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(floori(at.x/8.0),floori(at.y/8.0)))
		if held.has(key): reached[key] = true
	check(await _idle(world),"the edit's re-mesh settles")
	var swapped := 0
	var swapped_alone := 0
	for key: String in reached:
		var data: Dictionary = world.terrain[key].get_meta("mesh_data") if world.terrain.has(key) else {}
		if data.is_empty() or is_same(held[key],data): continue
		swapped += 1
		if _keeps_pieces_alone(data): swapped_alone += 1
	check(not reached.is_empty() and swapped==reached.size(),"every chunk the edit reaches was swapped (%d of %d)" % [swapped,reached.size()])
	check(swapped_alone==swapped,"and keeps its pieces alone (%d of %d)" % [swapped_alone,swapped])
	counts = _resident(world)
	check(counts[2]==counts[0],"and cast from their new walls, drawn from the pieces (%d of %d)" % [counts[2],counts[0]])
	# Another shadow step: every chunk's walls again, from its pieces.
	TerrainShadowMesh.mode = TerrainShadowMesh.FAST if TerrainShadowMesh.mode==TerrainShadowMesh.EFFICIENT else TerrainShadowMesh.EFFICIENT
	world.shadows.refresh_all()
	check(await _idle(world),"the walls of the other step are built")
	counts = _resident(world)
	check(counts[1]==counts[0] and counts[2]==counts[0],"another shadow step draws every chunk's walls from its pieces (%d of %d)" % [counts[2],counts[0]])
	check(TerrainMeshData.remerged==0,"nothing in the world made the merged copy again (%d)" % TerrainMeshData.remerged)
	TerrainShadowMesh.mode = mode
	world.shadows.refresh_all()
	await _idle(world)
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(SETTLE_FRAMES): await process_frame

func run() -> void:
	await _on_data()
	await _in_world()
	print("RESIDENT CHUNK MEMORY: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
