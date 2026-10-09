extends SceneTree
## The Slime hops by its gaits (locomotion quality rule for a body without
## feet, user 2026-10-09): led over flat ground outside a world, its base
## never moves while it stands, its paces match the gait table and follow its
## size class, calm it turns with small hops and in a hurry with one high hop,
## it curves and changes its gait by their own clips; by its own mind it
## wanders, turns to its foe and lunges (the lunge as long for every size),
## spits from a distance, shows an idle variant in a pause, flinches on the
## ground only and falls when it dies in the air. Headless:
## Godot --headless --path game --script res://tests/test_slime_gaits.gd

const PACE_TOLERANCE := 0.03
## Whole cycles of both gaits (0.8 s and 0.6 s), so a stepped way measures true.
const PACE_SECONDS := 4.8
## The lunge's way (tools/blender_pixel/characters/slime/gaits.py LUNGE_M).
const LUNGE_M := 1.52
const LUNGE_TOLERANCE := 0.02
## The body may not move this far in a step while its base stands (m).
const SLIDE_EPS := 0.0005
const FAR := Vector3(60.0,0.0,0.0)
## The foe stands at this share of the lunge's range (a large slime's lunge is
## as long as a small one's and does not reach from the far end of its range).
const FOE_SHARE := 0.7

var failures: Array[String] = []
## The farthest the base moved in one step standing on the ground, and the
## clips the walker showed.
var slid := 0.0
var seen := {}
var states := {}
var top_px := 0.0

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func _steps(seconds: float, slime: SlimeMotion) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		var before := slime.global_position
		var stood := slime.height_px<=SlimeMotion.GROUND_PX
		await physics_frame
		if not is_instance_valid(slime): return
		var moved := Vector2(slime.global_position.x-before.x,slime.global_position.z-before.z).length()
		if stood and slime.height_px<=SlimeMotion.GROUND_PX: slid = maxf(slid,moved)
		if not slime.walker.resting(): seen[slime.walker.clip] = true
		states[slime.state] = true
		top_px = maxf(top_px,slime.height_px)

func _any(prefix: String) -> bool:
	return seen.keys().any(func(clip: String) -> bool: return clip.begins_with(prefix))

func _slime(size: String, foe: Node3D) -> SlimeMotion:
	var slime := SlimeMotion.new()
	root.add_child(slime)
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,Entity.create("test@slime","slime",1,"nature","hostile",SlimeBrain.BASE_HEALTH),size,foe,_ground,7)
	return slime

func run() -> void:
	var calm := SlimeMotion.GAIT_CALM
	var chase := SlimeMotion.GAIT_CHASE
	for size: String in SlimeBrain.SIZES:
		var foe := CharacterBody3D.new()
		root.add_child(foe)
		foe.global_position = FAR
		var slime := _slime(size,foe)
		var brain: SlimeBrain = slime.get_node("Brain")
		var scale := float(SlimeBrain.SIZES[size].scale)
		var label := size
		slid = 0.0
		seen = {}
		states = {}
		_check(slime.walker!=null and slime.data.has("travel_m"),"%s: its export brings the gait table" % label)
		# Led, its mind off: the spawn runs out, then it turns to the east with small hops.
		brain.set_physics_process(false)
		await _steps(1.0,slime)
		var east := GaitMotion.ground_offset("east",0.0,1.0,1.0).normalized()
		slime.walker.lead(Vector3.ZERO,"",east)
		await _steps(2.5,slime)
		_check(slime.walker.resting() and slime.facing=="east","%s: turns to the east and rests (%s)" % [label,slime.facing])
		_check(_any("turn_") and not seen.has("turn_hop"),"%s: calm, it turns with small hops" % label)
		for gait: String in [calm,chase]:
			slime.walker.lead(east,gait)
			await _steps(1.2,slime)
			_check(slime.walker.gait==gait and slime.state==SlimeMotion.WALK,"%s: hops in the %s (%s)" % [label,gait,slime.walker.clip])
			var from := slime.global_position
			top_px = 0.0
			await _steps(PACE_SECONDS,slime)
			var pace := slime.global_position.distance_to(from)/PACE_SECONDS
			var wanted := slime.speed_of(gait)
			_check(absf(wanted-slime.walker.speed_of(gait)*scale)<0.001,"%s: the %s pace follows its size (%.3f m/s)" % [label,gait,wanted])
			_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
			_check(is_equal_approx(top_px,float((slime.data.height_px[gait] as Array).max())),"%s: the %s rises %d texels" % [label,gait,int(top_px)])
		# Out of the chain into the calm hop and back, each by its own clip.
		slime.walker.lead(east,calm)
		await _steps(2.5,slime)
		slime.walker.lead(east,chase)
		await _steps(2.0,slime)
		_check(seen.has(chase+"_to_"+calm) and seen.has(calm+"_to_"+chase) and slime.walker.gait==chase,"%s: gait changes by their own clips" % label)
		# A curve: the way an octant off its facing turns it at a takeoff.
		var south_east := GaitMotion.ground_offset("south-east",0.0,1.0,1.0).normalized()
		slime.walker.lead(south_east,calm)
		await _steps(4.0,slime)
		_check(slime.facing=="south-east" and (_any(calm+"_left") or _any(calm+"_right") or _any(chase+"_left") or _any(chase+"_right")),"%s: curves an octant in a hop (%s)" % [label,slime.facing])
		# A reversal setting out in the chain: it stops and turns with the one high hop.
		slime.walker.lead(-east,chase)
		await _steps(4.0,slime)
		_check(slime.facing=="west" and slime.walker.gait==chase and seen.has("turn_hop"),"%s: reverses with the high hop and hops west (%s, %s)" % [label,slime.facing,slime.walker.clip])
		slime.walker.lead(Vector3.ZERO,"")
		await _steps(2.0,slime)
		_check(slime.walker.resting() and slime.state==SlimeMotion.IDLE,"%s: stops and rests (%s)" % [label,slime.state])
		for needed: String in [calm,calm+"_start",calm+"_stop",chase,chase+"_start",chase+"_stop"]:
			_check(seen.has(needed),"%s: showed %s" % [label,needed])
		var unplanned := seen.keys().filter(func(clip: String) -> bool: return not slime.data.travel_m.has(clip))
		_check(unplanned.is_empty(),"%s: only planned clips in its hops (%d seen) %s" % [label,seen.size(),str(unplanned)])
		_check(slid<=SLIDE_EPS,"%s: its base never moves while it stands (%.4f m)" % [label,slid])
		# Its own mind, no foe near: it wanders in the calm hop and pauses with an idle variant.
		slime.walker.release()
		brain.set_physics_process(true)
		brain.home = slime.global_position
		brain.state = SlimeBrain.State.IDLE
		brain.timer = 0.0
		seen = {}
		var from_wander := slime.global_position
		await _steps(3.0,slime)
		_check(seen.has(calm) and not seen.has(chase) and slime.global_position.distance_to(from_wander)>0.3,"%s: wanders in the calm hop (%.2f m)" % [label,slime.global_position.distance_to(from_wander)])
		brain._pause(4.0)
		brain.variant_in = 0.2
		states = {}
		await _steps(2.5,slime)
		_check(SlimeMotion.IDLE_VARIANTS.any(func(clip: String) -> bool: return states.has(clip)),"%s: a pause shows an idle variant (%s)" % [label,str(states.keys())])
		# A fight: the foe stands behind it in the lunge's reach. It turns with the high hop and lunges.
		brain.set_physics_process(false)
		slime.walker.lead(Vector3.ZERO,"",east)
		await _steps(3.0,slime)
		slime.walker.release()
		brain.home = slime.global_position
		foe.global_position = slime.global_position-east*SlimeBrain.ATTACK_RANGE*brain.reach()*FOE_SHARE
		var hits: Array[Node3D] = []
		var spits: Array[Vector3] = []
		slime.contact_hit.connect(func(target: Node3D) -> void: hits.append(target))
		slime.spat.connect(func(from: Vector3, _direction: Vector3) -> void: spits.append(from))
		seen = {}
		states = {}
		slid = 0.0
		brain.cooldown = 0.0
		brain.state = SlimeBrain.State.IDLE
		brain.timer = 5.0
		brain.set_physics_process(true)
		var lunge_from := Vector3.INF
		var lunge_to := Vector3.INF
		var faced := ""
		for i in range(int(4.0*Engine.physics_ticks_per_second)):
			var acting := slime.state in SlimeMotion.LUNGES
			if acting and not lunge_from.is_finite():
				lunge_from = slime.global_position
				faced = slime.facing
			await _steps(1.0/Engine.physics_ticks_per_second,slime)
			if acting and slime.state in SlimeMotion.LUNGES: lunge_to = slime.global_position
			if lunge_from.is_finite() and not slime.state in SlimeMotion.LUNGES: break
		_check(seen.has("turn_hop"),"%s: in a fight it turns to its foe with the high hop" % label)
		_check(lunge_from.is_finite() and faced=="west","%s: it lunges only turned to its foe (%s)" % [label,faced])
		_check(lunge_to.is_finite() and absf(lunge_from.distance_to(lunge_to)-LUNGE_M)<=LUNGE_TOLERANCE,"%s: the lunge is %.2f m for every size (%.3f)" % [label,LUNGE_M,lunge_from.distance_to(lunge_to) if lunge_to.is_finite() else -1.0])
		_check(hits.has(foe),"%s: the lunge touches its foe" % label)
		_check(slid<=SLIDE_EPS,"%s: its base stands through the lunge's crouch and landing (%.4f m)" % [label,slid])
		# From a distance it stops and spits; the lump flies in an arc and is gone.
		brain.set_physics_process(false)
		await _steps(1.5,slime)
		foe.global_position = slime.global_position-east*lerpf(SlimeBrain.SPIT_NEAR,SlimeBrain.SPIT_FAR,0.4)*brain.reach()
		brain.home = slime.global_position
		brain.state = SlimeBrain.State.CHASE
		brain.spit_cooldown = 0.0
		states = {}
		brain.set_physics_process(true)
		var spit_at := Vector3.INF
		for i in range(int(4.0*Engine.physics_ticks_per_second)):
			await _steps(1.0/Engine.physics_ticks_per_second,slime)
			if slime.state==SlimeMotion.SPIT:
				if not spit_at.is_finite(): spit_at = slime.global_position
				_check_quiet(slime.global_position.distance_to(spit_at)<=SLIDE_EPS,"%s: it stands while it spits" % label)
			elif spit_at.is_finite(): break
		_check(GelLump.available() and states.has(SlimeMotion.SPIT) and spits.size()==1,"%s: chasing from a distance it spits once (%d)" % [label,spits.size()])
		brain.set_physics_process(false)
		if not spits.is_empty():
			var lump := GelLump.new()
			lump.tint = slime.element_tint
			root.add_child(lump)
			lump.launch(slime,spits[0],foe.global_position,SlimeBrain.SPIT_DAMAGE,[],"slime",scale)
			var apex := 0.0
			for i in range(int(2.0*Engine.physics_ticks_per_second)):
				await physics_frame
				if not is_instance_valid(lump): break
				apex = maxf(apex,lump.global_position.y)
			_check(apex>spits[0].y+GelLump.ARC*0.5,"%s: the lump is thrown in an arc (%.2f m up)" % [label,apex])
			_check(not is_instance_valid(lump),"%s: the lump bursts at its spot and is gone" % label)
		# A blow: on the ground it flinches and goes on, in the air it hops on.
		foe.global_position = FAR
		slime.pending = ""
		await _steps(1.5,slime)
		slime.walker.lead(east,calm)
		var flinched_in_air := false
		var flinched := false
		for i in range(int(3.0*Engine.physics_ticks_per_second)):
			await _steps(1.0/Engine.physics_ticks_per_second,slime)
			if slime.state!=SlimeMotion.WALK: continue
			if slime.height_px>SlimeMotion.GROUND_PX and not flinched_in_air:
				flinched_in_air = true
				_check(not slime.play_hurt() and slime.state==SlimeMotion.WALK,"%s: a blow in the air does not break its hop" % label)
			elif flinched_in_air and slime.height_px<=SlimeMotion.GROUND_PX and slime._may_cut():
				flinched = slime.play_hurt()
				break
		_check(flinched and slime.state=="hurt" and slime.walker.resting(),"%s: a blow on the ground breaks its hop off (%s)" % [label,slime.state])
		await _steps(0.6,slime)
		_check(slime.state==SlimeMotion.WALK,"%s: it hops on after the flinch (%s)" % [label,slime.state])
		# Killed in the air it falls and then melts.
		var fell := false
		for i in range(int(3.0*Engine.physics_ticks_per_second)):
			await _steps(1.0/Engine.physics_ticks_per_second,slime)
			if slime.state==SlimeMotion.WALK and slime.height_px>SlimeMotion.GROUND_PX:
				slime.kill()
				fell = slime.falling_after_death
				break
		await _steps(1.0,slime)
		_check(fell and slime.state==SlimeMotion.DEATH and slime.height_px<=SlimeMotion.GROUND_PX,"%s: killed in the air it falls, then melts (%s)" % [label,slime.state])
		slime.queue_free()
		foe.queue_free()
		await physics_frame
	print("SLIME_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)

## A check made every step: only its failure is told (once).
func _check_quiet(ok: bool, what: String) -> void:
	if not ok and not failures.has(what):
		failures.append(what)
		print("FAIL "+what)
