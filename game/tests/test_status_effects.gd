extends SceneTree
## Status effects as pure data (StatusEffects) and through the authority,
## headless and without a scene (user decisions 2026-10-11):
##   * a single hit adds a stack to a dot, up to its limit; a lasting source
##     only refreshes; a stacked dot deals its damage per stack;
##   * each dot hurts in its own element;
##   * the pair rules: wet and burn end each other, cold on a wet body bites
##     harder and longer, cold on a wet and chilled body freezes and dries
##     it, fire ends the chill and burns half as long;
##   * records are validated with their stacks, and a schema 8 save gains one
##     stack per effect on load;
##   * water wets through the authority's tick.

const WORLD := "res://scripts/gameplay/duskroot_world.gd"
const SCHEMA := "res://scripts/gameplay/save_schema.gd"
const ACTOR := "local"
const SEED := 7
const DELTA := 1.0/60.0
const DPS := 2.0
const SECONDS := 4.0
const CHILL := 0.3

var checks := 0
var failures := 0

func _initialize() -> void:
	_stacks()
	_elements()
	_pairs()
	_records()
	_authority()
	print("STATUS EFFECT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func _stacks_of(running: StatusEffects, id: String) -> int:
	for effect: Dictionary in running.effects:
		if effect.id==id: return int(effect.stacks)
	return 0

func _stacks() -> void:
	var running := StatusEffects.new()
	for step in range(5): running.apply("burn",SECONDS,DPS,"lava")
	check(_stacks_of(running,"burn")==1,"a lasting source never adds a stack")
	for step in range(5): running.apply("burn",SECONDS,DPS,"bite",Vector2.ZERO,true)
	check(_stacks_of(running,"burn")==StatusEffects.stack_limit("burn"),"hits stack a burn up to its limit")
	var dealt := 0.0
	for step in range(int(1.0/DELTA)+1): dealt += running.tick(DELTA)
	check(is_equal_approx(dealt,DPS*3.0),"three stacks deal three times the damage in a second (%.2f)" % dealt)
	running.apply("chilled",SECONDS,CHILL,"shard",Vector2.ZERO,true)
	running.apply("chilled",SECONDS,CHILL,"shard",Vector2.ZERO,true)
	check(_stacks_of(running,"chilled")==1,"an effect without stacks only refreshes")
	for step in range(60): running.tick(DELTA)
	var chill_left := float(running.effects.filter(func(effect: Dictionary) -> bool: return effect.id=="chilled")[0].remaining)
	running.apply("chilled",SECONDS,CHILL*0.5,"shard",Vector2.ZERO,true)
	check(is_equal_approx(float(running.effects.filter(func(effect: Dictionary) -> bool: return effect.id=="chilled")[0].remaining),chill_left),
		"a weaker hit leaves a stronger effect without stacks as it is")
	running.apply("poisoned",SECONDS,DPS,"slime",Vector2.ZERO,true)
	running.apply("poisoned",SECONDS,DPS*0.5,"slime",Vector2.ZERO,true)
	check(_stacks_of(running,"poisoned")==2,"a weaker hit still adds its stack")

func _elements() -> void:
	var running := StatusEffects.new()
	running.apply("burn",SECONDS,DPS)
	running.apply("poisoned",SECONDS,DPS*2.0)
	var dealt := {}
	for step in range(int(StatusEffects.DOT_STEP/DELTA)+1):
		running.tick(DELTA)
		for element: String in running.dealt_last_tick: dealt[element] = float(dealt.get(element,0.0))+float(running.dealt_last_tick[element])
	check(is_equal_approx(float(dealt.get("flame",0.0)),DPS*StatusEffects.DOT_STEP),"a burn hurts as flame")
	check(is_equal_approx(float(dealt.get("nature",0.0)),DPS*2.0*StatusEffects.DOT_STEP),"poison hurts as nature")

func _pairs() -> void:
	var running := StatusEffects.new()
	running.apply("wet",StatusEffects.WET_SECONDS,1.0)
	check(running.apply("burn",SECONDS,DPS) and not running.has("burn") and not running.has("wet"),"a burn on a wet body dries it and never starts")
	running.apply("burn",SECONDS,DPS)
	running.apply("wet",StatusEffects.WET_SECONDS,1.0)
	check(running.has("wet") and not running.has("burn"),"water puts a burn out")
	running.apply("chilled",SECONDS,CHILL)
	var chill: Dictionary = running.effects.filter(func(effect: Dictionary) -> bool: return effect.id=="chilled")[0]
	check(is_equal_approx(float(chill.magnitude),CHILL*StatusEffects.COLD_ON_WET) and is_equal_approx(float(chill.duration),SECONDS*StatusEffects.COLD_ON_WET),
		"cold on a wet body bites harder and longer")
	check(not running.has("frozen"),"the first cold on a wet body does not freeze")
	running.apply("chilled",SECONDS,CHILL)
	check(not running.has("frozen") and running.has("wet"),"lasting cold on a wet and chilled body never freezes")
	running.apply("chilled",SECONDS,CHILL,"shard",Vector2.ZERO,true)
	check(running.has("frozen") and running.staggered() and not running.has("wet"),"a cold blow on a wet and chilled body freezes and dries it")
	running.apply("chilled",SECONDS,CHILL)
	for step in range(int(StatusEffects.FROZEN_SECONDS/DELTA)+2): running.tick(DELTA)
	check(not running.has("frozen") and running.has("chilled"),"the freeze ends by itself, the chill stays")
	running.apply("burn",SECONDS,DPS)
	var burn: Dictionary = running.effects.filter(func(effect: Dictionary) -> bool: return effect.id=="burn")[0]
	check(not running.has("chilled") and is_equal_approx(float(burn.duration),SECONDS*StatusEffects.FIRE_ON_CHILL),"fire ends the chill and burns half as long")

func _records() -> void:
	var running := StatusEffects.new()
	running.apply("burn",SECONDS,DPS,"bite",Vector2.ZERO,true)
	running.apply("burn",SECONDS,DPS,"bite",Vector2.ZERO,true)
	var data := running.as_data()
	check(StatusEffects.valid_data(data) and _stacks_of(StatusEffects.from_data(data),"burn")==2,"stacks survive the record")
	var too_many: Array = data.duplicate(true)
	too_many[0].stacks = StatusEffects.stack_limit("burn")+1
	check(not StatusEffects.valid_data(too_many),"more stacks than the limit are refused")
	var old: Array = data.duplicate(true)
	old[0].erase("stacks")
	check(not StatusEffects.valid_data(old),"a record without stacks is not the current shape")
	# A schema 8 save: the reader adds one stack per effect, on its copy only.
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(ACTOR)
	world.apply_effect(ACTOR,"burn",SECONDS,DPS)
	var saved: Dictionary = world.state.duplicate(true)
	saved.schema = 8
	saved.players[ACTOR].effects[0].erase("stacks")
	var before := saved.duplicate(true)
	var schema: Script = load(SCHEMA)
	var response: Dictionary = schema.migrate(saved)
	check(bool(response.ok) and bool(response.migrated) and schema.validate(response.state),"a schema 8 save is read as schema 9")
	check(response.ok and int(response.state.players[ACTOR].effects[0].stacks)==1,"its effects gain one stack")
	check(saved==before,"the loaded value itself is left as it was")

func _authority() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(ACTOR)
	var tick := AuthorityPlayerTick.new(world)
	world.apply_effect(ACTOR,"burn",SECONDS,DPS)
	tick.advance_actor(ACTOR,DELTA,false,true,false,true)
	var running: StatusEffects = world.player_effects(ACTOR)
	check(running.has("wet") and not running.has("burn"),"standing in water wets the body and puts the burn out")
	check(world.state.players[ACTOR].effects.size()==1 and world.state.players[ACTOR].effects[0].id=="wet","the saved copy follows")
	var hurt: Array = []
	world.player_hurt.connect(func(_id: String, _amount: float, element: String, _steady: bool) -> void: hurt.append(element))
	world.apply_effect(ACTOR,"poisoned",SECONDS,DPS,"slime",Vector2.ZERO,true)
	for step in range(int(StatusEffects.DOT_STEP/DELTA)+1): tick.advance_actor(ACTOR,DELTA,false,true,false)
	check(hurt.has("nature") and not hurt.has("flame"),"poison reaches the vitals as nature damage")
	_cold()

## The world's cold (user 2026-10-11): the snow climate's water chills at
## once; its open air chills after the exposure time while it snows or is
## night; shelter starts the count anew; a flame-element actor stays warm.
func _cold() -> void:
	var world: DuskrootWorld = load(WORLD).new(SEED)
	world.add_player(ACTOR)
	var tick := AuthorityPlayerTick.new(world)
	var running: StatusEffects = world.player_effects(ACTOR)
	var almost := int((AuthorityPlayerTick.COLD_EXPOSURE_SECONDS-1.0)/DELTA)
	world.state.weather = "clear"
	world.state.minute = 720
	for step in range(almost*2): tick.advance_actor(ACTOR,DELTA,false,true,false,false,false,true)
	check(not world.cold_out() and not running.has("chilled"),"a clear day's snow air does not chill")
	world.state.weather = "rain"
	for step in range(almost): tick.advance_actor(ACTOR,DELTA,false,true,false,false,false,true)
	check(world.cold_out() and not running.has("chilled"),"snowfall does not chill before the exposure time")
	tick.advance_actor(ACTOR,DELTA,false,true,false,false,false,false)
	for step in range(almost): tick.advance_actor(ACTOR,DELTA,false,true,false,false,false,true)
	check(not running.has("chilled"),"a moment of shelter starts the count anew")
	for step in range(int(2.0/DELTA)): tick.advance_actor(ACTOR,DELTA,false,true,false,false,false,true)
	check(running.has("chilled") and is_equal_approx(running.speed_scale(),1.0-DuskrootWorld.COLD_SLOW),"after the exposure time the open air chills")
	world.state.weather = "clear"
	world.state.minute = 1300
	check(world.cold_out(),"the night is cold too")
	world.rest(ACTOR)
	for step in range(int(3.0/DELTA)): tick.advance_actor(ACTOR,DELTA,false,true,false,true,true,false)
	check(running.has("chilled") and running.has("wet") and not running.has("frozen"),"cold water chills at once and never freezes its bather")
	world.rest(ACTOR)
	world.player_entity(ACTOR).primary_element = "flame"
	for step in range(int(3.0/DELTA)): tick.advance_actor(ACTOR,DELTA,false,true,false,true,true,false)
	check(not running.has("chilled"),"a flame-element actor is not chilled")
