extends SceneTree
## The ground cover's fingerprint (Documentation/plan/performance.md, package
## 4): seed 1, the chunks round the spawn once every job is done. Per quadrant
## and covered set the count of the tufts and a hash of their places (to the
## millimetre), variants, mirrors and tints, and the vertex count of a layer.
## Moving the cover's build (rays, worker, queueing) must leave it equal; a
## wanted change of the cover's look updates EXPECTED in the same commit.
## Then the queue: an arriving neighbour rebuilds no border quadrant it left
## unchanged, a plain queue rebuilds, a quadrant comes as short jobs. Last,
## structures by the spawn: the cover grows round them on a worker from a
## snapshot of their columns. Before all, on data: what the signature of a
## quadrant holds (GroundCoverInputs).

const CaptureStart := preload("res://tests/capture_start.gd")
const CoverSpot := preload("res://tests/cover_spot.gd")
## Chunk rings round the spawn's chunk that are fingerprinted.
const RINGS := 1
const IDLE_MSEC := 180000
const SETTLE_FRAMES := 30
## Places are compared on this grid (units per metre).
const SNAP := 1000.0
const TINT_STEPS := 255.0
const EXPECTED := "f6fc85e3f1e755e1"
## Jobs a queued quadrant may take before it counts as stuck (_check_jobs).
const MOST_JOBS := 16
## Heights round the ground asked of the snapshot and the live layer (m).
const ASKED_HEIGHTS := [-0.5,-0.25,0.0,0.25,0.5,1.0]
## The cover's reach above them (m, a tall tuft).
const ASKED_REACH := 0.5


var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## One quadrant's cover as a line: per set its count and hash, sorted.
static func quadrant_print(node: Node3D) -> String:
	var parts := PackedStringArray()
	for child: Node in node.get_children():
		var tufts := child as MultiMeshInstance3D
		if tufts!=null and tufts.multimesh!=null:
			var rows := PackedStringArray()
			for index in range(tufts.multimesh.instance_count):
				var at := tufts.multimesh.get_instance_transform(index).origin+node.global_position
				var data := tufts.multimesh.get_instance_custom_data(index)
				var tint := tufts.multimesh.get_instance_color(index)
				rows.append("%d,%d,%d,%d,%d,%d,%d,%d" % [roundi(at.x*SNAP),roundi(at.y*SNAP),roundi(at.z*SNAP),roundi(data.r),roundi(data.g),roundi(tint.r*TINT_STEPS),roundi(tint.g*TINT_STEPS),roundi(tint.b*TINT_STEPS)])
			rows.sort()
			parts.append("%s %d %s" % [child.name,rows.size(),"\n".join(rows).sha256_text().left(12)])
			continue
		var layer := child as MeshInstance3D
		if layer!=null and layer.mesh!=null:
			parts.append("%s layer %d" % [child.name,(layer.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	parts.sort()
	return "; ".join(parts)

## The instance ids of the cover nodes of the fingerprinted chunks, sorted.
func _cover_nodes(world: GeneratedWorld, centre: ChunkCoord) -> PackedInt64Array:
	var result := PackedInt64Array()
	for dy in range(-RINGS,RINGS+1):
		for dx in range(-RINGS,RINGS+1):
			var body: StaticBody3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(ChunkCoord.create(centre.x+dx,centre.y+dy)))
			if body==null: continue
			for quadrant in range(4):
				var node := body.get_node_or_null(GroundCover.NAME+str(quadrant))
				if node!=null: result.append(node.get_instance_id())
	result.sort()
	return result

func _idle(world: GeneratedWorld) -> void:
	var waited := Time.get_ticks_msec()
	while not world.jobs_idle() and Time.get_ticks_msec()-waited<IDLE_MSEC: await process_frame
	for frame in range(SETTLE_FRAMES): await process_frame

## A queued quadrant's main-thread part comes as short jobs (2026-10-27): its
## height grid a band of rows a job, equal to the grid read in one go, then
## its other inputs, each layered set's columns a band of rows a job, and its
## plan; the cover it grows is the one it had, also after a prop it read
## left before its plan.
func _check_jobs(world: GeneratedWorld, body: StaticBody3D, centre: ChunkCoord, lines: PackedStringArray) -> void:
	var size := GroundCoverField.QUADRANT_METRES
	world.cover.queue(body,centre,[0])
	var names := PackedStringArray()
	var banded := PackedFloat32Array()
	while world.cover.has_work() and names.size()<MOST_JOBS:
		var entry: Dictionary = world.cover.next_build()
		if entry.name==GroundCoverQueue.INPUTS_JOB: banded = world.cover._builds._reading.grid.heights
		names.append(entry.name)
		(entry.job as Callable).call()
		if entry.name==GroundCoverQueue.PLAN_JOB: break
	var origin := Vector2(centre.x,centre.y)*ChunkRuntimeCoordinator.CHUNK_METRES
	var layered := {}
	for cell: Variant in GroundCover._ground_cells(world,origin,size):
		if cell!=null and GroundCover.has_layer(cell[0]): layered[cell[0]] = true
	var bands := ceili(float(GroundCover.grid_nodes(size))/GroundCoverQueue.GRID_ROWS_PER_JOB)
	var expected := PackedStringArray()
	for band in range(bands): expected.append(GroundCoverQueue.ROWS_JOB)
	expected.append(GroundCoverQueue.INPUTS_JOB)
	var layer_bands := ceili(float(GroundCover.layer_rows(origin,size))/GroundCoverQueue.LAYER_ROWS_PER_JOB)
	for job in range(layered.size()*layer_bands): expected.append(GroundCoverQueue.LAYER_JOB)
	expected.append(GroundCoverQueue.PLAN_JOB)
	check(names==expected,"a quadrant is read in %d bands of rows, its inputs and %d layered sets, then planned (%s)" % [bands,layered.size(),", ".join(names)])
	var whole: PackedFloat32Array = GroundCover.heights(world,body,origin,size).heights
	check(banded.to_byte_array()==whole.to_byte_array(),"the grid read in bands is the grid read in one go")
	await _idle(world)
	# A prop read in the inputs job that is freed before the plan: the
	# quadrant is read anew, nothing touches the freed node (Codex 2026-10-27).
	world.cover.queue(body,centre,[0])
	var freed := Node3D.new()
	var requeued := false
	for step in range(MOST_JOBS):
		if not world.cover.has_work(): break
		var entry: Dictionary = world.cover.next_build()
		if entry.name==GroundCoverQueue.PLAN_JOB:
			(world.cover._builds._reading.read.near as Array).append(freed)
			freed.free()
		(entry.job as Callable).call()
		if entry.name==GroundCoverQueue.PLAN_JOB:
			requeued = world.cover._builds._queued.has("%s|0" % ChunkRuntimeCoordinator.key_for(centre))
			break
	check(requeued,"a quadrant whose read prop was freed before its plan is queued to be read anew")
	await _idle(world)
	var prefix := "%d,%d|0: " % [centre.x,centre.y]
	var node := body.get_node_or_null(GroundCover.NAME+"0") as Node3D
	for line: String in lines:
		if line.begins_with(prefix): check(prefix+(quadrant_print(node) if node!=null else "none")==line,"the quadrant read in bands grows the cover it had")

## Structures by the spawn (2026-10-27): the plan carries a snapshot of
## their columns (GroundCover._structure_columns with StructureLayer
## ground_spans) instead of the live layer, so the cover round them grows on
## a worker; the snapshot answers as the live layer (built_over) on every
## structure column at heights round the ground, and no tuft roots on the
## floor once the cover is rebuilt.
func _check_structures(world: GeneratedWorld, app: Node) -> void:
	var floor_columns := CoverSpot.build_by(app,"cover_fingerprint")
	check(not floor_columns.is_empty(),"a floor is built by the spawn")
	await _idle(world)
	var size := GroundCoverField.QUADRANT_METRES
	var quadrants := {}
	for column: Vector2i in floor_columns:
		var at := (Vector2(column)+Vector2.ONE*0.5)*TerrainEdits.COLUMN_METRES
		quadrants[(at/size).floor()*size] = true
	var asked := 0
	var differ := 0
	var on_floor := 0
	for origin: Vector2 in quadrants:
		var built := GroundCover._structure_columns(world.structures,origin-Vector2.ONE*GroundCover.GRID_PAD,size+2.0*GroundCover.GRID_PAD)
		for column: Vector2i in built:
			var x := (column.x+0.5)*TerrainEdits.COLUMN_METRES
			var z := (column.y+0.5)*TerrainEdits.COLUMN_METRES
			var ground := float(world.authority.height(column))*TerrainEdits.STEP_METRES
			for lift: float in ASKED_HEIGHTS:
				asked += 1
				if GroundCover._blocks(built,x,z,ground+lift,ASKED_REACH)!=GroundCover.built_over(world.structures,x,z,ground+lift,ASKED_REACH): differ += 1
		var body: StaticBody3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(origin.x+1.0,0.0,origin.y+1.0))))
		var quadrant := int(posmod(int(origin.x/size),2)+2*posmod(int(origin.y/size),2))
		var node := body.get_node_or_null(GroundCover.NAME+str(quadrant)) if body!=null else null
		if node==null: continue
		for child: Node in node.get_children():
			var tufts := child as MultiMeshInstance3D
			if tufts==null: continue
			for index in range(tufts.multimesh.instance_count):
				var root := tufts.global_transform*tufts.multimesh.get_instance_transform(index).origin
				if floor_columns.has(TerrainEdits.column_at(root.x,root.z)): on_floor += 1
	check(asked>0 and differ==0,"the structures' snapshot answers as the live layer (%d of %d differ)" % [differ,asked])
	check(on_floor==0,"no tuft roots on the floor (%d)" % on_floor)

## The signature holds what a neighbour's arrival can change about a
## quadrant, and for tufts nothing else (the padded rim changes with every
## neighbour and is read by a layer only).
func _signatures() -> void:
	var tufted := ""
	var layered := ""
	for texture_set: String in GroundCover.STYLES:
		if tufted.is_empty() and GroundCover.has_tufts(texture_set) and not GroundCover.has_layer(texture_set): tufted = texture_set
		if layered.is_empty() and GroundCover.has_layer(texture_set): layered = texture_set
	check(not tufted.is_empty() and not layered.is_empty(),"the styles hold a tufted set and a layered one")
	var size := GroundCoverField.QUADRANT_METRES
	var nodes := GroundCover.grid_nodes(size)
	var heights := PackedFloat32Array()
	heights.resize(nodes*nodes)
	heights.fill(1.0)
	var grid := {"heights":heights,"nodes":nodes,"first":-Vector2.ONE*GroundCover.GRID_PAD,"step":GroundCover.GRID_STEP}
	var cells := []
	var bare := []
	for index in range(16):
		cells.append([tufted,Color.WHITE])
		bare.append(null)
	var base := {"grid":grid,"near":[],"paving":[],"cells":cells,"pools":[],"bare_cells":bare}
	var plain := GroundCoverInputs.signature(size,base)
	var inside := GroundCover.inner_nodes(size)
	var low := inside.x
	var high := inside.x+inside.y-1
	var rim_heights := heights.duplicate()
	# The ring of nodes just outside the quadrant (tufts there read their own).
	rim_heights[(low-1)*nodes+low-1] = NAN
	rim_heights[(high+1)*nodes+high] = NAN
	var rim_grid := grid.duplicate()
	rim_grid["heights"] = rim_heights
	var rim := base.duplicate()
	rim["grid"] = rim_grid
	check(GroundCoverInputs.signature(size,rim)==plain,"tufts: the grid's padded rim is no part of the signature")
	for corner: Vector2i in [Vector2i(low,low),Vector2i(high,high)]:
		var inner_heights := heights.duplicate()
		inner_heights[corner.y*nodes+corner.x] = 2.0
		var inner_grid := grid.duplicate()
		inner_grid["heights"] = inner_heights
		var inner := base.duplicate()
		inner["grid"] = inner_grid
		check(GroundCoverInputs.signature(size,inner)!=plain,"the ground inside the quadrant is part of it (node %s)" % corner)
	var pooled := base.duplicate()
	pooled["pools"] = [{"x":3.0,"z":4.0,"radius":1.5,"kind":"pond"}]
	check(GroundCoverInputs.signature(size,pooled)!=plain,"a neighbour's pool is part of it")
	var edged_bare := bare.duplicate()
	edged_bare[5] = ["grass",true]
	var edged := base.duplicate()
	edged["bare_cells"] = edged_bare
	check(GroundCoverInputs.signature(size,edged)!=plain,"a bare band a neighbour's lower cell opens is part of it")
	var layer_cells := cells.duplicate()
	layer_cells[0] = [layered,Color.WHITE]
	var layer := base.duplicate()
	layer["cells"] = layer_cells
	var layer_rim := layer.duplicate()
	layer_rim["grid"] = rim_grid
	check(GroundCoverInputs.signature(size,layer_rim)!=GroundCoverInputs.signature(size,layer),"under a layer the padded rim is part of it")

func run() -> void:
	_signatures()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = "1"
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		check(false,"the world is ready")
		print("COVER FINGERPRINT: %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	app.begin()
	var world: GeneratedWorld = app.world_root
	var waited := Time.get_ticks_msec()
	while not world.jobs_idle() and Time.get_ticks_msec()-waited<IDLE_MSEC: await process_frame
	for frame in range(SETTLE_FRAMES): await process_frame
	check(world.jobs_idle(),"every job of the start is done")
	var centre := ChunkRuntimeCoordinator.coord_for_position(world.spawn_anchor)
	var lines := PackedStringArray()
	var tufts := 0
	for dy in range(-RINGS,RINGS+1):
		for dx in range(-RINGS,RINGS+1):
			var coord := ChunkCoord.create(centre.x+dx,centre.y+dy)
			var body: StaticBody3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(coord))
			check(body!=null,"chunk %d,%d is resident" % [coord.x,coord.y])
			if body==null: continue
			for quadrant in range(4):
				var node := body.get_node_or_null(GroundCover.NAME+str(quadrant)) as Node3D
				var line := "%d,%d|%d: %s" % [coord.x,coord.y,quadrant,quadrant_print(node) if node!=null else "none"]
				lines.append(line)
				if node==null: continue
				for child: Node in node.get_children():
					if child is MultiMeshInstance3D: tufts += (child as MultiMeshInstance3D).multimesh.instance_count
	var fingerprint := "\n".join(lines).sha256_text().left(16)
	# A neighbour's arrival rebuilds only what it changed: here nothing.
	var before := _cover_nodes(world,centre)
	world.cover.queue_neighbours(centre)
	check(world.cover.has_queued(),"an arriving chunk queues its neighbours' border quadrants")
	await _idle(world)
	var after := _cover_nodes(world,centre)
	check(after==before,"border quadrants a neighbour left unchanged are not rebuilt")
	var middle: StaticBody3D = world.terrain.get(ChunkRuntimeCoordinator.key_for(centre))
	if middle!=null:
		world.cover.queue(middle,centre)
		await _idle(world)
		var fresh := 0
		for id: int in _cover_nodes(world,centre):
			if not before.has(id): fresh += 1
		check(fresh>0,"a plain queue rebuilds its quadrants (%d new)" % fresh)
		await _check_jobs(world,middle,centre,lines)
	check(tufts>0,"the chunks round the spawn carry cover (%d tufts)" % tufts)
	check(fingerprint==EXPECTED,"the cover's fingerprint is unchanged (%s, expected %s)" % [fingerprint,EXPECTED])
	await _check_structures(world,app)
	if fingerprint!=EXPECTED: print("\n".join(lines))
	print("COVER FINGERPRINT %s: %d tufts, %d checks, %d failures" % [fingerprint,tufts,checks,failures])
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(SETTLE_FRAMES): await process_frame
	quit(1 if failures>0 else 0)
