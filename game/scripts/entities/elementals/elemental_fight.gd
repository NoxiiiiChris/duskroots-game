class_name ElementalFight
extends RefCounted
## How an elemental fights (user decisions 2026-10-10, earth): which attack
## it picks when, and what each attack's poses do to the world. Simulation
## only, plain state; every attack is a blow through WorldImpacts
## (ElementalActor.strike) or an actor of its own (the free fist, the
## columns, the splinters). The values are the user's "Mittel" set.

## Attack choice by the distance to the player (m, edge of the bands): near
## the slam or the blow, in the middle the blow or the rush, far the splinter
## throw or the rush; never the same attack twice in a row.
const NEAR_M := 2.5
const FAR_M := 6.0
const SHARED := {"near":["slam","blow"],"mid":["blow","rush"],"far":["throw","rush"]}
## Every n-th attack is one of its element (phase -> n): near the shell,
## otherwise the columns.
const ELEMENT_EVERY := {1:4,2:2}
## Seconds between two attacks, by phase.
const PAUSE_S := {1:1.6,2:1.0}
## Attacks that need both hands at the body.
const TWO_HANDED := ["slam","blow","throw","columns"]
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
## Splinter throw: the chips thrown and the fan between them (degrees).
const SPLINTERS := 3
const SPLINTER_FAN_DEG := 12.0
## Rock columns: how many by phase, the first this far ahead (m), their
## spacing (m) and the delay between two (s). A row runs straight at where the
## player stood, or follows the player (each column turns at most
## COLUMN_BEND_DEG toward them): picked at random in both phases (user).
const COLUMNS := {1:5,2:7}
const COLUMN_FIRST_M := 1.5
const COLUMN_GAP_M := 1.4
const COLUMN_DELAY_S := 0.15
const COLUMN_BEND_DEG := 25.0
const COLUMN_FOLLOW_CHANCE := 0.5
## Stone shell: while pulled tight it takes this share of a hit's damage
## (user: 80 % less) and neither flinches nor is thrown; the burst's ring.
const SHELL_SHARE := 0.2
const SHELL_DAMAGE := 30.0
const SHELL_REACH := 3.0
const SHELL_PUSH := 8.0
const SHELL_WEIGHT := 3.0
const SHELL_SHAKE_M := 5.0
const SHELL_GUARDED := ["pull","hold"]

var actor: ElementalActor
var random := RandomNumberGenerator.new()
var pause_left := 0.0
var attacks_done := 0
var last_attack := ""
## The rush: its locked direction, the way left and who it rammed already.
var rush_along := Vector3.ZERO
var rush_left := 0.0
var _rammed: Array = []
## The columns still to break out: the row's next spot, direction and timer.
var row_left := 0
var row_at := Vector3.ZERO
var row_along := Vector3.ZERO
var row_follows := false
var row_wait := 0.0
var _row_volley: Array = []

func _init(owner_actor: ElementalActor, seed_value: int) -> void:
	actor = owner_actor
	random.seed = seed_value

## The attack to start now ("" while it waits, or when none fits).
func choose(distance: float) -> String:
	if pause_left>0.0: return ""
	var band := "near" if distance<=NEAR_M else ("mid" if distance<=FAR_M else "far")
	var element_turn := (attacks_done+1)%int(ELEMENT_EVERY[actor.phase])==0
	var options: Array = []
	if element_turn: options = ["shell" if band=="near" else "columns"]
	if options.is_empty() or not _fits(str(options[0])):
		options = (SHARED[band] as Array).filter(func(attack: String) -> bool: return attack!=last_attack and _fits(attack))
	# With a hand away only the rush is left to it.
	if options.is_empty() and last_attack!=LONE_ATTACK and not actor.hands.home(): options = [LONE_ATTACK]
	return str(options[random.randi_range(0,options.size()-1)]) if not options.is_empty() else ""

func _fits(attack: String) -> bool:
	return actor.hands.home() or attack not in TWO_HANDED

func began(attack: String) -> void:
	last_attack = attack
	attacks_done += 1

func ended() -> void:
	pause_left = float(PAUSE_S[actor.phase])

func step(delta: float) -> void:
	pause_left = maxf(0.0,pause_left-delta)
	if row_left<=0: return
	row_wait -= delta
	while row_left>0 and row_wait<=0.0:
		row_wait += COLUMN_DELAY_S
		_next_column()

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
		"columns":
			if pose==int(phases.heave[0]): _start_row()
		"shell":
			if pose==int(phases.burst[0]):
				actor.strike({"at":actor.global_position,"reach":SHELL_REACH,"damage":SHELL_DAMAGE,"push":SHELL_PUSH,
					"weight":SHELL_WEIGHT,"ground":true,"shake":SHELL_SHAKE_M},"shell")
		"rush":
			if plain=="rush": _ram()

## Pulled tight inside its shell (the clip's pull and hold phases).
func shelled(plain: String, pose: int) -> bool:
	if plain!="shell": return false
	var phases: Dictionary = actor.data.phases[plain]
	for part: String in SHELL_GUARDED:
		if pose>=int(phases[part][0]) and pose<=int(phases[part][1]): return true
	return false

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
	for index in range(SPLINTERS):
		var turn := deg_to_rad(SPLINTER_FAN_DEG)*(float(index)-float(SPLINTERS-1)*0.5)
		ElementalSplinter.throw(actor,from,hand.y,aim.normalized().rotated(Vector3.UP,turn))
	actor.sound("throw",from)

func _start_row() -> void:
	var aim := actor.target_point()-actor.global_position
	aim.y = 0.0
	row_along = aim.normalized() if aim.length_squared()>0.0001 else actor.ahead()
	row_at = actor.global_position+row_along*COLUMN_FIRST_M
	row_left = int(COLUMNS[actor.phase])
	row_follows = random.randf()<COLUMN_FOLLOW_CHANCE
	row_wait = 0.0
	_row_volley = []

func _next_column() -> void:
	row_left -= 1
	var at := Vector3(row_at.x,actor.contact.ground_y(row_at.x,row_at.z),row_at.z)
	ElementalColumn.raise(actor,at,_row_volley)
	if row_follows:
		var wanted := actor.target_point()-row_at
		wanted.y = 0.0
		if wanted.length_squared()>0.0001:
			var bend := deg_to_rad(COLUMN_BEND_DEG)
			row_along = row_along.rotated(Vector3.UP,clampf(row_along.signed_angle_to(wanted.normalized(),Vector3.UP),-bend,bend)).normalized()
	row_at += row_along*COLUMN_GAP_M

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
		"rush_along":[rush_along.x,rush_along.z],"rush_left":rush_left,"row_left":row_left,"row_at":[row_at.x,row_at.y,row_at.z],
		"row_along":[row_along.x,row_along.z],"row_follows":row_follows,"row_wait":row_wait}
