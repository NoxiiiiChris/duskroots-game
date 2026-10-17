extends SceneTree
## The Eisschnepfe hops and flies by its planned clips (locomotion quality
## rule read for a bird): led over flat ground outside a world, its hops show
## only planned clips, their pace matches the gait table and follows its
## size, calm it turns with small hops; by its own mind it hops to a spot,
## turns to a foe with one hop, takes off (its feet leave the ground with the
## takeoff clip), climbs, circles in the glide with banked curves, sinks and
## lands (the height is gone on the land clip's touch pose); in the air its
## facing changes one octant at a time where a clip ends, and it strikes only
## facing its prey; from a distance it flings three shards, and a shard flies
## to its spot and is gone. Headless:
## Godot --headless --path game --script res://tests/test_eisschnepfe_gaits.gd

const PACE_TOLERANCE := 0.12
const SIZES := [1.0,1.25]
const HOPS: Array[String] = [Eisschnepfe.GAIT_HOP]
## The foe stands this far from the bird in the fights (m).
const FOE_BEHIND := 1.6
const FOE_CLOSE := 1.2
const FOE_FAR := 9.0
const FOE_SALVO := 7.5

var failures: Array[String] = []
## Checks made (the full suite reads the summary line, tools/check.py).
var checks := 0
## What must never happen in the air, over the whole run of one bird.
var faults := {}

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

## Steps the bird; notes the clips its walk shows (`seen`), every clip shown
## and state passed (`log`) and what must never happen (`faults`).
func _steps(seconds: float, bird: Eisschnepfe, seen: Dictionary, log: Dictionary = {}) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		var facing_before := bird.facing
		var clip_before := bird.shown_clip()
		var altitude_before := bird.altitude
		await physics_frame
		if not bird.walker.resting(): seen[bird.walker.clip] = true
		log[bird.state] = true
		log["clip:"+bird.shown_clip()] = true
		# In the air the facing turns an octant at most, and only where a clip ends.
		if altitude_before>0.0 and bird.altitude>0.0 and bird.facing!=facing_before:
			if absi(OctantFacing.steps(facing_before,bird.facing))>1: faults["turned more than an octant at once in the air"] = true
			if bird.shown_clip()==clip_before and bird.visual.frame!=0: faults["turned in the middle of %s" % clip_before] = true
		# A blow in the air starts facing its prey.
		if bird.state in ["dive","frostfieder"] and bird.state_time<=1.0/Engine.physics_ticks_per_second and is_instance_valid(bird.player):
			if OctantFacing.from_world(bird.to_player(),bird.facing)!=bird.facing: faults["started %s not facing its prey" % bird.state] = true
		if bird.state=="land":
			var touched := bird.visual.frame>=(bird.data.frame_semantics.land as Array).find(Eisschnepfe.LAND_TOUCH)
			if touched and bird.altitude>0.001: faults["shows the touch pose %.2f m up" % bird.altitude] = true
		if bird.state=="takeoff" and bird.altitude>altitude_before: faults["gains height before the takeoff clip ends"] = true

func _any(seen: Dictionary, prefix: String) -> bool:
	return seen.keys().any(func(clip: String) -> bool: return clip.begins_with(prefix))

func run() -> void:
	for size: float in SIZES:
		var bird := Eisschnepfe.new()
		bird.configure(Entity.create("test@snipe","eisschnepfe",1,"frost","hostile",Eisschnepfe.MAX_HEALTH),null,_ground,7,Vector3.ZERO,size)
		root.add_child(bird)
		var label := "size %.2f" % size
		_check(bird.stride!=null and bird.walker!=null and bird.flight!=null,"%s: its export brings planned hops and a flight table" % label)
		if bird.stride==null or bird.flight==null: break
		var east := GaitMotion.ground_offset("east",0.0,1.0,bird.stride.depth_share).normalized()
		var seen := {}
		bird.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,bird,seen)
		_check(bird.walker.resting() and bird.facing=="east","%s: turns to the east with small hops and rests (%s)" % [label,bird.facing])
		_check(not seen.has("turn_hop") and (seen.has("turn_left") or seen.has("turn_right")),"%s: calm, it turns an octant per hop" % label)
		for gait: String in HOPS:
			bird.walker.lead(east,gait)
			await _steps(1.5,bird,seen)
			_check(bird.walker.looping() and bird.walker.gait==gait,"%s: hops in %s (%s)" % [label,gait,bird.walker.clip])
			var from := bird.global_position
			await _steps(2.4,bird,seen)
			var pace := bird.global_position.distance_to(from)/2.4
			var wanted := bird.stride.speed_of(gait)
			_check(absf(wanted-bird.walker.speed_of(gait)*size)<0.001,"%s: the %s pace follows its size (%.3f m/s)" % [label,gait,wanted])
			_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
			# A curve: the way an octant off its facing turns it in one hop's air.
			var south_east := GaitMotion.ground_offset("south-east",0.0,1.0,bird.stride.depth_share).normalized()
			bird.walker.lead(south_east,gait)
			await _steps(1.5,bird,seen)
			_check(bird.facing=="south-east" and _any(seen,gait+"_right"),"%s: curves an octant in %s (%s)" % [label,gait,bird.facing])
			bird.walker.lead(Vector3.ZERO,"",east)
			await _steps(2.0,bird,seen)
			_check(bird.walker.resting() and bird.facing=="east","%s: stops out of %s and rests" % [label,gait])
			for needed: String in [gait,gait+"_start",gait+"_stop"]:
				_check(seen.has(needed),"%s: showed %s" % [label,needed])
		var unplanned := seen.keys().filter(func(clip: String) -> bool: return not bird.data.travel_m.has(clip))
		_check(unplanned.is_empty(),"%s: only planned clips on the ground (%d seen) %s" % [label,seen.size(),str(unplanned)])
		_check(bird.stride.feet.feet.size()==2,"%s: two feet with their own ground contact" % label)
		# Its own mind, nobody near: a few hops to a spot, then perched with a variant now and then.
		bird.walker.release()
		bird.home = bird.global_position
		bird.set_state("hop")
		bird.hop_to = bird.global_position+east*1.2*size
		var from_hop := bird.global_position
		var log := {}
		await _steps(5.0,bird,seen,log)
		_check((bird.global_position-from_hop).dot(east)>0.7*size and bird.state=="perch","%s: hops to its spot and perches (%.2f m, %s)" % [label,(bird.global_position-from_hop).dot(east),bird.state])
		await _steps(7.0,bird,seen,log)
		_check(Eisschnepfe.PERCH_VARIANTS.any(func(clip: String) -> bool: return log.has("clip:"+clip)),"%s: perched, it shows a variant" % label)
		# A foe behind it: startled, it turns with one hop, takes off, climbs and hunts.
		var foe := CharacterBody3D.new()
		root.add_child(foe)
		bird.set_state("perch")
		bird.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,bird,seen,log)
		bird.walker.release()
		bird.set_state("perch")
		foe.global_position = bird.global_position-east*FOE_BEHIND
		bird.player = foe
		seen.clear()
		log.clear()
		bird._alert()
		await _steps(2.0,bird,seen,log)
		_check(seen.has("turn_hop"),"%s: startled, it turns to its foe with one hop" % label)
		for needed: String in ["alert","takeoff","climb"]:
			_check(log.has(needed),"%s: the alarm went through %s" % [label,needed])
		foe.global_position = bird.global_position+east*FOE_CLOSE
		await _steps(9.0,bird,seen,log)
		_check(log.has("stalk") and log.has("frostfieder"),"%s: it hovers at its foe and beats its wings" % label)
		_check(log.has("clip:hover"),"%s: it stands in the air by its hover" % label)
		# Nobody near: it circles in the glide with banked curves, comes home, sinks and lands.
		bird.player = null
		bird.home = bird.global_position
		log.erase("clip:flap_left")
		log.erase("clip:flap_right")
		bird.set_state("circle")
		await _steps(10.0,bird,seen,log)
		_check(log.has("clip:glide") and (log.has("clip:glide_left") or log.has("clip:glide_right")),"%s: circles in the glide with banked curves" % label)
		_check(absf(bird.altitude-Eisschnepfe.CRUISE_ALTITUDE)<0.01,"%s: circles at cruise height (%.2f m)" % [label,bird.altitude])
		bird.home = bird.global_position
		bird.set_state("home")
		await _steps(5.0,bird,seen,log)
		for needed: String in ["descend","land","perch","clip:sink","clip:land"]:
			_check(log.has(needed),"%s: the way down went through %s" % [label,needed])
		_check(bird.state=="perch" and bird.altitude==0.0,"%s: perched again on the ground (%s, %.2f m)" % [label,bird.state,bird.altitude])
		# A dive from cruise height at a foe it flies up to.
		bird.set_state("takeoff")
		bird.hunting = true
		bird.attacks_left = Eisschnepfe.MAX_ATTACKS
		foe.global_position = bird.global_position+east*FOE_FAR
		bird.player = foe
		await _steps(12.0,bird,seen,log)
		_check(log.has("dive"),"%s: it dives from cruise height" % label)
		# From a distance it flings its shards in a fan, facing its foe.
		var salvos: Array = []
		bird.flung.connect(func(launch: ProjectileLaunch) -> void: salvos.append([launch.from,launch.targets]))
		bird.salvo_cooldown = 0.0
		bird.attacks_left = Eisschnepfe.MAX_ATTACKS
		foe.global_position = bird.global_position+east*FOE_SALVO
		bird.set_state("stalk")
		await _steps(14.0,bird,seen,log)
		_check(log.has("eissplitter") and not salvos.is_empty() and (salvos[0][1] as Array).size()==Eisschnepfe.SALVO_SHARDS,"%s: it flings a salvo of shards (%d)" % [label,salvos.size()])
		if not salvos.is_empty():
			var shard := MobProjectile.made(ProjectileSpec.of(Eisschnepfe.SHARD_SPEC))
			root.add_child(shard)
			var spot: Vector3 = salvos[0][1][0]
			shard.launch(bird,salvos[0][0],spot,Eisschnepfe.SHARD_DAMAGE,[],"eisschnepfe",size)
			await _steps(0.1,bird,seen,log)
			_check(is_instance_valid(shard) and shard.global_position.distance_to(spot)<(salvos[0][0] as Vector3).distance_to(spot),"%s: a shard flies toward its spot" % label)
			await _steps(2.0,bird,seen,log)
			_check(not is_instance_valid(shard),"%s: the shard shatters at its spot and is gone" % label)
		# A blow on the ground: it recoils and takes off.
		bird.player = null
		bird.home = bird.global_position
		bird.set_state("home")
		await _steps(6.0,bird,seen,log)
		bird.player = foe
		bird.take_hit(1.0,bird.global_position+east,"",0.0,foe)
		await _steps(0.1,bird,seen,log)
		_check(bird.state=="recoil" and bird.walker.resting(),"%s: a blow on the ground makes it recoil (%s)" % [label,bird.state])
		log.clear()
		await _steps(1.5,bird,seen,log)
		_check(log.has("takeoff"),"%s: it takes off after the blow" % label)
		_check(faults.is_empty(),"%s: its flight keeps the rule %s" % [label,str(faults.keys())])
		faults.clear()
		bird.queue_free()
		foe.queue_free()
		await physics_frame
	print("EISSCHNEPFE GAITS: %d checks, %d failures" % [checks,failures.size()])
	print("EISSCHNEPFE_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
