class_name ElementalHand
extends RefCounted
## One hand of an elemental (user 2026-10-09: the hands move free of the body
## in every direction, also seeking the player). Simulation only, plain state:
## over its body it is part of the body's clip; the blow hands it to the game
## at the launch pose (library.json free_hand, hands_m), it flies, strikes
## the ground, sticks, works itself loose and flies back in a bow to where
## the catch clip takes it again, without a jump (user 2026-10-10).

enum Mode {ATTACHED, FLY, HIT, PULL, RETURN, WAIT}
## The clip a hand away from its body plays in each mode, by its side.
const MODE_CLIPS := {Mode.FLY:"fist_fly_",Mode.HIT:"fist_hit_",Mode.PULL:"fist_pull_",Mode.RETURN:"hand_return_",Mode.WAIT:"hand_return_"}

## Phase one: it steers toward its target while it flies FLY_S at FLY_SPEED
## (4.5 m in 0.5 s); phase two: it hunts for HUNT_S at HUNT_SPEED.
const FLY_SPEED := 9.0
const FLY_S := 0.5
const FLY_TURN_DEG := 60.0
const HUNT_SPEED := 4.5
const HUNT_S := 1.5
const HUNT_TURN_DEG := 180.0
## It comes down on a target this close (m, to the target's edge) and on
## whatever solid stands in its way (a pillar).
const STRIKE_NEAR := 0.35
## The pose of fist_hit that meets the ground, and how long it sticks there (s).
const STRIKE_POSE := 1
const STUCK_S := 0.8
## The way back: RETURN_S long, bowed BOW_M to the side and ARC_M upward.
const RETURN_S := 0.5
const BOW_M := 0.9
const ARC_M := 0.5
## A flight is tested against what is solid at this height (m).
const SOLID_HEIGHT := 0.5
const SOLID_MASK := PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
const BEAT_MS := 100.0

var layer := ""
## "l" or "r": the suffix of its clips.
var side := ""
var mode := Mode.ATTACHED
## The ground point under the palm (world) and the palm's height above it (m).
var at := Vector3.ZERO
var height := 0.0
var heading := Vector3.ZERO
var facing := "south"
var clip := ""
var pose := 0
var pose_ms := 0.0
## Seconds in the mode, and since it struck the ground.
var time := 0.0
var stuck := 0.0
var hunting := false
var _from := Vector3.ZERO
var _from_height := 0.0
var _launch_height := 0.0

func _init(hand_layer: String) -> void:
	layer = hand_layer
	side = hand_layer.right(1)

func away() -> bool:
	return mode!=Mode.ATTACHED

## It can be hit while it sticks in the ground or works itself loose.
func exposed() -> bool:
	return (mode==Mode.HIT and pose>=STRIKE_POSE) or mode==Mode.PULL

## The blow lets go of it at `point` (ground point, y = height above it),
## flying along `ahead`.
func launch(point: Vector3, ground: float, ahead: Vector3, body_facing: String, hunts: bool) -> void:
	mode = Mode.FLY
	at = Vector3(point.x,ground,point.z)
	height = point.y
	_launch_height = point.y
	heading = Vector3(ahead.x,0.0,ahead.z).normalized()
	facing = body_facing
	hunting = hunts
	time = 0.0
	_play("fist_fly_"+side)

func attach() -> void:
	mode = Mode.ATTACHED
	clip = ""

## It is gone with its body (the elemental died while it was away).
func drop() -> void:
	mode = Mode.ATTACHED
	clip = ""

## One physics step of a hand that is away. `actor` gives the world: the
## target, the ground, the picture heights and the spot it is caught at.
func step(delta: float, actor: ElementalActor) -> void:
	if mode==Mode.ATTACHED: return
	time += delta
	var entered := _advance(delta,actor.data)
	match mode:
		Mode.FLY: _fly(delta,actor)
		Mode.HIT:
			if entered and pose==STRIKE_POSE:
				stuck = 0.0
				actor.fist_struck(self)
			elif pose>=STRIKE_POSE: stuck += delta
			if stuck>=STUCK_S and pose>=actor.data.timing_ms[clip].size()-1:
				mode = Mode.PULL
				time = 0.0
				_play("fist_pull_"+side)
				actor.sound("fist_pull",at)
			height = actor.hands.picture_height(self)
		Mode.PULL:
			height = actor.hands.picture_height(self)
			if time>=actor.clip_seconds(clip):
				mode = Mode.RETURN
				time = 0.0
				_from = at
				_from_height = height
				_play("hand_return_"+side)
		Mode.RETURN, Mode.WAIT: _come_back(actor)

func _fly(delta: float, actor: ElementalActor) -> void:
	var limit := HUNT_S if hunting else FLY_S
	var target := actor.target_point()
	var wanted := Vector3(target.x-at.x,0.0,target.z-at.z)
	if wanted.length_squared()>0.0001:
		var turn := deg_to_rad(HUNT_TURN_DEG if hunting else FLY_TURN_DEG)*delta
		var angle := heading.signed_angle_to(wanted.normalized(),Vector3.UP)
		heading = heading.rotated(Vector3.UP,clampf(angle,-turn,turn)).normalized()
	var step_m := (HUNT_SPEED if hunting else FLY_SPEED)*delta
	var next := at+heading*step_m
	var solid := actor.solid_between(at+Vector3.UP*SOLID_HEIGHT,next+Vector3.UP*SOLID_HEIGHT,SOLID_MASK)
	if not solid.is_empty(): next = at
	at = Vector3(next.x,actor.contact.ground_y(next.x,next.z),next.z)
	facing = OctantFacing.from_world(heading,facing)
	# It sinks from where it was let go to where its strike begins.
	var strike_from: float = actor.data.hands_m["fist_hit_"+side][layer][0][2]
	height = lerpf(_launch_height,strike_from,clampf(time/limit,0.0,1.0))
	if not solid.is_empty() or time>=limit or wanted.length()<=actor.target_radius()+STRIKE_NEAR:
		mode = Mode.HIT
		time = 0.0
		stuck = 0.0
		_play("fist_hit_"+side)

## The bow back to the spot the catch clip takes it at; there it waits, held
## on that spot, until the body catches it.
func _come_back(actor: ElementalActor) -> void:
	var goal := actor.hands.catch_point(self)
	var share := clampf(time/RETURN_S,0.0,1.0)
	if share>=1.0: mode = Mode.WAIT
	var eased := smoothstep(0.0,1.0,share)
	var way := Vector3(goal.x-_from.x,0.0,goal.z-_from.z)
	var bow := way.normalized().cross(Vector3.UP)*BOW_M*sin(PI*share)*(1.0 if side=="l" else -1.0)
	var flat := Vector3(lerpf(_from.x,goal.x,eased),0.0,lerpf(_from.z,goal.z,eased))+bow
	at = Vector3(flat.x,actor.contact.ground_y(flat.x,flat.z),flat.z)
	height = lerpf(_from_height,goal.y,eased)+ARC_M*sin(PI*share)
	if share<1.0 and way.length_squared()>0.0001: facing = OctantFacing.from_world(way,facing)
	elif share>=1.0: facing = actor.facing

func _play(clip_name: String) -> void:
	clip = clip_name
	pose = 0
	pose_ms = 0.0

## Steps the hand's own clip at the beat (a one-shot holds its last pose);
## true when a new pose was entered.
func _advance(delta: float, data: Dictionary) -> bool:
	pose_ms += delta*1000.0
	var entered := false
	var count: int = data.timing_ms[clip].size()
	while pose_ms>=BEAT_MS:
		pose_ms -= BEAT_MS
		if pose+1<count: pose += 1
		elif bool(data.loop.get(clip,false)): pose = 0
		else: continue
		entered = true
	return entered

func as_data() -> Dictionary:
	return {"layer":layer,"mode":mode,"at":[at.x,at.y,at.z],"height":height,"heading":[heading.x,heading.z],"facing":facing,
		"clip":clip,"pose":pose,"pose_ms":pose_ms,"time":time,"stuck":stuck,"hunting":hunting,
		"from":[_from.x,_from.y,_from.z],"from_height":_from_height,"launch_height":_launch_height}

## Whether `saved` is this hand's state (as_data) with the clips of `timing`
## (its library's timing_ms; ElementalState checks the whole).
func valid_data(saved: Variant, timing: Dictionary) -> bool:
	if not saved is Dictionary: return false
	var hand: Dictionary = saved
	if str(hand.get("layer",""))!=layer or not ElementalState.whole(hand.get("mode"),0,Mode.size()-1) or not hand.get("hunting") is bool: return false
	if not hand.get("clip") is String or not hand.get("facing") is String or not str(hand.facing) in OctantFacing.DIRECTIONS: return false
	# At the body it plays none; away the clip of its mode on its side (as step plays them).
	var away := int(hand.mode)!=Mode.ATTACHED
	var shown := str(hand.clip)
	if shown!=(str(MODE_CLIPS[int(hand.mode)])+side if away else ""): return false
	if away and (not timing.has(shown) or not ElementalState.whole(hand.get("pose"),0,(timing[shown] as Array).size()-1)): return false
	if not ElementalState.is_point(hand.get("at")) or not ElementalState.is_point(hand.get("from")): return false
	if not hand.get("heading") is Array or (hand.heading as Array).size()!=2 or not (hand.heading as Array).all(func(item: Variant) -> bool: return ElementalState.number(item)): return false
	for key: String in ["height","pose_ms","time","stuck","from_height","launch_height"]:
		if not ElementalState.number(hand.get(key)): return false
	return ElementalState.whole(hand.get("pose"),0,ElementalState.MAX_COUNT)

## Sets it back as `saved` holds it (as_data; valid_data was asked first).
func restore(saved: Dictionary) -> void:
	mode = int(saved.mode) as Mode
	at = ElementalState.point(saved.at)
	height = float(saved.height)
	heading = Vector3(float(saved.heading[0]),0.0,float(saved.heading[1]))
	facing = str(saved.facing)
	clip = str(saved.clip)
	pose = int(saved.pose)
	pose_ms = float(saved.pose_ms)
	time = float(saved.time)
	stuck = float(saved.stuck)
	hunting = bool(saved.hunting)
	_from = ElementalState.point(saved.from)
	_from_height = float(saved.from_height)
	_launch_height = float(saved.launch_height)
