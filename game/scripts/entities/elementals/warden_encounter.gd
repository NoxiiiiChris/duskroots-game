class_name WardenEncounter
extends RefCounted
## The fight of a cave's warden on the host (A4.8 boss rooms, user 2026-10-17
## and 2026-10-24, Documentation/plan/dungeons-and-bosses.md §1): who takes
## part, the health it assembles with and what everyone who took part gets
## when it calms. Plain data, the same on every host for the same hits; a
## late joiner receives it (as_data), a save never keeps it (a running fight
## resets on load).
##
## Taking part (plan/combat.md §1.5): a hit within PART_SECONDS of its fight
## clock before it calms and standing within PART_METRES of it then; a
## companion's hit counts for its owner. Its health grows by
## SCALE_PER_PLAYER for every further player in its hall when it assembles,
## fixed until it rests again (whoever comes or goes later changes nothing).
## Everyone who took part is credited its one drop (ElementalDrops: later
## victories half the matter and ore, the Wirbelkern always) and, once per
## element, the first victory (DuskrootWorld.calm_warden: XP by the cave's
## tier, the findings block).

const PART_SECONDS := 30.0
const PART_METRES := 30.0
const SCALE_PER_PLAYER := 0.6
## At most this many players' hits are held (co-op is designed up to 16).
const MAX_HITTERS := 16

## Its element and the cave's tier ("medium", "hard").
var element := ""
var tier := ""
## The host's world (crediting, findings); null in a test without one.
var authority: DuskrootWorld
## The players who may take part (Callable() -> Array of bodies with an
## actor_id): the local one until A5.
var bodies := Callable()
## Player id -> its last hit on the fight clock (s).
var last_hits := {}
## The health factor it assembled with (1 for one player).
var scale := 1.0

static func create(of_element: String, cave_tier: String, world: DuskrootWorld, players: Callable) -> WardenEncounter:
	var result := WardenEncounter.new()
	result.element = of_element
	result.tier = cave_tier
	result.authority = world
	result.bodies = players
	return result

## The player id a hit counts for: a player's own, a companion's owner's
## ("" for a hit of nobody's).
static func hitter_of(attacker: Node) -> String:
	if attacker==null: return ""
	if "owner_id" in attacker and not str(attacker.get("owner_id")).is_empty(): return str(attacker.get("owner_id"))
	return str(attacker.get("actor_id")) if "actor_id" in attacker else ""

## A hit on the warden by `attacker` at its fight clock `at` (s).
func hit(attacker: Node, at: float) -> void:
	var id := hitter_of(attacker)
	if not id.is_empty(): last_hits[id] = at

## It assembles with `occupants` players in its hall: its health grows with
## every further one, fixed until it rests again.
func assemble(record: Entity, base_health: float, occupants: int) -> void:
	scale = 1.0+SCALE_PER_PLAYER*float(maxi(occupants,1)-1)
	record.health_max = base_health*scale
	record.health = record.health_max

## Who took part when it calms at `where` on fight clock `now`: a hit within
## PART_SECONDS and standing within PART_METRES; in id order.
func participants(where: Vector3, now: float) -> Array[String]:
	var near := {}
	for body: Variant in (bodies.call() if bodies.is_valid() else []):
		if body is Node3D and "actor_id" in body and (body as Node3D).global_position.distance_to(where)<=PART_METRES:
			near[str(body.get("actor_id"))] = true
	var result: Array[String] = []
	for id: String in last_hits:
		if near.has(id) and now-float(last_hits[id])<=PART_SECONDS: result.append(id)
	result.sort()
	return result

## Credits everyone who took part (`gains`: its drop, ElementalDrops.of) and
## notes each one's first victory; returns {player id: what it was credited}.
func reward(where: Vector3, now: float, gains: Dictionary) -> Dictionary:
	var given := {}
	for id: String in participants(where,now):
		var first := authority!=null and not authority.calmed_warden(id,element)
		var share := gains if first or authority==null else ElementalDrops.later(gains,element)
		if authority!=null:
			ElementalDrops.credit_to(authority,id,share)
			authority.calm_warden(id,element,tier)
		given[id] = share
	return given

## It rests again: the fight is forgotten.
func reset() -> void:
	last_hits.clear()
	scale = 1.0

## The fight's state for a late joiner.
func as_data() -> Dictionary:
	return {"element":element,"tier":tier,"last_hits":last_hits.duplicate(),"scale":scale}

## Whether `saved` is a fight's state (as_data): who hit when and the
## health factor (one player or more).
static func valid_data(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	var fight: Dictionary = saved
	if not fight.get("last_hits") is Dictionary or (fight.last_hits as Dictionary).size()>MAX_HITTERS: return false
	if not ElementalState.number(fight.get("scale")) or float(fight.scale)<1.0: return false
	for id: Variant in fight.last_hits:
		if not id is String or str(id).is_empty() or not ElementalState.number(fight.last_hits[id]): return false
	return true

## Sets the fight back as a late joiner receives it (as_data; valid_data was asked first).
func restore(saved: Dictionary) -> void:
	last_hits = (saved.last_hits as Dictionary).duplicate()
	scale = float(saved.scale)
