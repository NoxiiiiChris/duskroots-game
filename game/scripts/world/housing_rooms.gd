class_name HousingRooms
extends RefCounted
## Room recognition for housing (A4, alpha-plan §7.1): a home is a closed
## room on a plot. Starting from a column, the room is the 4-connected set
## of columns lower than a wall (WALL steps = 2 m above its floor) that all
## lie under a roof plate with HEADROOM, bounded by walls, doors and windows,
## with at least one door. Pure data (terrain heights, the structure layer
## and the structure authority's plots): runs headless.

## A wall rises this many 0.25 m steps above the floor; a roof leaves this
## much headroom.
const WALL := 8
const HEADROOM := 8
const MAX_CELLS := 400
const NEIGHBOURS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

## The room around `column` at floor step `floor`, or {}: {cells: Array[
## Vector2i], floor, doors, low: Vector2i, high: Vector2i (bounding box),
## core: the plot's core id}.
static func room_at(builds: StructureAuthority, column: Vector2i, floor: int) -> Dictionary:
	var core := builds.plot_at(column)
	if core.is_empty(): return {}
	var terrain := builds.terrain
	var layer := builds.layer
	if terrain.height(column)>=floor+WALL or not _roofed(layer,column,floor): return {}
	var seen := {column:true}
	var cells: Array[Vector2i] = [column]
	var queue: Array[Vector2i] = [column]
	var doors := {}
	var low := column
	var high := column
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in NEIGHBOURS:
			var next: Vector2i = cell+step
			if seen.has(next): continue
			var boundary := _boundary(layer,terrain,next,floor)
			if boundary.begins_with("door:"):
				doors[boundary] = true
				continue
			if boundary=="wall": continue
			if not _roofed(layer,next,floor): return {}
			seen[next] = true
			cells.append(next)
			queue.append(next)
			low = Vector2i(mini(low.x,next.x),mini(low.y,next.y))
			high = Vector2i(maxi(high.x,next.x),maxi(high.y,next.y))
			if cells.size()>MAX_CELLS: return {}
	if doors.is_empty() or cells.size()<2: return {}
	return {"cells":cells,"floor":floor,"doors":doors.size(),"low":low,"high":high,"core":core.id}

## A door's piece id ("door:..."), "wall" or "" (open floor) for a column
## around a room.
static func _boundary(layer: StructureLayer, terrain: TerrainEditAuthority, column: Vector2i, floor: int) -> String:
	for value: Dictionary in layer.pieces_at(column):
		if value.kind=="door" and absi(int(value.level)-floor)<=2: return str(value.id)
		if value.kind=="window": return "wall"
	if terrain.height(column)>=floor+WALL: return "wall"
	# A lintel or wall top plate reaching down to head height also closes it.
	for bottom: int in layer.plate_levels(column):
		if bottom<floor+WALL and bottom+layer.plate(column,bottom).y>=floor+WALL: return "wall"
	return ""

static func _roofed(layer: StructureLayer, column: Vector2i, floor: int) -> bool:
	for bottom: int in layer.plate_levels(column):
		if bottom>=floor+HEADROOM: return true
	return false

## Every room on a core's plot (for the core panel).
static func rooms_in(builds: StructureAuthority, core: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var taken := {}
	var half := StructureAuthority.half_of(core)
	var at: Vector2i = core.column
	var terrain := builds.terrain
	for z in range(at.y-half,at.y+half):
		for x in range(at.x-half,at.x+half):
			var column := Vector2i(x,z)
			if taken.has(column) or builds.layer.plate_levels(column).is_empty(): continue
			var room := room_at(builds,column,terrain.height(column))
			if room.is_empty(): continue
			for cell: Vector2i in room.cells: taken[cell] = true
			result.append(room)
	return result
