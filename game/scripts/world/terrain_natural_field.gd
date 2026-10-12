class_name TerrainNaturalField
extends RefCounted
## Natural (unedited) height and lake level of 0.5 m columns, straight from
## the generator and the contour field the mesher draws: Vector2i(height in
## 0.25 m steps, water level or NO_WATER); and the distance to the nearest
## real edge the tops' bare ground follows (real_edge, for the ground
## cover). Headless, cached, main-thread owned (the edit authority's view of
## untouched ground).

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_LEVELS := TerrainSample.LEVELS
const S_LEVEL := TerrainSample.LEVEL
## Most cached values (columns, sample levels, edge distances) before all
## caches start over.
const CACHE_LIMIT := 262144
## 0.25 m samples along a column's side.
const COLUMN_SAMPLES := 2
## bed_cell where the ground lies on no stream bed.
const NO_BED := Vector2i(-2147483648,-2147483648)

var generator: TerracedWorldGenerator
var _mesher: TerrainContourMesher
var _cache := {}
## Column -> its lowest natural ground (low).
var _lows := {}
## 0.25 m sample -> the cell whose bed owns it (bed_cell).
var _beds := {}
## 0.25 m sample -> natural level, and Vector3i(sample, level) -> distance
## (m) to the real edge below that level.
var _levels := {}
var _edges := {}
## The last fresh sample (real_edge reads its nearest sample twice).
var _last_index := Vector2i.MAX
var _last_sample: Array = []

static func create(source: TerracedWorldGenerator) -> TerrainNaturalField:
	if source==null or not source.valid(): return null
	var result := TerrainNaturalField.new()
	result.generator = source
	result._reset()
	return result

func _reset() -> void:
	_cache.clear()
	_lows.clear()
	_beds.clear()
	_levels.clear()
	_edges.clear()
	_last_index = Vector2i.MAX
	_mesher = TerrainContourMesher.create({},generator.edge_seed())
	_mesher.fields.field = TerracedWorldGenerator.Field.new(generator)

func column(at: Vector2i) -> Vector2i:
	if _cache.has(at): return _cache[at]
	if _cache.size()>=CACHE_LIMIT: _reset()
	var result := _mesher.fields.natural_column(at)
	_cache[at] = result
	return result

## The lowest natural ground (steps) a stream's water lies on within a
## column, else the column's own: the levels of the 0.25 m samples on it and
## on its edge (the points the mesher draws its ground from) that a
## generated stream's bed owns at its own level. Where the rounded corner of
## a lower bed reaches into a column whose middle stands on the bank, this
## reads the bed (TerrainWater.flow_height: a pit beside it drains there).
func low(at: Vector2i) -> int:
	var cached: Variant = _lows.get(at)
	if cached!=null: return cached
	var result := column(at).x
	for dy in range(COLUMN_SAMPLES+1):
		for dx in range(COLUMN_SAMPLES+1):
			var index := at*COLUMN_SAMPLES+Vector2i(dx,dy)
			if _level(index)>=result: continue
			var sample := _natural(index)
			var owner := _mesher.fields.bed_owner(sample)
			if owner!=TerrainContourField.NO_OWNER and int((sample[S_LEVELS] as PackedFloat32Array)[owner])==int(sample[S_LEVEL]): result = int(sample[S_LEVEL])
	_lows[at] = result
	return result

## The 2 m generator cell whose stream bed the natural ground under `point`
## lies on, read at the nearest 0.25 m sample (the points the mesher draws
## its ground from): where a higher bed bows downstream into the next cell
## with its round step (TerrainContourField.bed_owner), the higher cell's;
## NO_BED on a bank (ground above the owning bed) and away from any bed.
## Where a body stands in a brook (WorldGait) follows from it.
func bed_cell(point: Vector2) -> Vector2i:
	var index := Vector2i((point*float(TerrainContourMesher.FINE)/TerrainContourMesher.CELL).round())
	var cached: Variant = _beds.get(index)
	if cached!=null: return cached
	var result := NO_BED
	var sample := _natural(index)
	var owner := _mesher.fields.bed_owner(sample)
	if owner!=TerrainContourField.NO_OWNER and int((sample[S_LEVELS] as PackedFloat32Array)[owner])==int(sample[S_LEVEL]):
		var span := TerrainContourField.REACH*2+1
		var at: Vector2 = sample[S_POINT]
		var home := Vector2i(floori(at.x/TerrainContourMesher.CELL),floori(at.y/TerrainContourMesher.CELL))
		result = home+Vector2i(owner%span-TerrainContourField.REACH,owner/span-TerrainContourField.REACH)
	_beds[index] = result
	return result

## Surface biome of the 2 m generator cell a column lies in (A3 yields).
func biome(at: Vector2i) -> String:
	return _mesher.fields.field.biome(floori(at.x/4.0),floori(at.y/4.0))

## Distance (m) from ground point `point` to the nearest real edge below its
## terrace (a drop of two steps or more): the distance the mesher gives the
## tops for the bare ground's eroded band (TerrainBare), bilinear over the
## 0.25 m samples. Natural ground only.
func real_edge(point: Vector2) -> float:
	var at := point*float(TerrainContourMesher.FINE)/TerrainContourMesher.CELL
	var low := Vector2i(at.floor())
	var f := at-Vector2(low)
	var level := _level(Vector2i(at.round()))
	return lerpf(lerpf(_edge(low,level),_edge(low+Vector2i(1,0),level),f.x),
		lerpf(_edge(low+Vector2i(0,1),level),_edge(low+Vector2i(1,1),level),f.x),f.y)

func _level(index: Vector2i) -> int:
	var cached: Variant = _levels.get(index)
	if cached!=null: return cached
	var result := int(_natural(index)[S_LEVEL])
	_levels[index] = result
	return result

func _edge(index: Vector2i, level: int) -> float:
	var key := Vector3i(index.x,index.y,level)
	var cached: Variant = _edges.get(key)
	if cached!=null: return cached
	var field := _mesher.fields.g(_natural(index),level-1)
	var result := clampf(field*TerrainContourMesher.FIELD_METRES,0.0,TerrainContourMesher.FAR)
	_edges[key] = result
	return result

## A fresh natural sample (only the last is kept: the caches above hold
## what is needed).
func _natural(index: Vector2i) -> Array:
	if index==_last_index: return _last_sample
	if _levels.size()+_edges.size()+_beds.size()>=CACHE_LIMIT: _reset()
	_last_index = index
	_last_sample = _mesher.fields.natural_at(Vector2(index)*(TerrainContourMesher.CELL/float(TerrainContourMesher.FINE)))
	return _last_sample
