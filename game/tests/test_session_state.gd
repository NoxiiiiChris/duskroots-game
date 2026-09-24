extends SceneTree

const World = preload("res://scripts/gameplay/duskroot_world.gd")
const Schema = preload("res://scripts/gameplay/save_schema.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: "+message)
	else:
		failures += 1
		push_error("FAIL: "+message)

func intent(world: RefCounted, id: int) -> Dictionary:
	return {"id":id,"epoch":world.epoch,"verb":"unavailable","revision":world.state.revision,"actor_revision":0}

func run() -> void:
	var world := World.new()
	check(Schema.validate(world.state),"Minimal schema-6 world is valid")
	check(world.state.keys().size()==9 and world.state.mobs==World.empty_mobs() and world.state.players.local.keys()==["revision","vitals","entity"] and world.state.players.local.revision==0,"Only minimal clock and private record fields exist")
	for seed_value: int in [-1,1000001]:
		var invalid := World.new(seed_value)
		check(invalid.state.is_empty() and not invalid.request("local",{}).ok,"Invalid seed fails closed: "+str(seed_value))
	for delta: float in [-1,NAN,INF,61]:
		var before := world.state.duplicate(true)
		world.tick(delta)
		check(world.state==before and world.elapsed==0,"Invalid clock delta is rejected: "+str(delta))
	world.tick(0.125)
	check(world.state.minute==360 and world.minute_fraction==0.5,"Clock retains sub-minute elapsed time")
	world.tick(0.125)
	check(world.state.minute==361 and world.minute_fraction==0,"Two fractional ticks produce one minute")
	world.state.minute = 1439
	world.tick(0.5)
	check(world.state.day==2 and world.state.minute==361 and Schema.validate(world.state),"Day boundary keeps remainder and valid schema")
	world.state.day = 28
	world.next_day()
	check(world.state.season=="Summer","Calendar season advances without farming")
	var equal := World.new()
	equal.state.day = 28
	equal.next_day()
	check(equal.state.weather==world.state.weather,"Weather remains deterministic for seed/day")
	for bad in [true,"1",1.5,NAN,INF,-1]:
		check(not World.whole(bad,0,100),"Integer validator rejects malformed counter: "+str(bad))
	check(world.add_player("guest") and world.add_player("third") and world.add_player("fourth"),"Up to four private records are supported")
	check(not world.add_player("fifth") and not world.add_player("") and not world.add_player("x".repeat(65)),"Player count/ID limits fail closed")
	world.set_position("local",Vector3.ZERO)
	world.set_position("guest",Vector3.ONE)
	world.set_position("guest",Vector3(INF,0,0))
	check(world.positions.guest==Vector3.ONE,"Nonfinite trusted position cannot replace presence")
	world.set_position("unknown",Vector3.ZERO)
	check(not world.positions.has("unknown"),"Unknown player cannot establish presence")
	check(not world.request("unknown",intent(world,1)).ok,"Unknown actor is rejected")
	world.disconnect_player("guest")
	check(world.state.players.has("guest") and not world.positions.has("guest"),"Disconnect clears presence but keeps private identity")
	check(not world.request("guest",intent(world,1)).ok,"Disconnected actor is rejected")
	var forged := intent(world,1)
	forged.actor = "local"
	check(not world.request("local",forged).ok and world.high_water.is_empty(),"Unrecognized sender field is rejected before sequence mutation")
	for field: String in ["epoch","id","revision","actor_revision"]:
		var bad := intent(world,world.high_water.get("local",0)+1)
		bad[field] = "stale" if field=="epoch" else -1
		world.elapsed += 1
		check(not world.request("local",bad).ok,"Invalid authority field rejects: "+field)
	var request := intent(world,10)
	world.elapsed += 1
	var before := world.state.duplicate(true)
	var response := world.request("local",request)
	check(not response.ok and world.state==before,"Unavailable verbs cannot mutate state")
	check(world.request("local",request)==response,"Duplicate sequence replays exactly one cached result")
	response.message = "tampered"
	check(world.request("local",request).message!="tampered","Caller cannot mutate cached response")
	check(world.request("local",intent(world,11)).message.contains("wait"),"Authority rate limit survives excision")
	for sequence in range(12,152):
		world.elapsed += 1
		world.request("local",intent(world,sequence))
	check(world.recent.size()==128 and not world.request("local",request).ok and world.request("local",request).message.contains("Expired"),"Replay cache stays bounded and evicted requests cannot be replayed")
	var old_epoch := world.epoch
	world.reset_runtime()
	check(world.epoch!=old_epoch and world.positions.is_empty() and world.recent.is_empty() and world.high_water.is_empty(),"Load/reset clears transient authority state and rotates epoch")
	world.state.revision = World.MAX_COUNTER-1
	world.state.minute = 1439
	before = world.state.duplicate(true)
	world.tick(1)
	check(world.state==before,"Revision rollover fails closed before partial day mutation")
	world.state.revision = 0
	world.state.day = 1000000
	before = world.state.duplicate(true)
	world.tick(1)
	check(world.state==before,"Maximum day cannot overflow persisted calendar")
	vitals_checks()
	print("SESSION STATE: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func vitals_checks() -> void:
	var world := World.new()
	var vitals: PlayerVitalsState = world.player_vitals("local")
	check(vitals!=null and vitals.stamina==vitals.stamina_max,"New player starts with full stamina")
	check(not world.exert("local",0.1,false) and vitals.stamina==vitals.stamina_max,"Walking does not consume stamina")
	check(world.exert("local",1.0,true) and is_equal_approx(vitals.stamina,vitals.stamina_max-PlayerVitalsState.SPRINT_COST_PER_SECOND),"Sprinting consumes stamina per authority step")
	check(world.state.players.local.vitals.stamina==vitals.stamina and Schema.validate(world.state),"Authority mirrors vitals into valid save state")
	for i in range(20): world.exert("local",1.0,true)
	check(vitals.stamina==0.0 and not world.exert("local",0.1,true),"Stamina floors at zero and then refuses sprint")
	check(not world.spend_stamina("local",PlayerVitalsState.SPRINT_JUMP_COST) and vitals.stamina==0.0,"Empty stamina cannot authorize a strenuous action")
	world.exert("local",PlayerVitalsState.RECOVERY_DELAY*0.5,false)
	check(vitals.stamina==0.0,"Recovery waits for its delay")
	world.exert("local",PlayerVitalsState.RECOVERY_DELAY*0.5,false)
	world.exert("local",0.5,false)
	check(vitals.stamina>0.0 and vitals.stamina<PlayerVitalsState.SPRINT_RESTART_MIN,"Recovery starts after the delay")
	check(not world.exert("local",0.1,true),"Sprint cannot restart below the restart threshold")
	var revision := vitals.revision
	world.rest("local")
	check(vitals.stamina==vitals.stamina_max and vitals.revision>revision,"Rest restores stamina through the authority")
	check(not world.exert("local",NAN,true) and not world.exert("local",-1.0,true) and vitals.stamina==vitals.stamina_max,"Invalid step durations are ignored")
	check(PlayerVitalsState.from_data({"health":1}) == null,"Malformed vitals are rejected")
