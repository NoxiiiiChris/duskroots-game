class_name WorldPropPlan
extends RefCounted
## A chunk's scatter props, planned with the chunk on its generation task
## (2026-10-11). WorldPropScatter.candidates ran in the physics tick in which
## a chunk became resident: 19 ms a chunk with a cold memo, 27 ms at worst
## in a walk. All it reads is pure but for one test: on its own cells a prop
## needs open ground (WorldGround.is_open_ground: edits, the water model,
## pools, structures' levels).
##
## So the worker plans the chunk as if all its ground were open, each cell
## with its generated biome (bare patches left out, as
## WorldPropField._prop_biome leaves them), and the main thread drops what
## stands on closed ground or in the spawn clearing when the chunk becomes
## resident (standing): the moment the live test ran before. Both ways place
## the same props in the same order, because
##   * the live biome of a cell is its generated biome or none, and
##   * every later step of the scatter (density, pick, grove zone, the
##     spacing against the neighbours' candidates, the cover layer's
##     clearance) judges a candidate on its own, never against the chunk's
##     other candidates.
## tests/test_prop_plan.gd holds both ways against each other.
##
## Thread rules: each task uses a terrain field, a grove field and a memo of
## its own (they fill caches while they read). The seed, the catalogue
## (read-only once parsed) and the generator are shared, as the generation
## tasks share the generator already.

## Chunk body meta: the chunk's planned candidates.
const META := "prop_plan"

## The catalogue the plans are made from.
var catalog: WorldPropCatalog
var _seed: WorldSeed
var _generator: TerracedWorldGenerator

## null without a seed, props or a generator.
static func create(seed: WorldSeed, props: WorldPropCatalog, generator: TerracedWorldGenerator) -> WorldPropPlan:
	if seed==null or props==null or props.is_empty() or generator==null: return null
	var plan := WorldPropPlan.new()
	plan._seed = seed
	plan.catalog = props
	plan._generator = generator
	return plan

## Worker: the chunk's candidates as if all its ground were open, in the
## scatter's order. `cells`: the chunk's generated cells (cell -> {biome,
## ...}, TerracedWorldGenerator.cells_around).
func candidates(coord: ChunkCoord, cells: Dictionary) -> Array[Dictionary]:
	var field := TerracedWorldGenerator.Field.new(_generator)
	return WorldPropScatter.candidates(_seed,catalog,coord,Vector3.ZERO,0.0,
		func(x: float, z: float) -> String: return generated_biome(cells,x,z),
		func(x: float, z: float) -> String: return spacing_biome(field,x,z),WorldGroves.enabled(),{})

## The biome a prop finds at (x, z) on open ground: the generated cell's,
## "" on a bare patch (TerrainBare, "never at props").
static func generated_biome(cells: Dictionary, x: float, z: float) -> String:
	var cell: Dictionary = cells.get(Vector2i(floori(x/TerrainPresenter.CELL_METRES),floori(z/TerrainPresenter.CELL_METRES)),{})
	var biome := str(cell.get("biome",""))
	return "" if TerrainBare.bare_at(biome,x,z) else biome

## The biome the spacing rule reads at (x, z), from the natural terrain
## alone (no chunk residency, so spacing never depends on the load order):
## the climate, "" in water and on a bank. No levels, streams or landmarks
## are needed for it.
static func spacing_biome(field: TerracedWorldGenerator.Field, x: float, z: float) -> String:
	var cx := floori(x/field.metres)
	var cy := floori(z/field.metres)
	return "" if field.is_water(cx,cy) or field.bank(cx,cy) else field.climate(cx,cy)

## Main thread: the candidates of `plan` that stand in the live world, on
## open ground and outside the spawn clearing.
static func standing(world: GeneratedWorld, plan: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var clearing := world.spawn_anchor
	for candidate: Dictionary in plan:
		if Vector2(candidate.x-clearing.x,candidate.z-clearing.z).length()<GeneratedWorld.SPAWN_CLEARING_METRES: continue
		if world.is_open_ground(candidate.x,candidate.z): result.append(candidate)
	return result
