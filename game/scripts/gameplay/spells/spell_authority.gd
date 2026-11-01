class_name SpellAuthority
extends RefCounted
## The world authority's part of casting (Documentation/plan/spells.md §7,
## §7.1): it decides whether an actor may cast, takes the rift energy, keeps
## the cooldowns and hands back the cast as a serialisable event
## {id, actor, spell, element, origin, target, at}. Whoever shows the cast
## (the rift tool's magic part, the body's PlayerCast) acts on that event
## only. Nothing here reads the scene; a client never decides a cast by
## itself.
##
## A flick pays and cools down at its start. A charged spell (cast "charge")
## is held: its seconds count on the actor's tick; a charged line pays at its
## release by the share it was charged (spells.md §2, user 2026-10-16: an
## early release is a weaker shot); a shield pays while it is held, catches
## the one hit `guard` answers (a parry inside its window) and breaks.
##
## What a cast does is resolved once at its start from the spell's data, the
## caster's focus form and modifiers (SpellResolver; spells improvement plan,
## package 1) and stays with the cast to its end: its cost, hold, release,
## cooldown and whatever runs on after it read that spec (`kind_of`). A cast
## that differs from its spell's data carries the resolved entry as its
## `snapshot` (plain values), so a peer never resolves bonuses of its own.

## Why a cast is refused (shown through the tool's texts).
const REFUSED_UNKNOWN := "unknown"
const REFUSED_LOCKED := "locked"
const REFUSED_COMING := "coming"
const REFUSED_ELEMENT := "element"
const REFUSED_COOLDOWN := "cooldown"
const REFUSED_ENERGY := "energy"
const REFUSED_INVALID := "invalid"
const REFUSED_DEAD := "dead"
const REFUSED_BUSY := "busy"
## An ult's meter is not full (UltimateSpell).
const REFUSED_METER := "meter"
## What a raised shield does with a hit (`guard`): nothing raised, it caught
## the hit, it was raised just in time and throws back.
const GUARD_NONE := ""
const GUARD_BLOCK := "block"
const GUARD_PARRY := "parry"
## Nothing reaches the actor (an ult forming, UltimateSpell): no damage, no
## effect, no push; nothing is used up.
const GUARD_IMMUNE := "immune"
## The farthest a cast's origin may be from where the authority knows the
## actor (m); beyond it the cast is refused (a client cannot cast from afar).
const MAX_ORIGIN_OFFSET_M := 3.0

## The authority it belongs to, held weakly (it holds this part).
var _world: WeakRef
## Until A6 opens the Rissgeflecht's rules, spells are cast only with the
## developer setting (user 2026-10-16); with it every spell and every
## element of the bolt may be chosen. The host sets it from its settings.
var unlocked := false
## The developer switch's spells cost no rift energy (user 2026-10-18: endless
## energy for testing them); their cooldowns stay. The host sets it with the
## switch, apart from `unlocked` (A6 will open Magie without it).
var free := false
var _next_id := 1
## actor -> {spell id -> seconds left}
var _cooldowns: Dictionary = {}
## actor -> the cast begun and not yet released (its event).
var _pending: Dictionary = {}
## actor -> the id of a released Bruchwelle whose ring may still be granted.
var _rings: Dictionary = {}
## actor -> the intent id of the one ring intent granted at the spell's cost
## (RiftToolMatter.charge takes it; retired after its submission either way).
var _dissolve: Dictionary = {}
## actor -> {id, pulses}: pulses a breath had due when it ended, handed out once.
var _left_pulses: Dictionary = {}
## actor -> how its shield answered the last hit it caught (GUARD_PARRY or
## GUARD_BLOCK; for what shows and sounds), cleared by the next cast.
var _guarded: Dictionary = {}
## The ult meter of every actor (ults, Documentation/plan/ults.md).
var meter := UltMeter.new()
## The caster's Rissgeflecht state for a spell: Callable(actor: String,
## spell_id: String) -> {"focus": a focus form, "mods": SpellResolver's
## modifiers}. A6 sets it from the player's progress; until then nobody has
## any and every cast takes its spell's data as it is.
var loadout := Callable()
## actor -> {id, spec, kind} of its last cast that differs from its spell's
## data (rebuilt from the cast's snapshot when missing); one per actor,
## replaced by its next such cast.
var _resolved: Dictionary = {}

func _init(authority: DuskrootWorld) -> void:
	_world = weakref(authority)

## The spec `actor` casts `spell_id` with now: the spell's data with the
## actor's focus form and modifiers (`loadout`), the data itself without them;
## null for an unknown spell or modifiers that break its bounds.
func spec_for(actor: String, spell_id: String) -> SpellSpec:
	var base := SpellBook.spec(spell_id)
	if base==null or not loadout.is_valid(): return base
	var state: Variant = loadout.call(actor,spell_id)
	if not state is Dictionary: return base
	var mods: Variant = state.get("mods",[])
	return SpellResolver.resolve(base,str(state.get("focus","")),mods if mods is Array else [])

## The behaviour of the cast `cast` (an event or a pending record): its
## snapshot's, else its spell's own.
func kind_of(cast: Dictionary) -> Spell:
	if not cast.has("snapshot"): return SpellKinds.of(SpellBook.spec(str(cast.get("spell",""))))
	var actor := str(cast.get("actor",""))
	var known: Dictionary = _resolved.get(actor,{})
	if not known.is_empty() and int(known.id)==int(cast.get("id",-1)): return known.kind
	var kind := SpellKinds.of(SpellResolver.from_snapshot(str(cast.get("spell","")),cast.snapshot))
	if kind!=null: _resolved[actor] = {"id":int(cast.get("id",-1)),"spec":kind.spec,"kind":kind}
	return kind

## The spec the cast `cast` was begun with (`kind_of`), or null.
func spec_of(cast: Dictionary) -> SpellSpec:
	var kind := kind_of(cast)
	return kind.spec if kind!=null else null

## Starts a cast of `spell_id` by `actor` with `element` from `origin` toward
## `target` (world points). Returns {"ok": true, "cast": event} or
## {"ok": false, "reason": REFUSED_*}. The cost is taken only when it is ok.
func begin(actor: String, spell_id: String, element: String, origin: Vector3, target: Vector3) -> Dictionary:
	var world := _world.get_ref() as DuskrootWorld
	if SpellBook.spec(spell_id)==null or world==null: return _refuse(REFUSED_UNKNOWN)
	if not unlocked: return _refuse(REFUSED_LOCKED)
	var spec := spec_for(actor,spell_id)
	if spec==null: return _refuse(REFUSED_INVALID)
	var kind := SpellKinds.of(spec)
	if kind==null: return _refuse(REFUSED_COMING)
	var vitals := world.player_vitals(actor)
	if vitals==null or not vitals.alive(): return _refuse(REFUSED_DEAD)
	if not origin.is_finite() or not target.is_finite(): return _refuse(REFUSED_INVALID)
	_guarded.erase(actor)
	if world.positions.has(actor):
		var known: Variant = world.positions[actor]
		if known is Vector3 and (known as Vector3).distance_to(origin)>MAX_ORIGIN_OFFSET_M: return _refuse(REFUSED_INVALID)
	var cast_element := allowed_element(world,actor,spec,element)
	if cast_element.is_empty(): return _refuse(REFUSED_ELEMENT)
	if cooldown_left(actor,spell_id)>0.0: return _refuse(REFUSED_COOLDOWN)
	# A held spell is not dropped by starting another.
	if bool(_pending.get(actor,{}).get("charge",false)): return _refuse(REFUSED_BUSY)
	var charged := kind.held()
	var refused := kind.refuse_start(self,world,actor,vitals)
	if not refused.is_empty(): return _refuse(refused)
	if not pay(world,actor,kind.start_cost(vitals.rift_energy_max)): return _refuse(REFUSED_ENERGY)
	if kind.cools_at_start(): cool(actor,spec)
	var cast := {"id":_next_id,"actor":actor,"spell":spell_id,"element":cast_element,"origin":origin,"target":target,"at":world.elapsed}
	if spec!=SpellBook.spec(spell_id):
		cast["snapshot"] = SpellResolver.snapshot(spec)
		_resolved[actor] = {"id":_next_id,"spec":spec,"kind":kind}
	_next_id += 1
	_pending[actor] = cast.merged({"charge":charged,"held":0.0,"pulses":0,"pulse_left":spec.value("tick_s")})
	return {"ok":true,"cast":cast}

## Takes `amount` of `actor`'s rift energy for a spell (nothing while `free`):
## false when the pool cannot pay it.
func pay(world: DuskrootWorld, actor: String, amount: float) -> bool:
	return free or world.spend_rift_energy(actor,amount)

## The cast `cast_id` of `actor` leaves the hand at `from` along `heading`
## (the body's contact frame). Returns {"ok": true, "release": {id, spell,
## element, from, heading, aim, at}} once per cast, or {"ok": false, "reason"}:
## a cast that was not begun, was released already, or leaves far from where
## the actor stands. A finite `target` replaces the begin target as `aim`;
## null keeps that target, an invalid supplied target leaves the cast pending.
func release(actor: String, cast_id: int, from: Vector3, heading: Vector3, target: Variant = null) -> Dictionary:
	var world := _world.get_ref() as DuskrootWorld
	var cast: Dictionary = _pending.get(actor,{})
	if world==null or cast.is_empty() or int(cast.id)!=cast_id: return _refuse(REFUSED_INVALID)
	var flat := Vector3(heading.x,0.0,heading.z)
	if not from.is_finite() or not flat.is_finite() or flat.length_squared()<=0.0001: return _refuse(REFUSED_INVALID)
	if world.positions.has(actor) and (world.positions[actor] as Vector3).distance_to(from)>MAX_ORIGIN_OFFSET_M: return _refuse(REFUSED_INVALID)
	var kind := kind_of(cast)
	# A held spell is lowered, never released (`lower`).
	if kind==null or not kind.releasable(): return _refuse(REFUSED_INVALID)
	if target!=null and (not target is Vector3 or not (target as Vector3).is_finite()): return _refuse(REFUSED_INVALID)
	var release := {"id":cast_id,"spell":cast.spell,"element":cast.element,"from":from,"heading":flat.normalized(),"at":world.elapsed,"share":1.0,
		"aim":cast.target if target==null else target}
	# The kind settles the rest (a charge's share and cost, a ring's target).
	var reason := kind.settle_release(self,world,actor,cast,release)
	_pending.erase(actor)
	if not reason.is_empty(): return _refuse(reason)
	return {"ok":true,"release":release}

## A released Bruchwelle `cast_id` of `actor` may have its ring granted
## (RingSpell.settle_release).
func note_ring(actor: String, cast_id: int) -> void:
	_rings[actor] = cast_id

## The released Bruchwelle `cast_id` of `actor` will dissolve its ring with
## the intent `intent_id`: that one intent is granted at the spell's cost.
## False when no such release waits (once per cast).
func grant_dissolve(actor: String, cast_id: int, intent_id: String) -> bool:
	if int(_rings.get(actor,-1))!=cast_id or intent_id.is_empty(): return false
	_rings.erase(actor)
	_dissolve[actor] = intent_id
	return true

## Whether the intent `intent_id` of `actor` is the ring its Bruchwelle paid
## for; true once (RiftToolMatter.charge: its energy is the spell's).
func take_dissolve(actor: String, intent_id: String) -> bool:
	if intent_id.is_empty() or str(_dissolve.get(actor,""))!=intent_id: return false
	_dissolve.erase(actor)
	return true

## The ring's submission is over, accepted or not: its grant is gone.
func retire_dissolve(actor: String) -> void:
	_dissolve.erase(actor)
	_rings.erase(actor)

## The pulses a held cone (Glutatem) has due since it was last asked (also
## those due when it ended): each one is a blow of its breath, counted on the
## actor's tick every tick_s, handed out once.
func take_pulses(actor: String, cast_id: int) -> int:
	var due := 0
	var left: Dictionary = _left_pulses.get(actor,{})
	if not left.is_empty() and int(left.id)==cast_id:
		due += int(left.pulses)
		_left_pulses.erase(actor)
	var cast: Dictionary = _pending.get(actor,{})
	if not cast.is_empty() and int(cast.id)==cast_id:
		due += int(cast.pulses)
		cast.pulses = 0
	return due

## The held shield `cast_id` of `actor` is lowered (its cooldown starts);
## false when it was not raised (it broke already).
func lower(actor: String, cast_id: int) -> bool:
	var cast: Dictionary = _pending.get(actor,{})
	if cast.is_empty() or int(cast.id)!=cast_id: return false
	_end(actor,cast)
	return true

## A cast of `actor` was cut short before its release (a stagger, a death,
## the body took over): nothing is paid that was not paid, no cooldown starts.
func cancel(actor: String, cast_id: int) -> void:
	if int(_pending.get(actor,{}).get("id",-1))==cast_id: _pending.erase(actor)

## The charge `cast_id` of `actor` was let go: its seconds stop counting
## (the release clip's lead-in adds no charge, spells.md §7.1).
func freeze(actor: String, cast_id: int) -> void:
	var cast: Dictionary = _pending.get(actor,{})
	if not cast.is_empty() and int(cast.id)==cast_id: cast["frozen"] = true

## Whether the charge or shield `cast_id` of `actor` is still held.
func holding(actor: String, cast_id: int) -> bool:
	var cast: Dictionary = _pending.get(actor,{})
	return not cast.is_empty() and int(cast.id)==cast_id and bool(cast.charge)

## Seconds the actor's running charge or shield has been held (0: none).
func held(actor: String) -> float:
	return float(_pending.get(actor,{}).get("held",0.0))

## The running cast's share by its kind's rule, including its least share
## and a frozen charge's held time; whole without a pending cast.
func charge_share(actor: String) -> float:
	var cast: Dictionary = _pending.get(actor,{})
	var kind := kind_of(cast)
	return kind.charge_share(float(cast.get("held",0.0))) if kind!=null else 1.0

## What `actor`'s pending cast does with the hit that reaches it now, once
## (spells.md §7.1: one decision before any consequence), as its kind says
## (Spell.guard): a raised shield catches it (GUARD_PARRY inside its window
## from raising, else GUARD_BLOCK, and breaks), an ult forming lets nothing
## reach (GUARD_IMMUNE). GUARD_NONE without such a cast.
func guard(actor: String) -> String:
	var cast: Dictionary = _pending.get(actor,{})
	var kind := kind_of(cast)
	if cast.is_empty() or kind==null: return GUARD_NONE
	return kind.guard(self,actor,cast)

## A shield's cast `cast` of `actor` caught a hit with `answer`: it ends (its
## cooldown starts) and the answer is kept for what shows (ShieldSpell.guard).
func catch(actor: String, cast: Dictionary, answer: String) -> void:
	_end(actor,cast)
	_guarded[actor] = answer

## Whether nothing harms `actor` now (its pending cast says so: an ult forming).
func untouchable(actor: String) -> bool:
	var cast: Dictionary = _pending.get(actor,{})
	var kind := kind_of(cast)
	return not cast.is_empty() and kind!=null and kind.untouchable(cast)

## A blow `blow` was dealt and did `report` (WorldImpacts.strike, where the
## blows are resolved): the damage its source dealt to creatures fills that
## actor's ult meter; an ult's own blows fill nothing (`ult` set).
func credit(blow: Dictionary, report: Dictionary) -> void:
	if bool(blow.get(ULT_BLOW,false)): return
	var dealt := float(report.get("dealt",0.0))
	var source: Variant = blow.get("source")
	if dealt<=0.0 or not source is Object or not is_instance_valid(source): return
	var actor: Variant = (source as Object).get("actor_id")
	if actor is String and not (actor as String).is_empty(): meter.credit(actor,dealt)

## How `actor`'s shield answered the last hit it caught (GUARD_NONE when none
## since its last cast began).
func guarded(actor: String) -> String:
	return str(_guarded.get(actor,GUARD_NONE))

## The element a cast of `spec` by `actor` carries when `wanted` was chosen,
## or "" when that choice is not allowed. A spell of the caster's own element
## takes the actor's element; the developer setting lets the bolt take any.
func allowed_element(world: DuskrootWorld, actor: String, spec: SpellSpec, wanted: String) -> String:
	var record := world.player_entity(actor)
	var own := record.primary_element if record!=null else ""
	if spec.element!=SpellSpec.OWN_ELEMENT: return spec.element
	if wanted.is_empty() or wanted==own: return own
	return wanted if unlocked and wanted in Entity.all_elements() else ""

## The blow key that marks an ult's own blows (they fill no meter).
const ULT_BLOW := "ult"

## Seconds until `actor` may cast `spell_id` again.
func cooldown_left(actor: String, spell_id: String) -> float:
	return float(_cooldowns.get(actor,{}).get(spell_id,0.0))

## One physics tick of `actor`'s casting (AuthorityPlayerTick.advance_actor):
## the cooldowns run off, the ult meter's streak window runs off, a held
## spell counts its seconds, a shield pays for them and breaks when the pool
## cannot.
func tick(actor: String, delta: float) -> void:
	meter.tick(actor,delta)
	var running: Dictionary = _cooldowns.get(actor,{})
	for spell_id: String in running.keys():
		running[spell_id] = float(running[spell_id])-delta
		if float(running[spell_id])<=0.0: running.erase(spell_id)
	var cast: Dictionary = _pending.get(actor,{})
	if cast.is_empty() or not bool(cast.charge) or bool(cast.get("frozen",false)): return
	cast.held = float(cast.held)+delta
	var kind := kind_of(cast)
	var world := _world.get_ref() as DuskrootWorld
	if kind==null or world==null: return
	# The kind holds it on (a shield paid for, a breath's pulses) or ends it.
	if not kind.tick_cast(self,world,actor,cast,delta): _end(actor,cast)

## A held spell ends: its cooldown starts; pulses still due are kept for
## their one hand-out.
func _end(actor: String, cast: Dictionary) -> void:
	_pending.erase(actor)
	if int(cast.get("pulses",0))>0: _left_pulses[actor] = {"id":int(cast.id),"pulses":int(cast.pulses)}
	var spec := spec_of(cast)
	if spec!=null: cool(actor,spec)

## The cooldown of `spec` starts for `actor` (at a start, a release or an end,
## as its kind says).
func cool(actor: String, spec: SpellSpec) -> void:
	_cooldowns[actor] = _cooldowns.get(actor,{})
	_cooldowns[actor][spec.id] = spec.cooldown_s

## Forgets an actor's cooldowns and ult meter (respawn, leaving).
func forget(actor: String) -> void:
	meter.forget(actor)
	_cooldowns.erase(actor)
	_pending.erase(actor)
	_dissolve.erase(actor)
	_rings.erase(actor)
	_left_pulses.erase(actor)
	_resolved.erase(actor)

## The epoch of the authority's runtime (a load starts a new one; an ult's
## run cast under an older one ends), empty without a world.
func epoch() -> String:
	var world := _world.get_ref() as DuskrootWorld if _world!=null else null
	return world.epoch if world!=null else ""

## Forgets every cooldown and ult meter (the authority's runtime was reset: a load).
func clear() -> void:
	meter.clear()
	_cooldowns.clear()
	_pending.clear()
	_dissolve.clear()
	_rings.clear()
	_left_pulses.clear()
	_resolved.clear()

func _refuse(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}
