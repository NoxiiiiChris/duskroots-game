class_name PlayerStride
extends RefCounted
## How the player's figure walks by its planned gaits (locomotion quality
## rule, user 2026-10-01/02/03) while its physics and input move the body as
## before: the clips are planned so that a planted foot stays put
## (tools/blender_pixel/characters/rifthollow/gaits.py) and bring the body's
## travel per pose (motion.json travel_m, travel_side_m, lead_m, beat_m);
## this advances a pose when the body has covered its travel, so the feet
## keep their place at every pace the physics gives. The figure steps on with
## each pose (user pick 2026-10-03): it stands where the pose began until the
## next one, on a spot that moves on by each pose's planned way, so a planted
## foot keeps its pixels on the ground.
##
## Out of the stance it turns on the spot (an octant in two steps, wider with
## a hop) and starts the gait. In the loop, at any moment: the key released
## stops it out of the pose shown (the sprint skids), the key turned by an
## octant turns its way at once (a clip where a foot stands into the next
## pose, else the next pose shows in the new facing), a wider turn is a hop
## (the sprint's reversal its skid turn). On a foot's strike it changes the
## gait through a clip of its own, in the air without one. Presentation only:
## it reads the body's way and picks the frame; rules on plain data.

enum Phase {REST, CLIP, LOOP}
## The world's beat (s; gaits.py BEAT): how long a pose without travel is shown.
const BEAT_S := 0.1
## A pose this close to its end has ended (s; the physics steps do not add up to the beat exactly).
const TIME_EPS_S := 0.002
## A facing this many octants off is no turn on the way: the figure hops.
const WIDE_TURN_OCTANTS := 2
## A sprint turned this many octants or more is the skid turn.
const REVERSE_OCTANTS := 3
## A pose with less travel than this lasts its time (stride m).
const TRAVEL_EPS_M := 0.005
## Pose changes one physics step may bring (a guard, never reached at the game's paces).
const MAX_POSES_PER_STEP := 4
## A body that moved further than this in one step was set there (respawn).
const TELEPORT_M := 1.0
## The figure may stand this far behind or ahead of the body along its way
## before it is pulled along (m): the body's way inside one physics step.
const ANCHOR_SLACK_M := 0.12
## A body slower than this stands (m/s): a stop begins once it does.
const STOPPED_PACE := 0.1
## A turn by an octant wished for later than this share of the pose shown
## turns out of the next pose: the turn plans the whole pose on the new way,
## and the body walked most of it on the old one.
const TURN_LATE_SHARE := 0.5
## The state shown while it turns on the spot (PlayerClips base state).
const TURNING := "turn"
## The way wanted counts as off the pose's way below this cosine between
## them (more than 60 degrees: a turn by an octant stays on it).
const OFF_WAY_COS := 0.5
## A stride straight ahead (to its right, forward): the way of a pose without travel.
const FORWARD := Vector2(0.0,1.0)

## The walk, the run and the trudge with 6 poses a cycle instead of 4 (runtime
## "six_poses"; an open choice, user 2026-10-04: switched in the Animation
## Lab, tab "Gangarten", until the user has picked; the losing set and this
## switch are deleted then).
static var six_poses := true
## The figure moves on with the body between two poses instead of standing
## where the pose began (an open choice, user 2026-10-04: stepping with each
## pose read as a camera that jumps, because the camera follows the body;
## switched in the Animation Lab like six_poses, the loser is deleted after
## the pick). The feet's ground contact keeps the planned spots either way.
static var glide := true

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var data: Dictionary
var runtime: Dictionary
var phase := Phase.REST
var clip := ""
var pose := 0
## The gait walked ("" at rest and while turning on the spot); the player
## state it shows is its "role".
var gait := ""
## The direction the figure shows (it follows the player's facing in steps).
var shown_facing := "south"
var _share := 1.0
var _covered := 0.0
## The body's planned way while the pose shown lasts (stride m: to its
## right, forward) and the way it covers meanwhile; the world direction of
## that way and the world metres per stride metre along it.
var _step := Vector2.ZERO
var _target := 0.0
var _axis := Vector3.ZERO
var _world_per_stride := 1.0
var _pose_s := 0.0
## The one-shot that follows the pose shown: once its lead is covered, or
## (a stop) once the pose has had its beat and the body stands.
var _pending := ""
var _pending_stop := false
## The facing the next loop pose shows (a turn by an octant out of a pose
## whose standing foot lifts before the next pose: no clip needed).
var _turn_to := ""
## The clip shown is one of the sprint's keyed skids (no motion data).
var _keyed := false
var _hop_to := ""
## The gait and its loop pose that follow the flight pose shown (a gait change in the air).
var _change_gait := ""
var _change_pose := 0
var _wanted_gait := ""
var _wanted_facing := "south"
var _pace := 0.0
## Where the figure stands on the ground (it steps on with each pose).
var _anchor := Vector3.ZERO

func _init(owner: CharacterBody3D, motion: Dictionary) -> void:
	player = owner
	data = motion
	runtime = motion.get("runtime",{})
	if not walks_planned(): return
	_share = GaitMotion.depth_share(float(data.camera_elevation_deg))

## The character brings planned gaits (without them the player shows no gait).
func walks_planned() -> bool:
	return runtime.has("gaits")

## The player state the figure shows (PlayerClips base state).
func state() -> String:
	return str(runtime.gaits[gait].get("role",gait)) if not gait.is_empty() else TURNING

## Back to the stance at once (a jump, a fall, a seat, a strike take the figure).
func rest() -> void:
	phase = Phase.REST
	clip = ""
	gait = ""
	pose = 0
	_pending = ""
	_turn_to = ""
	_keyed = false
	_hop_to = ""
	_change_gait = ""
	_covered = 0.0
	shown_facing = player.facing

## One physics step on the ground: the body moved `moved` and walks at
## `pace` (m/s); it wants to go in the gait of the state `role` ("" or a
## state without a planned gait: to stand) facing `facing`. True while the
## figure shows a pose of its locomotion (the frame is set), false in the
## stance.
func walk(delta: float, moved: Vector3, role: String, facing: String, pace: float) -> bool:
	if not walks_planned(): return false
	var wanted := str(runtime.get("six_poses",{}).get(role,role)) if six_poses else role
	_wanted_gait = wanted if runtime.gaits.has(wanted) else ""
	_wanted_facing = facing
	_pace = pace
	# A state with a clip of its own (swimming): the stride stands aside.
	if not role.is_empty() and _wanted_gait.is_empty():
		rest()
		return false
	var way := Vector2(moved.x,moved.z).length()
	if way>TELEPORT_M: rest()
	if phase==Phase.REST:
		_leave_rest()
	else:
		_pose_s += delta
		# Only the body's way along the figure's counts: off it (a diagonal, a
		# turn, along a wall) the figure is set beside the body as the pose ends.
		_covered += maxf(Vector3(moved.x,0.0,moved.z).dot(_axis),0.0)/_world_per_stride
		# The key is pressed again before the stop began: walk on.
		if _pending_stop and not _wanted_gait.is_empty(): _pending = ""
		for _change in range(MAX_POSES_PER_STEP):
			if phase==Phase.LOOP and (_pending.is_empty() or not _pending_stop): _steer()
			if phase==Phase.REST or not _pose_done(): break
			_next_pose(pace)
	if phase==Phase.REST: return false
	_show()
	return true

## Where the figure is drawn against the body: on it (glide), or on the
## spot where the pose shown began.
func offset() -> Vector3:
	return Vector3.ZERO if glide else _stand()

## Where the figure's planned ground spot lies, seen from the body.
func _stand() -> Vector3:
	if phase==Phase.REST: return Vector3.ZERO
	return Vector3(_anchor.x-player.global_position.x,0.0,_anchor.z-player.global_position.z)

## The feet of the pose shown in the world (ActorFeet.place).
func foot_spots() -> Array[Vector3]:
	var feet: Array = runtime.rest_feet_m
	if phase!=Phase.REST and not _keyed: feet = data.feet_m[clip][pose]
	return GaitMotion.foot_spots(feet,shown_facing,player.global_position+_stand(),_share)

## Out of the stance (both feet on the ground): turn toward the facing,
## then start the gait.
func _leave_rest() -> void:
	_covered = 0.0
	_anchor = player.global_position
	var off := _octants_to(_wanted_facing)
	if off!=0: _turn(off)
	elif not _wanted_gait.is_empty():
		gait = _wanted_gait
		_play(str(runtime.gaits[gait].start),true)

## A turn on the spot: an octant in two steps, a wider one as a hop.
func _turn(off: int) -> void:
	gait = ""
	_turn_to = ""
	var turns: Dictionary = runtime.stand_turns
	if absi(off)>=WIDE_TURN_OCTANTS:
		_hop_to = _wanted_facing
		_play(str(turns.hop),false)
	else: _play(str(turns.left if off<0 else turns.right),false)

## In the loop, at any moment: a wider turn, the stop and a turn by an octant
## do not wait for a strike; in the air the gait changes without a clip.
func _steer() -> void:
	var entry: Dictionary = runtime.gaits[gait]
	var off := _octants_to(_wanted_facing)
	if absi(off)>=WIDE_TURN_OCTANTS:
		_pending = ""
		if absi(off)>=REVERSE_OCTANTS and _wanted_gait==gait and entry.has("reverse") and _has(str(entry.reverse),_wanted_facing):
			# The skid turn is rendered in the new facing.
			shown_facing = _wanted_facing
			_play_keyed(str(entry.reverse))
		else: _turn(off)
	elif _wanted_gait.is_empty():
		_turn_to = ""
		if entry.has("skid") and _has(str(entry.skid),shown_facing):
			_pending = ""
			_play_keyed(str(entry.skid))
		elif entry.exits.get(str(pose),{}).has("stop"):
			_pending = str(entry.exits[str(pose)].stop)
			_pending_stop = true
		else: rest()
	elif off!=0 and _pending.is_empty() and _turn_to.is_empty() and _covered<=_target*TURN_LATE_SHARE:
		var exits: Dictionary = entry.exits.get(str(pose),{})
		if exits.has("left"):
			# A foot stands into the next pose: the clip turns the way at once and the body after it.
			_pending = str(exits["left" if off<0 else "right"])
			_pending_stop = false
			_plan(_lead(_pending))
		else: _turn_to = _turned(off)
	elif _wanted_gait!=gait and _pending.is_empty() and _change_gait.is_empty() and _airborne():
		# No foot stands: the other gait takes over with the strike that comes
		# next, as soon as the body has covered a pose of its own.
		var other: Dictionary = runtime.gaits[_wanted_gait]
		_change_gait = _wanted_gait
		_change_pose = int(other.strikes[_next_strike(entry)])
		_plan(_step.limit_length(GaitMotion.pose_travel(data,str(other.loop),_change_pose).length()))

func _pose_done() -> bool:
	var shown := _pose_s+TIME_EPS_S
	if _keyed: return shown>=player.clip_frame_seconds(clip+"_"+shown_facing,pose)
	# A stop begins when the pose has had its beat and the body stands (its
	# first pose then shows the figure where the body came to rest).
	if not _pending.is_empty() and _pending_stop: return shown>=BEAT_S and _pace<STOPPED_PACE
	# A body that no longer walks the pose's way (the key released or turned
	# away in a start, a turn or a change) plays the clip out on the beat.
	if _target>TRAVEL_EPS_M: return _covered>=_target or ((_wanted_gait.is_empty() or _off_way()) and shown>=BEAT_S)
	return shown>=float(data.timing_ms[clip][pose])/1000.0

func _next_pose(pace: float) -> void:
	# A stop's first pose shares no standing foot with the pose before (the
	# one in the air has set down, the other steps): the figure stands at the body.
	if not _pending.is_empty() and _pending_stop: _anchor = player.global_position
	else: _step_anchor()
	# What the body covered beyond the pose counts for the next one: the beat stays even.
	_covered = maxf(_covered-_target,0.0) if _target>TRAVEL_EPS_M and _covered>=_target else 0.0
	_pose_s = 0.0
	if not _pending.is_empty():
		var next := _pending
		_pending = ""
		_turn_to = ""
		_play(next,false)
	elif phase==Phase.LOOP:
		if not _turn_to.is_empty():
			shown_facing = _turn_to
			_turn_to = ""
		if not _change_gait.is_empty(): _arrive(_change_gait,_change_pose)
		else: _arrive(gait,(pose+1)%_count())
	elif _lands_walking(pace):
		# Both feet are in the air: the gait's first strike follows (no start).
		_arrive(_wanted_gait,0)
	elif pose+1<_count():
		pose += 1
		_plan(GaitMotion.pose_travel(data,clip,pose) if not _keyed else Vector2.ZERO)
		# A hop turns while the feet are in the air.
		if not _hop_to.is_empty() and pose==int(runtime.stand_turns.hop_pose):
			shown_facing = _hop_to
			_hop_to = ""
	else: _end_clip()

## The way wanted has left the way of the pose shown.
func _off_way() -> bool:
	return GaitMotion.ground_offset(_wanted_facing,0.0,1.0,_share).normalized().dot(_axis)<OFF_WAY_COS

## A hop turned in the air while the body moves on: it lands in the gait's
## first strike instead of its own landing pose (both feet set down under a
## body that moves on would slide).
func _lands_walking(pace: float) -> bool:
	if _keyed or _wanted_gait.is_empty() or clip!=str(runtime.stand_turns.hop) or pose!=int(runtime.stand_turns.hop_pose): return false
	return pace>=STOPPED_PACE

func _end_clip() -> void:
	_hop_to = ""
	if _keyed:
		_keyed = false
		if clip==str(runtime.gaits[gait].get("reverse","")) and _wanted_gait==gait:
			_arrive(gait,int(runtime.gaits[gait].reverse_enters))
			return
	else:
		shown_facing = _turned(int(runtime.turns.get(clip,0)))
		var enters: Variant = runtime.enters.get(clip)
		if enters!=null:
			_arrive(str(enters[0]),int(enters[1]))
			return
	phase = Phase.REST
	clip = ""
	gait = ""
	pose = 0
	_leave_rest()

## The gait's loop reaches pose `index`. On a foot's strike another gait
## wanted begins with its change clip (or, without one, with its own pose of
## the same strike: the foot that struck stands in both); else it walks on.
func _arrive(gait_name: String, index: int) -> void:
	gait = gait_name
	phase = Phase.LOOP
	_keyed = false
	_change_gait = ""
	var entry: Dictionary = runtime.gaits[gait]
	clip = str(entry.loop)
	pose = index
	_plan(GaitMotion.pose_travel(data,clip,pose))
	var foot := _strike_of(entry,pose)
	if foot<0 or _wanted_gait.is_empty() or _wanted_gait==gait: return
	var changes: Dictionary = entry.exits.get(str(pose),{}).get("to",{})
	if changes.has(_wanted_gait):
		_pending = str(changes[_wanted_gait])
		_pending_stop = false
		_plan(_lead(_pending))
		return
	gait = _wanted_gait
	entry = runtime.gaits[gait]
	clip = str(entry.loop)
	pose = int(entry.strikes[foot])
	_plan(GaitMotion.pose_travel(data,clip,pose))

## No foot of the pose shown stands on the ground.
func _airborne() -> bool:
	var planted := float(runtime.foot_planted_m)
	for foot: Array in data.feet_m[clip][pose]:
		if absf(float(foot[2]))<=planted: return false
	return true

## The foot that strikes next after the loop pose shown.
func _next_strike(entry: Dictionary) -> int:
	var count := _count()
	for ahead in range(1,count+1):
		var foot := _strike_of(entry,(pose+ahead)%count)
		if foot>=0: return foot
	return 0

## Which foot strikes on a loop pose (-1: none).
func _strike_of(entry: Dictionary, index: int) -> int:
	var strikes: Array = entry.strikes
	for foot in range(strikes.size()):
		if int(strikes[foot])==index: return foot
	return -1

## A planned one-shot from its first pose; `from_stance`: its first pose
## shows the body its lead ahead of where it stood, so the figure answers
## the key at once (it stands the lead ahead).
func _play(clip_name: String, from_stance: bool) -> void:
	phase = Phase.CLIP
	clip = clip_name
	pose = 0
	_keyed = false
	_change_gait = ""
	_pose_s = 0.0
	_plan(GaitMotion.pose_travel(data,clip,0))
	if not from_stance: return
	var lead := _lead(clip)
	_anchor = player.global_position+GaitMotion.ground_offset(shown_facing,-lead.x,lead.y,_share)

## One of the sprint's approved keyed skids (shown by its own frame times).
func _play_keyed(clip_name: String) -> void:
	phase = Phase.CLIP
	clip = clip_name
	pose = 0
	_keyed = true
	_turn_to = ""
	_change_gait = ""
	_pose_s = 0.0
	_covered = 0.0
	_plan(Vector2.ZERO)
	player.body_event.emit(&"skid")

func _count() -> int:
	if _keyed: return player.visual.sprite_frames.get_frame_count(clip+"_"+shown_facing)
	return (data.timing_ms[clip] as Array).size()

## The body's planned way from the pose shown to the next (stride m: to its
## right, forward) and the way it covers while the pose is shown: the same,
## but for a start, whose poses are taken in the middle of their beats
## (motion.json beat_m).
func _plan(step: Vector2) -> void:
	_step = step
	_target = step.length()
	if not _keyed and _pending.is_empty() and data.beat_m.has(clip): _target = float(data.beat_m[clip][pose])
	var along := step if step.length()>TRAVEL_EPS_M else FORWARD
	var world := GaitMotion.ground_offset(shown_facing,-along.x,along.y,_share)
	_axis = world.normalized()
	_world_per_stride = world.length()/along.length()

## The body's way from the pose a one-shot comes out of to the clip's first
## pose (stride m: to its right, forward).
func _lead(clip_name: String) -> Vector2:
	var lead: Array = data.lead_m.get(clip_name,[0.0,0.0])
	return Vector2(float(lead[1]),float(lead[0]))

## The spot the figure stands on moves on as the pose ends: by the pose's
## planned way, so a planted foot keeps its place; a pose without travel (a
## stop, a turn, a skid) stands where the body is. The body's physics is its
## own: where it leaves the planned way sideways (it walks a diagonal 9
## degrees steeper than the sprites show it, it slides along a wall) the
## figure is set beside it again, which is the slide that remains.
func _step_anchor() -> void:
	var body: Vector3 = player.global_position
	if _target<=TRAVEL_EPS_M:
		_anchor = body
		return
	var way := GaitMotion.ground_offset(shown_facing,-_step.x,_step.y,_share)
	_anchor += way
	var along := way.normalized()
	var ahead := Vector3(body.x-_anchor.x,0.0,body.z-_anchor.z).dot(along)
	_anchor = body-along*clampf(ahead,-ANCHOR_SLACK_M,ANCHOR_SLACK_M)

func _has(state_name: String, direction: String) -> bool:
	return player.visual.sprite_frames.has_animation(state_name+"_"+direction)

## Octants from the facing shown to `direction` (negative: to the left).
func _octants_to(direction: String) -> int:
	return OctantFacing.steps(shown_facing,direction)

func _turned(octants: int) -> String:
	return OctantFacing.turned(shown_facing,octants)

func _show() -> void:
	var animation := clip+"_"+shown_facing
	if not player.visual.sprite_frames.has_animation(animation): return
	if player.visual.animation!=animation: player.visual.animation = animation
	player.visual.speed_scale = 1.0
	player.visual.pause()
	player.visual.set_frame_and_progress(pose,0.0)
