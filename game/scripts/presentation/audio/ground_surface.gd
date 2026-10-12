class_name GroundSurface
extends RefCounted
## Acoustic surface under a world position (A8): one of the ten footstep
## surfaces of the SFX catalogue (grass, earth, stone, gravel, sand, snow,
## mud, water, wood, ash). Water wins, then a structure plate or floor, then
## a world prop's paving (a ruin's plaza: it lies on the ground, over the
## biome's snow, sand or ash), then a built terrain material, then the
## biome's natural ground.

const FALLBACK := "grass"
## Feet this little (m) below a water surface still stand dry (ground level
## with a lake is its shore).
const DRY_MARGIN := 0.01
## Surface of a world prop's paving (WorldGait.on_paving).
const PAVING_SURFACE := "stone"
## A tunnel's floor in a material without a surface of its own.
const HOLLOW_SURFACE := "stone"
const MATERIAL_SURFACE := {
	"earth": "earth", "clay": "earth", "fibre": "earth",
	"stone": "stone", "cobblestone": "stone", "stone_brick": "stone", "brick": "stone",
	"crystal_stone": "stone", "glass": "stone", "obsidian": "stone",
	"sand": "sand", "sandstone": "sand",
	"snow": "snow", "ice": "snow",
	"wood": "wood", "planks": "wood", "birch_planks": "wood", "dark_planks": "wood",
	"crystal_grass": "grass", "ember_stone": "ash",
}
const BIOME_SURFACE := {
	"grass": "grass", "grove": "grass", "forest": "earth", "magic": "grass",
	"stone": "gravel", "snow": "snow", "ice": "snow", "desert": "sand",
	"beach": "sand", "swamp": "mud", "water": "water", "ash": "ash",
}

static func at(world: GeneratedWorld, position: Vector3) -> String:
	if world==null or world.authority==null: return FALLBACK
	if is_water(world,position): return "water"
	var column := TerrainEdits.column_at(position.x,position.z)
	# In a tunnel: the material its floor is cut into.
	var hollow := world.ground.hollow_at(position)
	if not hollow.is_empty(): return MATERIAL_SURFACE.get(world.authority.material_at(column,hollow[0]),HOLLOW_SURFACE)
	var terrain_top: int = world.authority.height(column)
	if world.builds!=null:
		var floor := HousingRooms.floor_at(world.builds,position)
		if floor!=terrain_top: return MATERIAL_SURFACE.get(world.builds.top_material(column,floor),FALLBACK)
	if WorldGait.on_paving(world,position): return PAVING_SURFACE
	var built := world.edits.top_material(column)
	if built>0: return MATERIAL_SURFACE.get(MaterialRegistry.id_of(built),FALLBACK)
	return BIOME_SURFACE.get(str(world.cell_at(position.x,position.z).get("biome",FALLBACK)),FALLBACK)

## Cheap per-frame test: standing in water, a lake's, a stream's or the
## water model's (its pools and courses, A4.8: they splash too), below its
## surface (WorldGait.water_level; not on a plate over it).
static func is_water(world: GeneratedWorld, position: Vector3) -> bool:
	if world==null or world.authority==null: return false
	var level := WorldGait.water_level(world,position)
	return not is_nan(level) and position.y<level-DRY_MARGIN

## Footstep event id for `surface`.
static func step_id(surface: String) -> StringName:
	return StringName("sfx_step_"+surface)

## Body sound of the player on `surface` (A8, user 2026-09-30): sitting down,
## rising and skidding have takes per surface; water only has the skid (a sit
## at the water line uses the mud takes).
static func body_id(kind: String, surface: String) -> StringName:
	if surface=="water" and kind!="skid": surface = "mud"
	return StringName("sfx_ply_"+kind+"_"+surface)
