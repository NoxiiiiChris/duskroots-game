class_name RegionDescriptor
extends RefCounted
## One canonical regional lattice cell; provenance only, never a persistent ID.

const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
const Macro = preload("res://scripts/world/macro_region_descriptor.gd")
const VERSION := 1
const CONTRACT := "r4-region-v1"
const DOMAIN := "region"
var _seed: WorldSeed
var _parent: MacroRegionDescriptor
var _parent_identity := ""
var _parent_key := ""
var _region_x: int = 0
var _region_y: int = 0

static func from_address(seed: Variant, config: Variant, world: Variant, address: Variant, version: Variant = VERSION, macro_version: Variant = Macro.VERSION, generator_version: Variant = Generator.VERSION) -> RegionDescriptor:
	if not WorldContract.integer(version, VERSION, VERSION): return null
	var parent := Macro.from_address(seed, config, world, address, macro_version, generator_version)
	if parent == null: return null
	var cells: Array[int] = address.global_cells(config)
	var result := RegionDescriptor.new()
	result._seed = WorldSeed.create(seed.value)
	result._parent = parent
	result._parent_identity = parent.identity()
	result._parent_key = parent.region_key()
	result._region_x = ChunkCoord.floor_div(cells[0], Generator.REGION_CELLS)
	result._region_y = ChunkCoord.floor_div(cells[1], Generator.REGION_CELLS)
	return result if result.valid() else null

static func from_chunk(seed: Variant, config: Variant, world: Variant, coord: Variant, version: Variant = VERSION, macro_version: Variant = Macro.VERSION, generator_version: Variant = Generator.VERSION) -> RegionDescriptor:
	if not (config is WorldGenerationConfig) or not (coord is ChunkCoord): return null
	if not config.valid() or not coord.valid() or not WorldContract.token(world): return null
	var address := WorldAddress.create(world, coord, 0, 0, "ground", config)
	return from_address(seed, config, world, address, version, macro_version, generator_version)

func valid() -> bool:
	if _seed == null or WorldSeed.create(_seed.value) == null or _parent == null or not _parent.valid(): return false
	var parent := _parent.as_data()
	if parent.identity != _parent_identity or parent.region_key != _parent_key: return false
	# Bind the private seed to the public parent contract without private-field access.
	var prefix: String = Macro.CONTRACT + "|" + parent.generation_identity
	if _seed.domain_hash(Macro.DOMAIN, prefix) != _parent_identity: return false
	if _seed.domain_hash(Macro.DOMAIN, prefix + "|" + parent.macro_x + "," + parent.macro_y) != _parent_key: return false
	var bounds: Dictionary = parent.nominal_bounds
	var span: int = Generator.REGION_CELLS
	# Range-check before multiplying even a forged int64 region coordinate.
	if _region_x < ChunkCoord.floor_div(bounds.min_x.to_int(), span) or _region_x >= ChunkCoord.floor_div(bounds.max_x.to_int(), span): return false
	if _region_y < ChunkCoord.floor_div(bounds.min_y.to_int(), span) or _region_y >= ChunkCoord.floor_div(bounds.max_y.to_int(), span): return false
	var x := _region_x * span
	var y := _region_y * span
	var clipped: Dictionary = parent.valid_bounds
	return maxi(x, clipped.min_x.to_int()) < mini(x + span, clipped.max_x.to_int()) \
		and maxi(y, clipped.min_y.to_int()) < mini(y + span, clipped.max_y.to_int())

func identity() -> String:
	return _seed.domain_hash(DOMAIN, CONTRACT + "|" + _parent_identity) if valid() else ""

func region_key() -> String:
	return _seed.domain_hash(DOMAIN, CONTRACT + "|" + _parent_key + "|" + str(_region_x) + "," + str(_region_y)) if valid() else ""

static func _bounds(min_x: int, min_y: int, max_x: int, max_y: int) -> Dictionary:
	return {"min_x":str(min_x), "min_y":str(min_y), "max_x":str(max_x), "max_y":str(max_y)}

func as_data() -> Dictionary:
	if not valid(): return {}
	var parent := _parent.as_data()
	var span: int = Generator.REGION_CELLS
	var x := _region_x * span
	var y := _region_y * span
	var clipped: Dictionary = parent.valid_bounds
	return {"contract":CONTRACT, "version":VERSION, "identity":identity(), "region_key":region_key(),
		"macro_region":parent, "region_x":str(_region_x), "region_y":str(_region_y), "size_cells":span,
		"nominal_bounds":_bounds(x, y, x + span, y + span),
		"valid_bounds":_bounds(maxi(x, clipped.min_x.to_int()), maxi(y, clipped.min_y.to_int()),
			mini(x + span, clipped.max_x.to_int()), mini(y + span, clipped.max_y.to_int()))}
