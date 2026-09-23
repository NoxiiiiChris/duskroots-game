class_name MacroRegionDescriptor
extends RefCounted
## Generation provenance for one existing macro lattice cell, not a save ID.

const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
const VERSION := 1
const CONTRACT := "r4-macroregion-v1"
const DOMAIN := "macro-region"
var _seed: WorldSeed
var _config: WorldGenerationConfig
var _world := ""
var _macro_x: int = 0
var _macro_y: int = 0

static func from_address(seed: Variant, config: Variant, world: Variant, address: Variant, version: Variant = VERSION, generator_version: Variant = Generator.VERSION) -> MacroRegionDescriptor:
	if not (seed is WorldSeed) or not (config is WorldGenerationConfig) or not (address is WorldAddress): return null
	if not WorldContract.integer(version, VERSION, VERSION) or not WorldContract.integer(generator_version, Generator.VERSION, Generator.VERSION): return null
	if not WorldContract.token(world) or WorldSeed.create(seed.value) == null or not config.valid(): return null
	if not address.valid(config) or address.world_id != world or address.surface_id != "ground": return null
	var cells: Array[int] = address.global_cells(config)
	var result := MacroRegionDescriptor.new()
	result._seed = WorldSeed.create(seed.value)
	result._config = WorldGenerationConfig.from_data(config.as_data())
	result._world = world
	result._macro_x = ChunkCoord.floor_div(cells[0], Generator.MACRO_CELLS)
	result._macro_y = ChunkCoord.floor_div(cells[1], Generator.MACRO_CELLS)
	return result if result.valid() else null

static func from_chunk(seed: Variant, config: Variant, world: Variant, coord: Variant, version: Variant = VERSION, generator_version: Variant = Generator.VERSION) -> MacroRegionDescriptor:
	if not (config is WorldGenerationConfig) or not (coord is ChunkCoord): return null
	if not config.valid() or not coord.valid() or not WorldContract.token(world): return null
	var address := WorldAddress.create(world, coord, 0, 0, "ground", config)
	return from_address(seed, config, world, address, version, generator_version)

func valid() -> bool:
	if _seed == null or WorldSeed.create(_seed.value) == null or _config == null or not _config.valid() or not WorldContract.token(_world): return false
	var size: int = _config.get_value("chunk_cells")
	var minimum := ChunkCoord.floor_div(-ChunkCoord.LIMIT * size, Generator.MACRO_CELLS)
	var maximum := ChunkCoord.floor_div((ChunkCoord.LIMIT + 1) * size - 1, Generator.MACRO_CELLS)
	return _macro_x >= minimum and _macro_x <= maximum and _macro_y >= minimum and _macro_y <= maximum

func _generation_identity() -> String:
	return Generator.create(_seed, _config, _world).identity()

func identity() -> String:
	return _seed.domain_hash(DOMAIN, CONTRACT + "|" + _generation_identity()) if valid() else ""

func region_key() -> String:
	return _seed.domain_hash(DOMAIN, CONTRACT + "|" + _generation_identity() + "|" + str(_macro_x) + "," + str(_macro_y)) if valid() else ""

static func _bounds(min_x: int, min_y: int, max_x: int, max_y: int) -> Dictionary:
	return {"min_x":str(min_x), "min_y":str(min_y), "max_x":str(max_x), "max_y":str(max_y)}

func as_data() -> Dictionary:
	if not valid(): return {}
	var span: int = Generator.MACRO_CELLS
	var x := _macro_x * span
	var y := _macro_y * span
	var size: int = _config.get_value("chunk_cells")
	var low := -ChunkCoord.LIMIT * size
	var high := (ChunkCoord.LIMIT + 1) * size
	return {"contract":CONTRACT, "version":VERSION, "generator_contract":Generator.CONTRACT,
		"generator_version":Generator.VERSION, "generation_identity":_generation_identity(),
		"identity":identity(), "region_key":region_key(), "world_id":_world,
		"macro_x":str(_macro_x), "macro_y":str(_macro_y), "size_cells":span,
		"nominal_bounds":_bounds(x, y, x + span, y + span),
		"valid_bounds":_bounds(maxi(x, low), maxi(y, low), mini(x + span, high), mini(y + span, high))}
