class_name CaveLayout
extends RefCounted
## The layout of one natural cave (A4.8 caves, user 2026-10-09): the cave
## behind a rift is its own space, a heightfield like the overworld's (one
## floor height per 2 m cell, in 0.25 m steps) cut into solid rock. A cave is
## a chain of halls on storeys, each storey joined to the next by a descent of
## small landings, with dead-end side chambers off the halls; passages wind
## between them and never climb faster than a body walks (WALK_STEPS per
## cell). Its difficulty tier (0 easy .. 2 hard) steers its size and depth.
##
## Built once per cave from the world seed and the rift's id, so the server
## and every client compute the same cave; a layout whose rooms cannot all be
## walked to from the arrival and back is rolled again (ATTEMPTS), then the
## plain fallback (one hall) stands. Pure data, read-only after create: safe
## on worker threads.
##
## Heights: the space has its own frame. The arrival hall's floor lies at
## ENTRANCE_STEPS and the cave goes down from there, so the deepest floor
## (DEPTH_STEPS below) and what is dug under it stay inside the edit limits
## (TerrainEdits.MIN_HEIGHT .. MAX_HEIGHT) without moving them.
##
## Versions (A4.8 boss rooms, user 2026-10-18): a cave is built at the layout
## version saved with it (CaveVersion). Version 1 is the layout from before
## the boss rooms and is kept exactly as it was; from BOSS_VERSION on, a cave
## that holds a warden's chamber (CaveChamber.FROM_TIER) ends in a boss hall
## 22 to 26 m across in a block of slots of its own, entered only through an
## anteroom and the seal across its neck.

const TIER_COUNT := 3
## The newest layout version, the first one, and the first with boss halls.
const VERSION := 2
const FIRST_VERSION := 1
const BOSS_VERSION := 2
## The arrival floor, the solid rock's top and the deepest floor a cave may
## reach below the arrival (user 2026-09-30: about -48 m), in steps.
const ENTRANCE_STEPS := 160
const ROCK_STEPS := 176
const DEPTH_STEPS := 192
## Level difference between neighbouring cells a body still walks (0.5 m).
const WALK_STEPS := 2
## The rock's biome (its ground and wall looks).
const BIOME := "stone"
const STEP := TerracedWorldGenerator.STEP_METRES
const CELL := 2.0
## Rooms stand on a grid of slots this many cells wide; a slot holds at most
## one room, a passage joins the rooms of two neighbouring slots.
const SLOT_CELLS := 12
## Per tier: storeys, halls per storey (from, to), side chambers per storey
## (from, to), landings between two storeys and the drop of one descent
## passage (steps).
const TIERS := [
	{"storeys":1,"halls":Vector2i(3,4),"sides":Vector2i(1,2),"landings":0,"drop":0},
	{"storeys":2,"halls":Vector2i(3,4),"sides":Vector2i(1,3),"landings":4,"drop":12},
	{"storeys":4,"halls":Vector2i(3,5),"sides":Vector2i(2,3),"landings":4,"drop":15},
]
## Room radii (m) by kind, how far a room's centre is thrown off its slot's
## centre (m), and how far a hall's floor may differ from its storey's (steps,
## reached over its passage like a descent).
const HALL_RADIUS := Vector2(5.0,8.0)
const SIDE_RADIUS := Vector2(3.5,5.5)
const LANDING_RADIUS := Vector2(2.6,3.4)
const JITTER := 2.5
const HALL_WANDER := 2
## Outline wobble of a room (share of its radius, lobes).
const WOBBLE := 0.16
const LOBES := Vector2i(3,6)
## Passages: half width (m), sample spacing (m), sideways sway (m) and its
## waves along one passage.
const PASSAGE_RADIUS := Vector2(1.8,2.6)
const SAMPLE_METRES := 1.0
const SWAY := Vector2(1.0,3.0)
const WAVES := Vector2(0.5,1.5)
## Layout rolls before the fallback, and tries per room to find a free slot.
const ATTEMPTS := 12
const SLOT_TRIES := 8
const DIRS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
## A neighbouring cell this much higher is a wall (1.5 m, the cliff rule).
const WALL_STEPS := 6
## From BOSS_VERSION on: the boss hall stands at the middle of a block of
## BOSS_SLOTS x BOSS_SLOTS free slots reserved beside the last hall of the
## last storey before that storey's side chambers (user 2026-10-18: 22-26 m
## across, a boss footprint with its clearance): its radius (m), outline
## wobble and lobes, and how many steps its floor lies under the storey's
## lowest hall (from, to; at least HALL_WANDER, so no side chamber of the
## storey lies deeper). Its own random domain (BOSS_DOMAIN).
const BOSS_SLOTS := 2
const BOSS_RADIUS := Vector2(11.5,12.5)
const BOSS_WOBBLE := 0.04
const BOSS_LOBES := Vector2i(3,5)
const BOSS_DROP := Vector2i(HALL_WANDER,HALL_WANDER+2)
const BOSS_DOMAIN := "cave-layout-boss"
## Its anteroom (radius, m) on the side of that last hall, at the boss hall's
## level, joined to it by a straight neck NECK_RADIUS either side of its axis
## and NECK_METRES long between the two rims; the seal lies across the neck on
## the boss hall's rim.
const ANTE_RADIUS := Vector2(3.0,3.4)
const NECK_RADIUS := 1.6
const NECK_METRES := 2.0
enum {HALL, LANDING, SIDE, BOSS, ANTE}

var tier := 0
## The layout version it was built at (CaveVersion: the one saved with the
## cave, the newest for a cave never saved).
var version := VERSION
## From BOSS_VERSION on, with a chamber: the boss hall's and its anteroom's
## room indices (-1 without), and the seal across the neck: its centre on the
## boss hall's rim (m), the way along it and the way into the hall.
var boss := -1
var ante := -1
var seal_centre := Vector2.ZERO
var seal_along := Vector2.RIGHT
var seal_inward := Vector2.UP
## The rift this cave lies behind and that rift's element (TerrainRifts
## .ELEMENTS; "" unknown). The element shapes no rock: it colours the cave's
## crystals and its creatures (CaveFinds, the cave creatures).
var id := ""
var element := ""
## The rift's ground point in the overworld (x, z in m), set by the space
## that opens the cave (WorldSpaces); it shapes no rock: a cave slime's level
## is the one a slime would have there (CaveResidents). Zero when unknown.
var origin := Vector2.ZERO
## [{kind, slot, centre (m), radius (m), level (steps), storey, phase, lobes}]
## in build order; rooms[0] is the arrival hall.
var rooms: Array[Dictionary] = []
## Where a body arrives (m) and where the way back lies on the floor: its
## centre (m) and the direction of its tear.
var arrival := Vector2.ZERO
var exit_centre := Vector2.ZERO
var exit_along := Vector2.RIGHT
## The carved cells' area and the attempt that stood (ATTEMPTS: the fallback).
var bounds := Rect2i()
var attempt := 0
## The cave's lakes, streams and lava (CaveWaters), planned once the layout
## stands; its lakes' beds are part of the floor (level).
var waters: CaveWaters
var _levels := {}

## The cave of `id` (the rift's id, RiftSites) at `tier`, built at
## `layout_version`, or null for arguments no cave can be made of.
static func create(seed: WorldSeed, id: String, cave_tier: int, of_element: String = "", layout_version: int = VERSION) -> CaveLayout:
	if not can_create(seed,id,cave_tier,layout_version): return null
	var with_boss := layout_version>=BOSS_VERSION and cave_tier>=CaveChamber.FROM_TIER
	for roll in range(ATTEMPTS+1):
		var layout := CaveLayout.new()
		layout.tier = cave_tier
		layout.id = id
		layout.element = of_element
		layout.version = layout_version
		layout.attempt = roll
		var rng := RandomNumberGenerator.new()
		rng.seed = seed.domain_hash(BOSS_DOMAIN if with_boss else "cave-layout","%s|%d|%d" % [id,cave_tier,roll]).substr(0,15).hex_to_int()
		if roll==ATTEMPTS:
			if with_boss: layout._fallback_boss(rng)
			else: layout._fallback()
		elif not (layout._plan_boss(rng) if with_boss else layout._plan(rng)): continue
		layout._carve(rng)
		if not layout.connected() or (with_boss and not layout.sealed()): continue
		layout._levels.make_read_only()
		layout.waters = CaveWaters.create(seed,layout)
		return layout
	return null

## Whether `create` takes these arguments (it is then null only when no roll
## and not even the fallback walks, which a hall alone always does): a known
## layout version among them.
static func can_create(seed: WorldSeed, id: String, cave_tier: int, layout_version: int = VERSION) -> bool:
	return seed!=null and not id.is_empty() and cave_tier>=0 and cave_tier<TIER_COUNT and layout_version>=FIRST_VERSION and layout_version<=VERSION

## The floor level (steps) of a cell: a carved cell's (a lake's bed where
## one lies, CaveWaters), else the solid rock's.
func level(x: int, y: int) -> int:
	var own := int(_levels.get(Vector2i(x,y),ROCK_STEPS))
	return own if waters==null else waters.bed(Vector2i(x,y),own)

## The floor level (steps) of a cell as carved, before the waters.
func carved_level(x: int, y: int) -> int:
	return int(_levels.get(Vector2i(x,y),ROCK_STEPS))

func carved(x: int, y: int) -> bool:
	return _levels.has(Vector2i(x,y))

## The carved cells, in carving order.
func cells() -> Array:
	return _levels.keys()

## Carved cell -> its floor as carved (read-only once the layout stands).
func floors() -> Dictionary:
	return _levels

## The cell holding a point (m).
static func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x/CELL),floori(point.y/CELL))

## The sides (DIRS) on which a carved cell meets a wall: solid rock, or a
## floor at least WALL_STEPS higher. Empty for a cell that is not carved.
func wall_sides(x: int, y: int) -> Array[Vector2i]:
	var sides: Array[Vector2i] = []
	if not carved(x,y): return sides
	for side: Vector2i in DIRS:
		if level(x+side.x,y+side.y)-level(x,y)>=WALL_STEPS: sides.append(side)
	return sides

## The storey (0: the arrival's) a floor level belongs to.
func storey_of(steps: int) -> int:
	var storey := int(TIERS[tier].landings)*int(TIERS[tier].drop)
	return 0 if storey==0 else clampi((ENTRANCE_STEPS-steps+storey/2)/storey,0,int(TIERS[tier].storeys)-1)

## Metres a floor level lies below the arrival hall.
static func depth_metres(steps: int) -> float:
	return float(ENTRANCE_STEPS-steps)*STEP

## The room of the warden's chamber (A4.8): the boss hall where there is one,
## else the deepest hall beyond the arrival of a version 1 cave from
## CaveChamber.FROM_TIER on; -1 without a chamber.
func chamber_room() -> int:
	if boss>=0: return boss
	if tier<CaveChamber.FROM_TIER or version>=BOSS_VERSION: return -1
	var deepest := -1
	for index in range(rooms.size()):
		var room: Dictionary = rooms[index]
		if index==CaveSpawns.ARRIVAL_ROOM or int(room.kind)!=HALL: continue
		if deepest<0 or int(room.level)<int(rooms[deepest].level): deepest = index
	return deepest

## Whether a point (m) lies in the boss hall: past the seal, inside the
## hall's rim (and `inset` m inside it). False without a boss hall.
func in_boss(point: Vector2, inset: float = 0.0) -> bool:
	if boss<0: return false
	var room: Dictionary = rooms[boss]
	var offset := point-(room.centre as Vector2)
	return offset.length()<rim_of(room,offset)-inset

## Whether a point (m) lies in the boss hall, its anteroom or the neck
## between them (where the boss room's own cut shows, DepthCutaway).
func in_boss_area(point: Vector2) -> bool:
	if boss<0: return false
	if in_boss(point): return true
	var hall_ante: Dictionary = rooms[ante]
	var offset := point-(hall_ante.centre as Vector2)
	if offset.length()<rim_of(hall_ante,offset): return true
	return Geometry2D.get_closest_point_to_segment(point,hall_ante.centre,seal_centre).distance_to(point)<=NECK_RADIUS

## A room's radius (m) toward `direction` from its centre, with its outline's
## wobble (as _disc carves it).
static func rim_of(room: Dictionary, direction: Vector2) -> float:
	if int(room.lobes)==0: return float(room.radius)
	var wobble := BOSS_WOBBLE if int(room.kind)==BOSS else WOBBLE
	return float(room.radius)*(1.0+wobble*sin(direction.angle()*int(room.lobes)+float(room.phase)))

## One hall with the arrival in it.
func _fallback() -> void:
	rooms = [_room(HALL,Vector2i.ZERO,Vector2.ZERO,HALL_RADIUS.x,ENTRANCE_STEPS,0,0.0,LOBES.x,-1)]

## The arrival hall with the boss hall's block beside it (a cave that holds a
## chamber keeps one when no roll stood).
func _fallback_boss(rng: RandomNumberGenerator) -> void:
	_fallback()
	var halls: Array[int] = [0]
	_add_boss(rng,{Vector2i.ZERO:true},0,halls,0)

## Rolls the rooms: a self-avoiding walk over the slots. False when it ran
## into itself.
func _plan(rng: RandomNumberGenerator) -> bool:
	var spec: Dictionary = TIERS[tier]
	var taken := {}
	var at := Vector2i.ZERO
	var heading := rng.randi_range(0,DIRS.size()-1)
	var floor := ENTRANCE_STEPS
	var previous := -1
	for storey in range(int(spec.storeys)):
		var halls: Array[int] = []
		for hall in range(rng.randi_range(spec.halls.x,spec.halls.y)):
			if previous>=0:
				var next := _free_slot(rng,taken,at,heading)
				if next.z<0: return false
				at = Vector2i(next.x,next.y)
				heading = next.z
			var own := floor if previous<0 else floor-rng.randi_range(0,HALL_WANDER)
			previous = _add(rng,taken,HALL,at,HALL_RADIUS,own,storey,previous)
			halls.append(previous)
		for side in range(rng.randi_range(spec.sides.x,spec.sides.y)):
			var from: int = halls[rng.randi_range(0,halls.size()-1)]
			var spot := _free_slot(rng,taken,rooms[from].slot,rng.randi_range(0,DIRS.size()-1))
			if spot.z<0: continue
			_add(rng,taken,SIDE,Vector2i(spot.x,spot.y),SIDE_RADIUS,int(rooms[from].level)-rng.randi_range(0,HALL_WANDER),storey,from)
		if storey==int(spec.storeys)-1: break
		for landing in range(int(spec.landings)):
			var next := _free_slot(rng,taken,at,heading)
			if next.z<0: return false
			at = Vector2i(next.x,next.y)
			heading = next.z
			floor -= int(spec.drop)
			previous = _add(rng,taken,LANDING,at,LANDING_RADIUS,floor,storey,previous)
	return floor>=ENTRANCE_STEPS-DEPTH_STEPS

## The walk of _plan from BOSS_VERSION on: the boss hall follows the last
## storey's halls, its block reserved beside the last of them ahead of the
## storey's side chambers (which keep to the other halls). False when the walk
## ran into itself or no block beside that hall was free.
func _plan_boss(rng: RandomNumberGenerator) -> bool:
	var spec: Dictionary = TIERS[tier]
	var taken := {}
	var at := Vector2i.ZERO
	var heading := rng.randi_range(0,DIRS.size()-1)
	var floor := ENTRANCE_STEPS
	var previous := -1
	var last := int(spec.storeys)-1
	for storey in range(int(spec.storeys)):
		var halls: Array[int] = []
		for hall in range(rng.randi_range(spec.halls.x,spec.halls.y)):
			if previous>=0:
				var next := _free_slot(rng,taken,at,heading)
				if next.z<0: return false
				at = Vector2i(next.x,next.y)
				heading = next.z
			var own := floor if previous<0 else floor-rng.randi_range(0,HALL_WANDER)
			previous = _add(rng,taken,HALL,at,HALL_RADIUS,own,storey,previous)
			halls.append(previous)
		if storey==last and not _add_boss(rng,taken,previous,halls,storey): return false
		for side in range(rng.randi_range(spec.sides.x,spec.sides.y)):
			var from: int = halls[rng.randi_range(0,halls.size()-1)]
			var spot := _free_slot(rng,taken,rooms[from].slot,rng.randi_range(0,DIRS.size()-1))
			if spot.z<0: continue
			_add(rng,taken,SIDE,Vector2i(spot.x,spot.y),SIDE_RADIUS,int(rooms[from].level)-rng.randi_range(0,HALL_WANDER),storey,from)
		if storey==last: break
		for landing in range(int(spec.landings)):
			var next := _free_slot(rng,taken,at,heading)
			if next.z<0: return false
			at = Vector2i(next.x,next.y)
			heading = next.z
			floor -= int(spec.drop)
			previous = _add(rng,taken,LANDING,at,LANDING_RADIUS,floor,storey,previous)
	return floor>=ENTRANCE_STEPS-DEPTH_STEPS

## Reserves a free block of BOSS_SLOTS x BOSS_SLOTS slots beside the slot of
## room `previous` and adds the boss hall at its middle (under the lowest of
## `halls`) and its anteroom toward `previous`, joined to it by its passage.
## False when every block beside it is taken.
func _add_boss(rng: RandomNumberGenerator, taken: Dictionary, previous: int, halls: Array[int], storey: int) -> bool:
	var blocks := _free_blocks(taken,rooms[previous].slot)
	if blocks.is_empty(): return false
	var origin: Vector2i = blocks[rng.randi_range(0,blocks.size()-1)]
	for dy in range(BOSS_SLOTS):
		for dx in range(BOSS_SLOTS):
			taken[origin+Vector2i(dx,dy)] = true
	var lowest := ENTRANCE_STEPS
	for index: int in halls: lowest = mini(lowest,int(rooms[index].level))
	var centre := (Vector2(origin)+Vector2.ONE*BOSS_SLOTS*0.5)*SLOT_CELLS*CELL
	var toward := ((rooms[previous].centre as Vector2)-centre).normalized()
	var hall := _room(BOSS,origin,centre,rng.randf_range(BOSS_RADIUS.x,BOSS_RADIUS.y),lowest-rng.randi_range(BOSS_DROP.x,BOSS_DROP.y),storey,
		rng.randf_range(0.0,TAU),rng.randi_range(BOSS_LOBES.x,BOSS_LOBES.y),-1)
	var rim := rim_of(hall,toward)
	var ante_radius := rng.randf_range(ANTE_RADIUS.x,ANTE_RADIUS.y)
	rooms.append(_room(ANTE,origin,centre+toward*(rim+NECK_METRES+ante_radius),ante_radius,int(hall.level),storey,
		rng.randf_range(0.0,TAU),rng.randi_range(LOBES.x,LOBES.y),previous))
	ante = rooms.size()-1
	hall.from = ante
	rooms.append(hall)
	boss = rooms.size()-1
	seal_centre = centre+toward*rim
	seal_inward = -toward
	seal_along = toward.orthogonal()
	return true

## The origins of the blocks of BOSS_SLOTS x BOSS_SLOTS free slots that touch
## slot `at` on one of its sides, in a fixed order.
static func _free_blocks(taken: Dictionary, at: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for side: Vector2i in DIRS:
		for shift in range(BOSS_SLOTS):
			var across := Vector2i(absi(side.y),absi(side.x))
			var ahead := side if side.x+side.y>0 else side*BOSS_SLOTS
			var origin: Vector2i = at+ahead-across*shift
			var free := true
			for dy in range(BOSS_SLOTS):
				for dx in range(BOSS_SLOTS):
					if taken.has(origin+Vector2i(dx,dy)): free = false
			if free: result.append(origin)
	return result

## A free slot beside `at`, straight on from `heading` or turned: Vector3i
## (slot x, slot y, heading), heading -1 when every side is taken.
func _free_slot(rng: RandomNumberGenerator, taken: Dictionary, at: Vector2i, heading: int) -> Vector3i:
	for attempt_index in range(SLOT_TRIES):
		var turn := rng.randi_range(-1,1) if attempt_index>0 else (0 if rng.randf()<0.5 else rng.randi_range(-1,1))
		var way := posmod(heading+turn,DIRS.size())
		var slot: Vector2i = at+DIRS[way]
		if not taken.has(slot): return Vector3i(slot.x,slot.y,way)
	return Vector3i(0,0,-1)

func _add(rng: RandomNumberGenerator, taken: Dictionary, kind: int, slot: Vector2i, radius: Vector2, floor: int, storey: int, from: int) -> int:
	taken[slot] = true
	var centre := (Vector2(slot)+Vector2(0.5,0.5))*SLOT_CELLS*CELL+Vector2(rng.randf_range(-JITTER,JITTER),rng.randf_range(-JITTER,JITTER))
	rooms.append(_room(kind,slot,centre,rng.randf_range(radius.x,radius.y),floor,storey,rng.randf_range(0.0,TAU),rng.randi_range(LOBES.x,LOBES.y),from))
	return rooms.size()-1

static func _room(kind: int, slot: Vector2i, centre: Vector2, radius: float, floor: int, storey: int, phase: float, lobes: int, from: int) -> Dictionary:
	return {"kind":kind,"slot":slot,"centre":centre,"radius":radius,"level":floor,"storey":storey,"phase":phase,"lobes":lobes,"from":from}

## Cuts the rooms and the passages into the rock. Every carver is a disc
## with a level; a cell takes the level of the disc it lies deepest inside
## (by its share of the radius), so a room keeps its floor where a passage
## enters it.
func _carve(rng: RandomNumberGenerator) -> void:
	var scores := {}
	for room: Dictionary in rooms:
		_disc(scores,room.centre,float(room.radius),int(room.level),float(room.phase),int(room.lobes),BOSS_WOBBLE if int(room.kind)==BOSS else WOBBLE)
	for room: Dictionary in rooms:
		if int(room.from)<0: continue
		var other: Dictionary = rooms[int(room.from)]
		if int(room.kind)==BOSS: _neck(scores,other,room)
		else: _passage(rng,scores,other,room)
	var first: Dictionary = rooms[0]
	# The way back lies off the hall's centre, the body arrives beside it.
	var side := Vector2.from_angle(rng.randf_range(0.0,TAU))
	exit_centre = (first.centre as Vector2)+side*float(first.radius)*0.35
	exit_along = side.orthogonal()
	arrival = (first.centre as Vector2)-side*float(first.radius)*0.15
	var low := Vector2i(2147483647,2147483647)
	var high := Vector2i(-2147483648,-2147483648)
	for cell: Vector2i in _levels:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	bounds = Rect2i(low,high-low+Vector2i.ONE)

## A winding passage from room `a` to room `b`: level with `a` inside it,
## then falling evenly to `b`'s floor at its rim.
func _passage(rng: RandomNumberGenerator, scores: Dictionary, a: Dictionary, b: Dictionary) -> void:
	var from: Vector2 = a.centre
	var to: Vector2 = b.centre
	var length := from.distance_to(to)
	var across := (to-from).orthogonal().normalized()
	var sway := rng.randf_range(SWAY.x,SWAY.y)*(1.0 if rng.randf()<0.5 else -1.0)
	var waves := rng.randf_range(WAVES.x,WAVES.y)
	var radius := rng.randf_range(PASSAGE_RADIUS.x,PASSAGE_RADIUS.y)
	var leave := float(a.radius)/length
	var enter := 1.0-float(b.radius)/length
	var samples := ceili(length/SAMPLE_METRES)
	for index in range(samples+1):
		var share := float(index)/samples
		var point := from.lerp(to,share)+across*sin(share*PI)*sin(share*TAU*waves)*sway
		var fall := clampf((share-leave)/maxf(enter-leave,0.001),0.0,1.0)
		_disc(scores,point,radius,roundi(lerpf(float(a.level),float(b.level),fall)),0.0,0)

## The boss hall's straight neck from its anteroom `a` to `hall`'s seal and
## a little past it, at the hall's level.
func _neck(scores: Dictionary, a: Dictionary, hall: Dictionary) -> void:
	var from: Vector2 = a.centre
	var to := seal_centre+seal_inward*NECK_RADIUS
	var samples := ceili(from.distance_to(to)/SAMPLE_METRES)
	for index in range(samples+1):
		_disc(scores,from.lerp(to,float(index)/samples),NECK_RADIUS,int(hall.level),0.0,0)

func _disc(scores: Dictionary, centre: Vector2, radius: float, floor: int, phase: float, lobes: int, wobble: float = WOBBLE) -> void:
	var reach := radius*(1.0+wobble)
	var low := Vector2i(floori((centre.x-reach)/CELL),floori((centre.y-reach)/CELL))
	var high := Vector2i(floori((centre.x+reach)/CELL),floori((centre.y+reach)/CELL))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var offset := (Vector2(x,y)+Vector2(0.5,0.5))*CELL-centre
			var rim := radius if lobes==0 else radius*(1.0+wobble*sin(offset.angle()*lobes+phase))
			var score := offset.length()/rim
			var cell := Vector2i(x,y)
			if score>=1.0 or score>=float(scores.get(cell,2.0)): continue
			scores[cell] = score
			_levels[cell] = floor

## Whether the boss hall is walked into only through its neck: every step
## between a cell of the hall and a carved cell outside it comes from the
## neck (the anteroom's side of the seal). True without a boss hall.
func sealed() -> bool:
	if boss<0: return true
	var from: Vector2 = rooms[ante].centre
	for cell: Vector2i in _levels:
		if not in_boss((Vector2(cell)+Vector2(0.5,0.5))*CELL): continue
		for step: Vector2i in DIRS:
			var next := cell+step
			if not _levels.has(next) or absi(int(_levels[next])-int(_levels[cell]))>WALK_STEPS: continue
			var at := (Vector2(next)+Vector2(0.5,0.5))*CELL
			if in_boss(at): continue
			if Geometry2D.get_closest_point_to_segment(at,from,seal_centre).distance_to(at)>NECK_RADIUS+CELL: return false
	return true

## Whether every carved cell is walked to from the arrival (and so back:
## the step rule is the same both ways).
func connected() -> bool:
	var start := Vector2i(floori(arrival.x/CELL),floori(arrival.y/CELL))
	if not _levels.has(start): return false
	var seen := {start:true}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for step: Vector2i in DIRS:
			var next := cell+step
			if seen.has(next) or not _levels.has(next) or absi(int(_levels[next])-int(_levels[cell]))>WALK_STEPS: continue
			seen[next] = true
			open.append(next)
	return seen.size()==_levels.size()
