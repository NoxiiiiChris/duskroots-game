class_name CaveLavaLight
extends OmniLight3D
## The warm light of a cave's lava pool (A4.8 cave waters, user 2026-10-17:
## "Echtes warmes Licht"): one unshadowed light over each pool's melt
## (CaveWaters.pools), reaching the pool's radius and CaveWaterPlan
## .LIGHT_REACH beyond, its energy stepped at the world's 100 ms beat
## (PlayerStride.BEAT_S) so the glow flickers in steps as the melt's look
## does. It goes out while the pool's well holds no lava (the water model
## took its generated lava, TerrainWater.dry, and no course brings lava over
## it) and goes whole with the cave view and the Riss-Sog
## (CutawayPieces.follow, by the melt under it). Its light island is
## CaveFinds.lights. Presentation only: the same on every host by the pool,
## its flicker by the beat.

## The mockup's warm light the user chose (capture_cave_waters.gd): colour,
## energy and height over the pool's floor (m).
const COLOUR := Color(1.0,0.52,0.2)
const ENERGY := 1.6
const LIFT := 1.0
## Each beat's energy lies within this share round ENERGY.
const FLICKER := 0.18
const SALT := 0x1a71
const MS := 1000.0

## The pool's well (the cell whose lava it shines over) and the water model
## that says whether it still holds lava.
var cell := Vector2i.ZERO
var water: TerrainWater
var _beat := -1

## The light of `pool` (a CaveWaters.pools entry) over the lava `liquids`
## hold (null: always lit).
static func build(pool: Dictionary, liquids: TerrainWater) -> CaveLavaLight:
	var light := CaveLavaLight.new()
	light.name = "LavaLight"
	light.cell = pool.cell
	light.water = liquids
	light.light_color = COLOUR
	light.light_energy = ENERGY
	light.omni_range = float(pool.radius)
	light.shadow_enabled = false
	light.light_specular = 0.0
	return light

func _process(_delta: float) -> void:
	var lit := water==null or not water.dry.has(cell) or _melt()
	if visible!=lit: visible = lit
	var beat := floori(float(Time.get_ticks_msec())/(PlayerStride.BEAT_S*MS))
	if beat==_beat: return
	_beat = beat
	light_energy = ENERGY*(1.0+FLICKER*(TerrainStreams.hash01(Vector2i(beat,cell.x^cell.y),SALT)*2.0-1.0))

## Whether a course's lava still covers a column of the well (its generated
## lava is gone, TerrainWater.dry).
func _melt() -> bool:
	for y in range(TerrainWater.CELL_COLUMNS):
		for x in range(TerrainWater.CELL_COLUMNS):
			var held: Variant = water.at(cell*TerrainWater.CELL_COLUMNS+Vector2i(x,y))
			if held!=null and (held as Vector4i).z&TerrainWater.FLAG_LAVA!=0: return true
	return false
