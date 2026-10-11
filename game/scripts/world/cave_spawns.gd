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
## authority keeps. The arrival hall holds no creature.

const Clock = preload("res://scripts/gameplay/time_system.gd")

const KIESELMOLCH := "kieselmolch"
const ERZKNACKER := "erzknacker"
const HOHLSPINNE := "hohlspinne"
const GLIMMFALTER := "glimmfalter"
## kind -> creatures (a Glimmfalter: swarms) per cave by tier (from, to), in
## planning order.
const COUNTS := {
	KIESELMOLCH:[Vector2i(1,2),Vector2i(2,3),Vector2i(3,4)],
	ERZKNACKER:[Vector2i(0,1),Vector2i(1,2),Vector2i(2,4)],
	HOHLSPINNE:[Vector2i(0,0),Vector2i(2,3),Vector2i(4,6)],
	GLIMMFALTER:[Vector2i(1,1),Vector2i(1,2),Vector2i(2,3)],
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

## The spawns of the cave `finds` belongs to: [{spawn_id, kind, x, z (m),
## room, storey, rng, count (a swarm's moths, else 1), find (the key of the
## vein an Erzknacker lives at or the find a swarm starts from, else ""),
## ore (an Erzknacker's), wall (the CaveFinds wall spot a Hohlspinne lurks
## on, else {}), thread (the thread spot it hangs over, else {})}].
static func plan(seed: WorldSeed, finds: CaveFinds) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if seed==null or finds==null: return result
	var layout := finds.layout
	var rng := RandomNumberGenerator.new()
	rng.seed = seed.domain_hash("cave-spawns","%s|%d" % [layout.id,layout.tier]).substr(0,15).hex_to_int()
	var rooms: Array[int] = []
	for index in range(layout.rooms.size()):
		if index!=ARRIVAL_ROOM and int(layout.rooms[index].kind)!=CaveLayout.LANDING: rooms.append(index)
	var beyond := func(site: Dictionary) -> bool: return int(site.room)!=ARRIVAL_ROOM
	var veins: Array = finds.finds.filter(func(find: Dictionary) -> bool: return str(find.kind)==CaveFinds.ORE and beyond.call(find))
	var stops: Array = finds.finds.filter(beyond)
	var lights := finds.lights(null)
	var dark := func(site: Dictionary) -> bool:
		return beyond.call(site) and not lights.any(func(island: Dictionary) -> bool:
			return (island.centre as Vector2).distance_to(Vector2(site.x,site.z))<=float(island.radius))
	var walls: Array = finds.walls.filter(dark)
	var threads: Array = finds.threads.filter(dark)
	for kind: String in COUNTS:
		var range_of: Vector2i = COUNTS[kind][layout.tier]
		for index in range(rng.randi_range(range_of.x,range_of.y)):
			var roll := rng.randi()
			var spawn := {"spawn_id":ID % [kind,layout.id,index],"kind":kind,"rng":rng.randi()|1,"count":1,"find":"","ore":"","wall":{},"thread":{}}
			var angle := rng.randf_range(0.0,TAU)
			var share := rng.randf_range(0.0,ROOM_SHARE)
			var moths := rng.randi_range(SWARM.x,SWARM.y)
			match kind:
				KIESELMOLCH:
					if rooms.is_empty(): continue
					var room_index: int = rooms.pop_at(roll%rooms.size())
					var room: Dictionary = layout.rooms[room_index]
					_site(spawn,(room.centre as Vector2)+Vector2.from_angle(angle)*float(room.radius)*share,room_index,int(room.storey))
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

static func _site(spawn: Dictionary, at: Vector2, room: int, storey: int) -> void:
	spawn["x"] = at.x
	spawn["z"] = at.y
	spawn["room"] = room
	spawn["storey"] = storey

static func chunk_of(spawn: Dictionary) -> Vector2i:
	return Vector2i(floori(float(spawn.x)/ChunkRuntimeCoordinator.CHUNK_METRES),floori(float(spawn.z)/ChunkRuntimeCoordinator.CHUNK_METRES))
