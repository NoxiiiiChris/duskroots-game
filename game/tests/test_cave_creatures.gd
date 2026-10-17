extends SceneTree
## The cave creatures in the game (Erzknacker, Hohlspinne, Glimmfalter; user
## 2026-10-09/10): led over flat ground outside a world, the two walkers show
## only planned clips at the paces of their gait tables; by their own minds
## the Erzknacker feeds, stays neutral, threatens, strikes, rams, slams and
## pulls its head in; the Hohlspinne comes down its thread, leaps from its
## wall, bites, throws its lump, keeps out of the light and flinches from a
## flash; the Glimmfalter swarm rests, wanders, scatters and gathers, and a
## struck moth falls. The key ramps swap. Every creature's body enters the
## world at its place (ActorContact.placed_late stays empty). Headless:
## Godot --headless --path game --script res://tests/test_cave_creatures.gd

const LookWatch := preload("res://tests/look_watch.gd")

const PACE_TOLERANCE := 0.12
const SIZES := [1.0,1.25]
## Where the Hohlspinne hangs that is struck as it comes down (m).
const HANGING_AT := Vector3(20.0,0.0,20.0)
## Where the Hohlspinne lurks on its wall (m).
const LURKER_AT := Vector3(40.0,0.0,0.0)

var failures: Array[String] = []
## Checks made (the full suite reads the summary line).
var checks := 0
var flung: Array = []
var lumps: Array = []
var fallen: Array = []

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

## Steps the physics for `seconds`; notes the walk clips, own clips and states of `mob`.
func _steps(seconds: float, mob: FragmentMob, seen: Dictionary = {}, states: Dictionary = {}, shown: Dictionary = {}) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)):
		await physics_frame
		if not is_instance_valid(mob): return
		if mob.walker!=null and not mob.walker.resting(): seen[mob.walker.clip] = true
		states[mob.state] = true
		shown[mob.shown_clip()] = true

func _any(seen: Dictionary, prefix: String) -> bool:
	return seen.keys().any(func(clip: String) -> bool: return clip.begins_with(prefix))

## The world direction a creature facing east walks along.
func _east() -> Vector3:
	return CardinalFacing.screen_to_world(OctantFacing.screen_vector("east")).normalized()

func _foe(at: Vector3) -> CharacterBody3D:
	var foe := CharacterBody3D.new()
	root.add_child(foe)
	foe.global_position = at
	return foe

## A walker led east in each of its gaits: the pace of the table times its size, planned clips only.
func _paces(mob: FragmentMob, gaits: Array, feet: int, label: String) -> void:
	_check(mob.stride!=null and mob.walker!=null,"%s: its export brings planned gaits" % label)
	if mob.stride==null: return
	var east := GaitMotion.ground_offset("east",0.0,1.0,mob.stride.depth_share).normalized()
	var seen := {}
	mob.walker.lead(Vector3.ZERO,"",east)
	await _steps(3.0,mob,seen)
	_check(mob.walker.resting() and mob.facing=="east","%s: turns to the east in steps and rests (%s)" % [label,mob.facing])
	for gait: String in gaits:
		mob.walker.lead(east,gait)
		await _steps(2.0,mob,seen)
		_check(mob.walker.looping() and mob.walker.gait==gait,"%s: walks in the %s (%s)" % [label,gait,mob.walker.clip])
		var from := mob.global_position
		await _steps(3.0,mob,seen)
		var pace := mob.global_position.distance_to(from)/3.0
		var wanted := mob.stride.speed_of(gait)
		_check(absf(pace-wanted)<=wanted*PACE_TOLERANCE,"%s: %s pace %.3f m/s (table %.3f)" % [label,gait,pace,wanted])
	mob.walker.lead(-east,str(gaits[1]))
	await _steps(4.0,mob,seen)
	_check(mob.facing=="west" and _any(seen,"turn_fast"),"%s: a reversal in a hurry turns in quick steps (%s)" % [label,mob.facing])
	mob.walker.lead(Vector3.ZERO,"")
	await _steps(2.5,mob,seen)
	_check(mob.walker.resting(),"%s: stops and rests" % label)
	var unplanned := seen.keys().filter(func(clip: String) -> bool: return not mob.data.travel_m.has(clip))
	_check(unplanned.is_empty(),"%s: only planned clips in its walk (%d seen) %s" % [label,seen.size(),str(unplanned)])
	_check(mob.stride.feet.feet.size()==feet,"%s: %d feet with their own ground contact" % [label,feet])
	mob.walker.release()

func _beetle(size: float, ore: String) -> Erzknacker:
	var beetle := Erzknacker.new()
	beetle.ore = ore
	beetle.configure(Entity.create("test@knacker","erzknacker",1,Erzknacker.ELEMENT,"wild",Erzknacker.MAX_HEALTH),null,_ground,7,Vector3.ZERO,size)
	root.add_child(beetle)
	return beetle

func _spider(size: float, lurk: String, element: String = "moon") -> Hohlspinne:
	var spider := Hohlspinne.new()
	spider.lurk = lurk
	spider.configure(Entity.create("test@spinne","hohlspinne",1,element,"hostile",Hohlspinne.MAX_HEALTH),null,_ground,11,Vector3.ZERO,size)
	return spider

func _erzknacker() -> void:
	for size: float in SIZES:
		var walker := _beetle(size,CaveFinds.COPPER)
		await _paces(walker,[Erzknacker.GAIT_WALK,Erzknacker.GAIT_CHARGE],6,"Erzknacker %.2f" % size)
		walker.queue_free()
		await physics_frame
	var east := _east()
	var beetle := _beetle(1.0,CaveFinds.SILVER)
	beetle.flung.connect(func(launch: ProjectileLaunch) -> void: flung.append(launch.targets))
	_check(int(beetle.crack_material.get_shader_parameter("swap_count"))==KeyRamp.ramp(Erzknacker.KIND).size() and KeyRamp.ramp(Erzknacker.KIND).size()>0,
		"Erzknacker: its ore wears the vein's variant (%s tones)" % str(beetle.crack_material.get_shader_parameter("swap_count")))
	var plain := _beetle(1.0,"")
	_check(int(plain.crack_material.get_shader_parameter("swap_count"))==0,"Erzknacker: without a known ore the ramp stays as rendered")
	plain.queue_free()
	# Calm: at its vein it turns to it and feeds; a player who only stands near is nothing to it.
	beetle.home = beetle.global_position
	beetle.vein = "vein"
	beetle.vein_at = beetle.global_position+east*1.2
	var foe := _foe(beetle.global_position+Vector3(0.0,0.0,1.6))
	beetle.player = foe
	beetle.set_state("feed")
	var states := {}
	var shown := {}
	await _steps(6.0,beetle,{},states,shown)
	_check(shown.has("feed") and beetle.facing=="east","Erzknacker: it turns to its vein and feeds (%s)" % beetle.facing)
	_check(not beetle.angered and not states.has("fight") and not states.has("threaten"),"Erzknacker: neutral while the player only stands near")
	# Mining far from its vein leaves it calm; at its vein it threatens, then fights.
	beetle.disturb(beetle.vein_at+east*20.0)
	_check(not beetle.angered and beetle.state!="threaten","Erzknacker: mining far from its vein does not anger it")
	beetle.disturb(beetle.vein_at)
	states.clear()
	shown.clear()
	var seen := {}
	await _steps(9.0,beetle,seen,states,shown)
	_check(states.has("threaten") and shown.has("threaten") and states.has("fight"),"Erzknacker: its vein mined, it threatens and fights")
	_check(states.has("slam") and not flung.is_empty() and (flung[0] as Array).size()==Erzknacker.SPLINTERS,"Erzknacker: the ground slam throws %d splinters" % Erzknacker.SPLINTERS)
	foe.global_position = beetle.global_position+CardinalFacing.screen_to_world(OctantFacing.screen_vector(beetle.facing)).normalized()*0.9
	beetle.slam_cooldown = 60.0
	beetle.ram_cooldown = 60.0
	states.clear()
	shown.clear()
	await _steps(6.0,beetle,seen,states,shown)
	_check(states.has("strike") and shown.has("strike"),"Erzknacker: it strikes with its mandibles at a player in reach")
	# The ram: windup, the charge, and its own end on the player.
	foe.global_position = beetle.global_position+east*6.0
	beetle.ram_cooldown = 0.0
	beetle.strike_cooldown = 60.0
	states.clear()
	seen.clear()
	await _steps(9.0,beetle,seen,states,shown)
	_check(states.has("windup") and states.has("ram") and seen.has(Erzknacker.GAIT_CHARGE),"Erzknacker: the ram runs through the windup into the charge")
	_check(states.has("ram_hit") and _any(seen,Erzknacker.HIT_CLIP_PREFIX),"Erzknacker: the charge ends in its hit on the player %s" % str(seen.keys()))
	_check(beetle.state!="ram_hit" and beetle.walker.exit_by.is_empty(),"Erzknacker: the hit taken, none is left asked of its walk (%s)" % beetle.state)
	# A miss: the player steps aside and the charge runs out by its stop.
	foe.global_position = beetle.global_position+CardinalFacing.screen_to_world(OctantFacing.screen_vector(beetle.facing)).normalized()*5.0
	beetle.ram_cooldown = 0.0
	states.clear()
	seen.clear()
	await _steps(2.2,beetle,seen,states,shown)
	foe.global_position += Vector3(0.0,0.0,30.0)
	await _steps(7.0,beetle,seen,states,shown)
	_check(states.has("ram_out") and _any(seen,"charge_stop"),"Erzknacker: a missed charge runs out by its stop clip %s" % str(states.keys()))
	var unplanned := seen.keys().filter(func(clip: String) -> bool: return not beetle.data.travel_m.has(clip))
	_check(unplanned.is_empty(),"Erzknacker: only planned clips in its fight's walk %s" % str(unplanned))
	# The shell: its head pulled in, a blow deals a quarter.
	beetle.set_state("shell_in")
	await _steps(0.6,beetle)
	var before := beetle.entity.health
	beetle.take_hit(20.0,foe.global_position,"",0.0,foe)
	_check(beetle.state=="shell_hold" and absf((before-beetle.entity.health)-20.0*Erzknacker.SHELLED_FACTOR)<0.01,"Erzknacker: in its shell a blow deals %.2f of its damage" % Erzknacker.SHELLED_FACTOR)
	await _steps(3.0,beetle)
	_check(beetle.state=="fight","Erzknacker: it comes out of its shell and fights on (%s)" % beetle.state)
	for phase: String in Erzknacker.SHELL_STATES:
		beetle.set_state(phase)
		var health := beetle.entity.health
		beetle.take_hit(4.0,foe.global_position,"",0.0,foe)
		_check(beetle.state==phase and is_equal_approx(health-beetle.entity.health,4.0*Erzknacker.SHELLED_FACTOR),"Erzknacker: a quarter of the damage in %s, and it stays in it" % phase)
	beetle.set_state("fight")
	# The sparks' moments as it feeds: both of the loop's times in each cycle.
	beetle.angered = false
	beetle.home = beetle.global_position
	beetle.vein_at = beetle.global_position+east*1.2
	beetle.set_state("feed")
	var sparks := 0
	var feeding := 0.0
	for i in range(int(8.0*Engine.physics_ticks_per_second)):
		await physics_frame
		if beetle.shown_clip()!="feed": continue
		feeding += 1.0/Engine.physics_ticks_per_second
		if beetle._loop_event("spark_ms"): sparks += 1
	var cycle := float(FragmentMob._library(Erzknacker.DATA_ROOT).cycle_seconds.feed)
	var per_cycle: int = (beetle.data.events.feed.spark_ms as Array).size()
	_check(feeding>cycle and absf(float(sparks)-feeding/cycle*float(per_cycle))<=float(per_cycle),"Erzknacker: sparks fly %d times a feeding cycle (%d in %.1f s)" % [per_cycle,sparks,feeding])
	beetle.angered = true
	beetle.set_state("fight")
	# Left alone it calms.
	foe.global_position = beetle.global_position+east*40.0
	await _steps(Erzknacker.CALM_DOWN+2.0,beetle)
	_check(not beetle.angered and beetle.state in ["feed","rest","stroll"],"Erzknacker: left alone it calms (%s)" % beetle.state)
	var gains := FragmentSpawner.drops(Erzknacker.KIND,99,1.0,CaveFinds.SILVER)
	_check(gains.size()==1 and int(gains.get(CaveFinds.SILVER,0))>=2 and int(gains[CaveFinds.SILVER])<=5,"Erzknacker: it leaves 2 to 5 of its ore %s" % str(gains))
	beetle.queue_free()
	foe.queue_free()
	await physics_frame

func _hohlspinne() -> void:
	for size: float in SIZES:
		var walker := _spider(size,"")
		root.add_child(walker)
		await _paces(walker,[Hohlspinne.GAIT_CREEP,Hohlspinne.GAIT_SCUTTLE],8,"Hohlspinne %.2f" % size)
		walker.queue_free()
		await physics_frame
	var east := _east()
	# On its thread: unseen above, it comes down when the player is near, lands and hunts.
	var spider := _spider(1.0,Hohlspinne.LURK_THREAD)
	root.add_child(spider)
	spider.flung.connect(func(launch: ProjectileLaunch) -> void: lumps.append(launch.targets[0]))
	_check(int(spider.crack_material.get_shader_parameter("swap_count"))==KeyRamp.ramp(Hohlspinne.KIND).size() and KeyRamp.ramp(Hohlspinne.KIND).size()>0,
		"Hohlspinne: its mark wears the rift's element")
	var foe := _foe(spider.global_position+east*12.0)
	spider.player = foe
	await _steps(1.0,spider)
	_check(spider.state=="lurk_thread" and not spider.visual.visible and not spider.grounded() and spider.altitude>=Hohlspinne.HANG_HEIGHT,
		"Hohlspinne: it lurks unseen above the picture, out of reach")
	foe.global_position = spider.global_position+east*2.5
	var states := {}
	var threads := {}
	var seen := {}
	for i in range(int(4.0*Engine.physics_ticks_per_second)):
		await physics_frame
		states[spider.state] = true
		if not spider.walker.resting(): seen[spider.walker.clip] = true
		if spider.thread.visible: threads[spider.state] = true
	_check(states.has("descend") and states.has("land") and states.has("hunt") and spider.altitude<=0.0 and spider.visual.visible,
		"Hohlspinne: it comes down, lands and hunts %s" % str(states.keys()))
	_check(threads.has("descend") and not spider.thread.visible,"Hohlspinne: the thread shows while it hangs and is gone on the ground")
	_check(_any(seen,Hohlspinne.GAIT_SCUTTLE) and spider.global_position.distance_to(foe.global_position)<1.5,"Hohlspinne: landed, it scuttles up to the player (%.2f m)" % spider.global_position.distance_to(foe.global_position))
	# The hunt: it scuttles up and bites standing.
	states.clear()
	spider.web_cooldown = 60.0
	await _steps(6.0,spider,seen,states)
	_check(states.has("bite") and spider.walker.resting(),"Hohlspinne: it bites standing %s" % str(states.keys()))
	# The web lump at a player out of reach.
	foe.global_position = spider.global_position+east*5.0
	spider.web_cooldown = 0.0
	var aimed := foe.global_position
	states.clear()
	await _steps(2.5,spider,seen,states)
	_check(states.has("web") and lumps.size()==1 and (lumps[0] as Vector3).distance_to(aimed)<0.5,"Hohlspinne: it throws its lump at where the player stood %s" % str(lumps))
	var effects := StatusEffects.new()
	var caught: Dictionary = ProjectileSpec.of(Hohlspinne.LUMP_SPEC).status[0]
	_check(effects.apply(str(caught.id),float(caught.duration),float(caught.magnitude)) and is_equal_approx(effects.speed_scale(),1.0-float(caught.magnitude)),
		"Hohlspinne: caught in the lump the player is %.0f %% slower (scale %.2f)" % [float(caught.magnitude)*100.0,effects.speed_scale()])
	for step in range(int(float(caught.duration)*10.0)+1): effects.tick(0.1)
	_check(not effects.has(str(caught.id)) and is_equal_approx(effects.speed_scale(),1.0),"Hohlspinne: the web lets go after %.0f s" % float(caught.duration))
	# Light: a player in a light island is not bitten, and it never steps in.
	var edge := spider.global_position.dot(east)+3.0
	spider.avoid = func(point: Vector3) -> bool: return point.dot(east)>=edge
	foe.global_position = spider.global_position+east*4.0
	spider.web_cooldown = 60.0
	spider.bite_cooldown = 0.0
	spider.set_state("hunt")
	states.clear()
	var deepest := -INF
	for i in range(int(6.0*Engine.physics_ticks_per_second)):
		await physics_frame
		states[spider.state] = true
		deepest = maxf(deepest,spider.global_position.dot(east))
	_check(not states.has("bite") and deepest<edge,"Hohlspinne: it keeps out of the light and off a player who stands in it (%.2f < %.2f)" % [deepest,edge])
	_check(foe.global_position.distance_to(spider.global_position)>=Hohlspinne.LIGHT_KEEP*0.9,"Hohlspinne: it backs away from the light (%.2f m)" % foe.global_position.distance_to(spider.global_position))
	# The flash of a blow: it flinches and backs away, then hunts on.
	spider.avoid = Callable()
	var from := spider.global_position
	var flash_at := spider.global_position+east*2.0
	spider.set_state("hunt")
	spider.flash(flash_at)
	states.clear()
	await _steps(1.0+Hohlspinne.BACK_OFF_SECONDS,spider,seen,states)
	_check(states.has("flinch") and states.has("back_off") and (spider.global_position-from).dot(-east)>0.5,"Hohlspinne: it flinches from a blow's flash and backs away (%.2f m)" % (spider.global_position-from).dot(-east))
	await _steps(2.0,spider,seen,states)
	_check(states.has("hunt"),"Hohlspinne: after the flinch it hunts on")
	# Beyond its leash it creeps home and rests; a player on another level is lost too.
	spider.home = spider.global_position-east*1.5
	foe.global_position = spider.global_position+east*(Hohlspinne.LEASH_RADIUS+2.0)
	spider.set_state("hunt")
	states.clear()
	await _steps(9.0,spider,seen,states)
	_check(states.has("home") and spider.state=="rest" and spider.global_position.distance_to(spider.home)<=Hohlspinne.HOME_RADIUS+0.3,
		"Hohlspinne: beyond its leash it goes home and rests (%s, %.2f m)" % [spider.state,spider.global_position.distance_to(spider.home)])
	foe.global_position = spider.global_position+east*3.0+Vector3.UP*(MobFooting.CLIMB+1.0)
	spider.set_state("hunt")
	states.clear()
	await _steps(Hohlspinne.LOST_SECONDS+1.0,spider,seen,states)
	_check(states.has("home") and not states.has("bite"),"Hohlspinne: a player on another level is given up %s" % str(states.keys()))
	var unplanned := seen.keys().filter(func(clip: String) -> bool: return not spider.data.travel_m.has(clip))
	_check(unplanned.is_empty(),"Hohlspinne: only planned clips in its hunt's walk %s" % str(unplanned))
	spider.queue_free()
	# A blow as it comes down hurts it but does not leave it hanging.
	var hanging := _spider(1.0,Hohlspinne.LURK_THREAD)
	hanging.home = HANGING_AT
	hanging.position = HANGING_AT
	root.add_child(hanging)
	foe.global_position = hanging.global_position+east*2.5
	hanging.player = foe
	var struck := false
	for i in range(int(4.0*Engine.physics_ticks_per_second)):
		await physics_frame
		if not struck and hanging.state=="descend" and hanging.altitude<FragmentMob.FLIGHT_CLEARANCE:
			struck = true
			var health := hanging.entity.health
			hanging.take_hit(5.0,foe.global_position,"",0.0,foe)
			_check(hanging.state=="descend" and hanging.entity.health<health,"Hohlspinne: struck on its thread it is hurt and comes on down")
	_check(struck and hanging.altitude<=0.0 and hanging.state in ["hunt","bite","web"],"Hohlspinne: it stands on the ground after that (%s, %.2f m)" % [hanging.state,hanging.altitude])
	hanging.queue_free()
	# On a wall: head down, it leaps at a player who comes near.
	var lurker := _spider(1.0,Hohlspinne.LURK_WALL)
	lurker.wall_normal = east
	lurker.home = LURKER_AT
	lurker.position = LURKER_AT
	root.add_child(lurker)
	foe.global_position = lurker.global_position+east*12.0
	lurker.player = foe
	var shown := {}
	await _steps(1.0,lurker,{},{},shown)
	_check(lurker.state=="lurk_wall" and shown.has("wall_lurk"),"Hohlspinne: it lurks on its wall")
	foe.global_position = lurker.global_position+east*4.0
	var wall := lurker.global_position
	states.clear()
	await _steps(1.2,lurker,{},states,shown)
	_check(states.has("wall_leap") and shown.has("wall_leap") and (lurker.global_position-wall).dot(east)>2.0,"Hohlspinne: it leaps from the wall at the player (%.2f m)" % (lurker.global_position-wall).dot(east))
	var gains := FragmentSpawner.drops(Hohlspinne.KIND,5,1.0)
	_check(int(gains.get("fibre",0))>=2 and MaterialRegistry.valid("spider_silk"),"Hohlspinne: it leaves fibre %s" % str(gains))
	lurker.queue_free()
	foe.queue_free()
	await physics_frame

func _glimmfalter() -> void:
	var east := _east()
	var library: Dictionary = FragmentMob._library(Glimmfalter.DATA_ROOT).data
	var route: Array[Vector3] = [Vector3(80.0,0.0,0.0),Vector3(80.0,0.0,0.0)+east*3.0]
	var swarm := GlimmfalterSwarm.new(route,3,float(library.runtime.pace_mps[Glimmfalter.FLUTTER]))
	var moths: Array[Glimmfalter] = []
	var count := 6
	for index in range(count):
		var moth := Glimmfalter.new()
		moth.swarm = swarm
		moth.index = index
		moth.configure(Entity.create("test@falter%d" % index,"glimmfalter",1,"moon","wild",Glimmfalter.MAX_HEALTH),null,_ground,13+index*7919,swarm.place(index,count),1.0)
		# Placed before it comes into the world (the root is no Node3D: its position is its place).
		moth.position = moth.home
		root.add_child(moth)
		moth.defeated.connect(func(mob: FragmentMob) -> void: fallen.append(mob))
		swarm.join(moth)
		moths.append(moth)
	var first := moths[0]
	_check(first.flight!=null and first.stride==null,"Glimmfalter: it flies by its flight table and has no feet")
	swarm.timer = 1.0
	var shown := {}
	await _steps(0.8,first,{},{},shown)
	_check(moths.all(func(moth: Glimmfalter) -> bool: return moth.state=="sit" and moth.altitude==0.0) and shown.has("sit"),"Glimmfalter: the swarm rests, every moth sits")
	# It wanders to the next find and rests there.
	var states := {}
	shown.clear()
	var fastest := 0.0
	var last := swarm.centre
	for i in range(int(9.0*Engine.physics_ticks_per_second)):
		await physics_frame
		states[first.state] = true
		if first.state=="fly" and first.state_time>0.0: shown[first.shown_clip()] = true
		fastest = maxf(fastest,swarm.centre.distance_to(last)*Engine.physics_ticks_per_second)
		last = swarm.centre
	_check(states.has("takeoff") and states.has("fly") and states.has("land"),"Glimmfalter: it takes off, flies and lands %s" % str(states.keys()))
	_check(shown.keys().all(func(clip: String) -> bool: return clip in [Glimmfalter.FLUTTER,Glimmfalter.GLIDE]) and shown.has(Glimmfalter.FLUTTER),"Glimmfalter: in the swarm it flutters and glides %s" % str(shown.keys()))
	_check(fastest<=float(library.runtime.pace_mps[Glimmfalter.FLUTTER])+0.01 and fastest>=swarm.pace*0.9,"Glimmfalter: the swarm wanders at its pace, below a moth's %.2f m/s (%.2f)" % [float(library.runtime.pace_mps[Glimmfalter.FLUTTER]),fastest])
	_check(swarm.resting() and moths.all(func(moth: Glimmfalter) -> bool: return moth.state=="sit" and moth.global_position.distance_to(route[1])<1.5),
		"Glimmfalter: the swarm rests at the next find (%s)" % first.state)
	# Rushed at, it scatters fast; later it gathers again.
	var foe := _foe(route[1]+east*2.0)
	foe.velocity = -east*4.0
	for moth: Glimmfalter in moths: moth.player = foe
	await _steps(1.0,first)
	_check(swarm.scattered(),"Glimmfalter: a player rushing at it scatters the swarm")
	foe.velocity = Vector3.ZERO
	shown.clear()
	var from := first.global_position
	await _steps(1.0,first,{},{},shown)
	var pace := first.global_position.distance_to(from)
	var wanted := float(library.runtime.pace_mps[Glimmfalter.SCATTER])
	_check(first.state=="flee" and shown.has(Glimmfalter.SCATTER) and absf(pace-wanted)<=wanted*0.25,"Glimmfalter: it flees at %.2f m/s (table %.2f)" % [pace,wanted])
	_check(first.altitude>Glimmfalter.CRUISE_ALTITUDE*0.5 and first.altitude<FragmentMob.FLIGHT_CLEARANCE and first.grounded(),"Glimmfalter: it flies, and a blow still reaches it (%.2f m)" % first.altitude)
	await _steps(GlimmfalterSwarm.GATHER_SECONDS,first)
	_check(not swarm.scattered() and first.state in ["fly","land","sit"],"Glimmfalter: it gathers again (%s)" % first.state)
	# A blow that does not fell it hurts it and scatters the swarm.
	var hurt := moths[3]
	var health := hurt.entity.health
	hurt.take_hit(1.0,hurt.global_position+east,"",0.0,foe)
	_check(hurt.alive() and hurt.state=="recoil" and is_equal_approx(health-hurt.entity.health,1.0) and swarm.scattered(),"Glimmfalter: a light blow hurts a moth and scatters the swarm (%s)" % hurt.state)
	await _steps(GlimmfalterSwarm.GATHER_SECONDS+0.2,first)
	_check(not swarm.scattered() and hurt.state in ["fly","land","sit"],"Glimmfalter: the hurt moth flies on with the gathered swarm (%s)" % hurt.state)
	# A swarm without a find to go to rests where it is, also after a scare.
	var nowhere: Array[Vector3] = []
	var lone := GlimmfalterSwarm.new(nowhere,5,0.7)
	lone.startle(Vector3.ZERO)
	for frame in range(3): lone.tick(GlimmfalterSwarm.GATHER_SECONDS,frame,null)
	_check(lone.resting(),"Glimmfalter: a swarm with no find to go to rests")
	# Struck, a moth falls, its swarm scatters, and it leaves its glow dust.
	var victim := moths[1]
	victim.take_hit(22.0,victim.global_position+east,"",0.0,foe)
	_check(not victim.alive() and victim.state=="dead" and swarm.scattered(),"Glimmfalter: one blow fells a moth and scatters its swarm")
	await _steps(FragmentMob.CORPSE_SECONDS+0.5,first)
	_check(fallen.has(victim) and victim.altitude==0.0,"Glimmfalter: the fallen moth lies on the ground and is reported")
	_check(swarm.moths.size()==count-1,"Glimmfalter: the others fly on (%d)" % swarm.moths.size())
	# A moth freed with its chunk leaves the swarm without a fault.
	moths[2].queue_free()
	await _steps(0.2,first)
	_check(swarm.moths.size()==count-2 and not swarm.moths.has(null),"Glimmfalter: a moth freed with its chunk is no longer counted (%d)" % swarm.moths.size())
	var gains := FragmentSpawner.drops(Glimmfalter.KIND,5,1.0)
	_check(gains=={"glow_dust":1} and MaterialRegistry.valid("glow_dust"),"Glimmfalter: a moth leaves one glow dust %s" % str(gains))
	for moth: Variant in moths:
		if is_instance_valid(moth): (moth as Glimmfalter).queue_free()
	foe.queue_free()
	await physics_frame

func _key_ramps() -> void:
	var table := KeyRamp.table()
	var stone_spec := ProjectileSpec.of(Erzknacker.SPLINTER_SPEC)
	_check(table.has(Erzknacker.KIND) and table.has(Hohlspinne.KIND) and table.has(stone_spec.ramp_creature),"key ramps: the game's table holds the three creatures")
	for ore: String in Erzknacker.ORE_VARIANTS:
		_check(table[Erzknacker.KIND].variants.has(Erzknacker.ORE_VARIANTS[ore]),"key ramps: the ore %s has its variant" % ore)
	for element: String in Entity.all_elements():
		_check(table[Hohlspinne.KIND].variants.has(element),"key ramps: the mark has the element %s" % element)
	# A ramp round its own tone is itself: the splinters' stone would not change on its own ground.
	var entry: Dictionary = table[stone_spec.ramp_creature]
	var stone: Array = entry.ramp
	var tone: Array = stone[stone_spec.ramp_face_tone]
	var around := KeyRamp.around(Color8(int(tone[0]),int(tone[1]),int(tone[2])),stone_spec.ramp_face_tone,stone.size(),float(entry.light_step))
	_check(around.size()==stone.size() and around[stone_spec.ramp_face_tone]==[float(tone[0]),float(tone[1]),float(tone[2])],"key ramps: a ground's ramp keeps the ground's tone as its lit face")
	var darker := true
	for index in range(1,around.size()):
		if float(around[index][0])+float(around[index][1])+float(around[index][2])<float(around[index-1][0])+float(around[index-1][1])+float(around[index-1][2]): darker = false
	_check(darker,"key ramps: a ground's ramp runs dark to light")
	var splinter := MobProjectile.made(stone_spec,4)
	_check(splinter.clip==stone_spec.forms[1] and stone_spec.available() and ProjectileSpec.of(Hohlspinne.LUMP_SPEC).available(),"thrown objects: three splinter forms and the lump are exported")
	splinter.wear(Color8(210,184,126))
	_check(splinter.worn.size()==2 and (splinter.worn[1] as Array).size()==stone.size(),"rock splinter: it wears the ground's colour (its look swaps it once bound)")
	splinter.free()

func run() -> void:
	var looks := LookWatch.new(self)
	await _key_ramps()
	await _erzknacker()
	await _hohlspinne()
	await _glimmfalter()
	_check(looks.missing.is_empty(),"every look the cave's creatures and what they fling showed is in the catalogue of generated looks (%s)" % looks.named())
	_check(ActorContact.placed_late.is_empty(),"every cave creature's body entered the world at its place (placed after: %s)" % ", ".join(ActorContact.placed_late))
	print("CAVE CREATURES: %d checks, %d failures" % [checks,failures.size()])
	print("CAVE_CREATURES %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)
