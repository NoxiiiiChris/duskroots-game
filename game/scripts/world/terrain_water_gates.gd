class_name TerrainWaterGates
extends RefCounted
## The lake gates of the water model (TerrainWater; split out 2026-10-16 with
## A4.8 underground water): where ground is dug below a neighbouring lake's
## level (an open top beside the lake's columns, a tunnel whose mouth opens
## onto them), the lake's water enters at its level, an unlimited source
## (its level never drops). Static helpers on a TerrainWater; pure data.

## Lake gates near `seeds` (columns): the places dug below a neighbouring
## lake's level (open tops, and hollows whose mouth opens onto the lake),
## joined into gates (key -> {columns: places, level}), each keyed by its
## smallest place so the same terrain gives the same gates (an open top's
## key names its column, as before tunnels). Each column round the seeds is
## read once (a lasso chamber's 1,024 seeds share most of their neighbours:
## 217 ms of Graben's click, 2026-10-20).
static func near(water: TerrainWater, seeds: Array) -> Dictionary:
	var round_seeds := {}
	for column: Vector2i in seeds:
		for dy in range(-1,2):
			for dx in range(-1,2): round_seeds[column+Vector2i(dx,dy)] = true
	var levels := {}
	for column: Vector2i in round_seeds:
		if not beside_lake(water,column): continue
		for at: Vector3i in TerrainWaterPlaces.of(water,column):
			var level := level_at(water,at)
			if level!=TerrainEdits.NO_WATER: levels[at] = level
	var result := {}
	var seen := {}
	var sorted := levels.keys()
	sorted.sort()
	for start: Vector3i in sorted:
		if seen.has(start): continue
		var level: int = levels[start]
		var members := [start]
		var queue := [start]
		seen[start] = true
		while not queue.is_empty():
			var at: Vector3i = queue.pop_back()
			for next: Vector3i in TerrainWaterPlaces.joined(water,at):
				if seen.has(next) or level_at(water,next)!=level: continue
				seen[next] = true
				members.append(next)
				queue.append(next)
		members.sort()
		var first: Vector3i = members[0]
		var name := "%d,%d" % [first.x,first.y] if TerrainWaterPlaces.is_top(first) else "%d,%d,%d" % [first.x,first.y,first.z]
		result[TerrainWater.GATE_PREFIX+name] = {"columns":members,"level":level}
	return result

## The level of the lake beside a place dug below it (an open top beside the
## lake's columns, a hollow whose mouth opens onto them), else NO_WATER.
static func level_at(water: TerrainWater, place: Vector3i) -> int:
	var column := TerrainWaterPlaces.column_of(place)
	if not beside_lake(water,column): return TerrainEdits.NO_WATER
	var own := place.z
	if TerrainWaterPlaces.is_top(place):
		if not water._changed(column) or water.lake_level(column)!=TerrainEdits.NO_WATER: return TerrainEdits.NO_WATER
		own = water.height(column)
		for step: Vector2i in TerrainWater.DIRS4:
			var level := water.lake_level(column+step)
			if level!=TerrainEdits.NO_WATER and own<level: return level
		return TerrainEdits.NO_WATER
	for next: Vector3i in TerrainWaterPlaces.joined(water,place):
		if not TerrainWaterPlaces.is_top(next): continue
		var level := water.lake_level(TerrainWaterPlaces.column_of(next))
		if level!=TerrainEdits.NO_WATER and own<level: return level
	return TerrainEdits.NO_WATER

## Whether natural lake water lies on a neighbour (DIRS4) of `column`: the
## only columns level_at takes a level from (TerrainWater.lake_level of a
## neighbour's top), so a column without it holds no gate's place.
static func beside_lake(water: TerrainWater, column: Vector2i) -> bool:
	for step: Vector2i in TerrainWater.DIRS4:
		if water.natural.column(column+step).y!=TerrainEdits.NO_WATER: return true
	return false

## A lake gate: the lake's water enters its columns at the lake's level.
static func source(water: TerrainWater, gate: Dictionary) -> Dictionary:
	var result := TerrainWater._blank(false)
	result.gate = gate
	TerrainWaterCourse.run(water,(gate.columns as Array).duplicate(),int(gate.level),{"lava":false,"lake":int(gate.level),"own":{},"upstream":{}},result)
	return result
