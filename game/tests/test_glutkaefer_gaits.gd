extends SceneTree
## The Glutkaefer walks by its gaits (locomotion quality rule): led over flat
## ground outside a world, its walk shows only planned clips, its paces match
## the gait table and follow its size, calm it turns in steps and in a hurry
## in quick steps; by its own mind it patrols, and in a fight it stops, turns
## to the player, hisses, scuttles up and bites standing. Headless:
## Godot --headless --path game --script res://tests/test_glutkaefer_gaits.gd

const PACE_TOLERANCE := 0.12
const SIZES := [1.0,1.25]
## The player stands this far west of the beetle in the fight (m).
const FOE_DISTANCE := 1.6

var failures: Array[String] = []
## Checks made (the full suite reads the summary line, tools/check.py).
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _steps(seconds: float, beetle: Glutkaefer, seen: Dictionary, states: Dictionary = {}) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		await physics_frame
		if not beetle.walker.resting(): seen[beetle.walker.clip] = true
		# A blow is dealt only standing: the walk rests in the strike states.
		if beetle.state in ["hiss","bite","spit"] and not beetle.walker.resting(): states["struck_walking"] = true
		states[beetle.state] = true

func _any(seen: Dictionary, prefix: String) -> bool:
	return seen.keys().any(func(clip: String) -> bool: return clip.begins_with(prefix))

func run() -> void:
	var walk := Glutkaefer.GAIT_WALK
	var scuttle := Glutkaefer.GAIT_SCUTTLE
	for size: float in SIZES:
		var beetle := Glutkaefer.new()
		beetle.configure(Entity.create("test@beetle","glutkaefer",1,"flame","hostile",Glutkaefer.MAX_HEALTH),null,_ground,7,Vector3.ZERO,size)
		root.add_child(beetle)
		var label := "size %.2f" % size
		_check(beetle.stride!=null and beetle.walker!=null,"%s: its export brings planned gaits" % label)
		if beetle.stride==null: break
		var east := GaitMotion.ground_offset("east",0.0,1.0,beetle.stride.depth_share).normalized()
		var seen := {}
		beetle.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,beetle,seen)
		_check(beetle.walker.resting() and beetle.facing=="east","%s: turns to the east in steps and rests (%s)" % [label,beetle.facing])
		_check(not _any(seen,"turn_fast"),"%s: calm, it turns without the quick steps" % label)
		for gait: String in [walk,scuttle]:
			beetle.walker.lead(east,gait)
			await _steps(2.0,beetle,seen)
			_check(beetle.walker.looping() and beetle.walker.gait==gait,"%s: walks in the %s (%s)" % [label,gait,beetle.walker.clip])
			var from := beetle.global_position
			await _steps(3.0,beetle,seen)
			var pace := beetle.global_position.distance_to(from)/3.0
			var wanted := beetle.stride.speed_of(gait)
			_check(absf(wanted-beetle.walker.speed_of(gait)*size)<0.001,"%s: the %s pace follows its size (%.3f m/s)" % [label,gait,wanted])
			_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
		# Out of the walk into the scuttle and back, without a stop between them.
		beetle.walker.lead(east,walk)
		await _steps(2.0,beetle,seen)
		beetle.walker.lead(east,scuttle)
		await _steps(1.5,beetle,seen)
		beetle.walker.lead(east,walk)
		await _steps(2.0,beetle,seen)
		_check(_any(seen,walk+"_to_"+scuttle) and _any(seen,scuttle+"_to_"+walk),"%s: gait changes by their own clips" % label)
		_check(beetle.walker.looping() and beetle.walker.gait==walk,"%s: walks on after the changes (%s)" % [label,beetle.walker.clip])
		# A curve: the way an octant off its facing turns it on a strike, walking on.
		var south_east := GaitMotion.ground_offset("south-east",0.0,1.0,beetle.stride.depth_share).normalized()
		beetle.walker.lead(south_east,walk)
		await _steps(4.0,beetle,seen)
		_check(beetle.facing=="south-east" and beetle.walker.gait==walk and (_any(seen,walk+"_left") or _any(seen,walk+"_right")),"%s: curves an octant in the walk (%s, %s)" % [label,beetle.facing,beetle.walker.clip])
		beetle.walker.lead(-east,scuttle)
		await _steps(4.0,beetle,seen)
		_check(beetle.facing=="west" and beetle.walker.gait==scuttle,"%s: reverses and scuttles west (%s, %s)" % [label,beetle.facing,beetle.walker.clip])
		_check(_any(seen,"turn_fast") and not seen.has("turn_hop"),"%s: the reversal in a hurry turns in quick steps" % label)
		beetle.walker.lead(Vector3.ZERO,"")
		await _steps(2.0,beetle,seen)
		_check(beetle.walker.resting(),"%s: stops and rests" % label)
		for needed: String in [walk,walk+"_start",scuttle,scuttle+"_start"]:
			_check(seen.has(needed),"%s: showed %s" % [label,needed])
		# Its own mind, no player near: it patrols a leg and stops at its end.
		beetle.walker.release()
		beetle.home = beetle.global_position
		beetle.set_state("patrol")
		beetle.patrol_to = beetle.global_position-east*2.0
		var from_patrol := beetle.global_position
		await _steps(7.0,beetle,seen)
		_check((beetle.global_position-from_patrol).dot(-east)>1.2,"%s: patrols toward its leg's point (%.2f m)" % [label,(beetle.global_position-from_patrol).dot(-east)])
		# A fight: the player stands behind it; it stops, turns in quick steps, hisses, scuttles up and bites standing.
		beetle.walker.lead(Vector3.ZERO,"",-east)
		await _steps(3.0,beetle,seen)
		beetle.walker.release()
		var foe := CharacterBody3D.new()
		root.add_child(foe)
		foe.global_position = beetle.global_position+east*FOE_DISTANCE
		beetle.player = foe
		var states := {}
		seen.erase("turn_fast_left")
		seen.erase("turn_fast_right")
		var from_fight := beetle.global_position
		beetle.set_state("alert")
		await _steps(8.0,beetle,seen,states)
		_check(_any(seen,"turn_fast"),"%s: in a fight it turns to the player in quick steps" % label)
		for needed: String in ["alert","hiss","chase","bite"]:
			_check(states.has(needed),"%s: the fight went through %s" % [label,needed])
		_check(not states.has("struck_walking"),"%s: it hisses and bites only standing" % label)
		_check((beetle.global_position-from_fight).dot(east)>0.3,"%s: it closed in on the player (%.2f m)" % [label,(beetle.global_position-from_fight).dot(east)])
		var unplanned := seen.keys().filter(func(clip: String) -> bool: return not beetle.data.travel_m.has(clip))
		_check(unplanned.is_empty(),"%s: only planned clips in its walk (%d seen) %s" % [label,seen.size(),str(unplanned)])
		# A pause shows one of the idle variants and returns to the patrol.
		beetle.player = null
		beetle.set_state("pause")
		var shown := {}
		for i in range(int(6.0*Engine.physics_ticks_per_second)):
			await physics_frame
			shown[beetle.shown_clip()] = true
			if beetle.state!="pause": break
		_check(beetle.state=="patrol" and Glutkaefer.IDLE_VARIANTS.any(func(clip: String) -> bool: return shown.has(clip)),"%s: a pause plays an idle variant and ends (%s)" % [label,str(shown.keys())])
		# A blow in its walk: the walk breaks off, it recoils where it stands and goes on.
		beetle.patrol_to = beetle.global_position+east*3.0
		beetle.leg_done = false
		await _steps(1.5,beetle,seen)
		_check(not beetle.walker.resting(),"%s: walks again before the blow" % label)
		beetle.take_hit(1.0,beetle.global_position+east,"",0.0,foe)
		await _steps(0.1,beetle,seen)
		_check(beetle.state=="recoil" and beetle.walker.resting() and beetle.velocity.is_zero_approx(),"%s: a blow breaks its walk off (%s)" % [label,beetle.state])
		await _steps(1.0,beetle,seen)
		_check(beetle.state=="patrol","%s: it goes on after the flinch (%s)" % [label,beetle.state])
		_check(beetle.stride.feet.feet.size()==6,"%s: six feet with their own ground contact" % label)
		beetle.queue_free()
		foe.queue_free()
		await physics_frame
	print("GLUTKAEFER GAITS: %d checks, %d failures" % [checks,failures.size()])
	print("GLUTKAEFER_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
