extends SceneTree
## The Kiesel-Molch walks by its gaits (locomotion quality rule): led over
## flat ground outside a world, its walk shows only planned clips, its paces
## match the gait table and follow its size, a reversal in the sprint turns by
## the hop; by its own mind it wanders, and in a fight it turns to the player,
## scrapes, rams along its facing and lets the sprint run out. Headless:
## Godot --headless --path game --script res://tests/test_kieselmolch_gaits.gd

const PACE_TOLERANCE := 0.12
const SIZES := [1.0,1.25]
## The player stands this far east of the newt in the fight (m).
const FOE_DISTANCE := 5.0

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

func _steps(seconds: float, newt: Kieselmolch, seen: Dictionary, states: Dictionary = {}) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		await physics_frame
		if not newt.walker.resting(): seen[newt.walker.clip] = true
		states[newt.state] = true

func run() -> void:
	for size: float in SIZES:
		var newt := Kieselmolch.new()
		newt.configure(Entity.create("test@newt","kieselmolch",1,"earth","wild",Kieselmolch.MAX_HEALTH),null,_ground,7,Vector3.ZERO,size)
		root.add_child(newt)
		var label := "size %.2f" % size
		_check(newt.stride!=null and newt.walker!=null,"%s: its export brings planned gaits" % label)
		if newt.stride==null: break
		var east := GaitMotion.ground_offset("east",0.0,1.0,newt.stride.depth_share).normalized()
		var seen := {}
		newt.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,newt,seen)
		_check(newt.walker.resting() and newt.facing=="east","%s: turns to the east in steps and rests (%s)" % [label,newt.facing])
		_check(not seen.has("turn_hop"),"%s: calm, it turns without the hop" % label)
		for gait: String in [Kieselmolch.GAIT_WALK,Kieselmolch.GAIT_RAM]:
			newt.walker.lead(east,gait)
			await _steps(2.0,newt,seen)
			_check(newt.walker.looping() and newt.walker.gait==gait,"%s: walks in the %s (%s)" % [label,gait,newt.walker.clip])
			var from := newt.global_position
			await _steps(3.0,newt,seen)
			var pace := newt.global_position.distance_to(from)/3.0
			var wanted := newt.stride.speed_of(gait)
			_check(absf(wanted-newt.walker.speed_of(gait)*size)<0.001,"%s: the %s pace follows its size (%.3f m/s)" % [label,gait,wanted])
			_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
		# Out of the walk into the sprint and back, without a stop between them.
		newt.walker.lead(east,Kieselmolch.GAIT_WALK)
		await _steps(2.0,newt,seen)
		newt.walker.lead(east,Kieselmolch.GAIT_RAM)
		await _steps(1.5,newt,seen)
		newt.walker.lead(east,Kieselmolch.GAIT_WALK)
		await _steps(2.0,newt,seen)
		_check(seen.keys().any(func(clip: String) -> bool: return clip.begins_with("walk_to_ram")) and seen.keys().any(func(clip: String) -> bool: return clip.begins_with("ram_to_walk")),"%s: gait changes by their own clips" % label)
		_check(newt.walker.looping() and newt.walker.gait==Kieselmolch.GAIT_WALK,"%s: walks on after the changes (%s)" % [label,newt.walker.clip])
		newt.walker.lead(-east,Kieselmolch.GAIT_RAM)
		await _steps(3.0,newt,seen)
		_check(newt.facing=="west" and newt.walker.gait==Kieselmolch.GAIT_RAM,"%s: reverses and sprints west (%s, %s)" % [label,newt.facing,newt.walker.clip])
		_check(seen.has("turn_hop"),"%s: the reversal in a hurry is the hop turn" % label)
		newt.walker.lead(Vector3.ZERO,"")
		await _steps(2.0,newt,seen)
		_check(newt.walker.resting(),"%s: stops and rests" % label)
		for needed: String in [Kieselmolch.GAIT_WALK,Kieselmolch.GAIT_WALK+"_start",Kieselmolch.GAIT_RAM,Kieselmolch.GAIT_RAM+"_start"]:
			_check(seen.has(needed),"%s: showed %s" % [label,needed])
		# Its own mind, no player near: it wanders and rests by its states.
		newt.walker.release()
		newt.home = newt.global_position
		newt.set_state("calm")
		newt.wander_to = newt.global_position+east*2.0
		newt.dwell = 30.0
		var from_wander := newt.global_position
		await _steps(6.0,newt,seen)
		_check(newt.global_position.distance_to(from_wander)>1.2 and newt.walker.resting(),"%s: wanders to its point and stands (%.2f m)" % [label,newt.global_position.distance_to(from_wander)])
		# A fight: the player stands behind it; it turns by the hop, scrapes, rams and runs out.
		var foe := CharacterBody3D.new()
		root.add_child(foe)
		foe.global_position = newt.global_position-east*FOE_DISTANCE
		newt.player = foe
		var states := {}
		var hops := seen.has("turn_hop")
		seen.erase("turn_hop")
		var from_fight := newt.global_position
		newt.set_state("fight")
		await _steps(5.0,newt,seen,states)
		_check(seen.has("turn_hop"),"%s: in a fight it turns to the player by the hop" % label)
		for needed: String in ["windup","ram","ram_out"]:
			_check(states.has(needed),"%s: the fight went through %s" % [label,needed])
		_check((newt.global_position-from_fight).dot(-east)>FOE_DISTANCE*0.5,"%s: the ram ran toward the player (%.2f m)" % [label,(newt.global_position-from_fight).dot(-east)])
		_check(seen.has(Kieselmolch.GAIT_RAM+"_stop_l") or seen.has(Kieselmolch.GAIT_RAM+"_stop_r"),"%s: the sprint ran out by its stop clip" % label)
		if hops: seen["turn_hop"] = true
		var unplanned := seen.keys().filter(func(clip: String) -> bool: return not newt.data.travel_m.has(clip) and clip!="turn_hop")
		_check(unplanned.is_empty(),"%s: only planned clips in its walk (%d seen) %s" % [label,seen.size(),str(unplanned)])
		# A blow in its walk: the walk breaks off, it recoils where it stands and goes on.
		newt.player = null
		newt.set_state("calm")
		newt.wander_to = newt.global_position+east*3.0
		newt.dwell = 30.0
		await _steps(1.5,newt,seen)
		_check(not newt.walker.resting(),"%s: walks again before the blow" % label)
		newt.take_hit(1.0,newt.global_position+east,"",0.0,foe)
		await _steps(0.1,newt,seen)
		_check(newt.state=="recoil" and newt.walker.resting() and newt.velocity.is_zero_approx(),"%s: a blow breaks its walk off (%s)" % [label,newt.state])
		await _steps(1.0,newt,seen)
		_check(newt.state=="calm","%s: it goes on after the flinch (%s)" % [label,newt.state])
		# Its feet are placed by the pose shown, each on its own.
		_check(newt.stride.feet.feet.size()==4,"%s: four feet with their own ground contact" % label)
		newt.queue_free()
		foe.queue_free()
		await physics_frame
	print("KIESELMOLCH GAITS: %d checks, %d failures" % [checks,failures.size()])
	print("KIESELMOLCH_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
