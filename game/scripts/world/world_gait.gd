class_name WorldGait
extends RefCounted
## How the ground of a GeneratedWorld is crossed: "wade" (shallow water,
## flooded edits), "stream" (water at lake level that wades visibly but never
## slowed, Field.holds_lake), "pond" (ponds, lava), "swim" (deep water),
## "trudge" (snow and swamp ground, built snow; never a plate, a floor or a
## world prop's paving) or "" (plain ground). The gait sets the player's
## speed factor and gait clip.

## Wading speed factor on shallow water cells; ponds and lava slow a little less.
const SHALLOW_SPEED := 0.55
const POND_SPEED := 0.7
## Snow and swamp slow the stride.
const TRUDGE_SPEED := 0.85
## Speed factor per gait. Deep water is closed off; swimming keeps the full
## speed until its mechanic is decided.
const SPEED := {"":1.0,"wade":SHALLOW_SPEED,"pond":POND_SPEED,"stream":1.0,"trudge":TRUDGE_SPEED,"swim":1.0}
## Biomes and built materials whose ground is trudged through.
const TRUDGE_BIOMES := ["snow","swamp"]
const TRUDGE_MATERIALS := ["snow"]

static func at(world: GeneratedWorld, position: Vector3) -> String:
	var column := TerrainEdits.column_at(position.x,position.z)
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
	if TerrainAsh.live_lava(world,cell) or world.pool_at(position.x,position.z).get("kind","")=="pond": return "pond"
	return "trudge" if str(cell.get("biome","")) in TRUDGE_BIOMES and _on_terrain(world,position) else ""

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

## Water surface height over `position` (NAN without water).
static func water_level(world: GeneratedWorld, position: Vector3) -> float:
	var water: int = world.authority.water(TerrainEdits.column_at(position.x,position.z))
	return NAN if water==TerrainEdits.NO_WATER else float(water)*TerrainEdits.STEP_METRES
