class_name TerrainNaturalField
extends RefCounted
## Natural (unedited) height and lake level of 0.5 m columns, straight from
## the generator and the contour field the mesher draws: Vector2i(height in
## 0.25 m steps, water level or NO_WATER). Headless, cached, main-thread
## owned (the edit authority's view of untouched ground).

const CACHE_LIMIT := 262144

var generator: TerracedWorldGenerator
var _mesher: TerrainContourMesher
var _cache := {}

static func create(source: TerracedWorldGenerator) -> TerrainNaturalField:
	if source==null or not source.valid(): return null
	var result := TerrainNaturalField.new()
	result.generator = source
	result._reset()
	return result

func _reset() -> void:
	_cache.clear()
	_mesher = TerrainContourMesher.create({},generator.edge_seed())
	_mesher.fields.field = TerracedWorldGenerator.Field.new(generator)

func column(at: Vector2i) -> Vector2i:
	if _cache.has(at): return _cache[at]
	if _cache.size()>=CACHE_LIMIT: _reset()
	var result := _mesher.fields.natural_column(at)
	_cache[at] = result
	return result

## Surface biome of the 2 m generator cell a column lies in (A3 yields).
func biome(at: Vector2i) -> String:
	return _mesher.fields.field.biome(floori(at.x/4.0),floori(at.y/4.0))
