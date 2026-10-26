extends SceneTree
## A warden's running fight handed to a late joiner (A4.8 boss rooms BR5,
## user 2026-10-25), headless at a fixed 60 frames a second:
##   * its state (ElementalState: mind, body, hands, fight, encounter), taken
##     in the middle of an attack and given to a fresh warden at the same
##     place, goes on alike: for each attack of the earth and the flame warden
##     (and its slam in the second phase), taken early and late in it, the
##     lines of its mind, its body, its hands and its fight and its own blows
##     are the same for SECONDS_ON (its effects in flight and its splinters
##     come with A5, so their blows are not compared);
##   * a calmed one's whole state gives the late joiner the same cold heap,
##     off the ground;
##   * a state that does not fit is refused whole and leaves it as it was:
##     another element's (a calmed heap's too), another version's, an unknown
##     state, a clip or pose its library does not know, its health out of
##     range, a place that is no point, hands that are not its own or a hand
##     away without its mode's clip, an encounter that is broken;
##   * an encounter's state (who hit when, its health factor) round-trips.

const Traces := preload("res://tests/trace_creatures.gd")
const Unseen := preload("res://tests/test_elemental_unseen.gd")
## Where in an attack its state is taken (s), how long both go on after (s)
## and how long waking or a forced attack may take (ticks).
const SNAPS: Array[float] = [0.3,0.8]
const SECONDS_ON := 3.0
const WAIT_TICKS := 900
const WARDEN_ID := "state@warden_%s"
## The blows its ground effects strike in its name (game/data/effects
## `attack`): an effect in flight at the hand-over comes with A5, so these are
## not compared; what the warden lays after it shows in its state each tick.
const EFFECT_ATTACKS: Array[String] = ["column","ember","trail"]
const FOE_ID := "trace@foe"

var checks := 0
var failures := 0
var foe: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await process_frame
	if not is_equal_approx(root.get_process_delta_time(),1.0/float(Engine.physics_ticks_per_second)):
		print("ELEMENTAL STATE: run with --fixed-fps 60 (the fights step in frames)")
		quit(1)
		return
	var impacts := Traces.TraceImpacts.new()
	impacts.add_to_group(WorldImpacts.GROUP)
	root.add_child(impacts)
	foe = Traces.TraceFoe.new()
	root.add_child(foe)
	impacts.player = foe
	_check_encounter()
	for kind: String in Unseen.SimTrace.CASES:
		var element := kind.trim_prefix("elemental_")
		var attacks: Array[String] = ["blow","slam","rush","throw"]
		attacks.append_array(["shell","columns"] if element=="earth" else ["trail","ember_rain"])
		for attack: String in attacks:
			for snap: float in SNAPS: await _trip(element,attack,1,snap)
		await _trip(element,"slam",2,SNAPS[0])
		await _calmed_trip(element)
		await _check_refused(element)
	impacts.queue_free()
	foe.queue_free()
	for frame in range(4): await process_frame
	print("ELEMENTAL STATE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## One case: a warden woken, in `phase`, forced into `attack`, its state
## taken `snap` s into it; it goes on, and a fresh one given that state goes
## on alike.
func _trip(element: String, attack: String, phase: int, snap: float) -> void:
	var label := "%s %s (phase %d, %.1f s in)" % [element,attack,phase,snap]
	var shown: Array[String] = []
	var trace := Unseen.SimTrace.new(self,shown,foe)
	trace._world()
	var warden := ElementalActor.spawn(trace._app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element)
	check(warden!=null,"%s: the warden stands" % label)
	if warden==null:
		trace._clear()
		return
	warden.encounter = WardenEncounter.create(element,"medium",null,Callable())
	var ready := await _woken(trace,warden,phase)
	check(ready,"%s: it wakes and is ready" % label)
	var forced := ready and await _forced(trace,warden,attack)
	check(forced,"%s: the attack begins" % label)
	if not forced:
		trace._clear()
		return
	for tick in range(roundi(snap*Engine.physics_ticks_per_second)): await physics_frame
	warden.encounter.hit(foe,warden.effect_clock())
	var saved := warden.as_data()
	var at := foe.global_position
	_wire(warden,shown)
	await _go_on(trace,warden,shown)
	trace._clear()
	for frame in range(2): await process_frame
	# Taken over where the host's state was taken: before a physics step.
	await physics_frame
	var joined: Array[String] = []
	var again := Unseen.SimTrace.new(self,joined,foe)
	again._world()
	var late := ElementalActor.spawn(again._app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element)
	foe.global_position = at
	late.encounter = WardenEncounter.create(element,"medium",null,Callable())
	check(late.restore(saved),"%s: a fresh warden takes its state" % label)
	check(late.encounter.as_data()==saved.encounter,"%s: its encounter came with it" % label)
	_wire(late,joined)
	await _go_on(again,late,joined)
	again._clear()
	for frame in range(2): await process_frame
	_compare(label,shown,joined)

## Woken by the player beside it, then ready in `phase` (a blow below half
## its health for the second).
func _woken(trace: Unseen.SimTrace, warden: ElementalActor, phase: int) -> bool:
	var hit := false
	for tick in range(WAIT_TICKS):
		trace._place(warden,Unseen.SimTrace.WAKE_M,0.0)
		if warden.state=="ready" and warden.phase==phase: return true
		if not hit and warden.state=="ready" and phase==2 and warden.phase==1:
			hit = true
			warden.take_hit(warden.entity.health-warden.entity.health_max*ElementalActor.PHASE_TWO_SHARE+1.0,foe.global_position,"",0.0,foe)
		await physics_frame
	return false

## Forced into `attack` once it would choose one, the player ahead in its band.
func _forced(trace: Unseen.SimTrace, warden: ElementalActor, attack: String) -> bool:
	for tick in range(WAIT_TICKS):
		if trace._ready(warden) and trace._faces(warden):
			trace._place_ahead(warden,float(Unseen.SimTrace.BAND_OF[attack]))
			warden.set_state(attack)
			return true
		await physics_frame
	return false

## Its own blows, as they are struck (not its effects': EFFECT_ATTACKS).
func _wire(warden: ElementalActor, into: Array[String]) -> void:
	warden.struck.connect(func(blow: Dictionary, report: Dictionary) -> void:
		if str(blow.get("attack","")) in EFFECT_ATTACKS: return
		into.append("struck %s at=%s player=%s hit=%d" % [str(blow.get("attack","")),str(blow.get("at")),str(report.get("player",false)),(report.get("hit",[]) as Array).size()]))

## SECONDS_ON of its fight, the player standing still: a line a tick.
func _go_on(trace: Unseen.SimTrace, warden: ElementalActor, into: Array[String]) -> void:
	for tick in range(roundi(SECONDS_ON*Engine.physics_ticks_per_second)):
		await physics_frame
		if not is_instance_valid(warden): return
		trace._actor_lines(warden,"warden")
	into.append("encounter %s" % str(warden.encounter.as_data()))

func _compare(label: String, shown: Array[String], joined: Array[String]) -> void:
	var length := mini(shown.size(),joined.size())
	var first := -1
	for index in range(length):
		if shown[index]!=joined[index]:
			first = index
			break
	if first<0 and shown.size()!=joined.size(): first = length
	var detail := "" if first<0 else "line %d: on <%s> joined <%s>" % [first,shown[first].left(260) if first<shown.size() else "-",joined[first].left(260) if first<joined.size() else "-"]
	check(first<0 and shown.size()>0,"%s: the late joiner's fight goes on as the host's (%d lines; %s)" % [label,shown.size(),detail])

## A calmed one's whole state: the late joiner's heap is the same, cold and
## off the ground.
func _calmed_trip(element: String) -> void:
	var label := "%s calmed" % element
	var trace := Unseen.SimTrace.new(self,[] as Array[String],foe)
	trace._world()
	var warden := ElementalActor.spawn(trace._app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element+"_calmed")
	var ready := warden!=null and await _woken(trace,warden,1)
	check(ready,"%s: it wakes" % label)
	if not ready:
		trace._clear()
		return
	warden.take_hit(Unseen.SimTrace.KILL,foe.global_position,"",0.0,foe)
	for tick in range(WAIT_TICKS):
		if warden.state=="dead": break
		await physics_frame
	check(warden.state=="dead","%s: slain, it lies calm" % label)
	var saved := warden.as_data()
	trace._clear()
	for frame in range(2): await process_frame
	var again := Unseen.SimTrace.new(self,[] as Array[String],foe)
	again._world()
	var late := ElementalActor.spawn(again._app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element+"_calmed")
	check(late.restore(saved) and late.state=="dead" and late.as_data()==saved,"%s: the late joiner's heap is the host's" % label)
	check(not late.is_in_group(ActorContact.GROUP),"%s: off the ground as the host's" % label)
	again._clear()
	for frame in range(2): await process_frame

## States that do not fit are refused whole.
func _check_refused(element: String) -> void:
	var trace := Unseen.SimTrace.new(self,[] as Array[String],foe)
	trace._world()
	var warden := ElementalActor.spawn(trace._app,element,Vector3.ZERO,"south","medium",WARDEN_ID % element+"_refused")
	if warden==null:
		check(false,"%s: a warden to refuse states" % element)
		trace._clear()
		return
	var good := warden.as_data()
	var broken := {
		"another element's":func(state: Dictionary) -> void: state.element = "frost",
		"another version's":func(state: Dictionary) -> void: state.version = ElementalState.VERSION+1,
		"an unknown state":func(state: Dictionary) -> void: state.state = "dance",
		"an unknown clip":func(state: Dictionary) -> void: state.clip = "dance",
		"a pose past its clip":func(state: Dictionary) -> void: state.pose = 999,
		"its health above its most":func(state: Dictionary) -> void: state.health = float(state.health_max)+1.0,
		"a place that is no point":func(state: Dictionary) -> void: state.position = [0.0,1.0],
		"one hand only":func(state: Dictionary) -> void: (state.hands as Array).pop_back(),
		"a flying hand without its clip":_bare_flight,
		"a calmed heap of another element":_calmed_elsewhere,
		"a hand of another layer":func(state: Dictionary) -> void: state.hands[0].layer = "hand_x",
		"a fight without its clock":func(state: Dictionary) -> void: (state.fight as Dictionary).erase("clock"),
		"an encounter below one player":func(state: Dictionary) -> void: state.encounter = {"element":element,"tier":"medium","last_hits":{},"scale":0.5}}
	for case: String in broken:
		var state := good.duplicate(true)
		(broken[case] as Callable).call(state)
		var before := warden.as_data()
		check(not warden.restore(state) and warden.as_data()==before,"%s: %s state is refused and nothing is set" % [element,case])
	trace._clear()
	for frame in range(2): await process_frame

## A hand away in flight that names no clip.
func _bare_flight(state: Dictionary) -> void:
	state.hands[0].mode = ElementalHand.Mode.FLY
	state.hands[0].clip = ""

## A calmed heap's state of another element.
func _calmed_elsewhere(state: Dictionary) -> void:
	state.state = "dead"
	state.element = "frost"

## An encounter's state round-trips; a broken one is refused.
func _check_encounter() -> void:
	var held := WardenEncounter.create("earth","medium",null,Callable())
	held.hit(foe,4.5)
	held.scale = 1.6
	var data := held.as_data()
	var joined := WardenEncounter.create("earth","medium",null,Callable())
	check(WardenEncounter.valid_data(data),"an encounter's state is valid")
	joined.restore(data)
	check(joined.as_data()==data and (joined.last_hits as Dictionary).has(FOE_ID),"it round-trips: who hit when and its health factor")
	for bad: Variant in [null,{},{"last_hits":{},"scale":0.9},{"last_hits":{"":1.0},"scale":1.0},{"last_hits":{FOE_ID:"soon"},"scale":1.0}]:
		check(not WardenEncounter.valid_data(bad),"a broken encounter is refused (%s)" % str(bad))
