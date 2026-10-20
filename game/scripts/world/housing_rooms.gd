class_name HousingRooms
extends RefCounted
## Room recognition for housing (A4, alpha-plan §7.1; per floor since A4.5,
## §7.2): a room is the 4-connected set of columns on one floor (the terrain
## or a plate top) that all lie under a ceiling plate with HEADROOM, bounded
## by walls (terrain, plates or a window reaching head height WALL steps
## above the floor) and doors. A room is a home when it has a door, or when
## it connects through stairs, a ladder or an opening in its floor to a room
## that is one (upper floors, cellars). A surface tunnel counts as surface
## (A4.8 part 8, user 2026-10-17): its floor is a floor, its rock walls are
## walls (the runs know the hollows) and its rock a ceiling; caves hold no
## plot and so no home. Pure data (terrain heights, the structure layer and
## the structure authority's plots): runs headless.

## A wall rises this many 0.25 m steps above the floor; a ceiling leaves this
## much headroom.
const WALL := 8
const HEADROOM := 8
const MAX_CELLS := 400
## A floor column this many steps lower than the floor is an opening.
const OPENING := 4
## Rooms followed at most when looking for a door through links.
const MAX_LINKED := 8
const NEIGHBOURS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

## The home around `column` on floor step `floor`, or {}: {cells: Array[
## Vector2i], floor, ceiling (lowest ceiling step), doors, low: Vector2i,
## high: Vector2i (bounding box), core: the plot's core id, links: [{column,
## floor}] (rooms reached by stairs, ladders and openings)}.
static func room_at(builds: StructureAuthority, column: Vector2i, floor: int) -> Dictionary:
	var room := enclosure(builds,column,floor)
	if room.is_empty() or int(room.doors)>0: return room
	# No door of its own: a home when a linked room has one.
	var seen := {_key(room):true}
	var queue: Array[Dictionary] = [room]
	while not queue.is_empty() and seen.size()<=MAX_LINKED:
		var current: Dictionary = queue.pop_front()
		for link: Dictionary in current.links:
			var other := enclosure(builds,link.column,int(link.floor))
			if other.is_empty() or seen.has(_key(other)): continue
			if int(other.doors)>0: return room
			seen[_key(other)] = true
			queue.append(other)
	return {}

static func _key(room: Dictionary) -> String:
	return "%s|%d" % [room.low,int(room.floor)]

## The closed room around `column` on `floor` with or without a door, or {}.
static func enclosure(builds: StructureAuthority, column: Vector2i, floor: int) -> Dictionary:
	var core := builds.plot_at(column)
	if core.is_empty(): return {}
	if _boundary(builds,column,floor)!="" or _ceiling(builds,column,floor)==2147483647: return {}
	var seen := {column:true}
	var cells: Array[Vector2i] = [column]
	var queue: Array[Vector2i] = [column]
	var doors := {}
	var low := column
	var high := column
	var ceiling := _ceiling(builds,column,floor)
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in NEIGHBOURS:
			var next: Vector2i = cell+step
			if seen.has(next): continue
			var boundary := _boundary(builds,next,floor)
			if boundary.begins_with("door:"):
				doors[boundary] = true
				continue
			if boundary=="wall": continue
			var above := _ceiling(builds,next,floor)
			if above==2147483647: return {}
			ceiling = mini(ceiling,above)
			seen[next] = true
			cells.append(next)
			queue.append(next)
			low = Vector2i(mini(low.x,next.x),mini(low.y,next.y))
			high = Vector2i(maxi(high.x,next.x),maxi(high.y,next.y))
			if cells.size()>MAX_CELLS: return {}
	if cells.size()<2: return {}
	return {"cells":cells,"floor":floor,"ceiling":ceiling,"doors":doors.size(),"low":low,"high":high,"core":core.id,
		"links":_links(builds,cells,floor)}

## A door's piece id ("door:..."), "wall" or "" (open floor) for a column
## around a room.
static func _boundary(builds: StructureAuthority, column: Vector2i, floor: int) -> String:
	for value: Dictionary in builds.layer.pieces_at(column):
		if value.kind=="door" and absi(int(value.level)-floor)<=2: return str(value.id)
		if value.kind=="window" and int(value.level)>=floor and int(value.level)<floor+WALL: return "wall"
	# Terrain, a wall of plates, a lintel or wall top reaching head height.
	for run: Vector2i in builds.runs(column):
		if run.x<floor+WALL and run.y>=floor+WALL: return "wall"
	return ""

## Bottom step of the lowest plate or tunnel rock at least HEADROOM over the
## floor, or 2147483647 (open sky).
static func _ceiling(builds: StructureAuthority, column: Vector2i, floor: int) -> int:
	var result := 2147483647
	for bottom: int in builds.layer.plate_levels(column):
		if bottom>=floor+HEADROOM: result = mini(result,bottom)
	var rock := builds.space.ground_ceiling(column,floor)
	if rock!=BuildSpace.NO_CEILING and rock>=floor+HEADROOM: result = mini(result,rock)
	return result

## Rooms a room reaches: stairs and ladders on or next to its cells (up from
## this floor, or down from floors whose top arrives here) and openings in
## its floor (down to what lies under them).
static func _links(builds: StructureAuthority, cells: Array[Vector2i], floor: int) -> Array:
	var result := []
	var seen := {}
	var near := {}
	for cell: Vector2i in cells:
		near[cell] = true
		for step: Vector2i in NEIGHBOURS: near[cell+step] = true
	for cell: Vector2i in near:
		for value: Dictionary in builds.layer.pieces_at(cell):
			if not value.kind in ["stairs","ladder"] or seen.has(value.id): continue
			seen[value.id] = true
			var exit := StructureLayer.exit_of(value)
			if int(value.level)==floor: result.append({"column":exit.column,"floor":int(exit.level)})
			elif int(exit.level)==floor: result.append({"column":value.column,"floor":int(value.level)})
	for cell: Vector2i in cells:
		var below := int(builds.surface(cell,floor+1).top)
		if below<=floor-OPENING: result.append({"column":cell,"floor":below})
	return result

## The floor a player standing at `feet` is on: the ground, a tunnel's floor
## or a plate top on either (the runs know the hollows since A4.8 part 8, so a
## floor built in a tunnel counts; Codex 2026-10-20).
static func floor_at(builds: StructureAuthority, feet: Vector3) -> int:
	var column := TerrainEdits.column_at(feet.x,feet.z)
	return int(builds.surface(column,roundi(feet.y/TerrainEdits.STEP_METRES)+1).top)

## Every home on a core's plot, one per floor (for the core panel).
static func rooms_in(builds: StructureAuthority, core: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var taken := {}
	var half := StructureAuthority.half_of(core)
	var at: Vector2i = core.column
	for z in range(at.y-half,at.y+half):
		for x in range(at.x-half,at.x+half):
			var column := Vector2i(x,z)
			var tops: Array[int] = builds.layer.plate_tops(column)
			var held := builds.terrain.hollows.spans(column)
			if tops.is_empty() and held.is_empty(): continue
			# Candidate floors: the ground, every plate top and every tunnel
			# floor on the column (A4.8 part 8).
			tops.append(builds.terrain.height(column))
			for i in range(0,held.size(),2): tops.append(held[i])
			for floor: int in tops:
				if taken.has(Vector3i(x,floor,z)): continue
				var room := room_at(builds,column,floor)
				if room.is_empty(): continue
				for cell: Vector2i in room.cells: taken[Vector3i(cell.x,floor,cell.y)] = true
				result.append(room)
	return result
