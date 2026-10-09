extends SceneTree
## The Fadenfuchs walks by its gaits (locomotion quality rule): led over flat
## ground outside a world, its walk shows only planned clips, its paces match
## the gait table, a reversal in flight turns by the hop, and its rest and its
## pounce play out and end. Headless:
## Godot --headless --path game --script res://tests/test_fadenfuchs_gaits.gd

const PACE_TOLERANCE := 0.12
## The pounce's way may differ this much from POUNCE_LEAP_M (m): the sprites'
## depth share shortens a leap that is not along the screen's width.
const LEAP_TOLERANCE := 0.05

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

func _steps(seconds: float, fox: Fadenfuchs, seen: Dictionary) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		await physics_frame
		if not fox.walker.resting(): seen[fox.walker.clip] = true

func run() -> void:
	for juvenile: bool in [false,true]:
		var fox := Fadenfuchs.new()
		fox.configure(Entity.create("test@fox","fadenfuchs",1,"frost","wild",40.0),null,_ground,7,juvenile)
		root.add_child(fox)
		var label := "juvenile" if juvenile else "adult"
		var east := GaitMotion.ground_offset("east",0.0,1.0,fox.depth_share).normalized()
		var seen := {}
		fox.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,fox,seen)
		_check(fox.walker.resting() and fox.facing=="east","%s: turns to the east in steps and rests (%s)" % [label,fox.facing])
		for gait: String in [Fadenfuchs.GAIT_WALK,Fadenfuchs.GAIT_TROT,Fadenfuchs.GAIT_FLEE]:
			fox.walker.lead(east,gait)
			await _steps(2.0,fox,seen)
			_check(fox.walker.looping() and fox.walker.gait==gait,"%s: walks in the %s (%s)" % [label,gait,fox.walker.clip])
			var from := fox.global_position
			await _steps(3.0,fox,seen)
			var pace := fox.global_position.distance_to(from)/3.0
			var wanted := fox.walker.speed_of(gait)
			_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
		fox.walker.lead(-east,Fadenfuchs.GAIT_FLEE)
		await _steps(3.0,fox,seen)
		_check(fox.facing=="west" and fox.walker.gait==Fadenfuchs.GAIT_FLEE,"%s: reverses and flees west (%s, %s)" % [label,fox.facing,fox.walker.clip])
		_check(seen.has("turn_hop"),"%s: the reversal in a hurry is the hop turn" % label)
		fox.walker.lead(Vector3.ZERO,"")
		await _steps(2.0,fox,seen)
		_check(fox.walker.resting(),"%s: stops and rests" % label)
		var unplanned := seen.keys().filter(func(clip: String) -> bool: return not fox.data.travel_m.has(clip) and clip!="turn_hop")
		_check(unplanned.is_empty(),"%s: only planned clips in its walk (%d seen) %s" % [label,seen.size(),str(unplanned)])
		for needed: String in ["walk_start","walk","trot","flee","flee_start"]:
			_check(seen.has(needed),"%s: showed %s" % [label,needed])
		_check(seen.keys().any(func(clip: String) -> bool: return clip.begins_with("walk_to_trot")) and seen.keys().any(func(clip: String) -> bool: return clip.begins_with("trot_to_flee")),"%s: gait changes by their own clips" % label)
		# Its own mind, far from any player: a rest that ends, a pounce that leaps.
		fox.walker.release()
		fox.state = Fadenfuchs.State.IDLE
		fox._start_rest("sit",0.6)
		await _steps(0.3,fox,seen)
		_check(fox.state==Fadenfuchs.State.REST and fox.shown_clip.begins_with("sit"),"%s: sits down (%s)" % [label,fox.shown_clip])
		await _steps(2.5,fox,seen)
		_check(fox.state!=Fadenfuchs.State.REST,"%s: stands up again" % label)
		fox.state = Fadenfuchs.State.POUNCE
		fox.pounce_frame = -1
		fox._play("pounce",false,true)
		var before := fox.global_position
		await _steps(1.6,fox,seen)
		var leap := fox.global_position.distance_to(before)
		var gain := GaitMotion.gain(fox.facing,fox.depth_share)
		_check(absf(leap-Fadenfuchs.POUNCE_LEAP_M*fox.size*gain)<=LEAP_TOLERANCE,"%s: pounce leaps %.2f m" % [label,leap])
		_check(fox.state==Fadenfuchs.State.IDLE or fox.state==Fadenfuchs.State.WANDER,"%s: the pounce ends" % label)
		fox.queue_free()
		await physics_frame
	print("FADENFUCHS GAITS: %d checks, %d failures" % [checks,failures.size()])
	print("FADENFUCHS_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
