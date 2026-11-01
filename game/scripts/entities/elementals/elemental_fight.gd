class_name ElementalFight
extends RefCounted
## How an elemental fights (user decisions 2026-10-10, earth): which attack
## it picks when, and what each attack's poses do to the world. Simulation
## only, plain state; every attack is a blow through WorldImpacts
## (ElementalActor.strike) or an actor of its own (the free fist, the
## splinters). The values are the user's "Mittel" set. The two attacks of its
## element are its ElementalArts.

## Attack choice by the distance to the player (m, edge of the bands): near
## the slam or the blow, in the middle the blow or the rush, far the splinter
## throw or the rush; never the same attack twice in a row.
const NEAR_M := 2.5
const FAR_M := 6.0
const SHARED := {"near":["slam","blow"],"mid":["blow","rush"],"far":["throw","rush"]}
## Every n-th attack is one of its element (phase -> n): its near one when
## the player stands near, otherwise its far one (ElementalArts).
const ELEMENT_EVERY := {1:4,2:2}
## Seconds between two attacks, by phase.
const PAUSE_S := {1:1.6,2:1.0}
## Shared attacks that need both hands at the body.
const TWO_HANDED := ["slam","blow","throw"]
const LONE_ATTACK := "rush"

## The fist of the blow as it strikes the ground.
const BLOW_DAMAGE := 28.0
const BLOW_REACH := 0.9
const BLOW_PUSH := 6.0
const BLOW_WEIGHT := 3.0
const BLOW_SHAKE_M := 4.0
## Ground slam: the shock ring's reach by phase (m, as its effect shows it).
const SLAM_DAMAGE := 34.0
const SLAM_REACH := {1:1.72,2:2.18}
const SLAM_PUSH := 7.0
const SLAM_WEIGHT := 4.0
const SLAM_SHAKE_M := 6.0
## Whirl rush: RUSH_SPEED over RUSH_M, a ram ahead of the whirl at every pose
## (each body once per rush), a hard throw (user: 10 m/s).
const RUSH_DAMAGE := 30.0
const RUSH_SPEED := 6.0
const RUSH_M := 7.0
const RUSH_REACH := 0.5
const RUSH_ARC_DEG := 150.0
const RUSH_PUSH := 10.0
const RUSH_WEIGHT := 2.0
## Splinter throw: the chips thrown and the fan between them (degrees); each
## a mob's projectile of its spec (game/data/projectiles; its flight, reach,
## blow and light), flung the one way (Creature.fling, Flinging).
const SPLINTERS := 3
const SPLINTER_FAN_DEG := 12.0
const SPLINTER_SPEC := "elemental_splinter"
var actor: ElementalActor
var random := RandomNumberGenerator.new()
## Seconds it has fought (what lasts beyond one attack is timed by it).
var clock := 0.0
var pause_left := 0.0
var attacks_done := 0
var last_attack := ""
## The rush: its locked direction, the way left and who it rammed already.
var rush_along := Vector3.ZERO
var rush_left := 0.0
var _rammed: Array = []
## What is its element's own: its two attacks and what guards it.
var arts: ElementalArts

func _init(owner_actor: ElementalActor, seed_value: int) -> void:
	actor = owner_actor
	random.seed = seed_value
	arts = ElementalArts.of(actor.element,actor,self)

## The attack to start now ("" while it waits, or when none fits).
func choose(distance: float) -> String:
	if pause_left>0.0: return ""
	var band := "near" if distance<=NEAR_M else ("mid" if distance<=FAR_M else "far")
	var element_turn := (attacks_done+1)%int(ELEMENT_EVERY[actor.phase])==0
	var options: Array = []
	if element_turn: options = [arts.near() if band=="near" else arts.far()]
	if options.is_empty() or not _fits(str(options[0])):
		options = (SHARED[band] as Array).filter(func(attack: String) -> bool: return attack!=last_attack and _fits(attack))
	# With a hand away only the rush is left to it.
	if options.is_empty() and last_attack!=LONE_ATTACK and not actor.hands.home(): options = [LONE_ATTACK]
	return str(options[random.randi_range(0,options.size()-1)]) if not options.is_empty() else ""

func _fits(attack: String) -> bool:
	return actor.hands.home() or (attack not in TWO_HANDED and attack not in arts.two_handed())

func began(attack: String) -> void:
	last_attack = attack
	attacks_done += 1

func ended() -> void:
	pause_left = float(PAUSE_S[actor.phase])

func step(delta: float) -> void:
	clock += delta
	pause_left = maxf(0.0,pause_left-delta)
	arts.step(delta)

## What the pose just reached does: `attack` is the state, `plain` the clip
## without its phase prefix.
func on_pose(attack: String, plain: String, pose: int) -> void:
	var phases: Dictionary = actor.data.phases.get(plain,{})
	match attack:
		"blow":
			var free: Dictionary = actor.data.free_hand.get(plain,{})
			if pose==int(free.get("from_pose",-1)): actor.hands.launch(str(free.layer),pose)
		"slam":
			if pose==int(phases.slam[0]): _slam(pose)
		"throw":
			if pose==int(phases.throw[0]): _throw(pose)
		"rush":
			if plain=="rush": _ram()
		_:
			arts.on_pose(attack,plain,pose)

func _slam(pose: int) -> void:
	# Between the two fists, where they meet the ground.
	var left := actor.hands.point("hand_l",actor.clip,pose)
	var right := actor.hands.point("hand_r",actor.clip,pose)
	var at := (left+right)*0.5
	at.y = actor.contact.ground_y(at.x,at.z)
	actor.strike({"at":at,"reach":float(SLAM_REACH[actor.phase]),"damage":SLAM_DAMAGE,"push":SLAM_PUSH,
		"weight":SLAM_WEIGHT,"ground":true,"shake":SLAM_SHAKE_M},"slam")

func _throw(pose: int) -> void:
	var hand := actor.hands.point("hand_l",actor.clip,pose)
	var from := Vector3(hand.x,actor.contact.ground_y(hand.x,hand.z),hand.z)
	var aim := actor.target_point()-from
	aim.y = 0.0
	if aim.length_squared()<=0.0001: aim = actor.ahead()
	# One launch: each splinter's target its range along its heading in the fan.
	var spec := ProjectileSpec.of(SPLINTER_SPEC)
	var reach := spec.range_m if spec!=null else 0.0
	var targets: Array[Vector3] = []
	for index in range(SPLINTERS):
		var turn := deg_to_rad(SPLINTER_FAN_DEG)*(float(index)-float(SPLINTERS-1)*0.5)
		targets.append(from+aim.normalized().rotated(Vector3.UP,turn)*reach)
	var launch := ProjectileLaunch.make(SPLINTER_SPEC,actor,from,targets,spec.damage if spec!=null else 0.0,arts.blow_effects(),"elemental_"+actor.element,1.0)
	launch.element = actor.element
	launch.height = hand.y
	launch.form_by_index = false
	actor.fling(launch)
	actor.sound("throw",from)

## The rush begins: straight at where the player stands now.
func start_rush() -> void:
	var aim := actor.target_point()-actor.global_position
	aim.y = 0.0
	rush_along = aim.normalized() if aim.length_squared()>0.0001 else actor.ahead()
	rush_left = RUSH_M
	_rammed = []

func _ram() -> void:
	var report := actor.strike({"at":actor.global_position,"reach":actor.body_radius()+RUSH_REACH,"forward":rush_along,
		"arc_cos":cos(deg_to_rad(RUSH_ARC_DEG*0.5)),"damage":RUSH_DAMAGE,"push":RUSH_PUSH,"weight":RUSH_WEIGHT,
		"ground":true,"spare":_rammed.duplicate(),"player":actor.player not in _rammed},"rush")
	_rammed.append_array(report.get("hit",[]))
	if bool(report.get("player",false)): _rammed.append(actor.player)

func as_data() -> Dictionary:
	return {"seed":random.seed,"state":random.state,"pause_left":pause_left,"attacks_done":attacks_done,"last_attack":last_attack,
		"rush_along":[rush_along.x,rush_along.z],"rush_left":rush_left,"clock":clock,
		"rammed":_rammed.map(func(body: Variant) -> String: return ElementalState.body_id(body)),"arts":arts.as_data()}

## Whether `saved` is its fight's state (as_data; ElementalState checks the whole).
func valid_data(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	var held: Dictionary = saved
	if not held.get("seed") is int or not held.get("state") is int or not held.get("last_attack") is String: return false
	if not ElementalState.whole(held.get("attacks_done"),0,ElementalState.MAX_COUNT) or not held.get("rammed") is Array: return false
	if not (held.rammed as Array).all(func(id: Variant) -> bool: return id is String): return false
	if not held.get("rush_along") is Array or (held.rush_along as Array).size()!=2 or not (held.rush_along as Array).all(func(item: Variant) -> bool: return ElementalState.number(item)): return false
	for key: String in ["pause_left","rush_left","clock"]:
		if not ElementalState.number(held.get(key)): return false
	return arts.valid_data(held.get("arts"))

## Sets it back as `saved` holds it (as_data; valid_data was asked first):
## the random state, the timers, the rush and whom it rammed, its arts.
func restore(saved: Dictionary) -> void:
	random.seed = int(saved.seed)
	random.state = int(saved.state)
	pause_left = float(saved.pause_left)
	attacks_done = int(saved.attacks_done)
	last_attack = str(saved.last_attack)
	rush_along = Vector3(float(saved.rush_along[0]),0.0,float(saved.rush_along[1]))
	rush_left = float(saved.rush_left)
	clock = float(saved.clock)
	_rammed = []
	for id: Variant in saved.rammed:
		var body := ElementalState.body_of(actor,str(id))
		if body!=null: _rammed.append(body)
	arts.restore(saved.arts)
