class_name TerrainScoop
extends RefCounted
## The terrain op "scoop" (A4.8 part 8 package 8, user 2026-10-27: Shift +
## right click, on the pad LB held + LT, gathers water; a plain right click
## breaks the bed under water like any ground): one target [x, z, level],
## the column and the step the aim met (a bed under water, a tunnel's
## floor). The water standing there is credited as matter, a few steps of it
## by its depth (TerrainEditAuthority.SCOOP_MIN to SCOOP_LIMIT), paid in rift
## energy as a break's steps are. Nothing is edited, so no water moves and no
## undo step is kept (a lake is an unlimited source). The water is the open
## water over the column's top (a lake's, a stream's under the water table:
## TerrainEditAuthority.water; the water model's pool or course:
## TerrainWater.at; an open pond on its own ground, user 2026-10-27:
## TerrainPools) or the liquid of the hollow holding the level
## (TerrainWater.below_at). Lava is no water, dry ground and a frozen pond
## neither ("no_water"). Reach, staleness and plot protection hold as for a
## break.

const OP := "scoop"
## The refusal where no water stands at the aimed step.
const NO_WATER := "no_water"

## Validates and applies a scoop intent whose schema, actor, gate and centre
## passed (TerrainEditAuthority._submit).
static func submit(authority: TerrainEditAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var found := plan(authority,intent,feet)
	if not str(found.reason).is_empty(): return TerrainEditAuthority._reject(found.reason)
	var reason: String = authority.cost_check.call(intent,{},found.matter)
	if not reason.is_empty(): return TerrainEditAuthority._reject(reason)
	var none: Array[Vector2i] = []
	return {"ok":true,"reason":"","revision":authority.revision(),"changed":none,"hollowed":none,"flowed":none,
		"matter":found.matter,"removed_props":[],"actor":intent.actor}

## What a scoop would gather, read only (shared with the tool's preview,
## TerrainEditAuthority.check): {reason: a refusal, else "" with matter
## (TerrainHollowOps.matter_of)}.
static func plan(authority: TerrainEditAuthority, intent: Dictionary, feet: Vector3) -> Dictionary:
	var entry: Array = intent.targets[0]
	var column := Vector2i(int(entry[0]),int(entry[1]))
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	if Vector2(feet.x,feet.z).distance_to(middle)>TerrainEditAuthority.REACH_METRES: return {"reason":"range"}
	if authority.chunk_revision(TerrainEdits.chunk_of(column))>int(intent.base_revision): return {"reason":"stale"}
	if authority.guards(intent.actor,column): return {"reason":"protected"}
	var depth := depth_at(authority,column,int(entry[2]))
	if depth<0: return {"reason":NO_WATER}
	var amount := clampi(depth,TerrainEditAuthority.SCOOP_MIN,TerrainEditAuthority.SCOOP_LIMIT)
	return {"reason":"","matter":TerrainHollowOps.matter_of(authority,{},{},[],amount)}

## The depth (steps) of the water standing at step `level` of `column`: in
## the hollow holding that step, else over the column's open top; -1 where
## none stands (dry ground, lava, a step over the waterline: a cave's
## ceiling over a low pool, a cliff over a lake).
static func depth_at(authority: TerrainEditAuthority, column: Vector2i, level: int) -> int:
	var spans := authority.hollows.spans(column)
	for i in range(0,spans.size(),2):
		if level<spans[i] or level>=spans[i+1]: continue
		var below: Variant = authority.liquids.below_at(column,spans[i]) if authority.liquids!=null else null
		if below==null or (below as Vector4i).z&TerrainWater.FLAG_LAVA or level>(below as Vector4i).x: return -1
		return (below as Vector4i).x-spans[i]
	var top := authority.height(column)
	var surface := authority.water(column)
	var model: Variant = authority.liquids.at(column) if authority.liquids!=null else null
	if model!=null:
		if (model as Vector4i).z&TerrainWater.FLAG_LAVA: return -1
		surface = maxi(surface,(model as Vector4i).x)
	if surface==TerrainEdits.NO_WATER or surface<top:
		return 0 if level<=top and pond_at(authority,column) else -1
	if level>surface: return -1
	return surface-top

## True where an open pond (TerrainPools: a look of its own on level ground,
## no water of the edits or the model) covers the middle of `column` and the
## column's ground is still the pond's own level.
static func pond_at(authority: TerrainEditAuthority, column: Vector2i) -> bool:
	if authority.natural==null or authority.natural.generator==null: return false
	var middle := (Vector2(column)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	for pool: Dictionary in TerrainPools.of(authority.natural.generator,ChunkRuntimeCoordinator.coord_for_position(Vector3(middle.x,0.0,middle.y))):
		if TerrainPools.open_water(pool) and TerrainPools.distance(pool,middle.x,middle.y)<0.0: return int(pool.level)==authority.height(column)
	return false
