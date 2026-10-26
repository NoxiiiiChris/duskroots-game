class_name CaveSpawns
extends RefCounted
## The creatures of a natural cave (A4.8 caves, user 2026-10-10): how many of
## each kind a cave of a tier holds and where each one's site lies, planned
## once from the world seed, the rift's id and the cave's finds, so the
## server and every client plan the same and a revisit never rolls again.
## Pure data. Who stands there is the director's (MobDirector, a kind's own
## spawner): a kind without an actor is planned and not spawned.
##
## A spawn's id carries its cave: `<kind>@<rift id>:<index>`, so it never
## meets an overworld spawn (`<kind>@<chunk>:<index>`) in the cooldowns the
## authority keeps. The arrival hall holds no creature, and the warden's
## chamber (CaveChamber) none but its warden (user 2026-10-16).

const Clock = preload("res://scripts/gameplay/time_system.gd")

const KIESELMOLCH := "kieselmolch"
const ERZKNACKER := "erzknacker"
const HOHLSPINNE := "hohlspinne"
const GLIMMFALTER := "glimmfalter"
## Slimes in the form of the rift's element (user 2026-10-16): a group of one
## to three near the middle of a hall or side chamber, planned last so the
## other kinds keep their sites.
const SLIME := "slime"
## kind -> creatures (a Glimmfalter: swarms) per cave by tier (from, to), in
## planning order.
const COUNTS := {
	KIESELMOLCH:[Vector2i(1,2),Vector2i(2,3),Vector2i(3,4)],
	ERZKNACKER:[Vector2i(0,1),Vector2i(1,2),Vector2i(2,4)],
	HOHLSPINNE:[Vector2i(0,0),Vector2i(2,3),Vector2i(4,6)],
	GLIMMFALTER:[Vector2i(1,1),Vector2i(1,2),Vector2i(2,3)],
	SLIME:[Vector2i(0,1),Vector2i(1,1),Vector2i(1,2)],
}
## Moths of one Glimmfalter swarm.
const SWARM := Vector2i(5,8)
## A defeated cave creature stays away for the visit and comes back after a
## game day at the earliest.
const RESPAWN_MINUTES := Clock.END_OF_DAY
## A Kiesel-Molch stands within this share of its room's radius of the
## middle; an Erzknacker this far before its vein (m).
const ROOM_SHARE := 0.4
const VEIN_OUT := 1.2
const ID := "%s@%s:%d"
const ARRIVAL_ROOM := 0
## The arrival hall is a shelter (user 2026-10-16): hunters break off at its
## edge, wild creatures do not wander in. It reaches this share beyond its
## radius (the rock's lobes) and this far above and below its floor (m).
const SHELTER_REACH := 1.0+CaveLayout.WOBBLE
const SHELTER_RISE := 3.0
## No dry floor for a spawn (dry_spot).
const NO_SPOT := Vector2(INF,INF)

## The spawns of the cave `finds` belongs to: [{spawn_id, kind, x, z (m),
## room, storey, rng, count (a swarm's moths, else 1), find (the key of the
## vein an Erzknacker lives at or the find a swarm starts from, else ""),
## ore (an Erzknacker's), wall (the CaveFinds wall spot a Hohlspinne lurks
## on, else {}), thread (the thread spot it hangs over, else {}), digest (a
## slime group's rolls for SlimeHabitat.group, else "")}].
static func plan(seed: WorldSeed, finds: CaveFinds) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or finds==null: return result
	var layout := finds.layout
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("cave-spawns","%s|%d" % [layout.id,layout.tier]).substr(0,15).hex_to_int()
	var chamber := layout.chamber_room()
	var rooms: Array[int] = []
	for index in range(layout.rooms.size()):
		if index!=ARRIVAL_ROOM and index!=chamber and not int(layout.rooms[index].kind) in [CaveLayout.LANDING,CaveLayout.ANTE]: rooms.append(index)
	var beyond := func(site: Dictionary) -> bool: return int(site.room)!=ARRIVAL_ROOM and int(site.room)!=chamber
	var veins: Array = finds.finds.filter(func(find: Dictionary) -> bool: return str(find.kind)==CaveFinds.ORE and beyond.call(find))
	var stops: Array = finds.finds.filter(beyond)
	var lights := finds.lights(null)
	var dark := func(site: Dictionary) -> bool:
		return beyond.call(site) and not lights.any(func(island: Dictionary) -> bool:
			return (island.centre as Vector2).distance_to(Vector2(site.x,site.z))<=float(island.radius))
	var walls: Array = finds.walls.filter(dark)
	var threads: Array = finds.threads.filter(dark)
	# A slime group takes a room no Kiesel-Molch took, while there is one.
	var slime_rooms: Array[int] = rooms.duplicate()
	for kind: String in COUNTS:
		var range_of: Vector2i = COUNTS[kind][layout.tier]
		for index in range(rng.randi_range(range_of.x,range_of.y)):
			var roll := rng.randi()
			var spawn := {"spawn_id":ID % [kind,layout.id,index],"kind":kind,"rng":rng.randi()|1,"count":1,"find":"","ore":"","wall":{},"thread":{},"digest":""}
			var angle := rng.randf_range(0.0,TAU)
			var share := rng.randf_range(0.0,ROOM_SHARE)
			var moths := rng.randi_range(SWARM.x,SWARM.y)
			match kind:
				KIESELMOLCH:
					if rooms.is_empty(): continue
					var dry: Array = rooms.filter(func(room_index: int) -> bool: return dry_middle(layout,room_index))
					var choice: Array = dry if not dry.is_empty() else rooms
					var room_index: int = choice[roll%choice.size()]
					rooms.erase(room_index)
					var room: Dictionary = layout.rooms[room_index]
					if not _site(spawn,(room.centre as Vector2)+Vector2.from_angle(angle)*float(room.radius)*share,room_index,int(room.storey),layout): continue
				SLIME:
					if slime_rooms.is_empty(): continue
					var free: Array = slime_rooms.filter(func(room_index: int) -> bool: return rooms.has(room_index))
					var pool: Array = free if not free.is_empty() else slime_rooms
					var dry: Array = pool.filter(func(room_index: int) -> bool: return dry_middle(layout,room_index))
					if not dry.is_empty(): pool = dry
					var room_index: int = pool[roll%pool.size()]
					slime_rooms.erase(room_index)
					var room: Dictionary = layout.rooms[room_index]
					spawn.digest = seed.domain_hash("cave-slimes",str(spawn.spawn_id))
					if not _site(spawn,(room.centre as Vector2)+Vector2.from_angle(angle)*float(room.radius)*share,room_index,int(room.storey),layout): continue
				ERZKNACKER:
					if veins.is_empty(): continue
					var vein: Dictionary = veins.pop_at(roll%veins.size())
					spawn.find = vein.key
					spawn.ore = vein.ore
					_site(spawn,Vector2(vein.x,vein.z)+(vein.normal as Vector2)*VEIN_OUT,int(vein.room),int(vein.storey))
				HOHLSPINNE:
					# Wall and thread in turn, whichever the cave still offers.
					var on_wall := (index%2==0 and not walls.is_empty()) or threads.is_empty()
					var spots: Array = walls if on_wall else threads
					if spots.is_empty(): continue
					var spot: Dictionary = spots.pop_at(roll%spots.size())
					spawn["wall" if on_wall else "thread"] = spot
					_site(spawn,(Vector2(spot.cell as Vector2i)+Vector2(0.5,0.5))*CaveLayout.CELL,int(spot.room),int(spot.storey))
				GLIMMFALTER:
					if stops.is_empty(): continue
					var stop: Dictionary = stops.pop_at(roll%stops.size())
					spawn.find = stop.key
					spawn.count = moths
					_site(spawn,Vector2(stop.x,stop.z),int(stop.room),int(stop.storey))
			result.append(spawn)
	return result

## Whether `point` lies in the arrival hall of `layout`, the shelter.
static func in_arrival(layout: CaveLayout, point: Vector3) -> bool:
	if layout==null or layout.rooms.is_empty(): return false
	var hall: Dictionary = layout.rooms[ARRIVAL_ROOM]
	var floor := float(hall.level)*CaveLayout.STEP
	return absf(point.y-floor)<=SHELTER_RISE and Vector2(point.x,point.z).distance_to(hall.centre)<=float(hall.radius)*SHELTER_REACH

## Whether the way from `from` to `to` (m) on the arrival's storey leads
## through the arrival hall (the shelter): a swarm takes no such leg.
static func through_arrival(layout: CaveLayout, from: Vector2, to: Vector2) -> bool:
	if layout==null or layout.rooms.is_empty(): return false
	var hall: Dictionary = layout.rooms[ARRIVAL_ROOM]
	var nearest := Geometry2D.get_closest_point_to_segment(hall.centre,from,to)
	return nearest.distance_to(hall.centre)<=float(hall.radius)*SHELTER_REACH

## Whether `point` lies in a shelter of `layout`: its arrival hall, or its
## boss hall (A4.8 boss rooms, user 2026-10-24: hunters break off at the seal,
## wild creatures never wander in; on the hall's floor and SHELTER_RISE round
## it).
static func in_shelter(layout: CaveLayout, point: Vector3) -> bool:
	if in_arrival(layout,point): return true
	if layout==null or layout.boss<0: return false
	var floor := float(layout.rooms[layout.boss].level)*CaveLayout.STEP
	return absf(point.y-floor)<=SHELTER_RISE and layout.in_boss(Vector2(point.x,point.z))

## Whether a storey holds a shelter (the arrival hall's, a boss hall's): a
## swarm of that storey keeps its legs out of them (through_shelter).
static func shelter_storey(layout: CaveLayout, storey: int) -> bool:
	if layout==null or layout.rooms.is_empty(): return false
	if storey==int(layout.rooms[ARRIVAL_ROOM].storey): return true
	return layout.boss>=0 and storey==int(layout.rooms[layout.boss].storey)

## Whether the way from `from` to `to` (m) leads through a shelter: the
## arrival hall, or the boss hall (its widest rim round its centre).
static func through_shelter(layout: CaveLayout, from: Vector2, to: Vector2) -> bool:
	if through_arrival(layout,from,to): return true
	if layout==null or layout.boss<0: return false
	var hall: Dictionary = layout.rooms[layout.boss]
	var nearest := Geometry2D.get_closest_point_to_segment(hall.centre,from,to)
	return nearest.distance_to(hall.centre)<=float(hall.radius)*(1.0+CaveLayout.BOSS_WOBBLE)

## The plan as it stands with the veins still `left` (CaveFinds.left): an
## Erzknacker whose vein was mined moves to the nearest vein of its storey
## that still stands and no other Erzknacker lives at (user 2026-10-16),
## never into the arrival hall or the warden's chamber (`chamber`: its room,
## -1 without one), and carries that vein's ore; with none left it stays
## away. Plan order decides who moves first, so every host settles the same.
## Other spawns pass as they are.
static func settle(plan: Array[Dictionary], left: Array, chamber := -1) -> Array[Dictionary]:
	var standing := {}
	for find: Dictionary in left:
		if str(find.kind)!=CaveFinds.ORE: continue
		if int(find.room)!=ARRIVAL_ROOM and int(find.room)!=chamber: standing[str(find.key)] = find
	var taken := {}
	for spawn: Dictionary in plan:
		if str(spawn.kind)==ERZKNACKER and standing.has(str(spawn.find)): taken[str(spawn.find)] = true
	var result: Array[Dictionary] = []
	for spawn: Dictionary in plan:
		if str(spawn.kind)!=ERZKNACKER or standing.has(str(spawn.find)):
			result.append(spawn)
			continue
		var from := Vector2(spawn.x,spawn.z)
		var nearest: Dictionary = {}
		for key: String in standing:
			var vein: Dictionary = standing[key]
			if taken.has(key) or int(vein.storey)!=int(spawn.storey): continue
			if nearest.is_empty() or from.distance_to(Vector2(vein.x,vein.z))<from.distance_to(Vector2(nearest.x,nearest.z)): nearest = vein
		if nearest.is_empty(): continue
		taken[str(nearest.key)] = true
		var moved := spawn.duplicate()
		moved.find = nearest.key
		moved.ore = nearest.ore
		_site(moved,Vector2(nearest.x,nearest.z)+(nearest.normal as Vector2)*VEIN_OUT,int(nearest.room),int(nearest.storey))
		result.append(moved)
	return result

## A spawn's site at `at` (m); with `layout` moved off a liquid's reach
## (dry_spot), false where its room has no dry floor (the spawn is left
## out). An Erzknacker's stands in its vein's cell, which is dry (CaveFinds),
## as do a Hohlspinne's wall and thread spots and a swarm's find.
static func _site(spawn: Dictionary, at: Vector2, room: int, storey: int, layout: CaveLayout = null) -> bool:
	var dry := at if layout==null else dry_spot(layout,at,room)
	if not dry.is_finite(): return false
	spawn["x"] = dry.x
	spawn["z"] = dry.y
	spawn["room"] = room
	spawn["storey"] = storey
	return true

## Whether room `index` has dry floor within ROOM_SHARE of its radius round
## its middle (no lake, stream or lava there; CaveWaters.wet).
static func dry_middle(layout: CaveLayout, index: int) -> bool:
	return layout.waters==null or dry_spot(layout,layout.rooms[index].centre,index).is_finite()

## `at` (m), or where a liquid may reach it (CaveWaters.wet) the middle of
## the nearest dry cell on the floor of room `room` within ROOM_SHARE of its
## radius round its middle (the first in row order on a tie), so no creature
## stands in a lake or the lava and a group stays near the middle; NO_SPOT
## without one.
static func dry_spot(layout: CaveLayout, at: Vector2, room: int) -> Vector2:
	var waters := layout.waters
	if waters==null or not waters.wet_at(at): return at
	if room<0 or room>=layout.rooms.size(): return NO_SPOT
	var hall: Dictionary = layout.rooms[room]
	var reach := float(hall.radius)*(1.0+CaveLayout.WOBBLE)
	var low := CaveLayout.cell_at((hall.centre as Vector2)-Vector2(reach,reach))
	var high := CaveLayout.cell_at((hall.centre as Vector2)+Vector2(reach,reach))
	var best := NO_SPOT
	var nearest := INF
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			if not layout.carved(x,y) or layout.level(x,y)!=int(hall.level) or waters.wet(Vector2i(x,y)): continue
			var middle := (Vector2(x,y)+Vector2(0.5,0.5))*CaveLayout.CELL
			if middle.distance_to(hall.centre)>float(hall.radius)*ROOM_SHARE: continue
			if middle.distance_to(at)<nearest:
				nearest = middle.distance_to(at)
				best = middle
	return best

static func chunk_of(spawn: Dictionary) -> Vector2i:
	return Vector2i(floori(float(spawn.x)/ChunkRuntimeCoordinator.CHUNK_METRES),floori(float(spawn.z)/ChunkRuntimeCoordinator.CHUNK_METRES))
