class_name SlimeHabitat
extends RefCounted
## Where and when wild Slimes live (user 2026-10-09). Rules alone, the same on
## a host: the group a chunk holds (deterministic: seed, chunk and the biome at
## the planned spot), the element a biome is home to, the ground a slime keeps
## to, the celestial elements' times of day and the night a leaf slime rests
## in. MobDirector spawns by them, SlimeBrain lives by them.

const Clock = preload("res://scripts/gameplay/time_system.gd")

## A chunk holds slimes with this chance; their spot lies MARGIN m inside the
## chunk, within SPAN m.
const CHANCE := 0.3
const MARGIN := 2.0
const SPAN := 12.0
## Rolls are taken of this many.
const ROLLS := 1000
## Sun, moon and star are extremely rare (0.9 %, user 2026-09-26).
const CELESTIAL_ROLLS := 9
## The element a biome is home to (the surface biome at the planned spot: a
## lake and its bank are the water's, its ice the frost's). In its home a slime
## carries that element in HOME_ROLLS of ROLLS, else one of the other four
## base elements alike; a place that is nobody's home rolls freely.
const HOME := {"grass":"nature","grove":"nature","forest":"nature","stone":"earth","desert":"earth","swamp":"water",
	TerrainAsh.BIOME:"flame","snow":"frost","beach":"water","water":"water","ice":"frost"}
const HOME_ROLLS := 600
## A spawn is one slime below GROUP_TWO_FROM of ROLLS, two below
## GROUP_THREE_FROM, else three; they stand GROUP_SPREAD m round the spot. A
## celestial element's slime is always alone.
const GROUP_TWO_FROM := 400
const GROUP_THREE_FROM := 800
const GROUP_SPREAD := 1.6
## Size classes of ten rolls: small below, large from; a group holds at most
## one large slime.
const SIZE_ROLLS := 10
const SMALL_BELOW := 3
const LARGE_FROM := 8
## The level grows by one every so many metres from the world's origin, plus
## a roll of LEVEL_ROLLS.
const LEVEL_BAND_METRES := 64.0
const LEVEL_ROLLS := 3
## A group's members roll their own minds: the seed of each lies this far on.
const RNG_STRIDE := 7919
## The group stands turned by a roll of this many steps round its spot.
const TURN_STEPS := 4096
## Where the chunk's digest holds the size roll of the first member and of
## the later ones (two characters each, from MEMBER_SIZES_AT on).
const FIRST_SIZE_AT := 25
const MEMBER_SIZES_AT := 47
## Ground every slime is at home on beside the biome it was born in: a lake,
## its bank and its ice belong to no climate.
const SHORES := ["beach","water","ice"]
## The parts of a day (game minutes; test values beside the sky's own fades):
## dawn from an hour before the sky lightens, the day once it is light, dusk
## while it darkens, night once it is dark.
const DAWN := "dawn"
const DAY := "day"
const DUSK := "dusk"
const NIGHT := "night"
const DAWN_LEAD_MINUTES := 60
const DAWN_FROM := Clock.DAWN-DAWN_LEAD_MINUTES
const DAY_FROM := Clock.DAWN_FADE_END
const DUSK_FROM := Clock.NIGHT_FADE_START
const NIGHT_FROM := Clock.NIGHT_FULL
## The parts of the day a celestial element's slime is there in; outside them
## its place is empty.
const TIMES := {"sun":[DAY],"moon":[NIGHT],"star":[DAWN,DUSK]}
## The element whose slime rests at night (the leaf slime).
const NIGHT_REST := "nature"
## The grounds an element's slime is at home in (ActorContact.at_ease): they
## do not slow it, and lava does not burn it.
const AT_EASE := {"water":[ActorContact.WATER],"flame":[ActorContact.LAVA],"frost":[ActorContact.SNOW]}

static func _unit(digest: String, from: int) -> float:
	return digest.substr(from,7).hex_to_int()/float(0x10000000)

static func _roll(digest: String, from: int, length: int, of: int) -> int:
	return digest.substr(from,length).hex_to_int()%of

## The spot a chunk's slimes live round ({}: the chunk holds none): `x`, `z`,
## the chunk's `key` and its `digest`, of which group() reads the rest.
static func site(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	var digest := seed.domain_hash("mobs",coord.key())
	if digest.is_empty() or _unit(digest,0)>=CHANCE: return {}
	var chunk := ChunkRuntimeCoordinator.CHUNK_METRES
	return {"key":coord.key(),"digest":digest,"x":coord.x*chunk+MARGIN+_unit(digest,7)*SPAN,"z":coord.y*chunk+MARGIN+_unit(digest,14)*SPAN}

## The element of the slimes of a site whose spot lies in `biome`.
static func element(digest: String, biome: String) -> String:
	var roll := _roll(digest,21,4,ROLLS)
	if roll<CELESTIAL_ROLLS: return Entity.SPECIAL_ELEMENTS[roll%Entity.SPECIAL_ELEMENTS.size()]
	var home := str(HOME.get(biome,""))
	if home.is_empty(): return Entity.BASE_ELEMENTS[roll%Entity.BASE_ELEMENTS.size()]
	if _roll(digest,36,4,ROLLS)<HOME_ROLLS: return home
	var strangers: Array = Entity.BASE_ELEMENTS.filter(func(other: String) -> bool: return other!=home)
	return strangers[_roll(digest,40,2,strangers.size())]

## The slimes of a site (site()) whose spot lies in `biome`: one to three of
## one element and one level (a celestial element's: one), each {spawn_id, x,
## z, element, size, level, rng}. The first keeps the chunk's own id, so a
## cooldown saved before the groups still counts.
static func group(spot: Dictionary, biome: String) -> Array[Dictionary]:
	var digest: String = spot.digest
	var of_element := element(digest,biome)
	var count_roll := _roll(digest,42,4,ROLLS)
	var count := 1 if TIMES.has(of_element) else 1+int(count_roll>=GROUP_TWO_FROM)+int(count_roll>=GROUP_THREE_FROM)
	var level := 1+int(Vector2(spot.x,spot.z).length()/LEVEL_BAND_METRES)+_roll(digest,27,1,LEVEL_ROLLS)
	var turn := float(_roll(digest,46,3,TURN_STEPS))/float(TURN_STEPS)*TAU
	var seed_value := digest.substr(28,8).hex_to_int()
	var has_large := false
	var members: Array[Dictionary] = []
	for i in range(count):
		var size_roll := _roll(digest,FIRST_SIZE_AT if i==0 else MEMBER_SIZES_AT+2*i,2,SIZE_ROLLS)
		var size := "small" if size_roll<SMALL_BELOW else ("large" if size_roll>=LARGE_FROM and not has_large else "normal")
		has_large = has_large or size=="large"
		var away := Vector2.from_angle(turn+TAU*float(i)/float(count))*(GROUP_SPREAD if count>1 else 0.0)
		members.append({"spawn_id":"slime@"+str(spot.key) if i==0 else "slime@%s:%d" % [spot.key,i],
			"x":float(spot.x)+away.x,"z":float(spot.z)+away.y,"element":of_element,"size":size,"level":level,
			"rng":(seed_value+i*RNG_STRIDE)|1})
	return members

## The part of the day at `minute` of it.
static func part_of_day(minute: int) -> String:
	if minute<DAWN_FROM or minute>=NIGHT_FROM: return NIGHT
	if minute<DAY_FROM: return DAWN
	return DAY if minute<DUSK_FROM else DUSK

## Whether an element's slime is there at `minute` of the day (below 0: no
## clock, it is).
static func present(of_element: String, minute: int) -> bool:
	return minute<0 or not TIMES.has(of_element) or part_of_day(minute) in TIMES[of_element]

## Whether an element's slime rests at `minute` of the day.
static func rests(of_element: String, minute: int) -> bool:
	return of_element==NIGHT_REST and minute>=0 and part_of_day(minute)==NIGHT

## Whether ground of `biome` is home to a slime born in `home_biome` ("": it
## has none and is at home anywhere).
static func at_home(biome: String, home_biome: String) -> bool:
	return home_biome.is_empty() or biome==home_biome or biome in SHORES
