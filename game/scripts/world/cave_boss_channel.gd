class_name CaveBossChannel
extends RefCounted
## A flame boss hall's lava channel (A4.8 boss rooms BR6, user 2026-10-25):
## 2 m of lava along the far two thirds of the hall's rim, the seal side dry
## (BossRoomKit flame `lava`), planned with the cave's waters as lava traces
## of their own (the water model's lava: it burns, glows and raises the ash
## climate) that end in no basin (user 2026-10-25). Where the seal's sector
## falls inside the far arc the channel runs in two stretches. Its light is
## the lava vents' beside it (BossRoomKit flame places), none of its own, so
## the hall keeps within the lights an object takes. Layout version 2 only
## (a boss hall); version 1 caves hold none. Split out of CaveWaterPlan,
## which hands itself in.

const KIND := "channel"
## Its way runs along the band's middle (m in from the rim), walked in steps
## of STEP_DEG; a stretch shorter than a lava spring is none.
const OFF_RIM := BossRoom.LAVA_BAND*0.5
const STEP_DEG := 1.0
const MIN_CELLS := CaveWaterPlan.LAVA_SPRING_CELLS

## The channel's stretches in `layout`'s flame boss hall: each its cells one
## after the other in cardinal steps (a trace's way), all on the hall's floor;
## none without one.
static func stretches(layout: CaveLayout) -> Array[Array]:
	var result: Array[Array] = []
	if layout.boss<0 or layout.element!=CaveWaters.FLAME: return result
	var spec: Dictionary = BossRoomKit.ROOMS[BossRoomKit.template_of(layout.element)]
	if not spec.has("lava"): return result
	var hall: Dictionary = layout.rooms[layout.boss]
	var centre: Vector2 = hall.centre
	var half := float(spec.lava)
	var seal := (-layout.seal_inward).angle()
	var way: Array[Vector2i] = []
	var steps := roundi(half*2.0/STEP_DEG)
	for index in range(steps+1):
		var direction := BossRoom.FAR.angle()+deg_to_rad(-half+float(index)*STEP_DEG)
		var off := Vector2.from_angle(direction)
		var cell := CaveLayout.cell_at(centre+off*(CaveLayout.rim_of(hall,off)-OFF_RIM))
		if absf(angle_difference(direction,seal))<=deg_to_rad(BossRoom.SEAL_SECTOR+BossRoom.LAVA_SEAL_MARGIN):
			_close(way,result)
			way = []
			continue
		# A step whose cell lies off the floor (where the rim bends, its middle
		# falls outside the hall) is skipped: the way goes round its corner.
		if not _floor(layout,hall,cell) or way.has(cell): continue
		if not way.is_empty() and absi(cell.x-way[-1].x)+absi(cell.y-way[-1].y)>1:
			# A diagonal step goes round the corner that lies on the hall's floor.
			var corner := Vector2i(cell.x,way[-1].y) if _floor(layout,hall,Vector2i(cell.x,way[-1].y)) else Vector2i(way[-1].x,cell.y)
			if absi(cell.x-way[-1].x)>1 or absi(cell.y-way[-1].y)>1 or not _floor(layout,hall,corner):
				_close(way,result)
				way = []
			else: way.append(corner)
		way.append(cell)
	_close(way,result)
	return result

## Lays one stretch into `plan` as a lava trace (CaveWaterPlan's records): its
## bed sunk like all cave lava, the hall's floor it cuts off lying behind it,
## its ash ring round it; none when it would cut off more than its hall. It
## gathers no volume (record weight 0), so it never widens past its 2 m and
## its zone is its own cells and the floor behind them.
static func add(plan: CaveWaterPlan, cells: Array[Vector2i]) -> bool:
	var beds := {}
	for cell: Vector2i in cells: beds[cell] = plan.floor_of(cell)-TerracedWorldGenerator.LAVA_BED_STEPS
	var over := CaveWaterRoute.banks(beds,plan.waters.lake_water,plan._floors)
	var seen := {}
	var behind := {}
	if not plan._walks(beds,over,seen):
		var shut := plan._closed_with(beds)
		for cell: Vector2i in plan._floors:
			if shut.has(cell) or seen.has(cell): continue
			if int(plan._room_of.get(cell,-1))!=plan.layout.boss: return false
			behind[cell] = true
	var closed := beds.duplicate()
	closed.merge(behind)
	var zone := CaveWaterPlan._as_set(cells)
	zone.merge(behind)
	var record := plan._record(KIND,cells,true,true)
	record.basin = false
	record.weight = 0
	plan._items.append({"record":record,"kind":KIND,"zone":zone,"closed":closed,"over":over,"lava":beds})
	plan.waters.channel.append_array(cells)
	plan._index()
	return true

## A cell of the hall's own floor (carved, the hall's level, in the hall).
static func _floor(layout: CaveLayout, hall: Dictionary, cell: Vector2i) -> bool:
	var middle := (Vector2(cell)+Vector2(0.5,0.5))*CaveLayout.CELL
	return layout.carved(cell.x,cell.y) and layout.level(cell.x,cell.y)==int(hall.level) and layout.in_boss(middle)

static func _close(way: Array[Vector2i], into: Array[Array]) -> void:
	if way.size()>=MIN_CELLS: into.append(way.duplicate())
