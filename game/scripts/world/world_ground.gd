class_name WorldGround
extends RefCounted
## Ground and liquid queries of a resident generated world (split out of
## GeneratedWorld 2026-09-30, A4.8): open ground for props and spawns, the
## biome search of developer starts, ponds and puddles, wading speed and
## lava, reading the resident chunks' cells and the water model of the edits
## (TerrainWater: diverted streams, filled pits, dried beds).

## biome_point: search rings, open neighbourhood and view line (cells).
const BIOME_SEARCH_CELLS := 250
const BIOME_FINE_RINGS := 24
const BIOME_COARSE_STEP := 4
const BIOME_CLEAR_CELLS := 3
const BIOME_VIEW_CELLS := 10
## Steps the open neighbourhood may rise or fall (terrain v6 swamps have no
## wholly level 7x7 patch).
const BIOME_CLEAR_STEPS := 1
## Wading speed factor on shallow water cells and in ponds, lava and pools.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Pools within this margin (m) of a spot keep it from being open ground.
const OPEN_POOL_MARGIN := 0.4

var world: GeneratedWorld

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
	if world.edited_cell(at) or _water(TerrainEdits.column_at(x,z))!=null: return false
	if not pool_at(x,z,OPEN_POOL_MARGIN).is_empty(): return false
	for step: Vector2i in StructureLayer.DIRS:
		var other: Dictionary = cells.get(at+step,{})
		if other.is_empty() or other.kind!="ground" or other.level!=cell.level: return false
	return true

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

## Wading speed factor at a position: the water model's pools and a lake's
## shallows slow like a shore, lava and ponds a little less; flowing water
## never slows (user 2026-09-30).
func speed_scale_at(position: Vector3) -> float:
	var column := TerrainEdits.column_at(position.x,position.z)
	var value: Variant = _water(column)
	if value!=null:
		var flags := (value as Vector4i).z
		if flags&TerrainWater.FLAG_LAVA: return POND_SPEED
		return SHALLOW_SPEED if flags&TerrainWater.FLAG_POOL else 1.0
	# Edited ground: the lake's water left over it slows, dry ground never
	# (a pond or shallow the player filled in is gone).
	if world.edits.has_column(column):
		var edit := world.edits.column(column)
		return SHALLOW_SPEED if edit.z!=TerrainEdits.NO_WATER and edit.z>edit.x else 1.0
	# A stream at lake level holds the lake's water but wades like a stream
	# (it never slowed; Field.holds_lake).
	var cell := world.cell_at(position.x,position.z)
	if cell.get("kind","")=="water_shallow" and not (cell.has("stream") and str(cell.get("biome",""))!="water"): return SHALLOW_SPEED
	if TerrainAsh.live_lava(world,cell): return POND_SPEED
	return POND_SPEED if pool_at(position.x,position.z).get("kind","")=="pond" else 1.0

## Inside lava: a generated lava stream or lake that still carries it, or a
## course of lava (TerrainWater), within TerrainAsh.HEAT_HEIGHT above it.
func lava_at(position: Vector3) -> bool:
	var value: Variant = _water(TerrainEdits.column_at(position.x,position.z))
	if value!=null and (value as Vector4i).z&TerrainWater.FLAG_LAVA:
		return position.y<=TerrainContourStream.surface((value as Vector4i).x)+TerrainAsh.HEAT_HEIGHT
	return TerrainAsh.burns(world,world.cell_at(position.x,position.z),position.y)

## Lava ground at x, z at any height (creatures that burn keep out of it).
func lava_cell(x: float, z: float) -> bool:
	var value: Variant = _water(TerrainEdits.column_at(x,z))
	if value!=null: return (value as Vector4i).z&TerrainWater.FLAG_LAVA!=0
	return TerrainAsh.live_lava(world,world.cell_at(x,z))

## The water model's water on a column (TerrainWater.at), null for none (and
## in a world that fell back before it had one).
func _water(column: Vector2i) -> Variant:
	return world.water.at(column) if world.water!=null else null
