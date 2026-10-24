class_name WorldPropField
extends RefCounted
## Props and world finds of the resident chunks (split out of
## GeneratedWorld in A4.5): placing the scatter, rift remnants, shape
## splinters, Ancient traces, ruins and water plants on their chunk's ground
## (job by job), the columns solid props block for edits, the dissolvable
## ones by key and column, dropping dissolved ones, cover and water plants
## hidden by edits, and props an undo brings back once their ground is
## re-meshed.

var world: GeneratedWorld

## Props narrower than this still block edits under their foot.
const MIN_PROP_RADIUS := 0.25
## A water plant's node carries its spot (WorldWaterPlants.spot) under this meta.
const WATER_META := "water_spot"
## A prop a passing body touches carries WorldPropScatter.touch_of under
## this meta; they are found by the TOUCH_CELL (m) they stand in. A bush
## slows a body within BUSH_CORE of its reach (WorldGait).
const TOUCH_META := "touch"
const TOUCH_CELL := 2.0
const BUSH_CORE := 0.75

## Extra glades kept free of props (e.g. the starter Moosling): [position, radius].
var clearings: Array = []
## Columns solid props block (count per column) and per chunk key.
var _prop_columns := {}
var _chunk_props := {}
## A cave's warden chamber, planned once per cave: {cave, of: CaveChamber.of}.
var _chamber := {}
## Dissolvable props and rift remnants (A3): key -> {key, node, prop, chunk,
## columns, remnant, and for an ore vein its yield}; column -> keys standing
## on it; chunk key -> keys.
var _props_by_key := {}
var _column_keys := {}
var _chunk_keys := {}

## Chunk key -> {prop key: true}: props an undo brings back once the
## chunk's ground is re-meshed.
var _regrowing := {}
## Touchable props: touch cell -> [node], and chunk key -> [[cell, node]].
var _touch_cells := {}
var _chunk_touch := {}

## What the scatter's spacing rule reads of the chunks round a placed one
## (WorldPropScatter.candidates), kept while the world walks on: at most
## SCATTER_MEMO_CHUNKS chunks, then it starts over.
const SCATTER_MEMO_CHUNKS := 128
var _scatter_known := {}

## Diagnostics: the parts (ms) of the last place(), for the world's
## place_peak_parts.
var last_parts := {}
## Water plans: the chunks waiting ({key, body, coord, chunk, sites, ruins}),
## the one on the worker (+ task, out; empty when none) and the worker's own
## tools (_plan_water).
var _water_waiting: Array[Dictionary] = []
var _water_plan: Dictionary = {}
var _water_tools := {}
## A field of the natural terrain is dropped when its memo holds this much.
const FIELD_MEMO := 60000

func _scatter_memo() -> Dictionary:
	if _scatter_known.size()>SCATTER_MEMO_CHUNKS: _scatter_known.clear()
	return _scatter_known

## The scatter's candidates of a chunk that stand in the live world. A chunk
## planned on its generation task (WorldPropPlan) only passes the live tests
## here; one built without a plan (tests, tools, another catalogue) is
## planned at once as before.
func scatter_candidates(body: StaticBody3D, coord: ChunkCoord) -> Array[Dictionary]:
	var plan := _plan_of(body)
	if not plan.is_empty(): return WorldPropPlan.standing(world,plan[WorldPropPlan.SCATTER])
	return WorldPropScatter.candidates(world.runtime.seed,world.props,coord,world.spawn_anchor,GeneratedWorld.SPAWN_CLEARING_METRES,_prop_biome,_spacing_biome,WorldGroves.enabled(),_scatter_memo())

## The plan a chunk came with (WorldPropPlan.plan), {} without one or when
## it was made from another catalogue than the world's.
func _plan_of(body: StaticBody3D) -> Dictionary:
	var planner := world.runtime.prop_plan
	if planner==null or planner.catalog!=world.props or not body.has_meta(WorldPropPlan.META): return {}
	return body.get_meta(WorldPropPlan.META)

## The ruin pieces in and round a chunk and the sites near it, from its plan
## or, without one, searched at once: [pieces, sites].
func ruins_near(body: StaticBody3D, coord: ChunkCoord) -> Array:
	var plan := _plan_of(body)
	if not plan.is_empty(): return [plan[WorldPropPlan.RUINS],plan[WorldPropPlan.SITES]]
	return [RuinSites.pieces(world.runtime.seed,_field(),world.props,coord,RuinSites.PIECE_CLEAR+RuinSites.TREE_CROWN),
		RuinSites.sites_near(world.runtime.seed,_field(),world.props,coord)]

## Props go through the job queue one by one (ray + node per prop), as jobs
## of their chunk (evicting it drops the waiting ones). `only` (prop keys)
## places just those again (undo) and keeps the chunk's others.
func place(body: StaticBody3D, coord: ChunkCoord, only: Dictionary = {}) -> void:
	var began := Time.get_ticks_usec()
	var key: String = body.get_meta("chunk_key")
	if only.is_empty():
		_chunk_props[key] = []
		_chunk_keys[key] = []
		_forget_touch(key)
	var chunk := Vector2i(coord.x,coord.y)
	# A cave's rock carries none of the overworld's props, only its finds, its
	# warden chamber's pillars and its lava pools' light.
	if world.cave!=null:
		_place_finds(body,key,chunk,only)
		if only.is_empty():
			_place_pillars(body,key,chunk)
			_place_lava_lights(body,key,chunk)
		return
	var ruins: Array[Dictionary] = []
	var sites: Array[Vector2] = []
	# An undo (`only`) leaves the ruins alone: they never dissolve, and the
	# props it brings back stood clear of them before.
	if only.is_empty():
		# No ruin piece stands in the spawn clearing (the scatter keeps it free itself).
		var near := ruins_near(body,coord)
		ruins.assign((near[0] as Array).filter(
			func(piece: Dictionary) -> bool: return Vector2(piece.x-world.spawn_anchor.x,piece.z-world.spawn_anchor.z).length()>=GeneratedWorld.SPAWN_CLEARING_METRES))
		sites.assign(near[1])
	var ruined := Time.get_ticks_usec()
	for candidate: Dictionary in scatter_candidates(body,coord):
		if not only.is_empty() and not only.has(str(candidate.key)): continue
		world.queue_job("prop",key,func() -> void:
			# Dissolved props never regrow (A3).
			if world.edits.is_removed(chunk,str(candidate.key)): return
			if RuinSites.keeps_clear(sites,ruins,candidate.x,candidate.z,candidate.prop.category=="tree"): return
			var hit := _standing_hit(body,candidate.x,candidate.z)
			if hit.is_empty(): return
			# Children of the chunk body, so eviction frees them with their ground.
			var prop := WorldPropScatter.build(candidate,hit.position.y)
			body.add_child(prop)
			_note_touch(key,prop,candidate.prop)
			var claimed := _claim_prop_columns(key,candidate)
			if not MaterialRegistry.prop_yield(candidate.prop).is_empty():
				if claimed.is_empty(): claimed.append(TerrainEdits.column_at(candidate.x,candidate.z))
				_register_prop(key,{"key":str(candidate.key),"node":prop,"prop":candidate.prop,"chunk":chunk,"columns":claimed,"remnant":{}}))
	var scattered := Time.get_ticks_usec()
	if only.is_empty():
		# A chunk's water plants are planned on a worker (_plan_water).
		if world.authority!=null and world.props.has_water_plants():
			_water_waiting.append({"key":key,"body":body,"coord":coord,"chunk":chunk,"sites":sites,"ruins":ruins})
			_start_water()
	else:
		var plants := _waters()
		for candidate: Dictionary in plants.candidates(coord) if plants!=null else []:
			if only.has(str(candidate.key)): _queue_water(body,key,chunk,candidate,sites,ruins)
	var watered := Time.get_ticks_usec()
	var remnant := WorldRemnants.candidate(world.runtime.seed,coord)
	if not remnant.is_empty() and (only.is_empty() or only.has(remnant.key)) and not world.edits.is_removed(chunk,remnant.key):
		world.queue_job("remnant",key,func() -> void:
			if RuinSites.keeps_clear(sites,ruins,remnant.x,remnant.z): return
			var hit := _standing_hit(body,remnant.x,remnant.z)
			if hit.is_empty(): return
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
		world.queue_job("splinter",key,func() -> void:
			if RuinSites.keeps_clear(sites,ruins,splinter.x,splinter.z): return
			var hit := _standing_hit(body,splinter.x,splinter.z,false)
			if hit.is_empty(): return
			var node := RiftFx.make_remnant("splinter",int(splinter.seed))
			node.position = hit.position-body.global_position
			node.scale = Vector3.ONE*0.6
			node.set_meta("remnant_key",splinter.key)
			body.add_child(node)
			_register_prop(key,{"key":splinter.key,"node":node,"prop":{},"chunk":chunk,
				"columns":[TerrainEdits.column_at(splinter.x,splinter.z)],"remnant":splinter}))
	var remnants := Time.get_ticks_usec()
	# Ruins (protected: they block edits under their foot and never dissolve).
	for piece: Dictionary in ruins:
		if not piece.own: continue
		world.queue_job("ruin",key,func() -> void:
			var hit := _standing_hit(body,piece.x,piece.z)
			if hit.is_empty(): return
			var node := WorldPropScatter.build(piece,hit.position.y)
			if piece.prop.crystal_mask!=null: node.add_to_group(RuinSites.GLOW_GROUP)
			body.add_child(node)
			_claim_prop_columns(key,piece))
	# Ancient trace sites: only once their pipeline art is in the catalogue.
	var pieced := Time.get_ticks_usec()
	var trace := WorldRemnants.trace_candidate(world.runtime.seed,coord,_spacing_biome)
	if only.is_empty() and not trace.is_empty() and not world.props.by_id(trace.prop_id).is_empty() and not world.edits.is_removed(chunk,trace.key):
		world.queue_job("trace",key,func() -> void:
			if RuinSites.keeps_clear(sites,ruins,trace.x,trace.z): return
			var hit := _standing_hit(body,trace.x,trace.z,false)
			if hit.is_empty(): return
			var prop: Dictionary = world.props.by_id(trace.prop_id)
			var node := WorldPropScatter.build({"prop":prop,"x":trace.x,"z":trace.z,"flip":false,"key":trace.key,
				"biome":str(world.cell_at(trace.x,trace.z).get("biome",""))},hit.position.y)
			var sprite_height: float = WorldPropScatter.row_metres(prop)*float((prop.texture as Texture2D).get_height())
			AncientTrace.attach(node,str(trace.ancient),sprite_height)
			body.add_child(node))
	last_parts = {"ruin sites":(ruined-began)/1000.0,"scatter":(scattered-ruined)/1000.0,"water":(watered-scattered)/1000.0,
		"remnants":(remnants-watered)/1000.0,"ruin jobs":(pieced-remnants)/1000.0,"trace":(Time.get_ticks_usec()-pieced)/1000.0}

## A cave chunk's finds (CaveFinds) on the ground as it stands: each blocks
## the column under it; an ore vein dissolves like a rock and yields its ore.
func _place_finds(body: StaticBody3D, key: String, chunk: Vector2i, only: Dictionary) -> void:
	if world.finds==null: return
	for find: Dictionary in world.finds.in_chunk(chunk):
		var find_key := str(find.key)
		if not only.is_empty() and not only.has(find_key): continue
		world.queue_job("prop",key,func() -> void:
			if world.edits.is_removed(chunk,find_key): return
			var column := TerrainEdits.column_at(find.x,find.z)
			var node := CaveFindLook.build(find)
			node.position = Vector3(find.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,find.z)-body.global_position
			node.set_meta("find_key",find_key)
			body.add_child(node)
			_prop_columns[column] = int(_prop_columns.get(column,0))+1
			_chunk_props[key].append(column)
			if str(find.kind)!=CaveFinds.ORE: return
			_register_prop(key,{"key":find_key,"node":node,"prop":{"category":CaveFinds.ORE},"chunk":chunk,"columns":[column],
				"remnant":{},"yield":{str(find.ore):int(find.units)}}))

## The pillars of a cave's warden chamber (CaveChamber) that stand on this
## chunk, on the ground as it is: protected like ruins (they block the
## columns under them and never dissolve; user 2026-10-16), none under a
## plate.
func _place_pillars(body: StaticBody3D, key: String, chunk: Vector2i) -> void:
	if world.finds==null: return
	if _chamber.is_empty() or _chamber.get("cave")!=world.cave: _chamber = {"cave":world.cave,"of":CaveChamber.of(world.runtime.seed,world.finds)}
	var chamber: Dictionary = _chamber.of
	var pillars: Array = chamber.get("pillars",[])
	for index in range(pillars.size()):
		var spot: Vector2 = pillars[index]
		if CaveChamber.chunk_of(spot)!=chunk: continue
		world.queue_job("prop",key,func() -> void:
			var column := TerrainEdits.column_at(spot.x,spot.y)
			if _plated(column): return
			var node := CavePillarLook.build(Vector3(spot.x,float(world.authority.height(column))*TerrainEdits.STEP_METRES,spot.y)-body.global_position,index)
			body.add_child(node)
			_claim_disc(key,spot,CaveChamber.PILLAR_RADIUS))

## The warm lights of a cave's lava pools (CaveLavaLight) whose melt lies on
## this chunk, over the pool's floor; each goes with the cave cut by a
## marker on that floor (CutawayPieces.follow).
func _place_lava_lights(body: StaticBody3D, key: String, chunk: Vector2i) -> void:
	if world.cave.waters==null: return
	for pool: Dictionary in world.cave.waters.pools:
		var centre: Vector2 = pool.centre
		if Vector2i(floori(centre.x/CaveFinds.CHUNK),floori(centre.y/CaveFinds.CHUNK))!=chunk: continue
		world.queue_job("prop",key,func() -> void:
			var ground := Node3D.new()
			ground.name = "LavaPool"
			ground.position = Vector3(centre.x,float(pool.level)*TerrainEdits.STEP_METRES,centre.y)-body.global_position
			body.add_child(ground)
			var light := CaveLavaLight.build(pool,world.water)
			light.position.y = CaveLavaLight.LIFT
			ground.add_child(light)
			CutawayPieces.follow(light,ground))

## Blocks the columns a disc of `radius` round `centre` touches for edits,
## as a prop of chunk `key`; returns them.
func _claim_disc(key: String, centre: Vector2, radius: float) -> Array:
	var claimed := []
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

## True when a plate lies on or over a column's ground (nothing grows or
## stands there); a block in a tunnel under the land leaves its props alone
## (A4.8 part 8, build-rework.md §2.6).
func _plated(column: Vector2i) -> bool:
	var levels: Array = world.structures.plate_levels(column)
	if levels.is_empty(): return false
	var ground := world.authority.height(column) if world.authority!=null else TerrainEdits.MIN_HEIGHT
	for bottom: int in levels:
		if bottom>=ground: return true
	return false

## The terrain hit under (x, z) where something may stand on this chunk:
## open ground outside the clearings, on the chunk's own body and, with
## `plates`, not under a plate (nothing grows there). {} elsewhere.
func _standing_hit(body: StaticBody3D, x: float, z: float, plates := true) -> Dictionary:
	if in_clearing(x,z) or _on_rift(body,x,z) or not world.is_open_ground(x,z): return {}
	if plates and _plated(TerrainEdits.column_at(x,z)): return {}
	var hit := world.terrain_ray(x,z)
	return hit if not hit.is_empty() and hit.collider==body else {}

## A water plant of a chunk (WorldWaterPlants) on its natural water: a
## floating one on the surface, the others on the ground the terrain gives
## under their spot. Like a cover plant it can be dissolved, and it never
## regrows.
func _queue_water(body: StaticBody3D, key: String, chunk: Vector2i, candidate: Dictionary, sites: Array[Vector2], ruins: Array[Dictionary]) -> void:
	world.queue_job("prop",key,func() -> void: _place_water(body,key,chunk,candidate,sites,ruins))

## Starts the next waiting chunk's water plan when the worker is free.
func _start_water() -> void:
	if not _water_plan.is_empty() or _water_waiting.is_empty(): return
	_water_plan = _water_waiting.pop_front()
	var out := {}
	_water_plan["out"] = out
	_water_plan["task"] = WorkerThreadPool.add_task(_plan_water.bind(world.runtime.seed,world.props,world.runtime.generator,_water_tools,_water_plan.coord,out))

## Worker: a chunk's water plants (WorldWaterPlants.candidates reads the
## seed, the catalogue and the natural terrain alone, never the live world).
## `tools` holds the worker's own field and natural terrain: they fill
## caches while they read, so the main thread's are never shared; one plan
## runs at a time. Fills only its own `out`.
static func _plan_water(seed: WorldSeed, catalog: WorldPropCatalog, generator: TerracedWorldGenerator, tools: Dictionary, coord: ChunkCoord, out: Dictionary) -> void:
	var plants: WorldWaterPlants = tools.get("plants")
	if plants==null or plants.field.shapes.size()+plants.field.smooths.size()>FIELD_MEMO:
		plants = WorldWaterPlants.create(seed,catalog,TerracedWorldGenerator.Field.new(generator),TerrainNaturalField.create(generator))
		tools["plants"] = plants
	out["candidates"] = plants.candidates(coord) if plants!=null else []

## Takes a finished water plan (each frame): its plants become prop jobs of
## their chunk, unless it left meanwhile.
func collect() -> void:
	if _water_plan.is_empty() or not WorkerThreadPool.is_task_completed(_water_plan.task): return
	var plan := _water_plan
	_water_plan = {}
	WorkerThreadPool.wait_for_task_completion(plan.task)
	if is_instance_valid(plan.body) and world.terrain.get(plan.key)==plan.body:
		for candidate: Dictionary in plan.out.candidates: _queue_water(plan.body,plan.key,plan.chunk,candidate,plan.sites,plan.ruins)
	_start_water()

## Chunks whose water plants are still being planned.
func plans_open() -> int:
	return _water_waiting.size()+(0 if _water_plan.is_empty() else 1)

## Ends the planning (the world closes): a started task is waited for.
func shut() -> void:
	_water_waiting.clear()
	if not _water_plan.is_empty(): WorkerThreadPool.wait_for_task_completion(_water_plan.task)
	_water_plan = {}

func _place_water(body: StaticBody3D, key: String, chunk: Vector2i, candidate: Dictionary, sites: Array[Vector2], ruins: Array[Dictionary]) -> void:
	if world.edits.is_removed(chunk,str(candidate.key)) or in_clearing(candidate.x,candidate.z) or _on_rift(body,candidate.x,candidate.z): return
	if RuinSites.keeps_clear(sites,ruins,candidate.x,candidate.z): return
	var column := TerrainEdits.column_at(candidate.x,candidate.z)
	if _plated(column): return
	var y := WorldWaterPlants.surface_y(candidate.water)
	if str(candidate.habitat)!=WorldWaterPlants.AFLOAT:
		var hit := world.terrain_ray(candidate.x,candidate.z)
		if hit.is_empty() or hit.collider!=body: return
		y = hit.position.y
	var prop := WorldPropScatter.build(candidate,y)
	prop.set_meta(WATER_META,candidate.water)
	body.add_child(prop)
	_note_touch(key,prop,candidate.prop)
	prop.visible = _water_stays(body,prop)
	if not MaterialRegistry.prop_yield(candidate.prop).is_empty():
		_register_prop(key,{"key":str(candidate.key),"node":prop,"prop":candidate.prop,"chunk":chunk,"columns":[column],"remnant":{}})

## Whether a water plant still stands in what it grew in (user 2026-10-08:
## the plants follow the natural water): unedited ground, a pond no edit
## has dug into, a brook's bed the water model has not dried. A lake keeps
## its level, so its plants only need their ground.
func _water_stays(body: StaticBody3D, node: Node3D) -> bool:
	if world.edits.has_column(TerrainEdits.column_at(node.position.x,node.position.z)): return false
	var water: Dictionary = node.get_meta(WATER_META)
	if int(water.pond)>=0:
		var pools: Array = body.get_meta("pools",[])
		for index in range(pools.size()):
			if str(pools[index].kind)!="pond": continue
			var pool := body.get_node_or_null("Pool%d_pond" % index) as Node3D
			return pool==null or pool.visible
	if water.has("bed"): return world.water==null or not world.water.dry.has(water.bed)
	return true

## The chunk's water plants on the cached terrain field (made again when
## the field is).
var _water_plants: WorldWaterPlants

func _waters() -> WorldWaterPlants:
	var field := _field()
	var natural: TerrainNaturalField = world.authority.natural if world.authority!=null else null
	if _water_plants==null or _water_plants.field!=field:
		_water_plants = WorldWaterPlants.create(world.runtime.seed,world.props,field,natural)
	return _water_plants

## Solid props block edits on the columns under their foot (returned: the
## disc round their footprint, which may lie beside the anchor), and so does
## every ruin piece (protected), however small.
func _claim_prop_columns(key: String, candidate: Dictionary) -> Array:
	var claimed := []
	var prop: Dictionary = candidate.prop
	var footprint: Vector2 = prop.get("footprint",Vector2.ZERO)
	# Paving is a disc as wide as its footprint, a box reaches to its corners.
	var reach := footprint.x*0.5 if prop.get("flat",false) else footprint.length()*0.5
	var radius := maxf(float(prop.get("collision_radius",0.0)),reach)
	if radius<=0.0 and prop.category!=RuinSites.CATEGORY: return claimed
	radius = maxf(radius,MIN_PROP_RADIUS)
	var offset := WorldPropScatter.footprint_offset(prop,candidate.flip)
	var shift := Vector3(offset.x,0.0,offset.y).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	return _claim_disc(key,Vector2(candidate.x+shift.x,candidate.z+shift.z),radius)

## Notes a placed prop a passing body touches (WorldPropScatter.touch_of).
func _note_touch(chunk_key: String, node: Node3D, prop: Dictionary) -> void:
	var touch := WorldPropScatter.touch_of(prop)
	if touch.is_empty(): return
	node.set_meta(TOUCH_META,touch)
	var cell := _touch_cell(node.position.x,node.position.z)
	if not _touch_cells.has(cell): _touch_cells[cell] = []
	_touch_cells[cell].append(node)
	if not _chunk_touch.has(chunk_key): _chunk_touch[chunk_key] = []
	_chunk_touch[chunk_key].append([cell,node])

func _forget_touch(chunk_key: String) -> void:
	for entry: Array in _chunk_touch.get(chunk_key,[]):
		var nodes: Array = _touch_cells.get(entry[0],[])
		nodes.erase(entry[1])
		if nodes.is_empty(): _touch_cells.erase(entry[0])
	_chunk_touch.erase(chunk_key)

static func _touch_cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x/TOUCH_CELL),floori(z/TOUCH_CELL))

## The standing props a body of `radius` m at `position` touches (their
## reach and the body's meet), dissolved and hidden ones left out.
func touched(position: Vector3, radius: float) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var home := _touch_cell(position.x,position.z)
	for dz in range(-1,2):
		for dx in range(-1,2):
			for node: Variant in _touch_cells.get(home+Vector2i(dx,dz),[]):
				if not is_instance_valid(node) or not (node as Node3D).visible: continue
				var prop := node as Node3D
				var reach: float = prop.get_meta(TOUCH_META).reach
				if Vector2(prop.position.x-position.x,prop.position.z-position.z).length()<reach+radius: result.append(prop)
	return result

## Whether `position` lies in a bush (a body there is slowed, WorldGait).
func in_bush(position: Vector3) -> bool:
	for prop: Node3D in touched(position,0.0):
		var touch: Dictionary = prop.get_meta(TOUCH_META)
		if touch.bush and Vector2(prop.position.x-position.x,prop.position.z-position.z).length()<float(touch.reach)*BUSH_CORE: return true
	return false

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
	# Membership by dictionary: a lasso of a thousand columns stays linear.
	var seen := {}
	for column: Variant in columns:
		for key: String in _column_keys.get(column,[]):
			if seen.has(key): continue
			seen[key] = true
			result.append(key)
	return result

## Authority view of a dissolvable prop or remnant (TerrainEditAuthority.prop_info).
func prop_info(key: String) -> Dictionary:
	var entry: Dictionary = _props_by_key.get(key,{})
	if entry.is_empty() or not is_instance_valid(entry.node) or world.edits.is_removed(entry.chunk,key): return {}
	var node: Node3D = entry.node
	# Cover plants hidden by an edit under them are gone (no fibre from them).
	if not node.visible: return {}
	return {"key":key,"chunk":entry.chunk,"position":node.global_position,"columns":entry.columns,
		"yield":entry.get("yield",MaterialRegistry.prop_yield(entry.prop)),"find":entry.remnant}

func blocks(column: Vector2i) -> bool:
	return _prop_columns.has(column)

## Biome of open ground for props, "" where none may stand: bare patches
## and spots stay free of props (TerrainBare, "never at props").
func _prop_biome(x: float, z: float) -> String:
	if not world.is_open_ground(x,z): return ""
	var biome := str(world.cell_at(x,z).get("biome",""))
	return "" if TerrainBare.clear_at(biome,x,z) else biome

## Biome from the deterministic terrain field alone (no chunk residency), so
## prop spacing against neighbouring chunks never depends on load order.
var _spacing_field: TerracedWorldGenerator.Field

func _spacing_biome(x: float, z: float) -> String:
	return WorldPropPlan.spacing_biome(_field(),x,z)

## One cached field of the natural terrain (noise setup is costly); dropped
## when its memo grows large.
func _field() -> TerracedWorldGenerator.Field:
	if _spacing_field==null or _spacing_field.shapes.size()+_spacing_field.smooths.size()>FIELD_MEMO:
		_spacing_field = TerracedWorldGenerator.Field.new(world.runtime.generator)
	return _spacing_field

## Nothing stands on a rift's tear (the chunk's clearings, TerrainRifts).
static func _on_rift(body: StaticBody3D, x: float, z: float) -> bool:
	return TerrainRifts.clears(body.get_meta(TerrainRifts.CLEARINGS_META,[]),x,z)

func in_clearing(x: float, z: float) -> bool:
	for clearing: Array in clearings:
		if Vector2(x-clearing[0].x,z-clearing[0].z).length()<float(clearing[1]): return true
	return false

## Non-solid cover plants on edited columns disappear with the old ground
## (and come back when an undo leaves the column unedited again); water
## plants also where their water is gone (_water_stays).
func hide_cover(body: StaticBody3D) -> void:
	for child: Node in body.get_children():
		if not child.has_meta("prop_id") or not child is Node3D: continue
		var node := child as Node3D
		if node.has_meta(WATER_META): node.visible = _water_stays(body,node)
		else: node.visible = not world.edits.has_column(TerrainEdits.column_at(node.position.x,node.position.z))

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
	_water_waiting = _water_waiting.filter(func(plan: Dictionary) -> bool: return plan.key!=key)
	_regrowing.erase(key)
	_forget_touch(key)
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
