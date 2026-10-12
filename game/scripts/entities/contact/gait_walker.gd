class_name GaitWalker
extends RefCounted
## How a creature walks by its gaits (locomotion quality rule, user
## 2026-10-01/02): its clips are planned so that a planted foot stays put
## (tools/blender_pixel/creature_gait.py) and bring the body's travel per
## pose (library.json travel_m, travel_side_m); this plays them at the
## world's 100 ms beat and tells the owner how far to move the body. Out of
## the rest it turns on the spot (in steps; in a hurry a wide turn is one
## hop, or quick steps for a creature without a hop) and starts the gait; in
## the gait's loop, on each pose a foot strikes on, it may stop, change the
## gait or curve an octant (runtime.gaits); every one-shot leads on to a loop
## pose or back to the rest (runtime.enters).
## The body walks along its facing's axis, so its feet stay planted in all
## eight directions; the way wanted only picks the facing.
## Pure rules on plain data (clip, pose, facing): the same runs on a host.

enum Phase {REST, CLIP, LOOP}
## Group of the creatures that walk by a GaitWalker (their `walker`): a
## stage, a capture or the Animation Lab finds and leads them there.
const GROUP := "gait_walkers"
## A way this many octants off the facing is no curve: the creature stops
## and turns on the spot.
const REVERSE_OCTANTS := 3
## On the spot a turn of this many octants or more is hopped when the
## creature is in a hurry (user 2026-10-02: the gait it sets out in says so,
## runtime.gaits.<gait>.hop_turn; calm, or only looking, it turns in steps).
## The hop (runtime stand_turns.hop) turns while the feet are in the air,
## from its pose stand_turns.hop_pose on.
const HOP_OCTANTS := 2
## A pose this close to its end has ended (ms; float sums).
const POSE_EPS_MS := 0.001

var data: Dictionary
var runtime: Dictionary
var facing := "south"
var phase := Phase.REST
## The locomotion clip shown ("" at rest: the owner shows its own clips).
var clip := ""
var pose := 0
## The gait walked ("" at rest and while turning on the spot).
var gait := ""
## Led (lead()): a stage, a capture or the Animation Lab says where it
## walks instead of its owner's mind, along `led_way` in `led_gait` (zero:
## it stands and looks along `led_look`).
var led := false
var led_way := Vector3.ZERO
var led_gait := ""
var led_look := Vector3.ZERO
## An exit of its own the owner asks the loop for (runtime.gaits.<gait>.exits
## .<pose>.<name>, e.g. the Erzknacker's "hit": the charge's stop with the
## ram's blow laid over it): taken on the next strike that has it, then the
## creature rests. Cleared when taken and by halt().
var exit_by := ""
var _pose_ms := 0.0
var _share := 1.0
var _way := Vector3.ZERO
var _look := Vector3.ZERO
var _wanted := ""
var _hurried := false
var _hop_to := ""
## A wide turn in quick steps is under way: it stays quick to its end.
var _quick := false
## Per gait the way the body still makes when it is told to stop (m).
var _stop_reach: Dictionary = {}

func _init(library: Dictionary, start_facing: String) -> void:
	data = library
	runtime = library.runtime
	facing = start_facing
	_share = GaitMotion.depth_share(float(library.camera_elevation_deg))

func resting() -> bool:
	return phase==Phase.REST

## It walks in a gait's loop (not starting, stopping, curving or turning).
func looping() -> bool:
	return phase==Phase.LOOP

## The pace of a gait (m/s).
func speed_of(gait_name: String) -> float:
	return float(runtime.gaits[gait_name].speed_mps)

## World direction the body walks along (zero while it stands or turns).
func heading() -> Vector3:
	return GaitMotion.ground_offset(facing,0.0,1.0,_share).normalized() if not gait.is_empty() else Vector3.ZERO

func lead(way: Vector3, gait_name: String, look: Vector3 = Vector3.ZERO) -> void:
	led = true
	led_way = way
	led_gait = gait_name
	led_look = look

func release() -> void:
	led = false

## Breaks the walk off where it is (its owner was struck, crashed or died):
## it rests at once, facing as it does.
func halt() -> void:
	phase = Phase.REST
	clip = ""
	gait = ""
	pose = 0
	_pose_ms = 0.0
	_hop_to = ""
	_quick = false
	exit_by = ""

## The way the body still makes at most when it is told to stop in `gait_name`
## (m): on to the next strike, then the stop; out of the rest its start and
## the stop are shorter. What it must see ahead to halt in time.
func stop_reach(gait_name: String) -> float:
	if not _stop_reach.has(gait_name):
		var entry: Dictionary = runtime.gaits[gait_name]
		var stop := 0.0
		for exits: Dictionary in entry.exits.values(): stop = maxf(stop,GaitMotion.clip_travel(data,str(exits.stop)))
		_stop_reach[gait_name] = GaitMotion.clip_travel(data,str(entry.loop))+stop
	return float(_stop_reach[gait_name])

## One physics step: the creature wants to go along `way` in `wanted_gait`
## (zero: to stand) or, standing, to look along `look`; `rate` slows the
## beat (ActorContact.pace: wading, trudging). Returns how far the body
## moves this step on the ground plane: it steps on with each pose change
## (user 2026-10-02: no gliding between two poses, the planted foot stays
## on its pixels). `hurried`: standing and only looking, it is in a hurry
## all the same (a fighter that turns to its foe: a wide turn is the hop, or
## quick steps for a creature without one).
func step(delta: float, way: Vector3, wanted_gait: String, look: Vector3 = Vector3.ZERO, rate: float = 1.0, hurried: bool = false) -> Vector3:
	_hurried = hurried
	_way = Vector3(way.x,0.0,way.z)
	_look = Vector3(look.x,0.0,look.z)
	_wanted = wanted_gait if runtime.gaits.has(wanted_gait) else ""
	if _wanted.is_empty(): _way = Vector3.ZERO
	var moved := Vector3.ZERO
	if phase==Phase.REST: _leave_rest()
	var left := delta*1000.0*rate
	while left>0.0 and phase!=Phase.REST:
		var duration := float(data.timing_ms[clip][pose])
		var slice := minf(left,duration-_pose_ms)
		_pose_ms += slice
		left -= slice
		if _pose_ms<duration-POSE_EPS_MS: break
		moved += _pose_travel()
		_pose_ms = 0.0
		_next_pose()
	return moved

## The body's travel with the pose shown, in the world.
func _pose_travel() -> Vector3:
	var travel := GaitMotion.pose_travel(data,clip,pose)
	return GaitMotion.ground_offset(facing,-travel.x,travel.y,_share)

## Octants from the facing to `direction`'s (negative: to the left).
func _octants_to(direction: Vector3) -> int:
	return OctantFacing.steps(facing,OctantFacing.from_world(direction,facing))

func _turned(octants: int) -> String:
	return OctantFacing.turned(facing,octants)

func _play(clip_name: String) -> void:
	phase = Phase.CLIP
	clip = clip_name
	pose = 0
	_pose_ms = 0.0

## Out of the rest: turn toward the way (or the look), then start the gait.
func _leave_rest() -> void:
	var toward := _way if not _way.is_zero_approx() else _look
	var off := _octants_to(toward) if not toward.is_zero_approx() else 0
	if off==0: _quick = false
	if toward.is_zero_approx(): return
	if off!=0:
		var turns: Dictionary = runtime.stand_turns
		var hurried := _hurried if _way.is_zero_approx() else bool(runtime.gaits[_wanted].get("hop_turn",false))
		var side := "left" if off<0 else "right"
		if absi(off)>=HOP_OCTANTS and hurried and turns.has("hop"):
			_hop_to = _turned(off)
			_play(str(turns.hop))
			return
		# A creature without a hop turns a wide turn (HOP_OCTANTS or more) in
		# quick steps instead, through to its end; a single octant stays calm
		# (stand_turns.fast_left / fast_right; user 2026-10-06, the Glutkaefer).
		_quick = hurried and turns.has("fast_"+side) and (_quick or absi(off)>=HOP_OCTANTS)
		_play(str(turns["fast_"+side] if _quick else turns[side]))
	elif not _way.is_zero_approx():
		gait = _wanted
		_play(str(runtime.gaits[gait].start))

func _next_pose() -> void:
	var count: int = data.timing_ms[clip].size()
	if phase==Phase.LOOP:
		_arrive(gait,(pose+1)%count)
		return
	if pose+1<count:
		pose += 1
		# A hop turns while the feet are in the air.
		if not _hop_to.is_empty() and pose==int(runtime.stand_turns.hop_pose):
			facing = _hop_to
			_hop_to = ""
		return
	_hop_to = ""
	facing = _turned(int(runtime.turns.get(clip,0)))
	var enters: Variant = runtime.enters.get(clip)
	if enters!=null: _arrive(str(enters[0]),int(enters[1]))
	else:
		phase = Phase.REST
		clip = ""
		gait = ""
		pose = 0
		_leave_rest()

## The gait's loop reaches pose `index`: on a foot's strike the creature may
## leave the loop (stop, change the gait, curve), else it walks on.
func _arrive(gait_name: String, index: int) -> void:
	gait = gait_name
	var entry: Dictionary = runtime.gaits[gait]
	var exits: Variant = entry.exits.get(str(index))
	var next := _exit(exits) if exits!=null else ""
	if not next.is_empty():
		_play(next)
		return
	phase = Phase.LOOP
	clip = str(entry.loop)
	pose = index
	_pose_ms = 0.0

## The clip that leaves the loop on this strike ("": walk on).
func _exit(exits: Dictionary) -> String:
	if not exit_by.is_empty() and exits.has(exit_by):
		var own := str(exits[exit_by])
		exit_by = ""
		return own
	if _way.is_zero_approx(): return str(exits.stop)
	var off := _octants_to(_way)
	if absi(off)>=REVERSE_OCTANTS: return str(exits.stop)
	if _wanted!=gait: return str(exits.to.get(_wanted,exits.stop))
	if off!=0: return str(exits.left if off<0 else exits.right)
	return ""
