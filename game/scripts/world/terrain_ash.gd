class_name TerrainAsh
extends RefCounted
## Ash fields (fragment mobs, user 2026-09-29): small volcanic patches inside
## the stone mountains where the generator's "ash" noise peaks above
## THRESHOLD (TerracedWorldGenerator.Field.climate). The Glutkaefer lives
## there, and lava runs through them as the stream system's second liquid
## (TerrainStreams). Their ground is uneven (user 2026-09-29: "hollow + uneven
## ash ground + lava streams"): mounds and hollows of up to RELIEF_METRES from
## the "ash_relief" noise, faded in over BLEND of the ash noise past
## THRESHOLD, so the field's border keeps its ground; lava runs down it into
## the hollows. Here too the gameplay reading of that lava on a resident
## world. Pure functions.

const BIOME := "ash"
const THRESHOLD := 0.34
const BLEND := 0.08
const RELIEF_METRES := 1.0
## Lava burns a body at most this high above its surface (m): the bank beside
## it and a floor or plate built over it stay safe.
const HEAT_HEIGHT := 0.1

## Whether a rocky cell with this ash noise value is ash.
static func is_ash(ash_noise: float) -> bool:
	return ash_noise>THRESHOLD

## Uneven ground (m) of an ash cell from its ash and relief noise values.
static func relief(ash_noise: float, relief_noise: float) -> float:
	return relief_noise*RELIEF_METRES*smoothstep(THRESHOLD,THRESHOLD+BLEND,ash_noise)

## Whether a resident cell (GeneratedWorld.cell_at) holds lava that no edit
## has dug, filled or built over: the mesher draws none where a column
## changed (TerrainContourStream), flood water alone does not count. Reads
## the live edits, so an undo brings the lava back at once.
static func live_lava(world: GeneratedWorld, cell: Dictionary) -> bool:
	if not cell.has("lava"): return false
	var origin := Vector2i(int(cell.x),int(cell.y))*TerrainContourMesher.CELL_COLUMNS
	for dy in range(TerrainContourMesher.CELL_COLUMNS):
		for dx in range(TerrainContourMesher.CELL_COLUMNS):
			var column := origin+Vector2i(dx,dy)
			if world.edits.has_column(column) and world.edits.column(column).y&TerrainContourMesher.STYLE_MASK!=TerrainEdits.WATER_ONLY: return false
	return true

## Whether a body at `height` (m) over `cell` stands in its lava.
static func burns(world: GeneratedWorld, cell: Dictionary, height: float) -> bool:
	return live_lava(world,cell) and height<=TerrainContourStream.surface(int(cell.level))+HEAT_HEIGHT
