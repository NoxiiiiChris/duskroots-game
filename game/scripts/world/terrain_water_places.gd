class_name TerrainWaterPlaces
extends RefCounted
## The places the water model walks (A4.8 underground water, world.md §3.2
## row "Underground water and lava"): a 0.5 m column is one place on its open
## top and one more in each of its tunnel hollows (TerrainHollows spans).
## A place is Vector3i(column x, column z, floor): TOP for the open top (its
## ground is the column's, its air reaches up without end), a span's floor
## for a hollow (its air is the span, floor to ceiling). Two places of
## neighbouring columns are joined where their air overlaps: open tops always
## (as before tunnels), a hollow and an open top where the top lies below the
## hollow's ceiling (a mouth, a shaft, a pit beside it), two hollows where
## their spans overlap. Within a column the places never touch (at least
## TerrainHollows.ROOF of ground lies between them). Without hollows every
## place is TOP and the graph is the columns' of the model before tunnels.
## Static helpers on a TerrainWater (no cycle of references); pure data.

const TOP := TerrainWater.HIGH
const DIRS4 := TerrainWater.DIRS4

## The open top of a column.
static func top(column: Vector2i) -> Vector3i:
	return Vector3i(column.x,column.y,TOP)

static func column_of(place: Vector3i) -> Vector2i:
	return Vector2i(place.x,place.y)

static func is_top(place: Vector3i) -> bool:
	return place.z==TOP

## The column's places: its top first, then its hollows bottom to top.
static func of(water: TerrainWater, column: Vector2i) -> Array[Vector3i]:
	var result: Array[Vector3i] = [top(column)]
	if water.hollows==null or water.hollows.is_empty(): return result
	var held := water.hollows.spans(column)
	for i in range(0,held.size(),2): result.append(Vector3i(column.x,column.y,held[i]))
	return result

## The ground (steps) the liquid finds at a place: the column's flow height
## on its top (TerrainWater.flow_height; HIGH under a solid piece), the
## hollow's floor in a hollow.
static func ground(water: TerrainWater, place: Vector3i) -> int:
	return water.flow_height(Vector2i(place.x,place.y)) if place.z==TOP else place.z

## The ceiling of a hollow place (steps); HIGH on a top, and for a hollow
## that is gone (a stale place: no air).
static func ceiling(water: TerrainWater, place: Vector3i) -> int:
	if place.z==TOP: return TerrainWater.HIGH
	var held := water.hollows.spans(Vector2i(place.x,place.y))
	for i in range(0,held.size(),2):
		if held[i]==place.z: return held[i+1]
	return place.z

## The places of the four neighbouring columns joined to `place` (their air
## overlaps), in DIRS4 order, each column's top before its hollows.
static func joined(water: TerrainWater, place: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var hollows := water.hollows
	if hollows==null or hollows.is_empty():
		for step: Vector2i in DIRS4: result.append(Vector3i(place.x+step.x,place.y+step.y,TOP))
		return result
	if place.z==TOP:
		# An open top joins its neighbours' tops, and their hollows whose
		# ceiling stands over its ground (read only where one lies near).
		var low := TerrainWater.HIGH
		for step: Vector2i in DIRS4:
			var other := Vector2i(place.x+step.x,place.y+step.y)
			result.append(Vector3i(other.x,other.y,TOP))
			var held := hollows.spans(other)
			if held.is_empty(): continue
			if low==TerrainWater.HIGH: low = water.height(Vector2i(place.x,place.y))
			for i in range(0,held.size(),2):
				if low<held[i+1]: result.append(Vector3i(other.x,other.y,held[i]))
		return result
	var high := ceiling(water,place)
	for step: Vector2i in DIRS4:
		var other := Vector2i(place.x+step.x,place.y+step.y)
		if water.height(other)<high: result.append(Vector3i(other.x,other.y,TOP))
		var held := hollows.spans(other)
		for i in range(0,held.size(),2):
			if maxi(place.z,held[i])<mini(high,held[i+1]): result.append(Vector3i(other.x,other.y,held[i]))
	return result

## A place whose ground was dug: a hollow always (it fills as a dug pit
## does), a top below its natural ground.
static func dug(water: TerrainWater, place: Vector3i) -> bool:
	return place.z!=TOP or water.dug(Vector2i(place.x,place.y))

## A lake's level at a place (only on a top), else NO_WATER.
static func lake(water: TerrainWater, place: Vector3i) -> int:
	return water.lake_level(Vector2i(place.x,place.y)) if place.z==TOP else TerrainEdits.NO_WATER

## The composed liquid at a place (Vector4i), or null.
static func held(water: TerrainWater, place: Vector3i) -> Variant:
	return water.columns.get(Vector2i(place.x,place.y)) if place.z==TOP else water.below.get(place)

## Whether a hollow of the column or of a neighbour meets open air across
## their shared edge (a mouth): the water there can enter or leave a tunnel.
static func mouth(water: TerrainWater, column: Vector2i) -> bool:
	var hollows := water.hollows
	if hollows==null or hollows.is_empty(): return false
	var own := hollows.spans(column)
	for step: Vector2i in DIRS4:
		var other := column+step
		if not own.is_empty() and water.height(other)<own[own.size()-1]: return true
		var held := hollows.spans(other)
		if not held.is_empty() and water.height(column)<held[held.size()-1]: return true
	return false
