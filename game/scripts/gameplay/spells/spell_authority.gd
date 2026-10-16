class_name SpellAuthority
extends RefCounted
## The world authority's part of casting (Documentation/plan/spells.md §7,
## §7.1): it decides whether an actor may cast, takes the rift energy, keeps
## the cooldowns and hands back the cast as a serialisable event
## {id, actor, spell, element, origin, target}. Whoever shows the cast (the
## rift tool's magic part, the body's PlayerCast) acts on that event only.
## Nothing here reads the scene; a client never decides a cast by itself.

## Why a cast is refused (shown through the tool's texts).
const REFUSED_UNKNOWN := "unknown"
const REFUSED_LOCKED := "locked"
const REFUSED_COMING := "coming"
const REFUSED_ELEMENT := "element"
const REFUSED_COOLDOWN := "cooldown"
const REFUSED_ENERGY := "energy"
const REFUSED_INVALID := "invalid"
const REFUSED_DEAD := "dead"
## The farthest a cast's origin may be from where the authority knows the
## actor (m); beyond it the cast is refused (a client cannot cast from afar).
const MAX_ORIGIN_OFFSET_M := 3.0

## The authority it belongs to, held weakly (it holds this part).
var _world: WeakRef
## Until A6 opens the Rissgeflecht's rules, spells are cast only with the
## developer setting (user 2026-10-16); with it every spell and every
## element of the bolt may be chosen. The host sets it from its settings.
var unlocked := false
var _next_id := 1
## actor -> {spell id -> seconds left}
var _cooldowns: Dictionary = {}
## actor -> the cast begun and not yet released (its event).
var _pending: Dictionary = {}

func _init(authority: DuskrootWorld) -> void:
	_world = weakref(authority)

## Starts a cast of `spell_id` by `actor` with `element` from `origin` toward
## `target` (world points). Returns {"ok": true, "cast": event} or
## {"ok": false, "reason": REFUSED_*}. The cost is taken only when it is ok.
func begin(actor: String, spell_id: String, element: String, origin: Vector3, target: Vector3) -> Dictionary:
	var spec := SpellBook.spec(spell_id)
	var world := _world.get_ref() as DuskrootWorld
	if spec==null or world==null: return _refuse(REFUSED_UNKNOWN)
	if not unlocked: return _refuse(REFUSED_LOCKED)
	if not spec.implemented(): return _refuse(REFUSED_COMING)
	var vitals := world.player_vitals(actor)
	if vitals==null or not vitals.alive(): return _refuse(REFUSED_DEAD)
	if not origin.is_finite() or not target.is_finite(): return _refuse(REFUSED_INVALID)
	if world.positions.has(actor):
		var known: Variant = world.positions[actor]
		if known is Vector3 and (known as Vector3).distance_to(origin)>MAX_ORIGIN_OFFSET_M: return _refuse(REFUSED_INVALID)
	var cast_element := allowed_element(world,actor,spec,element)
	if cast_element.is_empty(): return _refuse(REFUSED_ELEMENT)
	if cooldown_left(actor,spell_id)>0.0: return _refuse(REFUSED_COOLDOWN)
	if not world.spend_rift_energy(actor,spec.start_cost(vitals.rift_energy_max)): return _refuse(REFUSED_ENERGY)
	_cooldowns[actor] = _cooldowns.get(actor,{})
	_cooldowns[actor][spell_id] = spec.cooldown_s
	var cast := {"id":_next_id,"actor":actor,"spell":spell_id,"element":cast_element,"origin":origin,"target":target,"at":world.elapsed}
	_next_id += 1
	_pending[actor] = cast
	return {"ok":true,"cast":cast}

## The cast `cast_id` of `actor` leaves the hand at `from` along `heading`
## (the body's contact frame). Returns {"ok": true, "release": {id, spell,
## element, from, heading, at}} once per cast, or {"ok": false, "reason"}:
## a cast that was not begun, was released already, or leaves far from where
## the actor stands.
func release(actor: String, cast_id: int, from: Vector3, heading: Vector3) -> Dictionary:
	var world := _world.get_ref() as DuskrootWorld
	var cast: Dictionary = _pending.get(actor,{})
	if world==null or cast.is_empty() or int(cast.id)!=cast_id: return _refuse(REFUSED_INVALID)
	var flat := Vector3(heading.x,0.0,heading.z)
	if not from.is_finite() or not flat.is_finite() or flat.length_squared()<=0.0001: return _refuse(REFUSED_INVALID)
	if world.positions.has(actor) and (world.positions[actor] as Vector3).distance_to(from)>MAX_ORIGIN_OFFSET_M: return _refuse(REFUSED_INVALID)
	_pending.erase(actor)
	return {"ok":true,"release":{"id":cast_id,"spell":cast.spell,"element":cast.element,"from":from,"heading":flat.normalized(),"at":world.elapsed}}

## The element a cast of `spec` by `actor` carries when `wanted` was chosen,
## or "" when that choice is not allowed. A spell of the caster's own element
## takes the actor's element; the developer setting lets the bolt take any.
func allowed_element(world: DuskrootWorld, actor: String, spec: SpellSpec, wanted: String) -> String:
	var record := world.player_entity(actor)
	var own := record.primary_element if record!=null else ""
	if spec.element!=SpellSpec.OWN_ELEMENT: return spec.element
	if wanted.is_empty() or wanted==own: return own
	return wanted if unlocked and wanted in Entity.all_elements() else ""

## Seconds until `actor` may cast `spell_id` again.
func cooldown_left(actor: String, spell_id: String) -> float:
	return float(_cooldowns.get(actor,{}).get(spell_id,0.0))

## One physics tick of `actor`'s casting (AuthorityPlayerTick.advance_actor).
func tick(actor: String, delta: float) -> void:
	var running: Dictionary = _cooldowns.get(actor,{})
	for spell_id: String in running.keys():
		running[spell_id] = float(running[spell_id])-delta
		if float(running[spell_id])<=0.0: running.erase(spell_id)

## Forgets an actor's cooldowns (respawn, leaving).
func forget(actor: String) -> void:
	_cooldowns.erase(actor)
	_pending.erase(actor)

## Forgets every cooldown (the authority's runtime was reset: a load).
func clear() -> void:
	_cooldowns.clear()
	_pending.clear()

func _refuse(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}
