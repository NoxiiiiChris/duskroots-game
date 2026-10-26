class_name ElementalState
extends RefCounted
## An elemental's whole state as plain data and back (A4.8 boss rooms BR5,
## user 2026-10-25): what a late joiner receives of a warden's running fight
## from the host. Its mind (state, its time, phase, clip, pose, the flags of
## its states), its body (place, home, health), its hands (each one's
## flight), its fight (the fight clock, the random state, its element's
## running attack) and its encounter (who hit when, its health factor). Its
## effects in flight and its thrown splinters are not in it, nor the groups
## its effects share: they come with A5, where the replication of every
## creature's effects is designed together. Plain numbers, never a world
## address that is saved: a running fight is never saved.
##
## What comes in is checked whole before anything is set (fails closed): a
## state, clip or pose its library does not know, a phase, health or number
## out of range, hands that are not its own leave it as it was.

const VERSION := 1
## A count's highest value (an attack count, a pose).
const MAX_COUNT := 2147483647
## A body named in its data: the player by its actor id, a creature by its
## record's id.
const PLAYER_ID := "player:%s"

static func of(actor: ElementalActor) -> Dictionary:
	return {"version":VERSION,"element":actor.element,"tier":actor.tier,"state":actor.state,"state_time":actor.state_time,"phase":actor.phase,
		"clip":actor.clip,"pose":actor.pose,"pose_ms":actor._pose_ms,"facing":actor.facing,"health":actor.entity.health,"health_max":actor.entity.health_max,
		"position":vector(actor.global_position),"home":vector(actor.home),"chamber_m":actor.chamber_m,"mask":actor.collision_mask,
		"flags":{"done":actor._done,"phase_due":actor._phase_due,"flinch_wait":actor._flinch_wait,"leaving":actor._leaving,
			"stop_wanted":actor._stop_wanted,"turn_way":actor._turn_way},
		"whirl_way":actor.way.whirl_way,"target":body_id(actor.player),"hands":actor.hands.as_data(),"fight":actor.fight.as_data(),
		"encounter":actor.encounter.as_data() if actor.encounter!=null else {}}

## Sets `actor` to the running fight in `saved` (of); false, and nothing set,
## when it does not fit this actor.
static func restore(actor: ElementalActor, saved: Variant) -> bool:
	if not valid(actor,saved): return false
	var data: Dictionary = saved
	var flags: Dictionary = data.flags
	actor.state = str(data.state)
	actor.state_time = float(data.state_time)
	actor.phase = int(data.phase)
	actor.clip = str(data.clip)
	actor.pose = int(data.pose)
	actor._pose_ms = float(data.pose_ms)
	actor.facing = str(data.facing)
	actor.entity.health_max = float(data.health_max)
	actor.entity.health = float(data.health)
	actor.global_position = point(data.position)
	actor.home = point(data.home)
	actor.chamber_m = float(data.chamber_m)
	actor.collision_mask = int(data.mask)
	actor._done = bool(flags.done)
	actor._phase_due = bool(flags.phase_due)
	actor._flinch_wait = float(flags.flinch_wait)
	actor._leaving = bool(flags.leaving)
	actor._stop_wanted = bool(flags.stop_wanted)
	actor._turn_way = int(flags.turn_way)
	actor.way.whirl_way = float(data.whirl_way)
	var target := body_of(actor,str(data.target))
	if target is CharacterBody3D: actor.player = target as CharacterBody3D
	actor.hands.restore(data.hands)
	actor.fight.restore(data.fight)
	if actor.encounter!=null and not (data.encounter as Dictionary).is_empty(): actor.encounter.restore(data.encounter)
	actor.contact.reset()
	# Dying or calmed, it has left the ground as it did entering its death.
	if actor.state in ["death","dead"]: actor.contact.leave()
	# Its whirl's sound and whoever shows its state (the boss room) follow.
	ElementalVoice.loop(actor,actor.state not in ElementalActor.QUIET_STATES and actor.state!="death")
	actor.state_changed.emit(actor.state)
	return true

## Whether `saved` is a running fight of this actor's kind (of).
static func valid(actor: ElementalActor, saved: Variant) -> bool:
	if not saved is Dictionary or actor.data.is_empty(): return false
	var data: Dictionary = saved
	if int(data.get("version",-1))!=VERSION or str(data.get("element",""))!=actor.element: return false
	for key: String in ["state","clip","facing","target"]:
		if not data.get(key) is String: return false
	if not knows_state(actor,str(data.state)) or not str(data.facing) in OctantFacing.DIRECTIONS: return false
	var timing: Dictionary = actor.data.timing_ms
	if not timing.has(str(data.clip)) or not whole(data.get("pose"),0,(timing[str(data.clip)] as Array).size()-1): return false
	if not whole(data.get("phase"),1,2) or not number(data.get("state_time")) or not number(data.get("pose_ms")) or not number(data.get("chamber_m")): return false
	if not number(data.get("whirl_way")) or not number(data.get("health_max")) or not number(data.get("health")): return false
	if float(data.health_max)<=0.0 or float(data.health)<0.0 or float(data.health)>float(data.health_max): return false
	if not is_point(data.get("position")) or not is_point(data.get("home")): return false
	# Its own mask, or the rush's that rams through the player.
	if not data.get("mask") in [PhysicsLayers.MOB_MASK,PhysicsLayers.MOB_MASK&~PhysicsLayers.PLAYER]: return false
	var flags: Variant = data.get("flags")
	if not flags is Dictionary or not (flags as Dictionary).has_all(["done","phase_due","flinch_wait","leaving","stop_wanted","turn_way"]): return false
	if not number(flags.flinch_wait) or not whole(flags.turn_way,-1,1): return false
	if not actor.hands.valid_data(data.get("hands")) or not actor.fight.valid_data(data.get("fight")): return false
	return data.get("encounter") is Dictionary and ((data.encounter as Dictionary).is_empty() or WardenEncounter.valid_data(data.encounter))

## Whether `name` is one of its states: one its actor leads, a shared attack
## or one of its element's, or its heap.
static func knows_state(actor: ElementalActor, name: String) -> bool:
	if name.is_empty(): return false
	for part: String in ["_enter_","_tick_","_end_"]:
		if actor.has_method(part+name): return true
	return name in ElementalActor.PLAIN_ATTACKS or name in actor.fight.arts.plain() or name in actor.fight.arts.led() or name=="dead"

## A body as its data names it ("" for none).
static func body_id(body: Variant) -> String:
	if not body is Node or not is_instance_valid(body): return ""
	if "actor_id" in body: return PLAYER_ID % str(body.get("actor_id"))
	var record: Variant = (body as Node).get("entity")
	return (record as Entity).entity_id if record is Entity else ""

## The body `id` names round `actor`: its player or a creature of the world (null: none).
static func body_of(actor: ElementalActor, id: String) -> Node3D:
	if id.is_empty(): return null
	if is_instance_valid(actor.player) and body_id(actor.player)==id: return actor.player
	for body: Variant in (actor.way.bodies.call() if actor.way.bodies.is_valid() else []):
		if body is Node3D and body_id(body)==id: return body as Node3D
	if not actor.is_inside_tree(): return null
	for node: Node in actor.get_tree().get_nodes_in_group(ActorContact.GROUP):
		if node is Node3D and node!=actor and body_id(node)==id: return node as Node3D
	return null

static func vector(at: Vector3) -> Array:
	return [at.x,at.y,at.z]

static func point(at: Array) -> Vector3:
	return Vector3(float(at[0]),float(at[1]),float(at[2]))

## A finite number.
static func number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

## A whole number from `low` to `high`.
static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and is_equal_approx(float(value),roundf(float(value))))) and int(value)>=low and int(value)<=high

## Three finite numbers.
static func is_point(value: Variant) -> bool:
	return value is Array and (value as Array).size()==3 and (value as Array).all(func(item: Variant) -> bool: return number(item))
