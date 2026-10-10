extends SceneTree
## The authority's player tick (AuthorityPlayerTick; player simulation plan,
## P8), headless and without an app or a scene: the object is fed by hand
## and its world is read.
##   * the clock runs, is held, and reports the actors' positions;
##   * a new day is told once and rests the actor;
##   * the sprint is allowed and charged as the vitals decide;
##   * effects and lava tick only while play runs;
##   * a defeated actor falls once, waits the respawn delay, then respawns;
##   * the autosave falls due after its time and starts over with a save.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const ACTOR := "local"
const SEED := 99
const DELTA := 1.0/60.0
## Ticks the clock and the sprint are run for.
const CLOCK_TICKS := 600
const SPRINT_TICKS := 600
const BURN_SECONDS := 3.0
## Ticks until a burn has hurt at least once.
const BURN_TICKS := 90
const BURN_DPS := 3.0

var checks := 0
var failures := 0

func _initialize() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	var tick := AuthorityPlayerTick.new(world)
	_clock(world,tick)
	_day(world,tick)
	_sprint(world,tick)
	_effects(world,tick)
	_fate(world,tick)
	_autosave(tick)
	print("AUTHORITY TICK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _clock(world: DuskrootWorld, tick: AuthorityPlayerTick) -> void:
	var start := world.total_minutes()
	var spot := Vector3(3.0,1.0,-2.0)
	for step in range(CLOCK_TICKS): tick.advance_clock(DELTA,{ACTOR:spot},false)
	check(world.total_minutes()==start,"a held clock stands still")
	var day_changed := 0
	for step in range(CLOCK_TICKS): day_changed |= tick.advance_clock(DELTA,{ACTOR:spot},true)
	check(world.total_minutes()>start and day_changed==0,"the clock runs (%d minutes in %d ticks)" % [world.total_minutes()-start,CLOCK_TICKS])
	check(world.positions.get(ACTOR)==spot,"the actor's position is reported")

func _day(world: DuskrootWorld, tick: AuthorityPlayerTick) -> void:
	var day := int(world.state.day)
	world.spend_stamina(ACTOR,world.player_vitals(ACTOR).stamina*0.5)
	var spent: float = world.player_vitals(ACTOR).stamina
	world.next_day()
	check(tick.advance_clock(DELTA,{ACTOR:Vector3.ZERO},true)==AuthorityPlayerTick.DAY_CHANGED and int(world.state.day)==day+1,"a new day is told")
	check(world.player_vitals(ACTOR).stamina>spent,"and rests the actor (stamina %.1f, was %.1f)" % [world.player_vitals(ACTOR).stamina,spent])
	check(tick.advance_clock(DELTA,{ACTOR:Vector3.ZERO},true)==0,"it is told once")
	# A day that turned while the clock was held is told when it runs again.
	world.next_day()
	check(tick.advance_clock(DELTA,{ACTOR:Vector3.ZERO},false)==0 and tick.advance_clock(DELTA,{ACTOR:Vector3.ZERO},true)==AuthorityPlayerTick.DAY_CHANGED,
		"a held clock tells its new day once it runs")

func _sprint(world: DuskrootWorld, tick: AuthorityPlayerTick) -> void:
	world.rest(ACTOR)
	# What a sprint costs is the vitals' rule (free today); the tick only
	# asks them, so its answer is theirs.
	var twin: DuskrootWorld = load(WORLD).new(SEED)
	twin.rest(ACTOR)
	var same := true
	for step in range(SPRINT_TICKS):
		if tick.advance_actor(ACTOR,DELTA,step%3!=0,true,false)!=twin.exert(ACTOR,DELTA,step%3!=0): same = false
	check(same and is_equal_approx(world.player_vitals(ACTOR).stamina,twin.player_vitals(ACTOR).stamina),"the sprint is allowed and charged as the vitals decide")
	check(not tick.advance_actor(ACTOR,DELTA,false,true,false),"an actor that does not want to sprint does not")

func _effects(world: DuskrootWorld, tick: AuthorityPlayerTick) -> void:
	world.rest(ACTOR)
	world.apply_effect(ACTOR,"burn",BURN_SECONDS,BURN_DPS,"authority_tick_test")
	var health: float = world.player_vitals(ACTOR).health
	for step in range(30): tick.advance_actor(ACTOR,DELTA,false,false,true)
	check(is_equal_approx(world.player_vitals(ACTOR).health,health),"before play starts neither effects nor lava tick")
	# The burn hurts in whole steps (StatusEffects.DOT_STEP).
	for step in range(BURN_TICKS): tick.advance_actor(ACTOR,DELTA,false,true,false)
	var burned: float = world.player_vitals(ACTOR).health
	check(burned<health,"a burn ticks while play runs (%.2f of %.2f)" % [burned,health])
	for step in range(int(BURN_SECONDS/DELTA)+60): tick.advance_actor(ACTOR,DELTA,false,true,false)
	var after: float = world.player_vitals(ACTOR).health
	for step in range(30): tick.advance_actor(ACTOR,DELTA,false,true,false)
	check(is_equal_approx(world.player_vitals(ACTOR).health,after),"the burn ends")
	for step in range(30): tick.advance_actor(ACTOR,DELTA,false,true,true)
	check(world.player_vitals(ACTOR).health<after,"lava burns an actor standing in it")

func _fate(world: DuskrootWorld, tick: AuthorityPlayerTick) -> void:
	world.rest(ACTOR)
	check(tick.fate_step(ACTOR,DELTA)==AuthorityPlayerTick.Fate.ALIVE,"a living actor is alive")
	world.damage_player(ACTOR,world.player_vitals(ACTOR).health_max*2.0)
	check(not world.player_vitals(ACTOR).alive() and tick.fate_step(ACTOR,DELTA)==AuthorityPlayerTick.Fate.FELL,"a defeated actor falls")
	var waited := 0
	var last := AuthorityPlayerTick.Fate.WAITING
	for step in range(600):
		last = tick.fate_step(ACTOR,DELTA)
		if last!=AuthorityPlayerTick.Fate.WAITING: break
		waited += 1
	var expected := int(AuthorityPlayerTick.RESPAWN_DELAY_SECONDS/DELTA)
	check(last==AuthorityPlayerTick.Fate.RESPAWN and absi(waited-expected)<=1,"it respawns after the delay (%d ticks, %d expected)" % [waited,expected])
	world.defeat(ACTOR)
	check(world.player_vitals(ACTOR).alive() and tick.fate_step(ACTOR,DELTA)==AuthorityPlayerTick.Fate.ALIVE,"the respawned actor is alive again")

func _autosave(tick: AuthorityPlayerTick) -> void:
	var half := AuthorityPlayerTick.AUTOSAVE_SECONDS*0.5
	check(not tick.autosave_due(half-1.0),"no save is due before its time")
	check(tick.autosave_due(half+1.0),"a save falls due after AUTOSAVE_SECONDS of play")
	tick.note_save()
	check(not tick.autosave_due(1.0),"a save starts the time over")
