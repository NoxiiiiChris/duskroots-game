class_name TunnelDepth
extends RefCounted
## How deep in a tunnel a spot lies (A4.8 tunnels, user 2026-10-10: daylight
## for the first metres behind an opening, cave-dark deeper in): the way
## through the hollows from a column to the nearest open air, in metres.
## Pure queries on the terrain edit authority (the same on every machine).

## Daylight reaches this far in (m); from here to DARK_METRES it fades to the
## cave's dark.
const DAY_METRES := 3.0
const DARK_METRES := 9.0
const COLUMN := TerrainEdits.COLUMN_METRES

## The way (m) from the hollow `span` ([floor, ceiling], steps) of `column`
## to the nearest open air, through hollows that join it; `limit` (m) when
## there is none within it. Open air is a neighbour column whose ground ends
## below the hollow's ceiling (a mouth, an open cut, a shaft broken through).
static func to_open_air(authority: TerrainEditAuthority, column: Vector2i, span: PackedInt32Array, limit: float = DARK_METRES) -> float:
	var reach := ceili(limit/COLUMN)
	# A column may be entered once per hollow of its own (two tunnels above
	# each other are two places).
	var seen := {Vector3i(column.x,column.y,span[0]):true}
	var front: Array = [[column,span[0],span[1]]]
	for ring in range(1,reach+1):
		var next: Array = []
		for entry: Array in front:
			for step: Vector2i in TerrainEditAuthority.NEIGHBOURS:
				var other: Vector2i = entry[0]+step
				if authority.height(other)<int(entry[2]): return float(ring)*COLUMN
				var joined := _joining(authority.hollows.spans(other),int(entry[1]),int(entry[2]))
				if joined.is_empty(): continue
				var place := Vector3i(other.x,other.y,joined[0])
				if seen.has(place): continue
				seen[place] = true
				next.append([other,joined[0],joined[1]])
		if next.is_empty(): break
		front = next
	return limit

## How dark it is that far in: 0 in daylight, 1 in the cave's dark.
static func darkness(way: float) -> float:
	return smoothstep(DAY_METRES,DARK_METRES,way)

## The span of `held` that shares air with the hollow [floor, ceiling].
static func _joining(held: PackedInt32Array, floor: int, ceiling: int) -> PackedInt32Array:
	for i in range(0,held.size(),2):
		if held[i]<ceiling and held[i+1]>floor: return held.slice(i,i+2)
	return PackedInt32Array()
