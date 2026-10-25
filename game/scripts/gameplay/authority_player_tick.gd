class_name AuthorityPlayerTick
extends RefCounted
## The world authority's work for its players over time, without a scene
## (player simulation plan, P8): the clock, the actors' positions, the day
## change, stamina, effects and lava damage per actor, the wait between a
## defeat and the respawn, and the decision that a save is due. Whoever
## hosts the authority feeds it and acts on what it returns: in single
## player that is DuskrootSession, which keeps every presentation (HUD,
## atmosphere, sounds) and performs the save, because saving flushes
## terrain edits through the scene.
##
## The order, as it was in the session:
##   per drawn frame of play (`advance_clock`, then `autosave_due`):
##     1. the actors' positions are reported,
##     2. the clock runs (unless it is held),
##     3. a new day rests every actor; the host then places the body and,
##        when it saves at all, saves at once,
##     4. the autosave time counts while saving is open.
##   per physics tick and actor, before that actor's body moves
##   (`advance_actor`, then `fate_step`):
##     1. the sprint is charged and allowed or refused,
##     2. the status effects tick, then the lava,
##     3. (the host hands the effects to the body,)
##     4. a defeated actor waits RESPAWN_DELAY_SECONDS for the respawn.

## Autosave (alpha-plan §3.1): every AUTOSAVE_SECONDS of play, plus on leaving.
const AUTOSAVE_SECONDS := 300.0
## Seconds between the death and the respawn; the death clip and the dissolve
## play in it (the planned respawn screen will own this wait).
const RESPAWN_DELAY_SECONDS := 1.8
## Returned by `advance_clock`: a new day began.
const DAY_CHANGED := 1
## Where an actor stands between life and respawn (`fate_step`).
enum Fate {ALIVE, FELL, WAITING, RESPAWN}

var world: DuskrootWorld
var day_seen := 1
var autosave_elapsed := 0.0
# Countdown to the respawn per defeated actor; negative while alive.
var _respawn_wait: Dictionary = {}
## Seconds an actor may stand in the cold open air before it chills.
const COLD_EXPOSURE_SECONDS := 20.0
# Seconds each actor has stood in the cold open air without a break.
var _cold_exposure: Dictionary = {}

func _init(authority: DuskrootWorld) -> void:
	world = authority
	note_loaded()

## The authority's state was replaced (a save was loaded): the day it is on
## is the day seen.
func note_loaded() -> void:
	day_seen = int(world.state.day)
	_cold_exposure.clear()

## One drawn frame of play. `positions` maps each actor to where its body
## stands; `clock_runs` is false while the clock is held. Returns
## DAY_CHANGED when a new day began (its actors are rested), else 0.
func advance_clock(delta: float, positions: Dictionary, clock_runs: bool) -> int:
	for actor: String in positions: world.set_position(actor,positions[actor] as Vector3)
	if not clock_runs: return 0
	world.tick(delta)
	if day_seen==int(world.state.day): return 0
	day_seen = int(world.state.day)
	for actor: String in positions: world.rest(actor)
	return DAY_CHANGED

## Counts a frame of play toward the autosave; true when one is due. The
## host calls it only while saving is open (a world with a save, no menu).
func autosave_due(delta: float) -> bool:
	autosave_elapsed += delta
	return autosave_elapsed>=AUTOSAVE_SECONDS

## A save was started (by the autosave, a new day or the player).
func note_save() -> void:
	autosave_elapsed = 0.0

## One physics tick of `actor`: charges the sprint it wants and returns
## whether it may sprint; while play runs (`playing`) its effects tick and,
## standing in lava, the lava burns; standing in water, it is wet. Cold
## (user 2026-10-11): `in_cold_water` is water of the snow climate and chills
## at once; `in_cold_air` is that climate's open air away from every
## shelter, which chills an actor who stayed in it for COLD_EXPOSURE_SECONDS
## while it snows or is night (DuskrootWorld.cold_out). `swimming`: the
## sprint is the fast swim, which costs stamina (the local body tells it
## today; a dedicated server derives it from the body's water at A5).
func advance_actor(actor: String, delta: float, wants_sprint: bool, playing: bool, in_lava: bool, in_water: bool = false,
		in_cold_water: bool = false, in_cold_air: bool = false, swimming: bool = false) -> bool:
	var allowed := world.exert(actor,delta,wants_sprint,swimming)
	if playing:
		world.tick_effects(actor,delta)
		world.spells.tick(actor,delta)
		if in_water: world.water_tick(actor)
		var exposed := float(_cold_exposure.get(actor,0.0))+delta if in_cold_air and world.cold_out() else 0.0
		_cold_exposure[actor] = minf(exposed,COLD_EXPOSURE_SECONDS)
		if in_cold_water or exposed>=COLD_EXPOSURE_SECONDS: world.cold_tick(actor)
		if in_lava: world.lava_tick(actor,delta)
	return allowed

## One physics tick of `actor`'s defeat: FELL in the tick it is found
## defeated, WAITING until the delay has passed, RESPAWN when the host is to
## bring it back.
func fate_step(actor: String, delta: float) -> Fate:
	var vitals: PlayerVitalsState = world.player_vitals(actor)
	var wait := float(_respawn_wait.get(actor,-1.0))
	if vitals==null or vitals.alive():
		_respawn_wait[actor] = -1.0
		return Fate.ALIVE
	if wait<0.0:
		_respawn_wait[actor] = RESPAWN_DELAY_SECONDS
		return Fate.FELL
	wait -= delta
	_respawn_wait[actor] = wait
	return Fate.RESPAWN if wait<=0.0 else Fate.WAITING
