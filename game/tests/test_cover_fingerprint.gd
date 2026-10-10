extends SceneTree
## The ground cover's fingerprint (Documentation/plan/performance.md, package
## 4): seed 1, the chunks round the spawn once every job is done. Per quadrant
## and covered set the count of the tufts and a hash of their places (to the
## millimetre), variants, mirrors and tints, and the vertex count of a layer.
## Moving the cover's build (rays, worker, queueing) must leave it equal; a
## wanted change of the cover's look updates EXPECTED in the same commit.

const CaptureStart := preload("res://tests/capture_start.gd")
## Chunk rings round the spawn's chunk that are fingerprinted.
const RINGS := 1
const IDLE_MSEC := 180000
const SETTLE_FRAMES := 30
## Places are compared on this grid (units per metre).
const SNAP := 1000.0
const TINT_STEPS := 255.0
const EXPECTED := "4d0d2a8c897abd6b"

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

func run() -> void:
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
	check(tufts>0,"the chunks round the spawn carry cover (%d tufts)" % tufts)
	check(fingerprint==EXPECTED,"the cover's fingerprint is unchanged (%s, expected %s)" % [fingerprint,EXPECTED])
	if fingerprint!=EXPECTED: print("\n".join(lines))
	print("COVER FINGERPRINT %s: %d tufts, %d checks, %d failures" % [fingerprint,tufts,checks,failures])
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(SETTLE_FRAMES): await process_frame
	quit(1 if failures>0 else 0)
