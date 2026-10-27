class_name TerrainRebuilds
extends RefCounted
## The edit re-mesh pipeline of a generated world (split out of GeneratedWorld
## 2026-10-10): which chunk cells an edit makes dirty, the worker rebuilds that
## re-mesh them, and the swap jobs that bring the new mesh in. It owns the
## dirty, running and swapping chunk sets, the edit timing diagnostics, the
## index of edited 4 m cells and the water the edits moved. The world's
## terrain, runtime, water and job queue are reached through `world`.

## Edit rebuilds running on workers at once.
const MAX_REBUILDS := 4

var world: GeneratedWorld
## Last edit rebuild: worker ms and submit-to-swap ms (diagnostics/tests).
var last_rebuild_ms := 0.0
var last_edit_latency_ms := 0.0
## Chunk key -> cells waiting for a re-mesh.
var dirty := {}
## Chunk key -> the rebuild running on workers.
var running := {}
var edited_cells := {}
var edit_started := {}
## Chunks whose rebuilt mesh waits in the job queue: their next rebuild must
## start from the swapped-in pieces, so it waits too.
var swapping := {}
## The water the edits moved, waiting for the rebuilds that show it.
var water_moves := WaterFillQueue.new()

## True while the chunk `key` has a re-mesh waiting, running or waiting to
## swap in.
func pending(key: String) -> bool:
	return dirty.has(key) or running.has(key) or swapping.has(key)

## Marks every cell an edit of `changed` columns and the water it moved
## (`flowed`: the authorities' results, TerrainWater.update) can reach for a
## re-mesh; `hollowed`: columns whose hollows changed under intact ground.
func schedule(changed: Array, flowed: Array = [], hollowed: Array = []) -> void:
	var now := Time.get_ticks_usec()
	var touched: Array = []
	for columns: Array in [changed,flowed,hollowed]: touched.append_array(columns)
	for at: Vector2i in TerrainContourMesher.reach_cells(touched):
		var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(floori(at.x/8.0),floori(at.y/8.0)))
		# Chunks not resident yet get the edits when they generate.
		if not world.terrain.has(key): continue
		mark_dirty(key,{at:true})
		if not edit_started.has(key): edit_started[key] = now
	for column: Vector2i in changed:
		edited_cells[Vector2i(floori(column.x/4.0),floori(column.y/4.0))] = true
	if world.water!=null: water_moves.note(world.water,world.terrain)

func mark_dirty(key: String, cells: Dictionary) -> void:
	if not dirty.has(key): dirty[key] = {}
	dirty[key].merge(cells)

func all_cells(coord: ChunkCoord) -> Dictionary:
	var result := {}
	for y in range(8):
		for x in range(8): result[Vector2i(coord.x*8+x,coord.y*8+y)] = true
	return result

func launch() -> void:
	for key: String in dirty.keys():
		if running.size()>=MAX_REBUILDS: return
		if running.has(key) or swapping.has(key) or not world.terrain.has(key): continue
		var body: StaticBody3D = world.terrain[key]
		if body.get_meta("staging",true): continue
		var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
		var windows := world.runtime.windows(coord)
		var window: Dictionary = windows.edits
		var flows: Dictionary = windows.water
		var previous: Dictionary = (body.get_meta("mesh_data") as Dictionary).get("pieces",{})
		var only: Array = dirty[key].keys()
		var ring: Dictionary = (body.get_meta("mesh_data") as Dictionary).get("ring",{})
		dirty.erase(key)
		# The water this rebuild's window shows fresh goes with it: a later
		# edit's water waits for the rebuild launched after it.
		var moved := water_moves.take(key)
		if previous.is_empty() or ring.is_empty():
			# Without cached pieces or ring the whole chunk is rebuilt at once.
			var out := {}
			var task := WorkerThreadPool.add_task(ChunkRuntimeCoordinator.rebuild.bind(world.runtime.generator,coord,window,flows,[],previous,out))
			running[key] = {"task":task,"group":false,"out":out,"body":body,"window":window,"flows":flows,"moved":moved,"only":[],"started":Time.get_ticks_usec()}
			continue
		# One worker job per dirty cell, spread over every core.
		var into := []
		for i in range(only.size()): into.append({})
		var group := WorkerThreadPool.add_group_task(ChunkRuntimeCoordinator.rebuild_cell.bind(ring,coord,world.runtime.generator.edge_seed(),window,flows,only,into),only.size())
		running[key] = {"task":group,"group":true,"into":into,"previous":previous,"ring":ring,"body":body,"window":window,"flows":flows,"moved":moved,"only":only,"started":Time.get_ticks_usec()}

func collect() -> void:
	for key: String in running.keys():
		var job: Dictionary = running[key]
		if job.group:
			if not WorkerThreadPool.is_group_task_completed(job.task): continue
			WorkerThreadPool.wait_for_group_task_completion(job.task)
		else:
			if not WorkerThreadPool.is_task_completed(job.task): continue
			WorkerThreadPool.wait_for_task_completion(job.task)
		running.erase(key)
		# The chunk was evicted while its worker ran (its body may be freed).
		if not is_instance_valid(job.body) or world.terrain.get(key)!=job.body: continue
		var body: StaticBody3D = job.body
		last_rebuild_ms = (Time.get_ticks_usec()-int(job.started))/1000.0
		if job.group:
			var pieces: Dictionary = (job.previous as Dictionary).duplicate()
			for index in range((job.only as Array).size()): pieces[job.only[index]] = job.into[index]
			var merged := TerrainContourMesher.merge(pieces)
			merged["pieces"] = pieces
			merged["ring"] = job.ring
			job["out"] = {"mesh":merged}
		swapping[key] = true
		world.queue_job("swap",key,func() -> void:
			swapping.erase(key)
			TerrainPresenter.swap(body,job.out.mesh,job.window,job.only,job.flows,job.moved.fill,job.moved.drain)
			world.shadows.refresh(key)
			body.set_meta("edits",job.window)
			body.set_meta("flows",job.flows)
			world.prop_field.hide_cover(body)
			if not dirty.has(key) and not running.has(key): world.prop_field.regrow(key,body)
			var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
			world.cover.queue(body,coord)
			# A home's cut caps the new ground with it.
			if world.structure_view!=null: world.structure_view.cutaway.ground_swapped(Vector2i(coord.x,coord.y))
			if edit_started.has(key):
				last_edit_latency_ms = (Time.get_ticks_usec()-int(edit_started[key]))/1000.0
				edit_started.erase(key),true)

func index_edited_cells() -> void:
	edited_cells.clear()
	for owner: Vector2i in world.edits.chunks:
		for local: Vector2i in world.edits.chunks[owner].columns:
			var column: Vector2i = owner*TerrainEdits.CHUNK_COLUMNS+local
			edited_cells[Vector2i(floori(column.x/4.0),floori(column.y/4.0))] = true

## True while the chunk `key` waits for or runs a re-mesh (props an undo
## brings back wait for the new ground).
func remeshing(key: String) -> bool:
	return dirty.has(key) or running.has(key) or swapping.has(key)

## True while an edit is still being re-meshed or swapped in.
func settled() -> bool:
	return dirty.is_empty() and running.is_empty() and swapping.is_empty() and edit_started.is_empty()

## The chunk `key` was evicted: its waiting re-mesh state goes with it.
func forget(key: String) -> void:
	swapping.erase(key)
	edit_started.erase(key)
	dirty.erase(key)
	water_moves.forget(key)

## A load animates nothing: the waiting water moves go, and rebuilds already
## under way show none either.
func clear_water_moves() -> void:
	water_moves.clear()
	for job: Dictionary in running.values(): job.moved = {"fill":{},"drain":{}}

## The world fell back: all re-mesh state is dropped (the caller has waited
## for the running workers).
func reset() -> void:
	running.clear()
	dirty.clear()
	swapping.clear()
	edit_started.clear()
	water_moves.clear()
