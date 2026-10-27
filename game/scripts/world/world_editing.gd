class_name WorldEditing
extends RefCounted
## A world's edit intents (split from GeneratedWorld in A4.8 part 8 by the
## ~600-line rule): an intent goes to its authority (terrain, structures,
## undo), and an accepted one brings the world up to date: the re-mesh of
## what it reaches, the props it took or gave back, the cave's finds it
## mined and the listeners' signals. Reloading the saved edits ("load last
## save") lives here too. Static functions over the world, no back
## reference; GeneratedWorld keeps the public entry points.

## Validates and applies one terrain edit intent (TerrainEditAuthority);
## `by_world` for the world's own edits (submit_as_world).
static func edit(world: GeneratedWorld, intent: Dictionary, by_world: bool) -> Dictionary:
	if world.authority==null or world.status!="READY": return {"ok":false,"reason":"not_ready","revision":-1,"changed":[]}
	var result := world.authority.submit_as_world(intent) if by_world else world.authority.submit(intent)
	if result.ok:
		for key: String in result.get("removed_props",[]): world.prop_field.drop(key)
		world.rebuilds.schedule(result.changed,result.flowed,result.hollowed)
		world.terrain_edited.emit(result)
		_mined(world,result.get("removed_props",[]),str(result.get("actor","")))
	return result

## A4.5: validates and applies an undo/redo intent (WorldUndo) and brings
## the terrain, structures and props it touched up to date.
static func undo(world: GeneratedWorld, intent: Dictionary) -> Dictionary:
	if world.undo==null or world.status!="READY": return WorldUndo.reject("not_ready")
	var result := world.undo.submit(intent)
	if not result.ok: return result
	for key: String in result.removed_props: world.prop_field.drop(key)
	world.rebuilds.schedule(result.changed,result.flowed,result.hollowed)
	world.prop_field.queue_regrow(result.regrow)
	_mined(world,result.removed_props,str(intent.get("actor","")))
	if not (result.chunks as Array).is_empty(): world.structures_changed.emit({"chunks":result.chunks})
	return result

## Holds the water back while the parts of `owner`'s gesture are submitted
## (a held right click breaking cell after cell, TerrainEditAuthority.hold_flow).
static func hold_water(world: GeneratedWorld, owner: String) -> void:
	if world.authority!=null: world.authority.hold_flow(owner)

## Ends `owner`'s hold: once none is left the held water is solved once over
## what the parts touched and the water it moved is re-meshed.
static func release_water(world: GeneratedWorld, owner: String) -> void:
	if world.authority==null: return
	var flowed := world.authority.release_flow(owner)
	if not flowed.is_empty(): world.rebuilds.schedule([],flowed)

## True while the chunk holding `column` is being rebuilt after an edit: its
## terrain re-mesh waits, runs or waits to swap in, or its structures' build
## is on its way. What is drawn and collides there is the old state until then.
static func settling(world: GeneratedWorld, column: Vector2i) -> bool:
	var at := Vector3((float(column.x)+0.5)*TerrainEdits.COLUMN_METRES,0.0,(float(column.y)+0.5)*TerrainEdits.COLUMN_METRES)
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(at))
	if world.rebuilds!=null and world.rebuilds.pending(key): return true
	return world.structure_view!=null and world.structure_view.building(key)

## Validates and applies one structure intent (StructureAuthority).
static func structure(world: GeneratedWorld, intent: Dictionary) -> Dictionary:
	if world.builds==null or world.status!="READY": return StructureAuthority.reject("not_ready")
	var result := world.builds.submit(intent)
	if result.ok:
		world.rebuilds.schedule([],result.flowed)
		world.structures_changed.emit(result)
	return result

## Drops unsaved edits and re-reads the saved ones ("load last save").
static func reload_saved(world: GeneratedWorld) -> Dictionary:
	if world.edits_folder.is_empty():
		world.edits.chunks.clear()
		world.edits.revision = 0
		world.hollows.clear()
	else:
		var loaded := RegionCommit.recover(world.edits_folder)
		if loaded.ok: loaded = world.edits.load_folder(world.edits_folder)
		if loaded.ok: loaded = world.structures.load_folder(world.edits_folder)
		if loaded.ok: loaded = world.hollows.load_folder(world.edits_folder)
		if loaded.ok and world.authority!=null:
			var unfit := TerrainHollowOps.mismatch(world.authority)
			if not unfit.is_empty(): loaded = {"ok":false,"message":unfit}
		if not loaded.ok: return loaded
	if world.edits_folder.is_empty(): world.structures.load_folder("")
	if world.undo!=null: world.undo.clear()
	world.edits.revision = maxi(world.edits.revision,maxi(world.structures.revision,world.hollows.revision))
	if world.structure_view!=null: world.structure_view.rebuild_all()
	world.rebuilds.index_edited_cells()
	world.water.solve_all()
	# A load animates nothing, in a rebuild already under way either.
	world.rebuilds.clear_water_moves()
	for key: String in world.terrain:
		world.rebuilds.mark_dirty(key,world.rebuilds.all_cells(ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)))
	return {"ok":true,"message":""}

## Tells who listens which of the removed props were this cave's ore veins.
static func _mined(world: GeneratedWorld, keys: Array, actor: String) -> void:
	if world.finds==null: return
	for key: Variant in keys:
		var find := world.finds.by_key(str(key))
		if not find.is_empty(): world.find_mined.emit(find,actor)
