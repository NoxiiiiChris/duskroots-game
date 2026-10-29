class_name FragmentStride
extends RefCounted
## The walk of a fragment creature whose export brings planned gaits
## (library.json runtime.gaits, feet_m, travel_m; locomotion quality rule,
## user 2026-10-01/02): a GaitWalker plays the gait table at the world's
## 100 ms beat, ActorContact moves the body by the walker's travel, ActorFeet
## lands each foot by itself. The creature's mind only says where it wants to
## go in which gait (FragmentMob.walk). An individual's size scales its
## sprite, so its strides and with them its pace follow its size (user
## 2026-10-06). A fragment creature whose export has no gait table has no
## FragmentStride and moves by FragmentMob.drive as before.

var mob: FragmentMob
var walker: GaitWalker
var feet: ActorFeet
## World metres on the ground per metre of depth its sprites show (GaitMotion).
var depth_share := 1.0
## Metres of its planned way the body could not make, pose after pose
## without a free one between them, at size 1: a rock, a wall, a plate's edge
## squarely in its way (grazing one does not add up).
var blocked_m := 0.0
var _set_down := true
## A pose whose way was made to this share was free (it only grazed something).
const FREE_SHARE := 0.8

## Whether a creature's export walks by planned gaits.
static func planned(data: Dictionary) -> bool:
	return data.has("feet_m") and data.has("travel_m") and data.get("runtime",{}).has("gaits")

## `step_gap_m`: the creature's own step sound is heard every so many metres
## of its way (at size 1), on the foot set down there.
func _init(owner: FragmentMob, step_gap_m: float) -> void:
	mob = owner
	var data := mob.data
	var runtime: Dictionary = data.runtime
	walker = GaitWalker.new(data,mob.facing)
	depth_share = GaitMotion.depth_share(float(data.camera_elevation_deg))
	# Each foot lands by itself (the print, the dust, the step); the body's
	# shadow and its push in the cover cover all of them.
	feet = ActorFeet.new()
	mob.add_child(feet)
	feet.configure((data.feet_m[str(runtime.rest_clip)][0] as Array).size(),float(runtime.foot_radius_m)*mob.size_factor,
		mob.footfall_weight*mob.size_factor,Vector2.ZERO,float(runtime.footfall_surface_db),false)
	feet.step_gap_m = step_gap_m*mob.size_factor
	feet.planted_m = float(runtime.foot_planted_m)
	feet.landed.connect(func(_index: int, at: Vector3, sounded: bool) -> void:
		if sounded and mob.voice!=null: mob.voice.step(mob,at))
	mob.add_to_group(GaitWalker.GROUP)

## The pace of a gait for this individual (m/s).
func speed_of(gait: String) -> float:
	return walker.speed_of(gait)*mob.size_factor

## Breaks the walk off where it is (a blow, a crash, its death): the
## creature shows its own clip next.
func halt() -> void:
	walker.halt()
	blocked_m = 0.0
	mob.velocity = Vector3.ZERO

## One physics step of its walk along `way` in `gait` (zero: it stands, and
## looks along `look`; `hurried`: a wide turn on the spot is the hop or quick steps);
## `may_hop` off: it does not break off for a terrain step (an attack's own
## run). True while the walk shows one of its clips (false: it rests and the
## creature shows its own).
func step(delta: float, way: Vector3, gait: String, look: Vector3, hurried: bool, may_hop: bool) -> bool:
	var contact := mob.contact
	if walker.led:
		way = walker.led_way
		gait = walker.led_gait
		look = walker.led_look
	# A creature that burns in lava keeps out of it: it must see it as far
	# ahead as its gait needs to stop, and takes no step at its edge.
	if mob.damage_factor("flame")>0.0 and walker.runtime.gaits.has(gait):
		var ahead := walker.heading() if not walker.gait.is_empty() else way
		var reach := walker.stop_reach(walker.gait if not walker.gait.is_empty() else gait)*mob.size_factor
		if contact.lava_ahead(ahead,reach): way = Vector3.ZERO
	# In the air of a hop or a fall its walk waits; wading and trudging slow its beat.
	var grounded := contact.air==ActorContact.Air.NONE
	var stride := walker.step(delta,way,gait,look,contact.pace(),hurried)*mob.size_factor if grounded else Vector3.ZERO
	contact.aloft = mob.altitude>0.0
	var target := contact.steer(Vector2(stride.x,stride.z)/maxf(delta,FragmentMob.MIN_DELTA))
	mob.velocity = Vector3(target.x,0.0,target.y)
	var before := mob.global_position
	mob.slide()
	mob.global_position.y = before.y
	# The footing guard keeps it on its plate (plate edges are no collision).
	var moved := contact.guard(before)
	contact.stepped(stride)
	var wanted := Vector2(stride.x,stride.z).length()
	if grounded and wanted>0.0:
		var made := Vector2(moved.x,moved.z).length()
		blocked_m = 0.0 if made>=wanted*FREE_SHARE else blocked_m+(wanted-made)/mob.size_factor
	var heading := walker.heading()
	# What reads its pace (cover particles, a hop's speed) sees the gait's.
	mob.velocity = heading*speed_of(walker.gait) if not walker.gait.is_empty() else Vector3.ZERO
	contact.settle(delta,heading,may_hop)
	mob.turn_to(walker.facing)
	if walker.resting(): blocked_m = 0.0
	else: mob.show_pose(walker.clip,walker.pose)
	# After a hop or a fall the contact's own landing speaks for the feet.
	if not grounded: _set_down = true
	return not walker.resting()

## Where a marker of its export is in the pose shown (library.json markers_m:
## spots the game needs and cannot read from a sprite, [left, forward, up] in
## metres from the ground centre); the body's place for a clip without it.
func marker(name: String) -> Vector3:
	var poses: Array = mob.data.get("markers_m",{}).get(name,{}).get(mob.shown_clip(),[])
	if poses.is_empty(): return mob.global_position
	var spot: Array = poses[clampi(mob.visual.frame,0,poses.size()-1)]
	var size := mob.size_factor
	return _centre()+GaitMotion.ground_offset(mob.facing,float(spot[0])*size,float(spot[1])*size,depth_share)+Vector3.UP*(float(spot[2])*size+mob.visual.position.y)

## The ground centre lies behind the pivot by the sprite's rows, which grow with the size.
func _centre() -> Vector3:
	return mob.global_position+(GaitMotion.ground_centre(mob.data,mob.global_position)-mob.global_position)*mob.size_factor

## Its feet where the pose shown has them: each sets down by itself.
func place_feet() -> void:
	var data := mob.data
	var poses: Array = data.feet_m.get(mob.shown_clip(),data.feet_m[str(data.runtime.rest_clip)])
	var pose: Array = poses[clampi(mob.visual.frame,0,poses.size()-1)]
	var sized: Array = pose.map(func(foot: Array) -> Array: return [float(foot[0])*mob.size_factor,float(foot[1])*mob.size_factor,float(foot[2])*mob.size_factor])
	var spots := GaitMotion.foot_spots(sized,mob.facing,_centre(),depth_share)
	var lift := mob.visual.position.y
	feet.place(spots,mob.contact.ground_y,walker.heading(),mob.is_visible_in_tree() and mob.alive(),_set_down,lift)
	if mob.contact.air==ActorContact.Air.NONE and lift<=ActorFeet.PLANTED_M: _set_down = false
