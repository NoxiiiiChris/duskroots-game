class_name WorldGround
extends RefCounted
## Ground and liquid queries of a resident generated world (split out of
## GeneratedWorld 2026-09-30, A4.8): open ground for props and spawns, the
## biome search of developer starts, ponds and puddles, and lava, reading
## the resident chunks' cells and the water model of the edits (TerrainWater:
## diverted streams, filled pits, dried beds). How the ground is crossed is
## WorldGait's.

## biome_point: search rings, open neighbourhood and view line (cells).
const BIOME_SEARCH_CELLS := 250
const BIOME_FINE_RINGS := 24
const BIOME_COARSE_STEP := 4
const BIOME_CLEAR_CELLS := 3
const BIOME_VIEW_CELLS := 10
## Steps the open neighbourhood may rise or fall (terrain v6 swamps have no
## wholly level 7x7 patch).
const BIOME_CLEAR_STEPS := 1
## Pools within this margin (m) of a spot keep it from being open ground.
const OPEN_POOL_MARGIN := 0.4

## Feet this far (steps) under a hollow's floor still stand in it (a body
## settles a little into its floor's collision).
const HOLLOW_SUNK := 1

var world: GeneratedWorld

## The hollow [floor, ceiling] (steps) a body with its feet at `position`
## stands in (A4.8 tunnels); empty on open ground and on the land above one.
func hollow_at(position: Vector3) -> PackedInt32Array:
	if world.authority==null or world.authority.hollows.is_empty(): return PackedInt32Array()
	return world.authority.hollows.span_at(TerrainEdits.column_at(position.x,position.z),roundi(position.y/TerrainEdits.STEP_METRES),HOLLOW_SUNK)

## Under a tunnel's roof: what lies on the surface above (water, snow,
## cover, props, lava) is not where this body stands.
func roofed(position: Vector3) -> bool:
	return not hollow_at(position).is_empty()

## The liquid in the tunnel a body with its feet at `position` stands in
## (TerrainWater.below_at, A4.8 underground water: Vector4i), null for none
## (also on open ground: liquid_at answers there).
func hollow_liquid(position: Vector3) -> Variant:
	if world.water==null or world.water.below.is_empty(): return null
	var span := hollow_at(position)
	if span.is_empty(): return null
	return world.water.below_at(TerrainEdits.column_at(position.x,position.z),span[0])

static func create(owner: GeneratedWorld) -> WorldGround:
	var result := WorldGround.new()
	result.world = owner
	return result

## Nearest cell of `biome` (ring search from `around`: every ring up to
## BIOME_FINE_RINGS, then every BIOME_COARSE_STEP-th, BIOME_SEARCH_CELLS
## rings) whose BIOME_CLEAR_CELLS neighbourhood is the same biome's ground on
## one level and that no higher ground hides from the camera
## (BIOME_VIEW_CELLS toward the screen's bottom): its centre, or null (also
## for a biome the generator does not make). Cheap tests first: the cached
## climate and level, the full cell only for a candidate.
func biome_point(biome: String, around: Vector3) -> Variant:
	if not biome in TerracedWorldGenerator.BIOMES: return null
	var field := TerracedWorldGenerator.Field.new(world.runtime.generator)
	var cell_metres := TerrainPresenter.CELL_METRES
	var centre := Vector2i(floori(around.x/cell_metres),floori(around.z/cell_metres))
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
	var ring := 0
	while ring<BIOME_SEARCH_CELLS:
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := centre+Vector2i(dx,dy)
				if field.climate(at.x,at.y)!=biome: continue
				if _biome_spot(field,at,biome,toward): return Vector3((at.x+0.5)*cell_metres,float(field.level(at.x,at.y))*TerracedWorldGenerator.STEP_METRES,(at.y+0.5)*cell_metres)
		ring += 1 if ring<BIOME_FINE_RINGS else BIOME_COARSE_STEP
	return null

static func _biome_spot(field: TerracedWorldGenerator.Field, at: Vector2i, biome: String, toward: Vector3) -> bool:
	var level := field.level(at.x,at.y)
	for j in range(-BIOME_CLEAR_CELLS,BIOME_CLEAR_CELLS+1):
		for i in range(-BIOME_CLEAR_CELLS,BIOME_CLEAR_CELLS+1):
			if field.climate(at.x+i,at.y+j)!=biome or absi(field.level(at.x+i,at.y+j)-level)>BIOME_CLEAR_STEPS: return false
	for k in range(1,BIOME_VIEW_CELLS+1):
		if field.level(at.x+roundi(toward.x*k),at.y+roundi(toward.z*k))>level: return false
	var info := field.cell(at.x,at.y)
	return info.kind=="ground" and str(info.biome)==biome

## Dry, flat, unedited ground away from cliff edges and water (props, mob
## spawns), also away from the water model's courses and pools.
func is_open_ground(x: float, z: float) -> bool:
	var cells := world.chunk_cells(x,z)
	var at := Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES))
	var cell: Dictionary = cells.get(at,{})
	# Stream beds (water or lava) are no open ground either.
	if cell.is_empty() or cell.kind!="ground" or cell.biome=="beach" or cell.has("stream"): return false
	if world.edited_cell(at) or liquid_at(TerrainEdits.column_at(x,z))!=null: return false
	if not pool_at(x,z,OPEN_POOL_MARGIN).is_empty(): return false
	for step: Vector2i in StructureLayer.DIRS:
		var other: Dictionary = cells.get(at+step,{})
		if other.is_empty() or other.kind!="ground" or other.level!=cell.level: return false
	return true

## The first wall a level line from `from` meets within `reach` (m) along
## `direction` (its y is ignored): ground, dug or built, that stands at
## least CaveLayout.WALL_STEPS over the height of `from`. {point (on the
## wall's face, at the height of `from`), normal (away from the wall),
## distance (m)}, or {} for none. Read from the columns as they stand (also
## where no chunk is resident), so a wall the player dug away is gone.
func wall_toward(from: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var way := Vector2(direction.x,direction.z)
	if world.authority==null or way.is_zero_approx() or reach<=0.0: return {}
	way = way.normalized()
	var metres := TerrainEdits.COLUMN_METRES
	var start := Vector2(from.x,from.z)
	var column := TerrainEdits.column_at(start.x,start.y)
	var limit := floori(from.y/TerrainEdits.STEP_METRES)+CaveLayout.WALL_STEPS
	var step := Vector2i(int(signf(way.x)),int(signf(way.y)))
	# Distance along the way to the next column border on each axis.
	var next := Vector2(INF,INF)
	var span := Vector2(INF,INF)
	for axis in range(2):
		if step[axis]==0: continue
		var border := float(column[axis]+(1 if step[axis]>0 else 0))*metres
		next[axis] = (border-start[axis])/way[axis]
		span[axis] = metres/absf(way[axis])
	while true:
		var axis := 0 if next.x<=next.y else 1
		var distance: float = next[axis]
		if distance>reach: return {}
		column[axis] += step[axis]
		next[axis] += span[axis]
		if world.authority.height(column)<limit: continue
		var normal := Vector3.ZERO
		normal[0 if axis==0 else 2] = -float(step[axis])
		var at := start+way*distance
		return {"point":Vector3(at.x,from.y,at.y),"normal":normal,"distance":distance}
	return {}

## Nearest open cell centre to (x, z) within `rings` cells, in the same
## resident chunk data; empty when none (deterministic ring order).
func open_spot_near(x: float, z: float, rings: int = 3) -> Dictionary:
	var metres := TerrainPresenter.CELL_METRES
	var cx := floori(x/metres)
	var cz := floori(z/metres)
	if is_open_ground(x,z): return {"x":x,"z":z}
	for ring in range(1,rings+1):
		for dz in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dz))!=ring: continue
				var px := (cx+dx+0.5)*metres
				var pz := (cz+dz+0.5)*metres
				if is_open_ground(px,pz): return {"x":px,"z":pz}
	return {}

## Pond or puddle whose rounded outline (plus margin, in metres) covers x, z.
func pool_at(x: float, z: float, margin: float = 0.0) -> Dictionary:
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(x,0,z)))
	if not world.terrain.has(key): return {}
	for pool: Dictionary in world.terrain[key].get_meta("pools",[]):
		if TerrainPools.distance(pool,x,z)*float(pool.radius)<margin: return pool
	return {}

## Inside lava: a generated lava stream or lake that still carries it, or a
## course of lava (TerrainWater), within TerrainAsh.HEAT_HEIGHT above it.
func lava_at(position: Vector3) -> bool:
	var roof := roofed(position)
	var value: Variant = hollow_liquid(position) if roof else liquid_at(TerrainEdits.column_at(position.x,position.z))
	if value!=null and (value as Vector4i).z&TerrainWater.FLAG_LAVA:
		return position.y<=TerrainContourStream.surface((value as Vector4i).x)+TerrainAsh.HEAT_HEIGHT
	# Under a roof only the tunnel's own lava burns.
	return not roof and TerrainAsh.burns(world,world.cell_at(position.x,position.z),position.y)

## Lava ground at x, z at any height (creatures that burn keep out of it).
func lava_cell(x: float, z: float) -> bool:
	var value: Variant = liquid_at(TerrainEdits.column_at(x,z))
	if value!=null: return (value as Vector4i).z&TerrainWater.FLAG_LAVA!=0
	return TerrainAsh.live_lava(world,world.cell_at(x,z))

## Whether the water model's lava (a diverted lava stream, a lava pit) lies
## within `reach` metres of a ground point.
func lava_near(x: float, z: float, reach: float) -> bool:
	if world.water==null or world.water.lava_columns==0: return false
	var home := TerrainEdits.column_at(x,z)
	var columns := ceili(reach/TerrainEdits.COLUMN_METRES)
	for dz in range(-columns,columns+1):
		for dx in range(-columns,columns+1):
			var liquid: Variant = world.water.at(home+Vector2i(dx,dz))
			if liquid==null or (liquid as Vector4i).z&TerrainWater.FLAG_LAVA==0: continue
			var low := Vector2(home+Vector2i(dx,dz))*TerrainEdits.COLUMN_METRES
			var nearest := Vector2(clampf(x,low.x,low.x+TerrainEdits.COLUMN_METRES),clampf(z,low.y,low.y+TerrainEdits.COLUMN_METRES))
			if nearest.distance_to(Vector2(x,z))<=reach: return true
	return false

## The water model's water on a column (TerrainWater.at: Vector4i), null for
## none (and in a world that fell back before it had one).
func liquid_at(column: Vector2i) -> Variant:
	return world.water.at(column) if world.water!=null else null
