class_name CaveWaterRoute
extends RefCounted
## The ways of a cave's springs, the dry walk, the banks and the lakes'
## outlines (A4.8 cave waters, split out of CaveWaterPlan): a spring's stream runs from a wall's foot by cardinal
## steps that never climb, winding across level floor by a hashed cost per
## cell, to the first lake (water) or lava lake (lava) it meets, onto an
## earlier trace of its liquid (and on along it, so two traces through one
## cell agree), or to the lowest room floor it reaches within its length.
## Ties go by the cell, so every host walks the same way. Static functions
## on a plan that is being built; pure data.

## The cost noise that winds a stream across a level floor.
const NOISE := 0.6
const NONE := Vector2i(2147483647,2147483647)

## The way of a spring from `start` on `waters` as planned so far (`lava`: a
## lava spring); [start] when it reaches nothing below it.
static func way(waters: CaveWaterPlan, start: Vector2i, lava: bool) -> Array[Vector2i]:
	var limit := (TerrainStreams.LAVA_MAX_CELLS if lava else TerrainStreams.MAX_CELLS)-TerrainStreamRoute.BRIDGE_CELLS
	var cost := {start:0.0}
	var steps := {start:1}
	var came := {}
	var settled := {}
	var heap := Heap.new()
	heap.push(0.0,start)
	var joins := waters.trace_cells(lava)
	var end := NONE
	var lowest := start
	while not heap.empty():
		var at: Vector2i = heap.pop()
		if settled.has(at): continue
		settled[at] = true
		var tail := tail_of(joins[at],at).size() if at!=start and joins.has(at) else 0
		var fits := int(steps[at])+tail<=limit
		if fits and at!=start and (waters.ends_in(at,lava) or joins.has(at)):
			end = at
			break
		if fits and waters.in_room(at) and _lower(waters,at,lowest,cost): lowest = at
		for side: Vector2i in CaveLayout.DIRS:
			var next: Vector2i = at+side
			if settled.has(next) or not waters.passable(at,next,lava,int(steps[at])): continue
			var total := float(cost[at])+1.0+TerrainStreams.hash01(next,waters.salt())*NOISE
			if cost.has(next) and float(cost[next])<=total: continue
			cost[next] = total
			steps[next] = int(steps[at])+1
			came[next] = at
			heap.push(total,next)
	if end==NONE: end = lowest
	var path: Array[Vector2i] = [end]
	while path[-1]!=start: path.append(came[path[-1]])
	path.reverse()
	if joins.has(end): path.append_array(tail_of(joins[end],end))
	return path

## Whether `cell` lies lower than `lowest` (the farther on a tie).
static func _lower(waters: CaveWaterPlan, cell: Vector2i, lowest: Vector2i, cost: Dictionary) -> bool:
	var own := waters.floor_of(cell)
	var other := waters.floor_of(lowest)
	return own<other or (own==other and float(cost[cell])>float(cost[lowest]))

## The cells after `cell` on the trace `record`.
static func tail_of(record: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var cells: Array = record.cells
	for index in range(cells.find(cell)+1,cells.size()): result.append(cells[index])
	return result

## `feet` furthest (Chebyshev cells) from the `ends` (cell -> room) of their
## room (`rooms`: cell -> room) first, then in cell order.
static func far_first(feet: Array[Vector2i], ends: Dictionary, rooms: Dictionary) -> Array[Vector2i]:
	var reach := {}
	for foot: Vector2i in feet:
		var nearest := 2147483647
		for cell: Vector2i in ends:
			if int(ends[cell])==int(rooms.get(foot,-1)): nearest = mini(nearest,maxi(absi(cell.x-foot.x),absi(cell.y-foot.y)))
		reach[foot] = nearest
	var result := feet.duplicate()
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if int(reach[a])!=int(reach[b]): return int(reach[a])>int(reach[b])
		return a.x<b.x or (a.x==b.x and a.y<b.y))
	return result

## The carved cells walked to from the arrival over cells off `closed`: a
## neighbour at most CaveLayout.WALK_STEPS above or below, by each cell's
## level in `over` or else in `floors` (cell -> steps). Cell -> true.
static func reached(layout: CaveLayout, closed: Dictionary, floors: Dictionary, over: Dictionary) -> Dictionary:
	var start := CaveLayout.cell_at(layout.arrival)
	if closed.has(start) or not floors.has(start): return {}
	var seen := {start:true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		var own := int(over.get(cell,floors[cell]))
		for side: Vector2i in CaveLayout.DIRS:
			var next: Vector2i = cell+side
			if seen.has(next) or closed.has(next) or not floors.has(next): continue
			if absi(int(over.get(next,floors[next]))-own)>CaveLayout.WALK_STEPS: continue
			seen[next] = true
			open.append(next)
	return seen

## Whether `seen` (reached) holds every one of the `carved` cells of
## `floors` off `closed`.
static func all_dry(carved: int, closed: Dictionary, floors: Dictionary, seen: Dictionary) -> bool:
	var shut := 0
	for cell: Vector2i in closed:
		if floors.has(cell): shut += 1
	return seen.size()==carved-shut

## The ground beside `beds` (cell -> bed steps) as TerrainStreams.level_of
## raises it: dry carved ground (in `floors`, off the beds and the `lakes`)
## beside a bed at or below it rises a step above it, and ground within
## BANK_REACH at a bed's level rises a step at a time. Cell -> its raised
## level, where it changes.
static func banks(beds: Dictionary, lakes: Dictionary, floors: Dictionary) -> Dictionary:
	var result := {}
	var done := {}
	var reach := TerrainStreams.BANK_REACH
	for bed_cell: Vector2i in beds:
		for dy in range(-reach,reach+1):
			for dx in range(-reach,reach+1):
				var cell: Vector2i = bed_cell+Vector2i(dx,dy)
				if done.has(cell) or beds.has(cell) or lakes.has(cell) or not floors.has(cell): continue
				done[cell] = true
				var own := int(floors[cell])
				var bank := own
				var levels := {}
				for ey in range(-reach,reach+1):
					for ex in range(-reach,reach+1):
						var other: Vector2i = cell+Vector2i(ex,ey)
						if not beds.has(other): continue
						var bed := int(beds[other])
						levels[bed] = true
						if bed>=own and maxi(absi(ex),absi(ey))==1: bank = maxi(bank,bed+TerracedWorldGenerator.BED_STEPS)
				while levels.has(bank): bank += TerracedWorldGenerator.BED_STEPS
				if bank!=own: result[cell] = bank
	return result

## Drops lake cells until each one's eight neighbours hold it: more lake,
## rock, or floor (`floors`) at least as high as the shore (never a passage falling
## away beside the water).
static func hold(cells: Dictionary, level: int, floors: Dictionary) -> void:
	var changed := true
	while changed:
		changed = false
		for cell: Vector2i in cells.keys():
			if not _held(cell,cells,level,floors):
				cells.erase(cell)
				changed = true

static func _held(cell: Vector2i, cells: Dictionary, level: int, floors: Dictionary) -> bool:
	for dy in range(-1,2):
		for dx in range(-1,2):
			var other := cell+Vector2i(dx,dy)
			if not cells.has(other) and floors.has(other) and int(floors[other])<level: return false
	return true

## Each lake cell's ring from the shore (1: beside dry ground).
static func rings(cells: Dictionary) -> Dictionary:
	var rings := {}
	var open: Array[Vector2i] = []
	for cell: Vector2i in cells:
		for side: Vector2i in CaveLayout.DIRS:
			if not cells.has(cell+side):
				rings[cell] = 1
				open.append(cell)
				break
	var at := 0
	while at<open.size():
		var cell: Vector2i = open[at]
		at += 1
		for side: Vector2i in CaveLayout.DIRS:
			var next := cell+side
			if cells.has(next) and not rings.has(next):
				rings[next] = int(rings[cell])+1
				open.append(next)
	return rings

## A small binary min-heap of (cost, cell).
class Heap:
	var costs: Array[float] = []
	var cells: Array[Vector2i] = []

	func empty() -> bool:
		return costs.is_empty()

	func push(cost: float, cell: Vector2i) -> void:
		costs.append(cost)
		cells.append(cell)
		var at := costs.size()-1
		while at>0:
			var parent := (at-1)/2
			if not _before(at,parent): break
			_swap(at,parent)
			at = parent

	func pop() -> Vector2i:
		var top := cells[0]
		var last := costs.size()-1
		_swap(0,last)
		costs.pop_back()
		cells.pop_back()
		var at := 0
		while true:
			var left := at*2+1
			var right := left+1
			var best := at
			if left<costs.size() and _before(left,best): best = left
			if right<costs.size() and _before(right,best): best = right
			if best==at: break
			_swap(at,best)
			at = best
		return top

	## Ties go by the cell, so every host walks the same way.
	func _before(a: int, b: int) -> bool:
		if costs[a]!=costs[b]: return costs[a]<costs[b]
		return cells[a].x<cells[b].x or (cells[a].x==cells[b].x and cells[a].y<cells[b].y)

	func _swap(a: int, b: int) -> void:
		var cost := costs[a]
		costs[a] = costs[b]
		costs[b] = cost
		var cell := cells[a]
		cells[a] = cells[b]
		cells[b] = cell
