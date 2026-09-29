class_name WorldPropField
extends RefCounted
## Props and world finds of the resident chunks (split out of
## GeneratedWorld in A4.5): placing the scatter, rift remnants, shape
## splinters and Ancient traces on their chunk's ground (job by job), the
## columns solid props block for edits, the dissolvable ones by key and
## column, dropping dissolved ones, cover plants hidden by edits, and props
## an undo brings back once their ground is re-meshed.

var world: GeneratedWorld

## Props narrower than this still block edits under their foot.
const MIN_PROP_RADIUS := 0.25

## Extra glades kept free of props (e.g. the starter Moosling): [position, radius].
var clearings: Array = []
## Columns solid props block (count per column) and per chunk key.
var _prop_columns := {}
var _chunk_props := {}
## Dissolvable props and rift remnants (A3): key -> {key, node, prop, chunk,
## columns, remnant}; column -> keys standing on it; chunk key -> keys.
var _props_by_key := {}
var _column_keys := {}
var _chunk_keys := {}

## Chunk key -> {prop key: true}: props an undo brings back once the
## chunk's ground is re-meshed.
var _regrowing := {}

## Props go through the job queue one by one (ray + node per prop). `only`
## (prop keys) places just those again (undo) and keeps the chunk's others.
func place(body: StaticBody3D, coord: ChunkCoord, only: Dictionary = {}) -> void:
	var key: String = body.get_meta("chunk_key")
	if only.is_empty():
		_chunk_props[key] = []
		_chunk_keys[key] = []
	var chunk := Vector2i(coord.x,coord.y)
	for candidate: Dictionary in WorldPropScatter.candidates(world.runtime.seed,world.props,coord,world.spawn_anchor,GeneratedWorld.SPAWN_CLEARING_METRES,_prop_biome,_spacing_biome):
		if not only.is_empty() and not only.has(str(candidate.key)): continue
		world.queue_job("prop",func() -> void:
			if world.terrain.get(key)!=body: return
			# Dissolved props never regrow (A3).
			if world.edits.is_removed(chunk,str(candidate.key)): return
			if in_clearing(candidate.x,candidate.z) or not world.is_open_ground(candidate.x,candidate.z): return
			# Nothing grows under a plate.
			if not world.structures.plate_levels(TerrainEdits.column_at(candidate.x,candidate.z)).is_empty(): return
			var hit := world.terrain_ray(candidate.x,candidate.z)
			if hit.is_empty() or hit.collider!=body: return
			# Children of the chunk body, so eviction frees them with their ground.
			var prop := WorldPropScatter.build(candidate,hit.position.y)
			var leaves := TreeLeafEmitter.create(candidate.prop,world.props,str(world.cell_at(candidate.x,candidate.z).get("biome","")),candidate.x,candidate.z)
			if leaves!=null: prop.add_child(leaves)
			body.add_child(prop)
			var claimed := _claim_prop_columns(key,candidate)
			if not MaterialRegistry.prop_yield(candidate.prop).is_empty():
				if claimed.is_empty(): claimed.append(TerrainEdits.column_at(candidate.x,candidate.z))
				_register_prop(key,{"key":str(candidate.key),"node":prop,"prop":candidate.prop,"chunk":chunk,"columns":claimed,"remnant":{}}))
	var remnant := WorldRemnants.candidate(world.runtime.seed,coord)
	if not remnant.is_empty() and (only.is_empty() or only.has(remnant.key)) and not world.edits.is_removed(chunk,remnant.key):
		world.queue_job("remnant",func() -> void:
			if world.terrain.get(key)!=body: return
			if in_clearing(remnant.x,remnant.z) or not world.is_open_ground(remnant.x,remnant.z): return
			if not world.structures.plate_levels(TerrainEdits.column_at(remnant.x,remnant.z)).is_empty(): return
			var hit := world.terrain_ray(remnant.x,remnant.z)
			if hit.is_empty() or hit.collider!=body: return
			remnant["ancient"] = WorldRemnants.ancient_for(str(world.cell_at(remnant.x,remnant.z).get("biome","")))
			var node := RiftFx.make_remnant(remnant.kind,int(remnant.seed),str(AncientRegistry.data(remnant.ancient).get("force","")))
			node.position = hit.position-body.global_position
			node.set_meta("remnant_key",remnant.key)
			body.add_child(node)
			_register_prop(key,{"key":remnant.key,"node":node,"prop":{},"chunk":chunk,
				"columns":[TerrainEdits.column_at(remnant.x,remnant.z)],"remnant":remnant}))
	# A4.5 shape splinters of their own (rare).
	var splinter := WorldRemnants.splinter_candidate(world.runtime.seed,coord)
	if not splinter.is_empty() and (only.is_empty() or only.has(splinter.key)) and not world.edits.is_removed(chunk,splinter.key):
		world.queue_job("splinter",func() -> void:
			if world.terrain.get(key)!=body: return
			if in_clearing(splinter.x,splinter.z) or not world.is_open_ground(splinter.x,splinter.z): return
			var hit := world.terrain_ray(splinter.x,splinter.z)
			if hit.is_empty() or hit.collider!=body: return
			var node := RiftFx.make_remnant("splinter",int(splinter.seed))
			node.position = hit.position-body.global_position
			node.scale = Vector3.ONE*0.6
			node.set_meta("remnant_key",splinter.key)
			body.add_child(node)
			_register_prop(key,{"key":splinter.key,"node":node,"prop":{},"chunk":chunk,
				"columns":[TerrainEdits.column_at(splinter.x,splinter.z)],"remnant":splinter}))
	# Ancient trace sites: only once their pipeline art is in the catalogue.
	var trace := WorldRemnants.trace_candidate(world.runtime.seed,coord,_spacing_biome)
	if only.is_empty() and not trace.is_empty() and not world.props.by_id(trace.prop_id).is_empty() and not world.edits.is_removed(chunk,trace.key):
		world.queue_job("trace",func() -> void:
			if world.terrain.get(key)!=body: return
			if in_clearing(trace.x,trace.z) or not world.is_open_ground(trace.x,trace.z): return
			var hit := world.terrain_ray(trace.x,trace.z)
			if hit.is_empty() or hit.collider!=body: return
			var prop: Dictionary = world.props.by_id(trace.prop_id)
			var node := WorldPropScatter.build({"prop":prop,"x":trace.x,"z":trace.z,"flip":false,"key":trace.key,
				"biome":str(world.cell_at(trace.x,trace.z).get("biome",""))},hit.position.y)
			var sprite_height: float = WorldPropScatter.row_metres(prop)*float((prop.texture as Texture2D).get_height())
			AncientTrace.attach(node,str(trace.ancient),sprite_height)
			body.add_child(node))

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
func drop(key: String) -> void:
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
	if entry.is_empty() or not is_instance_valid(entry.node) or world.edits.is_removed(entry.chunk,key): return {}
	var node: Node3D = entry.node
	# Cover plants hidden by an edit under them are gone (no fibre from them).
	if not node.visible: return {}
	return {"key":key,"chunk":entry.chunk,"position":node.global_position,"columns":entry.columns,
		"yield":MaterialRegistry.prop_yield(entry.prop),"find":entry.remnant}

func blocks(column: Vector2i) -> bool:
	return _prop_columns.has(column)

## Biome of open ground for props, "" where none may stand: bare patches
## stay free of props (TerrainBare, "never at props").
func _prop_biome(x: float, z: float) -> String:
	if not world.is_open_ground(x,z): return ""
	var biome := str(world.cell_at(x,z).get("biome",""))
	return "" if TerrainBare.bare_at(biome,x,z) else biome

## Biome from the deterministic terrain field alone (no chunk residency), so
## prop spacing against neighbouring chunks never depends on load order.
var _spacing_field: TerracedWorldGenerator.Field

func _spacing_biome(x: float, z: float) -> String:
	# One cached field (noise setup is costly); dropped when its memo grows large.
	if _spacing_field==null or _spacing_field.shapes.size()+_spacing_field.smooths.size()>60000:
		_spacing_field = TerracedWorldGenerator.Field.new(world.runtime.generator)
	# Climate only: no levels, streams or landmarks are needed for the biome.
	var cx := floori(x/_spacing_field.metres)
	var cy := floori(z/_spacing_field.metres)
	return "" if _spacing_field.is_water(cx,cy) or _spacing_field.bank(cx,cy) else _spacing_field.climate(cx,cy)

func in_clearing(x: float, z: float) -> bool:
	for clearing: Array in clearings:
		if Vector2(x-clearing[0].x,z-clearing[0].z).length()<float(clearing[1]): return true
	return false

## Non-solid cover plants on edited columns disappear with the old ground
## (and come back when an undo leaves the column unedited again).
func hide_cover(body: StaticBody3D) -> void:
	for child: Node in body.get_children():
		if not child.has_meta("prop_id") or not child is Node3D: continue
		var node := child as Node3D
		node.visible = not world.edits.has_column(TerrainEdits.column_at(node.position.x,node.position.z))

## Places the props an undo brought back in a resident chunk.
func regrow(key: String, body: StaticBody3D) -> void:
	var only: Dictionary = _regrowing.get(key,{})
	_regrowing.erase(key)
	if not only.is_empty(): place(body,ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD),only)

## Dissolvable prop/remnant keys standing on a column (TerrainEditAuthority.prop_keys).
func keys_on(column: Vector2i) -> Array:
	return _column_keys.get(column,[])

## Forgets an evicted chunk's props, blocked columns and pending regrowth.
func detach(key: String) -> void:
	_regrowing.erase(key)
	for column: Vector2i in _chunk_props.get(key,[]):
		var count: int = _prop_columns.get(column,0)-1
		if count<=0: _prop_columns.erase(column)
		else: _prop_columns[column] = count
	_chunk_props.erase(key)
	for prop_key: String in _chunk_keys.get(key,[]): _forget_prop(prop_key)
	_chunk_keys.erase(key)

## Props an undo brought back ([[chunk, key]]): placed now in resident
## chunks whose ground is settled, else after their re-mesh (regrow).
func queue_regrow(entries: Array) -> void:
	for entry: Array in entries:
		var chunk: Vector2i = entry[0]
		var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
		if not world.terrain.has(key): continue
		if not _regrowing.has(key): _regrowing[key] = {}
		_regrowing[key][entry[1]] = true
	for key: String in _regrowing.keys():
		if not world.remeshing(key): regrow(key,world.terrain[key])
