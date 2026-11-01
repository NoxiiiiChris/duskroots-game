class_name DuskrootWorld
extends RefCounted
## Minimal local authority. World addresses and persistent positions follow in R3.

const Weather = preload("res://scripts/gameplay/weather_system.gd")
const Clock = preload("res://scripts/gameplay/time_system.gd")
## Schema 6 (2026-09-23): every player carries a PlayerEntity record.
## Schema 7 (2026-09-26, A3): every player carries its MatterMemory.
## Schema 8 (2026-09-29, fragment mobs): every player carries its running
## StatusEffects (user decision: effects are saved).
## Schema 10 (2026-10-25, A4.8 boss rooms): every player carries its findings
## block (PlayerFindings: the wardens it calmed; released by the user).
const STATE_SCHEMA := 10
## Persistent mob memory: tamed companion and defeated-spawn cooldowns.
const MAX_DEFEATED := 256
const MAX_COUNTER := 2147483647
const INTENT_KEYS := ["id","epoch","verb","revision","actor_revision"]
var state: Dictionary
var positions: Dictionary = {}
var vitals: Dictionary = {}
var entities: Dictionary = {}
var matters: Dictionary = {}
var effects: Dictionary = {}
var epoch := ""
var high_water: Dictionary = {}
var recent: Dictionary = {}
var last_action: Dictionary = {}
var elapsed := 0.0
var minute_fraction := 0.0
## Casting: who may cast, the costs and the cooldowns (SpellAuthority).
var spells := SpellAuthority.new(self)

func _init(seed_value: int = 8157) -> void:
	if seed_value<0 or seed_value>1000000:
		state = {}
		return
	state = {"schema":STATE_SCHEMA,"seed":seed_value,"revision":0,"day":1,"minute":Clock.DAWN,"weather":Weather.for_day(seed_value,1),"season":"Spring","players":{},"mobs":empty_mobs()}
	add_player("local")
	reset_runtime()

func reset_runtime() -> void:
	epoch = Crypto.new().generate_random_bytes(16).hex_encode()
	high_water.clear()
	recent.clear()
	last_action.clear()
	positions.clear()
	elapsed = 0
	minute_fraction = 0
	spells.clear()
	vitals.clear()
	entities.clear()
	matters.clear()
	effects.clear()
	if state.is_empty(): return
	for player_id: String in state.players:
		var running := StatusEffects.from_data(state.players[player_id].get("effects"))
		effects[player_id] = running if running!=null else StatusEffects.new()
		var restored := PlayerVitalsState.from_data(state.players[player_id].get("vitals"))
		vitals[player_id] = restored if restored!=null else PlayerVitalsState.new()
		var record := Entity.from_data(state.players[player_id].get("entity"))
		entities[player_id] = record if record!=null else PlayerEntity.create(player_id,PlayerEntity.DEFAULT_ELEMENT)
		var memory := MatterMemory.from_data(state.players[player_id].get("matter"))
		matters[player_id] = memory if memory!=null else MatterMemory.create()

static func empty_mobs() -> Dictionary:
	return {"companion":{},"defeated":{}}

## Game minutes since day 1, 00:00; drives persistent respawn cooldowns.
func total_minutes() -> int:
	return (int(state.day)-1)*Clock.END_OF_DAY+int(state.minute) if not state.is_empty() else 0

func _touch() -> void:
	if int(state.revision)<MAX_COUNTER: state.revision = int(state.revision)+1

func companion() -> Dictionary:
	return state.mobs.companion if not state.is_empty() else {}

func set_companion(spawn_id: String, element: String) -> bool:
	if state.is_empty() or spawn_id.is_empty() or spawn_id.length()>64 or not element in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS: return false
	state.mobs.companion = {"spawn_id":spawn_id,"element":element}
	_touch()
	return true

## Records a defeated spawn; expired entries are pruned to keep saves bounded.
## A full list gives up the creature's entry that returns soonest, or refuses
## the new one when it would return first: a creature comes back early,
## nothing that waits longer is lost. A cave's warden's calm (its key begins
## with CaveChamber.WARDEN_PREFIX; three game days) is never given up for a
## creature's cooldown (Codex 2026-10-25); a list full of calms gives up the
## one that returns soonest (user 2026-10-25: 256 calms at once would take
## more than four wardens a minute, so the bound stays).
func mark_defeated(spawn_id: String, respawn_at: int, generation: int) -> bool:
	if state.is_empty() or spawn_id.is_empty() or spawn_id.length()>64: return false
	var defeated: Dictionary = state.mobs.defeated
	var now := total_minutes()
	for key: String in defeated.keys():
		if int(defeated[key].respawn_at)<=now: defeated.erase(key)
	if defeated.size()>=MAX_DEFEATED and not defeated.has(spawn_id):
		var soonest := _soonest_defeated(defeated,false)
		if soonest.is_empty() and spawn_id.begins_with(CaveChamber.WARDEN_PREFIX): soonest = _soonest_defeated(defeated,true)
		if soonest.is_empty() or int(defeated[soonest].respawn_at)>=respawn_at: return false
		defeated.erase(soonest)
	defeated[spawn_id] = {"respawn_at":maxi(respawn_at,0),"generation":clampi(generation,0,1000000)}
	_touch()
	return true

## The entry of `defeated` that returns soonest among the creatures' (among
## the wardens', `wardens`); "" without one.
static func _soonest_defeated(defeated: Dictionary, wardens: bool) -> String:
	var soonest := ""
	for key: String in defeated:
		if key.begins_with(CaveChamber.WARDEN_PREFIX)!=wardens: continue
		if soonest.is_empty() or int(defeated[key].respawn_at)<int(defeated[soonest].respawn_at): soonest = key
	return soonest

func defeated_entry(spawn_id: String) -> Dictionary:
	return state.mobs.defeated.get(spawn_id,{}) if not state.is_empty() else {}

func add_player(player_id: String) -> bool:
	if state.is_empty() or player_id.is_empty() or player_id.length()>64:
		return false
	if state.players.has(player_id):
		return true
	if state.players.size()>=4:
		return false
	var record := PlayerEntity.create(player_id,PlayerEntity.DEFAULT_ELEMENT)
	var memory := MatterMemory.create()
	state.players[player_id] = {"revision":0,"vitals":PlayerVitalsState.new().as_data(),"entity":record.as_data(),"matter":memory.as_data(),"effects":[],
		"findings":PlayerFindings.empty()}
	vitals[player_id] = PlayerVitalsState.new()
	entities[player_id] = record
	matters[player_id] = memory
	effects[player_id] = StatusEffects.new()
	return true

func player_entity(player_id: String) -> Entity:
	return entities.get(player_id)

func _store_entity(player_id: String) -> void:
	state.players[player_id].entity = entities[player_id].as_data()
	_touch()

## New-game element choice (five base elements, fresh level-1 record only).
func choose_player_element(player_id: String, element: String) -> bool:
	var record: Entity = entities.get(player_id)
	if record==null or not PlayerEntity.choose_element(record,element): return false
	_store_entity(player_id)
	return true

## Authority-side XP grant; returns levels gained. Sources arrive with M4/M6.
func grant_xp(player_id: String, amount: int) -> int:
	var record: Entity = entities.get(player_id)
	if record==null or amount<=0 or amount>100000: return 0
	var gained := record.add_xp(amount)
	_store_entity(player_id)
	return gained

# --- Matter memory (A3) ------------------------------------------------------

func player_matter(player_id: String) -> MatterMemory:
	return matters.get(player_id)

func _store_matter(player_id: String) -> void:
	state.players[player_id].matter = matters[player_id].as_data()
	_touch()

## Discovery XP (alpha-plan §6: discovery is an XP source).
func _discovered(player_id: String, kind: String, count: int = 1) -> void:
	if count>0: grant_xp(player_id,int(MaterialRegistry.XP[kind])*count)

## Authority-side: adds dissolved matter. {learned: [material ids]}
func credit_matter(player_id: String, gains: Dictionary) -> Dictionary:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null or gains.is_empty(): return {"learned":[]}
	var learned := memory.credit(gains)
	_store_matter(player_id)
	_discovered(player_id,"material",learned.size())
	return {"learned":learned}

## Authority-side: takes building material (all or nothing).
func spend_matter(player_id: String, costs: Dictionary) -> bool:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null or not memory.try_debit(costs): return false
	_store_matter(player_id)
	return true

func learn_shape(player_id: String, shape: String) -> bool:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null or not memory.learn_shape(shape): return false
	_store_matter(player_id)
	_discovered(player_id,"shape")
	return true

## A4.5: a special furniture piece from a shape splinter (discovery XP of a shape).
func learn_piece(player_id: String, piece: String) -> bool:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null or not memory.learn_piece(piece): return false
	_store_matter(player_id)
	_discovered(player_id,"shape")
	return true

func learn_recipe(player_id: String, recipe: String) -> bool:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null or not memory.learn_recipe(recipe): return false
	_store_matter(player_id)
	_discovered(player_id,"recipe")
	return true

## Next tier-1 line of an Ancient for this player (0: all seen).
func learn_lore(player_id: String, ancient: String) -> int:
	var memory: MatterMemory = matters.get(player_id)
	if memory==null: return 0
	var line := memory.learn_lore(ancient)
	if line>0: _store_matter(player_id)
	return line

## A world find (rift remnant) grants its bonus XP.
func found_remnant(player_id: String) -> void:
	if matters.has(player_id): _discovered(player_id,"find")

# --- Wardens (A4.8 boss rooms) -------------------------------------------------

## The first victory over a cave's warden, once per element and player (user
## 2026-10-24, plan/dungeons-and-bosses.md §1): XP by the cave's tier.
const WARDEN_XP := {"medium":400,"hard":800}

## Whether `player_id` has calmed the warden of `element` before.
func calmed_warden(player_id: String, element: String) -> bool:
	return state.players.has(player_id) and PlayerFindings.calmed(state.players[player_id].findings,element)

## Authority-side: `player_id` took part in calming the warden of `element`
## in a cave of `tier` ("medium", "hard"). The first time per element it is
## recorded in the player's findings and grants WARDEN_XP; returns whether it
## was the first.
func calm_warden(player_id: String, element: String, tier: String) -> bool:
	if not state.players.has(player_id) or not PlayerFindings.note_calmed(state.players[player_id].findings,element): return false
	_touch()
	grant_xp(player_id,int(WARDEN_XP.get(tier,0)))
	return true

## One fusion step: two ingredients (known materials or elements) into one
## result (alpha-plan §5.1). {ok, reason: ""|"nothing"|"unknown"|"matter"|
## "energy", recipe, discovered: bool, learned: [ids]}
## A4.5 QOL: `stock` {material: amount} in the player's feeding chests
## counts too; `draw` (shortfall) moves what the memory lacks out of them,
## once every other check passed.
func fuse(player_id: String, a: String, b: String, stock: Dictionary = {}, draw: Callable = Callable()) -> Dictionary:
	var memory: MatterMemory = matters.get(player_id)
	var fail := func(reason: String) -> Dictionary: return {"ok":false,"reason":reason,"recipe":"","discovered":false,"learned":[]}
	if memory==null: return fail.call("unknown")
	for id: String in [a,b]:
		if not MaterialRegistry.is_element(id) and not memory.knows(id): return fail.call("unknown")
	var recipe := MaterialRegistry.recipe_for(a,b)
	if recipe.is_empty(): return fail.call("nothing")
	var entry: Dictionary = MaterialRegistry.RECIPES[recipe]
	var costs: Dictionary = entry.amounts
	var shortfall := {}
	for id: String in costs:
		if memory.amount(id)+int(stock.get(id,0))<int(costs[id]): return fail.call("matter")
		if memory.amount(id)<int(costs[id]): shortfall[id] = int(costs[id])-memory.amount(id)
	if not shortfall.is_empty() and not draw.is_valid(): return fail.call("matter")
	if entry.element:
		var owner: PlayerVitalsState = vitals.get(player_id)
		if owner==null or not spend_rift_energy(player_id,owner.rift_energy_max/MaterialRegistry.FUSION_RESULTS_PER_POOL):
			return fail.call("energy")
	if not shortfall.is_empty() and not draw.call(shortfall): return fail.call("matter")
	memory.try_debit(costs)
	var learned := memory.credit({MaterialRegistry.result_of(recipe):int(entry.get("yield",1))})
	var discovered := memory.learn_recipe(recipe)
	_store_matter(player_id)
	_discovered(player_id,"material",learned.size())
	if discovered: _discovered(player_id,"recipe")
	return {"ok":true,"reason":"","recipe":recipe,"discovered":discovered,"learned":learned}

func player_vitals(player_id: String) -> PlayerVitalsState:
	return vitals.get(player_id)

## Sprint intent for one physics step (`swimming`: the fast swim, which
## costs stamina); returns whether sprinting is authorized.
func exert(player_id: String, delta: float, wants_sprint: bool, swimming: bool = false) -> bool:
	var owner: PlayerVitalsState = vitals.get(player_id)
	if owner==null: return false
	var revision := owner.revision
	var allowed := owner.exert(delta,wants_sprint,swimming)
	if owner.revision!=revision: state.players[player_id].vitals = owner.as_data()
	return allowed

func spend_stamina(player_id: String, cost: float) -> bool:
	var owner: PlayerVitalsState = vitals.get(player_id)
	if owner==null or not owner.try_spend_stamina(cost): return false
	state.players[player_id].vitals = owner.as_data()
	return true

## Rift energy for a tool action (authority side, all or nothing).
func spend_rift_energy(player_id: String, cost: float) -> bool:
	var owner: PlayerVitalsState = vitals.get(player_id)
	if owner==null or not owner.try_spend_rift(cost): return false
	state.players[player_id].vitals = owner.as_data()
	return true

## A4.5 undo/redo (WorldUndo.settle): matter {id: +gain / -cost} and rift
## energy (+refund up to the maximum / -spend), all or nothing. "" or the
## refusal: "material", "energy", "unknown_actor".
func settle_undo(player_id: String, matter: Dictionary, energy: float) -> String:
	var memory: MatterMemory = matters.get(player_id)
	var owner: PlayerVitalsState = vitals.get(player_id)
	if memory==null or owner==null: return "unknown_actor"
	var costs := {}
	var gains := {}
	for id: String in matter:
		if int(matter[id])<0: costs[id] = -int(matter[id])
		elif int(matter[id])>0: gains[id] = int(matter[id])
	if energy<0.0 and owner.rift_energy<-energy: return "energy"
	if not memory.try_debit(costs): return "material"
	memory.credit(gains)
	_store_matter(player_id)
	if energy<0.0: owner.try_spend_rift(-energy)
	elif energy>0.0: owner.restore(0.0,energy)
	state.players[player_id].vitals = owner.as_data()
	return ""

## A player lost `amount` health to `element` (`steady`: damage over time,
## as lava or a burn) or gained it, for whoever shows it (DamageNumbers
## through the session).
signal player_hurt(player_id: String, amount: float, element: String, steady: bool)
signal player_healed(player_id: String, amount: float)

## Authority-side damage; clients never submit health results.
func damage_player(player_id: String, amount: float, element: String = "", steady: bool = false) -> bool:
	var owner: PlayerVitalsState = vitals.get(player_id)
	# Nothing harms a player whose ult forms (SpellAuthority.untouchable).
	if owner==null or spells.untouchable(player_id) or not owner.take_damage(amount): return false
	state.players[player_id].vitals = owner.as_data()
	player_hurt.emit(player_id,amount,element,steady)
	return true

# --- Status effects (fragment mobs, 2026-09-29) ----------------------------------

func player_effects(player_id: String) -> StatusEffects:
	return effects.get(player_id)

func _store_effects(player_id: String) -> void:
	state.players[player_id].effects = effects[player_id].as_data()

## Authority-side: starts or refreshes a buff/debuff (StatusEffects.apply).
## `hit` is a single blow (it may add a stack); lasting sources leave it off.
func apply_effect(player_id: String, id: String, duration: float, magnitude: float, source: String = "", dir: Vector2 = Vector2.ZERO, hit: bool = false) -> bool:
	var running: StatusEffects = effects.get(player_id)
	var owner: PlayerVitalsState = vitals.get(player_id)
	if running==null or owner==null or not owner.alive(): return false
	# A forming ult takes no harmful effect (a burn, a chill, a push).
	if spells.untouchable(player_id) and not bool(StatusEffects.DEFS.get(id,{}).get("buff",false)): return false
	if not running.apply(id,duration,magnitude,source,dir,hit): return false
	_store_effects(player_id)
	return true

## One authority step of a player's effects: damage over time hits the
## vitals, each in its effect's element. The saved copy follows when an
## effect ends (and in sync_effects).
func tick_effects(player_id: String, delta: float) -> void:
	var running: StatusEffects = effects.get(player_id)
	if running==null or running.effects.is_empty(): return
	running.tick(delta)
	var ended := running.ended_last_tick
	var dealt := running.dealt_last_tick
	for element: String in dealt: damage_player(player_id,float(dealt[element]),element,true)
	if ended: _store_effects(player_id)

## One authority step of a player standing in water (the host decides that
## from the trusted body): the body is wet, and stays so for a while after.
func water_tick(player_id: String) -> void:
	apply_effect(player_id,"wet",StatusEffects.WET_SECONDS,1.0,"water")

## Brings the saved copies up to the running remaining times (before a save
## or a snapshot).
func sync_effects() -> void:
	for player_id: String in effects:
		if state.players.has(player_id): _store_effects(player_id)

# --- Cold (user 2026-10-11) ----------------------------------------------------------

## The world's cold slows by this share and lingers this long after its
## source (test values). The open air of the snow climate is cold while it
## snows (the day's rain) or from this share of the night on.
const COLD_SLOW := 0.25
const COLD_SECONDS := 4.0
const COLD_NIGHT := 0.5

## Whether the snow climate's open air chills right now.
func cold_out() -> bool:
	return str(state.weather)=="rain" or Clock.night_factor(int(state.minute))>=COLD_NIGHT

## One authority step of a player in the world's cold (its water, or its
## open air after the exposure time; the host decides both from the trusted
## body). A flame-element player is not chilled.
func cold_tick(player_id: String) -> void:
	var record: Entity = entities.get(player_id)
	if record!=null and record.primary_element=="flame": return
	apply_effect(player_id,"chilled",COLD_SECONDS,COLD_SLOW,"cold")

# --- Lava (ash fields, user 2026-09-29) ---------------------------------------------

## Inside lava: damage per second plus a burn that lingers after
## leaving. A flame-element player takes FLAME_LAVA_FACTOR of it, a fire-ward
## buff blocks its share (a full ward: nothing).
const LAVA_DPS := 25.0
const LAVA_BURN_DPS := 4.0
const LAVA_BURN_SECONDS := 3.0
const FLAME_LAVA_FACTOR := 0.5

## Share of flame damage a player takes (element and resistance buffs).
func fire_factor(player_id: String) -> float:
	var record: Entity = entities.get(player_id)
	var running: StatusEffects = effects.get(player_id)
	var factor := FLAME_LAVA_FACTOR if record!=null and record.primary_element=="flame" else 1.0
	return factor*(1.0-(running.resistance("flame") if running!=null else 0.0))

## One authority step of a player standing in lava (the host decides that
## from the trusted position).
func lava_tick(player_id: String, delta: float) -> void:
	if not is_finite(delta) or delta<=0.0 or delta>1.0: return
	var factor := fire_factor(player_id)
	if factor<=0.0: return
	damage_player(player_id,LAVA_DPS*factor*delta,"flame",true)
	apply_effect(player_id,"burn",LAVA_BURN_SECONDS,LAVA_BURN_DPS*factor,"lava")

## Death ends every effect; rest and the new day only the debuffs.
func _clear_effects(player_id: String, debuffs_only: bool = false) -> void:
	var running: StatusEffects = effects.get(player_id)
	if running==null: return
	if debuffs_only: running.clear_debuffs()
	else: running.clear()
	_store_effects(player_id)

# --- Base and housing (A4) ------------------------------------------------------

## HP regeneration per second and the extra rift refill (x the normal rate)
## inside a home (alpha-plan §7.1, start values).
const HOME_HEALTH_PER_SECOND := 2.0
const HOME_RIFT_EXTRA := 1.0

## A fallen player: takes the echo share of every material from their
## matter memory (returned, for the echo) and restores them for the respawn
## (full health, half rift energy).
func defeat(player_id: String) -> Dictionary:
	var owner: PlayerVitalsState = vitals.get(player_id)
	var memory: MatterMemory = matters.get(player_id)
	if owner==null or memory==null: return {}
	var share := StructureSupply.echo_share(memory.amounts)
	if not share.is_empty() and not spend_matter(player_id,share): share = {}
	owner.respawn()
	state.players[player_id].vitals = owner.as_data()
	_clear_effects(player_id)
	# A death empties the ult meter (ults, user 2026-10-18).
	spells.meter.forget(player_id)
	return share

## Comfort steps (A4.5, user 2026-09-28): HP per second and the total rift
## refill rate (x the normal one) per step bare / simple / cosy / snug.
const COMFORT_HEALTH := [2.0,2.5,3.0,4.0]
const COMFORT_RIFT := [2.0,2.25,2.5,3.0]

## One home tick: health and extra rift energy while inside a home.
func home_regen(player_id: String, delta: float, comfort: int = 0) -> void:
	var owner: PlayerVitalsState = vitals.get(player_id)
	if owner==null or not is_finite(delta) or delta<=0.0 or delta>1.0: return
	var revision := owner.revision
	var health := owner.health
	var step := clampi(comfort,0,COMFORT_HEALTH.size()-1)
	owner.restore(float(COMFORT_HEALTH[step])*delta,owner.rift_energy_max/PlayerVitalsState.RIFT_REFILL_SECONDS*(float(COMFORT_RIFT[step])-1.0)*delta)
	if owner.revision!=revision: state.players[player_id].vitals = owner.as_data()
	if owner.health>health: player_healed.emit(player_id,owner.health-health)

func rest(player_id: String) -> void:
	var owner: PlayerVitalsState = vitals.get(player_id)
	if owner==null: return
	owner.rest()
	state.players[player_id].vitals = owner.as_data()
	_clear_effects(player_id,true)

func set_position(player_id: String, position: Vector3) -> void:
	# Trusted local/server physics, never client-supplied position data.
	if not state.is_empty() and state.players.has(player_id) and position.is_finite():
		positions[player_id] = position

func disconnect_player(player_id: String) -> void:
	positions.erase(player_id)

func request(actor_id: String, intent: Dictionary) -> Dictionary:
	if state.is_empty() or not state.players.has(actor_id) or not positions.has(actor_id):
		return result(false,"Unknown or disconnected player.")
	if intent.size()!=INTENT_KEYS.size() or not intent.has_all(INTENT_KEYS):
		return result(false,"Unsupported action fields.")
	if intent.epoch!=epoch or not whole(intent.id,1,MAX_COUNTER):
		return result(false,"Invalid session or request ID.")
	var sequence := int(intent.id)
	var key := actor_id+":"+str(sequence)
	if recent.has(key):
		return recent[key].duplicate(true)
	if sequence<=high_water.get(actor_id,0):
		return result(false,"Expired request. Resynchronize before retrying.")
	high_water[actor_id] = sequence
	var response: Dictionary
	if elapsed-float(last_action.get(actor_id,-1.0))<0.15:
		response = result(false,"Please wait before another action.")
	else:
		last_action[actor_id] = elapsed
		if not intent.verb is String or not whole(intent.revision,0,MAX_COUNTER) or intent.revision!=state.revision:
			response = result(false,"Invalid action or stale world revision.")
		elif not whole(intent.actor_revision,0,MAX_COUNTER) or intent.actor_revision!=state.players[actor_id].revision:
			response = result(false,"Invalid or stale player revision.")
		else:
			# No domain verbs exist until their later product milestones.
			response = result(false,"World actions are not available in this foundation.")
	recent[key] = response.duplicate(true)
	if recent.size()>128:
		recent.erase(recent.keys()[0])
	return response

func result(ok: bool, message: String) -> Dictionary:
	return {"ok":ok,"message":message,"revision":state.get("revision",0)}

func tick(delta: float) -> void:
	if state.is_empty() or not is_finite(delta) or delta<0 or delta>60 or state.revision>=MAX_COUNTER:
		return
	var next_fraction := minute_fraction+delta*Clock.MINUTES_PER_SECOND
	var whole_minutes := int(next_fraction)
	var revision_cost := 1 if state.minute+whole_minutes<Clock.END_OF_DAY else 2
	if whole_minutes>0 and state.revision>MAX_COUNTER-revision_cost:
		return
	if state.day>=1000000 and state.minute+whole_minutes>=Clock.END_OF_DAY:
		return
	elapsed += delta
	minute_fraction = next_fraction-whole_minutes
	if whole_minutes==0:
		return
	state.minute += whole_minutes
	state.revision += 1
	if state.minute>=Clock.END_OF_DAY:
		var remainder: int = state.minute-Clock.END_OF_DAY
		next_day()
		state.minute += remainder

func next_day() -> void:
	if state.is_empty() or state.day>=1000000 or state.revision>=MAX_COUNTER:
		return
	state.day += 1
	state.minute = Clock.DAWN
	state.weather = Weather.for_day(int(state.seed),int(state.day))
	state.season = Clock.season(int(state.day))
	state.revision += 1

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value)) and value>=low and value<=high
