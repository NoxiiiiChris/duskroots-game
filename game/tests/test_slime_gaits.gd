extends SceneTree
## The Slime hops by its gaits (locomotion quality rule for a body without
## feet, user 2026-10-09): led over flat ground outside a world, its base
## never moves while it stands, its paces match the gait table and follow its
## size class, calm it turns with small hops and in a hurry with one high hop,
## it curves and changes its gait by their own clips; by its own mind it
## wanders, turns to its foe and lunges (the lunge as long for every size),
## spits from a distance, shows an idle variant in a pause, flinches on the
## ground only and falls when it dies in the air (how it lives by its habitat:
## test_slime_habitat.gd). Headless:
## Godot --headless --path game --script res://tests/test_slime_gaits.gd

const LookWatch := preload("res://tests/look_watch.gd")

const PACE_TOLERANCE := 0.03
## Whole cycles of both gaits (0.8 s and 0.6 s), so a stepped way measures true.
const PACE_SECONDS := 4.8
## The lunge's way of the normal size class (tools/blender_pixel/characters/slime/gaits.py
## LUNGE_M); a class's follows its reach.
const LUNGE_M := 1.52
const LUNGE_TOLERANCE := 0.02
## The body may not move this far in a step while its base stands (m).
const SLIDE_EPS := 0.0005
const FAR := Vector3(60.0,0.0,0.0)
## A camera standing as the game's does (App.CAMERA_OFFSET) and the ticks a
## form's light is given to show (SlimeForm.LIGHT_LOOK_S and the budget).
const GAME_CAMERA_OFFSET := Vector3(22.0,22.0,22.0)
const LIGHT_TICKS := 45
## The foe stands at this share of the lunge's range: only the last leap of
## the lunge reaches it there (the step that ends on the hit window's end).
const FOE_SHARE := 0.95
## The elements whose Slime wears a form with its own frames, and the plain one.
const FORM_ELEMENTS := ["nature","flame","water","frost","earth","star","moon"]
## No element: the plain Slime (every element has its form since 2026-10-09).
const PLAIN_ELEMENT := ""
## How far short of each event of an own clip a step ends before the next
## lands on it (ms): played at the physics rate alone, within TIME_EPS, and
## beyond it but within is_equal_approx's tolerance (creature-architecture.md 9.2.10).
const EVENT_GAPS_MS: Array[float] = [0.0,1e-9,1e-4]
## The rate the events are stepped at: the golden trace's fixed step
## (trace_creatures.gd, --fixed-fps 60).
const EVENT_RATE := 60.0
## Steps a play of an own clip may take before the test gives up on it.
const EVENT_STEPS_MAX := 200
var failures: Array[String] = []
## Checks made (the full suite reads the summary line, tools/check.py).
var checks := 0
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
	checks += 1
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
	var looks := LookWatch.new(self)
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
		var lunge_m := LUNGE_M*brain.reach()
		_check(lunge_to.is_finite() and absf(lunge_from.distance_to(lunge_to)-lunge_m)<=LUNGE_TOLERANCE,"%s: the lunge follows its reach, %.2f m (%.3f)" % [label,lunge_m,lunge_from.distance_to(lunge_to) if lunge_to.is_finite() else -1.0])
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
		_check(ProjectileSpec.of(MobDirector.SPIT_SPEC).available() and states.has(SlimeMotion.SPIT) and spits.size()==1,"%s: chasing from a distance it spits once (%d)" % [label,spits.size()])
		brain.set_physics_process(false)
		if not spits.is_empty():
			var lump := MobProjectile.made(ProjectileSpec.of(MobDirector.SPIT_SPEC),0,"",slime.element_tint)
			root.add_child(lump)
			lump.launch(slime,spits[0],foe.global_position,SlimeBrain.SPIT_DAMAGE,[],"slime",scale)
			var apex := 0.0
			for i in range(int(2.0*Engine.physics_ticks_per_second)):
				await physics_frame
				if not is_instance_valid(lump): break
				apex = maxf(apex,lump.global_position.y)
			_check(apex>spits[0].y+ProjectileSpec.of(MobDirector.SPIT_SPEC).arc*0.5,"%s: the lump is thrown in an arc (%.2f m up)" % [label,apex])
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
	await _forms()
	await _events_once()
	await _fails_closed()
	_sounds()
	_check(looks.missing.is_empty(),"every look the Slimes and their lumps showed is in the catalogue of generated looks (%s)" % looks.named())
	print("SLIME GAITS: %d checks, %d failures" % [checks,failures.size()])
	print("SLIME_GAITS %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)

## Every event of its own clips (the lunges, the spit) fires once a play,
## also where a tick's float sum ends just short of it and the next tick's
## step lands on it exactly (creature-architecture.md 9.2.10); at the
## trace's rate on the tick that reaches it, and one at the play's start
## with its first step. A flame Slime's landing, the marker its embers come
## with (MobDirector), comes once a lunge. Stepped by hand, its mind and its
## own tick off.
func _events_once() -> void:
	var foe := CharacterBody3D.new()
	root.add_child(foe)
	foe.global_position = FAR
	var slime := SlimeMotion.new()
	root.add_child(slime)
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,Entity.create("test@embers","slime",1,"flame","hostile",SlimeBrain.BASE_HEALTH),"normal",foe,_ground,7)
	brain.set_physics_process(false)
	slime.set_physics_process(false)
	var fired := {}
	slime.marker_reached.connect(func(label: String) -> void: fired[label] = int(fired.get(label,0))+1)
	var library: Dictionary = slime.data
	# A copy whose first lunge has events at its start (none of the exports has one).
	var at_start: Dictionary = library.duplicate(true)
	(at_start.events[SlimeMotion.LUNGES[0]] as Dictionary).merge({"at_start":0.0,"near_start":SlimeMotion.TIME_EPS*0.5})
	var plays: Array[Dictionary] = []
	for clip: String in SlimeMotion.LUNGES+[SlimeMotion.SPIT]:
		for gap: float in EVENT_GAPS_MS: plays.append({"data":library,"clip":clip,"gap":gap,"what":"gap %s ms" % str(gap)})
	plays.append({"data":at_start,"clip":SlimeMotion.LUNGES[0],"gap":0.0,"what":"events at its start"})
	var tick := 1.0/EVENT_RATE
	for play: Dictionary in plays:
		slime.data = play.data
		var clip: String = play.clip
		var gap: float = play.gap
		var events: Dictionary = slime.data.events[clip]
		var moments: Array[float] = []
		for moment: Variant in events.values(): moments.append(float(moment))
		moments.sort()
		fired.clear()
		var fired_on := {}
		slime.aim = Vector3.LEFT
		slime.begin(clip)
		var steps := 0
		while slime.state==clip and steps<EVENT_STEPS_MAX:
			steps += 1
			var step := tick
			if gap>0.0:
				for moment: float in moments:
					if moment-gap-slime.time_ms>SlimeMotion.TIME_EPS:
						step = minf(step,(moment-gap-slime.time_ms)/1000.0)
						break
			slime.advance(step)
			for label: String in fired:
				if not fired_on.has(label): fired_on[label] = steps
		var counts := events.keys().map(func(key: String) -> int: return int(fired.get(key,0)))
		_check(slime.state!=clip and counts.all(func(count: int) -> bool: return count==1),"events: %s fires each of its events once a play (%s) %s" % [clip,play.what,str(fired)])
		if is_same(slime.data,library) and gap==0.0:
			var late := events.keys().filter(func(key: String) -> bool: return key!="anticipation" and int(fired_on.get(key,-1))!=ceili((float(events[key])-SlimeMotion.TIME_EPS)*EVENT_RATE/1000.0))
			_check(late.is_empty(),"events: %s fires each event on the tick that reaches it (%d Hz) %s" % [clip,int(EVENT_RATE),str(fired_on)])
		if is_same(slime.data,library) and clip in SlimeMotion.LUNGES:
			_check(brain.leaves_embers() and int(fired.get(MobDirector.SLIME_LANDING,0))==1,"events: a flame Slime's %s leaves one ember marker a landing (%s)" % [clip,play.what])
	slime.data = library
	slime.queue_free()
	foe.queue_free()
	await physics_frame

## A Slime whose look cannot be had (its library failed) is an inert body
## and its brain does not start it: no contact, no spawn, no tick (its
## spawner frees it; fails closed, creature-architecture.md 9.3).
func _fails_closed() -> void:
	var held: Variant = Creature._libraries.get(SlimeMotion.DATA_ROOT)
	Creature._libraries[SlimeMotion.DATA_ROOT] = {"data":{},"frames":null,"errors":PackedStringArray(["test: a library that failed"])}
	var foe := CharacterBody3D.new()
	root.add_child(foe)
	var slime := SlimeMotion.new()
	root.add_child(slime)
	var brain := SlimeBrain.new()
	slime.add_child(brain)
	var started := brain.configure(slime,Entity.create("test@inert","slime",1,"frost","hostile",SlimeBrain.BASE_HEALTH),"normal",foe,_ground,7)
	_check(not started and not slime.dressed() and slime.creature_look==null and slime.contact==null and not slime.is_physics_processing()
		and not brain.is_physics_processing() and not slime.visual.visible and slime.visual.get_parent()==slime,"a Slime whose library cannot be shown is inert, shows nothing and is not started")
	if held!=null: Creature._libraries[SlimeMotion.DATA_ROOT] = held
	else: Creature._libraries.erase(SlimeMotion.DATA_ROOT)
	slime.queue_free()
	foe.queue_free()
	await physics_frame

## A Slime wears the form of its element: its own frames with every clip of
## the plain Slime and the same gait table, a glow, a ring of light, a real
## light; an element without a form is the plain Slime. The element effects.
func _forms() -> void:
	var foe := CharacterBody3D.new()
	root.add_child(foe)
	foe.global_position = FAR
	var plain := _slime("normal",foe)
	plain.set_element(PLAIN_ELEMENT)
	plain.set_element("flame")
	await physics_frame
	var lit := plain.form.light
	_check(lit!=null and plain.eye_material.next_pass!=null and float(plain.eye_material.get_shader_parameter("glow_lo"))<SlimeForm.NO_GLOW.x,"forms: the magma form brings its light, its ring and its glow band")
	# Its light shows under a camera standing as the game's does, far off its
	# picture, and goes dark once the point it looks at is beyond the sight
	# (regression, user 2026-10-26: measured from the camera itself, about
	# 38 m off, it never showed); it goes through the effect lights' budget.
	var view := Camera3D.new()
	root.add_child(view)
	view.global_position = plain.global_position+GAME_CAMERA_OFFSET
	view.look_at(plain.global_position,Vector3.UP)
	view.make_current()
	for i in range(LIGHT_TICKS): await physics_frame
	_check(is_instance_valid(lit) and lit.visible and EffectLights.shown()>=1,"forms: its light shows under the game's camera (%.1f m from the camera, %.1f m from what it looks at)" % [view.global_position.distance_to(plain.global_position),CreatureLook.from_view(view,plain.global_position)])
	view.global_position += Vector3(SlimeForm.LIGHT_SIGHT*2.0,0.0,0.0)
	for i in range(LIGHT_TICKS): await physics_frame
	_check(is_instance_valid(lit) and not lit.visible,"forms: and goes dark when the camera looks far off it")
	view.queue_free()
	plain.set_element(PLAIN_ELEMENT)
	await physics_frame
	_check(plain.form.id().is_empty() and plain.form.light==null and not is_instance_valid(lit) and plain.eye_material.next_pass==null
		and is_equal_approx(float(plain.eye_material.get_shader_parameter("glow_lo")),SlimeForm.NO_GLOW.x),"forms: an element without a form is the plain Slime, also dressed anew")
	# Both shaders compile (a headless run checks the shader language) and bring what a form sets.
	var ramp_uniforms := CreatureLookProfile.RAMP_SHADER.get_shader_uniform_list().map(func(uniform: Dictionary) -> String: return str(uniform.name))
	var halo_uniforms := CreatureLookProfile.HALO_SHADER.get_shader_uniform_list().map(func(uniform: Dictionary) -> String: return str(uniform.name))
	_check(["glow_lo","glow_hi","glow_colour","glow_ember","glow_flow","frame_canvas"].all(func(name: String) -> bool: return ramp_uniforms.has(name)),"forms: the ramp shader compiles with its glow band")
	_check(["halo_source","band_lo","band_hi","halo_radius","halo_strength"].all(func(name: String) -> bool: return halo_uniforms.has(name)),"forms: the halo shader compiles with its sources")
	var table: Dictionary = plain.data.get("forms",{})
	_check(table.size()>=FORM_ELEMENTS.size(),"forms: the plain Slime's export brings the table of forms (%d)" % table.size())
	var formless: Array = (Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS).filter(func(any: String) -> bool: return SlimeForm.row(plain.data,any).is_empty())
	_check(formless.is_empty(),"forms: every element has its form %s" % str(formless))
	for form_id: String in table:
		var element := str(table[form_id].element)
		var slime := _slime("normal",foe)
		var brain: SlimeBrain = slime.get_node("Brain")
		brain.entity.primary_element = element
		slime.set_element(element)
		var spec: Dictionary = slime.form.spec
		var own := element in FORM_ELEMENTS
		_check(slime.form.id()==form_id,"forms: %s wears the %s (%s)" % [element,form_id,slime.form.id()])
		_check((str(slime.data.get("variant",""))==form_id)==own,"forms: %s shows %s frames" % [element,"its own" if own else "the plain"])
		var missing: Array = plain.data.timing_ms.keys().filter(func(clip: String) -> bool: return slime.data.timing_ms.get(clip)!=plain.data.timing_ms[clip])
		var same := ["runtime","travel_m","travel_side_m","height_px","events"].all(func(key: String) -> bool: return slime.data.get(key)==plain.data.get(key))
		_check(missing.is_empty() and same,"forms: %s has every clip, way, height and event of the plain Slime %s" % [element,str(missing)])
		_check((slime.form.light!=null)==spec.has("light") and (slime.eye_material.next_pass!=null)==spec.has("halo"),"forms: %s has its light and its ring of light" % element)
		_check(is_equal_approx(slime.body_radius,SlimeMotion.BODY_RADIUS*float(spec.get("radius",1.0))),"forms: %s has its body's width" % element)
		# Led through a hop and a turn in its own frames.
		brain.set_physics_process(false)
		await _steps(1.0,slime)
		slime.walker.lead(GaitMotion.ground_offset("east",0.0,1.0,1.0).normalized(),SlimeMotion.GAIT_CHASE)
		slid = 0.0
		await _steps(3.0,slime)
		_check(slime.walker.gait==SlimeMotion.GAIT_CHASE and slime.visual.sprite_frames.has_animation(slime.visual.animation) and slid<=SLIDE_EPS,"forms: %s hops in its frames (%s)" % [element,slime.visual.animation])
		slime.queue_free()
	# The element effects (test values).
	var frost := _slime("normal",foe)
	var frost_brain: SlimeBrain = frost.get_node("Brain")
	frost_brain.entity.primary_element = "frost"
	_check(frost_brain.touch_effects().size()==1 and str(frost_brain.touch_effects()[0].id)=="chilled" and not frost_brain.leaves_embers(),"forms: a frost slime's touch chills")
	var flame := _slime("normal",foe)
	var flame_brain: SlimeBrain = flame.get_node("Brain")
	flame_brain.entity.primary_element = "flame"
	_check(flame_brain.leaves_embers() and flame_brain.touch_effects().is_empty(),"forms: a flame slime's lunge leaves embers")
	var water := _slime("normal",foe)
	var water_brain: SlimeBrain = water.get_node("Brain")
	water_brain.entity.primary_element = "water"
	water.set_element("water")
	water_brain.set_physics_process(false)
	await _steps(1.0,water)
	water_brain.set_physics_process(true)
	var ducked := 0
	var struck := 0
	var cut_short := 0
	for i in range(40):
		await _steps(1.4,water)
		if water_brain.state==SlimeBrain.State.DEAD: break
		water_brain.entity.health = water_brain.entity.health_max
		var dealt := water_brain.take_hit(1.0,water.global_position+Vector3.RIGHT,"",0.0,foe)
		if dealt>0.0: struck += 1
		elif water.state==SlimeMotion.DUCK:
			ducked += 1
			# The mind is on the chase by now: the duck still runs on.
			await _steps(0.4,water)
			if water.state!=SlimeMotion.DUCK: cut_short += 1
	_check(ducked>0 and struck>ducked,"forms: the puddle form ducks under some of the player's blows (%d of %d)" % [ducked,ducked+struck])
	_check(cut_short==0,"forms: a duck runs through although the slime gives chase (%d cut short)" % cut_short)
	for node: Node in [plain,frost,flame,water,foe]: node.queue_free()
	await physics_frame

## Every sound the Slime, its forms and its lump name is in the catalogue (an
## unknown id would only warn once and stay silent in the game).
func _sounds() -> void:
	var catalogue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio/sfx_catalogue.json"))
	var ids: Array = [SlimeMotion.SOUND_HOP,SlimeMotion.SOUND_LAND,SlimeMotion.SOUND_HURT,SlimeMotion.SOUND_DEATH,SlimeMotion.SOUND_DUCK,ProjectileSpec.of(MobDirector.SPIT_SPEC).break_sound]
	for clip: String in SlimeMotion.POSE_SOUNDS: ids.append_array((SlimeMotion.POSE_SOUNDS[clip] as Dictionary).values())
	ids.append_array(SlimeForm.LAND_SOUNDS.values())
	var unknown := ids.filter(func(id: StringName) -> bool: return not catalogue.has(str(id)))
	_check(unknown.is_empty(),"sounds: all %d ids are in the catalogue %s" % [ids.size(),str(unknown)])
	var library: Dictionary = Creature.library_of(SlimeMotion.DATA_ROOT).data
	var off: Array = []
	for clip: String in SlimeMotion.POSE_SOUNDS:
		for pose: int in SlimeMotion.POSE_SOUNDS[clip]:
			if not library.timing_ms.has(clip) or pose>=(library.timing_ms[clip] as Array).size(): off.append("%s/%d" % [clip,pose])
	_check(off.is_empty(),"sounds: every pose sound names a pose of its clip %s" % str(off))

## A check made every step: only its failure is told (once).
func _check_quiet(ok: bool, what: String) -> void:
	if not ok and not failures.has(what):
		failures.append(what)
		print("FAIL "+what)
