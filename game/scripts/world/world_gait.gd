class_name WorldGait
extends RefCounted
## How the ground of a GeneratedWorld is crossed: "wade" (shallow water, the
## lake's water over edited ground, pools of the water model), "stream"
## (a stream's water at lake level, Field.holds_lake: it wades visibly),
## "brook" (flowing stream water, a generated stream's or a course of the
## water model: the plain clips, with splashes), "pond" (ponds, lava, also
## the water model's), "swim" (deep water), "trudge" (snow and swamp ground,
## built snow; never a plate, a floor or a world prop's paving), "bush" (a
## bush walked through, user 2026-10-08: the plain clips, slower) or ""
## (plain ground). The gait sets the player's speed factor and gait clip.

## Wading speed factor on shallow water cells; ponds and lava slow a little less.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Snow and swamp slow the stride, and so does stream water (user
## 2026-10-01: everywhere, also at lake level).
const TRUDGE_SPEED := 0.85
const STREAM_SPEED := 0.85
## A bush is walked through like stream water (user 2026-10-08).
const BUSH_SPEED := 0.85
## Swimming at 60 % of the walk (user 2026-10-23): the body decides that it
## swims by the water's depth and also sets the faster swim (PlayerSwim).
const SWIM_SPEED := 0.6
## Speed factor per gait.
const SPEED := {"":1.0,"wade":SHALLOW_SPEED,"pond":POND_SPEED,"stream":STREAM_SPEED,"brook":STREAM_SPEED,"trudge":TRUDGE_SPEED,"bush":BUSH_SPEED,"swim":SWIM_SPEED}
## The gaits of open water (lava too is a "pond").
const WATER := ["wade","stream","brook","pond","swim"]
## Biomes and built materials whose ground is trudged through.
const TRUDGE_BIOMES := ["snow","swamp"]
const TRUDGE_MATERIALS := ["snow"]

static func at(world: GeneratedWorld, position: Vector3) -> String:
	var column := TerrainEdits.column_at(position.x,position.z)
	# The water model's water (TerrainWater, A4.8): a filled pit wades like a
	# shore, lava like a pond, a course's flowing water like any stream. A
	# tunnel's floor has only the tunnel's liquid (whatever lies on the land
	# above it): else it is plain dry ground.
	var roofed := world.ground.roofed(position)
	var liquid: Variant = world.ground.hollow_liquid(position) if roofed else world.ground.liquid_at(column)
	if roofed and liquid==null: return ""
	if liquid!=null:
		var flags := (liquid as Vector4i).z
		if flags&TerrainWater.FLAG_LAVA: return "pond"
		if flags&TerrainWater.FLAG_POOL: return "wade"
		return "brook" if _in_stream(position,(liquid as Vector4i).x) else ""
	if world.edits.has_column(column):
		# Edited ground: flooded columns wade like a shallow shore.
		var value := world.edits.column(column)
		if value.z!=TerrainEdits.NO_WATER and value.z>value.x: return "wade"
		var built := world.edits.top_material(column)
		return "trudge" if built>0 and MaterialRegistry.id_of(built) in TRUDGE_MATERIALS and _on_terrain(world,position) else ""
	var cell := world.cell_at(position.x,position.z)
	var kind := str(cell.get("kind",""))
	if kind=="water_deep": return "swim"
	if kind=="water_shallow":
		return "stream" if cell.has("stream") and str(cell.get("biome",""))!="water" else "wade"
	if TerrainAsh.live_lava(world,cell) or TerrainPools.open_water(world.pool_at(position.x,position.z)): return "pond"
	var bed := _bed(world,position,cell)
	if not bed.is_empty() and _in_stream(position,int(bed.level)): return "brook"
	if str(cell.get("biome","")) in TRUDGE_BIOMES and _on_terrain(world,position): return "trudge"
	return "bush" if world.prop_field.in_bush(position) else ""

## Whether a snow layer lies where a body at `position` stands: the ground
## it trudges through is snow (the biome's, or built snow), not swamp.
static func in_snow(world: GeneratedWorld, position: Vector3) -> bool:
	if at(world,position)!="trudge": return false
	# Edited ground is trudged through only as built snow.
	return world.edits.has_column(TerrainEdits.column_at(position.x,position.z)) or str(world.cell_at(position.x,position.z).get("biome",""))=="snow"

## Whether a resident cell is a generated stream's that still carries open
## water (not lava, not frozen: a snow stream or a bed in a frozen lake, not
## dried by the water model).
static func _brook(world: GeneratedWorld, cell: Dictionary) -> bool:
	if not cell.has("stream") or cell.has("lava") or str(cell.get("kind",""))=="ice" or TerrainContourStream.frozen(cell): return false
	return world.water==null or not world.water.dry.has(Vector2i(int(cell.x),int(cell.y)))

## The generated stream cell carrying open water whose bed the ground under
## `position` lies on ({} without one): where a higher bed bows into the next
## cell with its round step, the higher cell (TerrainNaturalField.bed_cell),
## else the cell the position lies in (`cell`).
static func _bed(world: GeneratedWorld, position: Vector3, cell: Dictionary) -> Dictionary:
	var owner := world.authority.natural.bed_cell(Vector2(position.x,position.z)) if world.authority!=null and world.authority.natural!=null else TerrainNaturalField.NO_BED
	if owner!=TerrainNaturalField.NO_BED and owner!=Vector2i(int(cell.get("x",0)),int(cell.get("y",0))):
		var other := world.cell_at((float(owner.x)+0.5)*TerrainPresenter.CELL_METRES,(float(owner.y)+0.5)*TerrainPresenter.CELL_METRES)
		if not other.is_empty(): cell = other
	return cell if _brook(world,cell) else {}

## Whether a body at `position` stands in the water of a stream bed at
## `level` (its banks inside the cell, and a plate over it, lie higher).
static func _in_stream(position: Vector3, level: int) -> bool:
	return position.y<=TerrainContourStream.surface(level)

## Standing on the terrain itself: not on a built plate or floor above it
## and not on paving (user 2026-10-02: no snow or mud lies on it).
static func _on_terrain(world: GeneratedWorld, position: Vector3) -> bool:
	var column := TerrainEdits.column_at(position.x,position.z)
	if world.builds!=null and HousingRooms.floor_at(world.builds,position)!=world.authority.height(column): return false
	return not on_paving(world,position)

## Standing on a world prop's paving (a ruin's plaza: bare stone lying on
## the ground, GroundCoverProps.PAVED_GROUP).
static func on_paving(world: GeneratedWorld, position: Vector3) -> bool:
	return world.is_inside_tree() and GroundCoverProps.on_paving(world.get_tree(),position)

## The water a swimmer swims in at `position` (WorldRoot.swim_level_at):
## water_level's surface, NAN without water and inside lava
## (WorldGround.lava_at). On open ground the two read the column, its
## liquid and the position's own cell once (fish performance, user
## 2026-10-29: the lava check read them again); every branch of each is
## kept (a pool's level also over lava, the edits' water before a course's,
## a stream bed's owner cell, the dry lava). Under a roof as they are.
static func swim_level(world: GeneratedWorld, position: Vector3) -> float:
	if world.ground.roofed(position):
		var hollow := water_level(world,position)
		return NAN if is_nan(hollow) or world.ground.lava_at(position) else hollow
	var column := TerrainEdits.column_at(position.x,position.z)
	var liquid: Variant = world.ground.liquid_at(column)
	var water: int = world.authority.water(column)
	var cell: Dictionary = {}
	var have_cell := false
	var level := NAN
	var settled := false
	if liquid!=null:
		var value: Vector4i = liquid
		if value.z&TerrainWater.FLAG_POOL: water = value.x
		elif water==TerrainEdits.NO_WATER and value.z&TerrainWater.FLAG_LAVA==0:
			level = TerrainContourStream.surface(value.x)
			settled = true
	elif water==TerrainEdits.NO_WATER:
		cell = world.cell_at(position.x,position.z)
		have_cell = true
		var bed := _bed(world,position,cell)
		if not bed.is_empty():
			level = TerrainContourStream.surface(int(bed.level))
			settled = true
	if not settled: level = NAN if water==TerrainEdits.NO_WATER else float(water)*TerrainEdits.STEP_METRES
	if is_nan(level): return NAN
	# WorldGround.lava_at on open ground: the liquid's lava, else the cell's.
	if liquid!=null and (liquid as Vector4i).z&TerrainWater.FLAG_LAVA:
		return NAN if position.y<=TerrainContourStream.surface((liquid as Vector4i).x)+TerrainAsh.HEAT_HEIGHT else level
	if not have_cell: cell = world.cell_at(position.x,position.z)
	return NAN if TerrainAsh.burns(world,cell,position.y) else level

## Water surface height over `position` (NAN without water): a lake's or a
## pool's, and a brook's over its bed (TerrainContourStream.surface).
static func water_level(world: GeneratedWorld, position: Vector3) -> float:
	if world.ground.roofed(position): return _hollow_level(world,position,false)
	var column := TerrainEdits.column_at(position.x,position.z)
	var liquid: Variant = world.ground.liquid_at(column)
	var water: int = world.authority.water(column)
	if liquid!=null:
		var value: Vector4i = liquid
		# A pool of the water model stands at its own surface, a course's
		# water over its ground.
		if value.z&TerrainWater.FLAG_POOL: water = value.x
		elif water==TerrainEdits.NO_WATER and value.z&TerrainWater.FLAG_LAVA==0: return TerrainContourStream.surface(value.x)
	elif water==TerrainEdits.NO_WATER:
		var bed := _bed(world,position,world.cell_at(position.x,position.z))
		if not bed.is_empty(): return TerrainContourStream.surface(int(bed.level))
	return NAN if water==TerrainEdits.NO_WATER else float(water)*TerrainEdits.STEP_METRES

## Surface height of the lava over `position` (NAN without lava): a lava
## pool's or course's of the water model, a lava stream's over its bed.
static func lava_level(world: GeneratedWorld, position: Vector3) -> float:
	if world.ground.roofed(position): return _hollow_level(world,position,true)
	var liquid: Variant = world.ground.liquid_at(TerrainEdits.column_at(position.x,position.z))
	if liquid!=null:
		var value: Vector4i = liquid
		return TerrainContourStream.surface(value.x) if value.z&TerrainWater.FLAG_LAVA else NAN
	var cell := world.cell_at(position.x,position.z)
	return TerrainContourStream.surface(int(cell.level)) if TerrainAsh.live_lava(world,cell) else NAN

## The surface (m) of the tunnel's water (lava: true, its lava) a body at
## `position` stands in, NAN without: a pool's own level, a course's water
## over its floor as a stream's over its bed; a full hollow's at its ceiling
## (the level the model keeps may stand above it).
static func _hollow_level(world: GeneratedWorld, position: Vector3, lava: bool) -> float:
	var liquid: Variant = world.ground.hollow_liquid(position)
	if liquid==null or (((liquid as Vector4i).z&TerrainWater.FLAG_LAVA)!=0)!=lava: return NAN
	var value: Vector4i = liquid
	var ceiling := float(world.ground.hollow_at(position)[1])*TerrainEdits.STEP_METRES
	if value.z&TerrainWater.FLAG_POOL and not lava: return minf(float(value.x)*TerrainEdits.STEP_METRES,ceiling)
	return minf(TerrainContourStream.surface(value.x),ceiling)
