extends SceneTree
## A Slime lives by SlimeHabitat (user 2026-10-09): a chunk's group by the
## biome (shares, one element, one large slime at most, a celestial slime
## alone), the day's parts, its home ground and the chase beyond it, its
## group's answer, the leaf slime's rest and what wakes it, a celestial
## slime melting away out of its time, each element's own ground, and the
## rest's clips in every form. Headless:
## Godot --headless --path game --script res://tests/test_slime_habitat.gd

const FAR := Vector3(60.0,0.0,0.0)
## The habitat's plan is counted over this square of chunks; a share may lie
## this far off its rule.
const PLAN_CHUNKS := 120
const SHARE_TOLERANCE := 0.03
## Minutes of the day by its parts (SlimeHabitat: 05:00, 07:00, 17:00, 19:00).
const AT_NIGHT := 1320
const AT_DAWN := 330
const BY_DAY := 720
const AT_DUSK := 1080
## The test's border: beyond this x lies another biome.
const BORDER_X := 3.0
const HOME_BIOME := "forest"
const OTHER_BIOME := "desert"

## A world whose ground is all of one gait, with or without lava.
class OneGround extends WorldRoot:
	var gait := ""
	var lava := false
	func gait_at(_position: Vector3) -> String:
		return gait
	func lava_at(_position: Vector3) -> bool:
		return lava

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

func run() -> void:
	_plan()
	_rest_clips()
	await _habitat()
	print("SLIME HABITAT: %d checks, %d failures" % [checks,failures.size()])
	print("SLIME_HABITAT %s" % ("PASS" if failures.is_empty() else "FAIL: "+"; ".join(failures)))
	quit(0 if failures.is_empty() else 1)

## The rest's clips are every form's (the same rig and clips): it settles, sleeps in a loop and rights itself.
func _rest_clips() -> void:
	var missing: Array[String] = []
	var roots := {"plain":SlimeMotion.DATA_ROOT}
	for of_element: String in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS: roots[of_element] = SlimeForm.root(SlimeMotion.DATA_ROOT,of_element)
	for who: String in roots:
		var library: Dictionary = FragmentMob._library(roots[who])
		for clip: String in SlimeMotion.SLEEP_CLIPS:
			if not library.data.timing_ms.has(clip) or not library.frames.has_animation(clip+"_south"): missing.append(who+"/"+clip)
		if bool(library.data.loop.get(SlimeMotion.SLEEP,false))!=true or bool(library.data.loop.get(SlimeMotion.SLEEP_START,true)): missing.append(who+"/loop")
	_check(missing.is_empty(),"rest: every form has the clips of the rest, the sleep a loop %s" % str(missing))

## The habitat's plan: a chunk's group is the same whenever it is asked, its
## shares follow the rule (chance, group sizes, the home element and the
## strangers), a group is of one element with one large slime at most, and
## the day's parts decide who is there and who rests.
func _plan() -> void:
	var seed := WorldSeed.create("7341")
	var sites := 0
	var sizes := {1:0,2:0,3:0}
	var elements := {}
	var faults: Array[String] = []
	var free := {}
	for x in range(PLAN_CHUNKS):
		for y in range(PLAN_CHUNKS):
			var coord := ChunkCoord.create(x-PLAN_CHUNKS/2,y-PLAN_CHUNKS/2)
			var spot := SlimeHabitat.site(seed,coord)
			if spot.is_empty(): continue
			sites += 1
			var group := SlimeHabitat.group(spot,HOME_BIOME)
			# A celestial element's slime is alone; the groups' shares are the others'.
			if SlimeHabitat.TIMES.has(group[0].element):
				if group.size()!=1: faults.append(coord.key())
			else:
				sizes[group.size()] += 1
			elements[group[0].element] = int(elements.get(group[0].element,0))+1
			free[SlimeHabitat.element(spot.digest,"")] = true
			var ids := {}
			var large := 0
			for member: Dictionary in group:
				ids[member.spawn_id] = true
				large += int(member.size=="large")
				if member.element!=group[0].element or member.level!=group[0].level or not SlimeBrain.SIZES.has(member.size): faults.append(str(member.spawn_id))
				if absf(float(member.x)-float(spot.x))>SlimeHabitat.GROUP_SPREAD+0.01 or absf(float(member.z)-float(spot.z))>SlimeHabitat.GROUP_SPREAD+0.01: faults.append(str(member.spawn_id))
			if ids.size()!=group.size() or large>1 or group[0].spawn_id!="slime@"+coord.key() or str(group)!=str(SlimeHabitat.group(SlimeHabitat.site(seed,coord),HOME_BIOME)): faults.append(coord.key())
	var chunks := float(PLAN_CHUNKS*PLAN_CHUNKS)
	_check(faults.is_empty(),"plan: a group is one element and one level, one large slime at most, its own ids, the same when asked again (%d faults)" % faults.size())
	_check(absf(sites/chunks-SlimeHabitat.CHANCE)<SHARE_TOLERANCE,"plan: %.1f %% of the chunks hold slimes" % (100.0*sites/chunks))
	var grouped := float(sizes[1]+sizes[2]+sizes[3])
	_check(absf(sizes[1]/grouped-0.4)<SHARE_TOLERANCE and absf(sizes[2]/grouped-0.4)<SHARE_TOLERANCE and absf(sizes[3]/grouped-0.2)<SHARE_TOLERANCE,
		"plan: groups of one, two and three in %.0f / %.0f / %.0f %%, a celestial slime alone" % [100.0*sizes[1]/grouped,100.0*sizes[2]/grouped,100.0*sizes[3]/grouped])
	var home := str(SlimeHabitat.HOME[HOME_BIOME])
	var strangers_fit := true
	for other: String in Entity.BASE_ELEMENTS:
		if other!=home and absf(int(elements.get(other,0))/float(sites)-0.1)>=SHARE_TOLERANCE: strangers_fit = false
	var celestial := 0
	for special: String in Entity.SPECIAL_ELEMENTS: celestial += int(elements.get(special,0))
	_check(absf(int(elements.get(home,0))/float(sites)-0.6)<SHARE_TOLERANCE and strangers_fit,"plan: in the forest %.0f %% carry nature, the other four a tenth each %s" % [100.0*int(elements.get(home,0))/sites,str(elements)])
	_check(celestial>0 and celestial/float(sites)<0.02,"plan: sun, moon and star stay rare (%d of %d)" % [celestial,sites])
	_check(Entity.BASE_ELEMENTS.all(func(any: String) -> bool: return free.has(any)),"plan: a place that is nobody's home rolls every base element")
	var homes := {"grass":"nature","grove":"nature","forest":"nature","stone":"earth","desert":"earth","swamp":"water","ash":"flame","snow":"frost","beach":"water","ice":"frost"}
	_check(homes.keys().all(func(biome: String) -> bool: return SlimeHabitat.HOME.get(biome)==homes[biome]) and TerracedWorldGenerator.BIOMES.all(func(biome: String) -> bool: return SlimeHabitat.HOME.has(biome)),
		"plan: every biome of the generator has its home element")
	_check(SlimeHabitat.part_of_day(AT_NIGHT)==SlimeHabitat.NIGHT and SlimeHabitat.part_of_day(AT_DAWN)==SlimeHabitat.DAWN and SlimeHabitat.part_of_day(BY_DAY)==SlimeHabitat.DAY and SlimeHabitat.part_of_day(AT_DUSK)==SlimeHabitat.DUSK
		and SlimeHabitat.part_of_day(0)==SlimeHabitat.NIGHT and SlimeHabitat.part_of_day(299)==SlimeHabitat.NIGHT and SlimeHabitat.part_of_day(300)==SlimeHabitat.DAWN and SlimeHabitat.part_of_day(420)==SlimeHabitat.DAY
		and SlimeHabitat.part_of_day(1020)==SlimeHabitat.DUSK and SlimeHabitat.part_of_day(1140)==SlimeHabitat.NIGHT,"plan: the day's parts begin at 05:00, 07:00, 17:00 and 19:00")
	_check(SlimeHabitat.present("sun",BY_DAY) and not SlimeHabitat.present("sun",AT_DUSK) and not SlimeHabitat.present("sun",AT_NIGHT)
		and SlimeHabitat.present("moon",AT_NIGHT) and not SlimeHabitat.present("moon",BY_DAY)
		and SlimeHabitat.present("star",AT_DAWN) and SlimeHabitat.present("star",AT_DUSK) and not SlimeHabitat.present("star",BY_DAY) and not SlimeHabitat.present("star",AT_NIGHT)
		and SlimeHabitat.present("earth",AT_NIGHT) and SlimeHabitat.present("sun",-1),"plan: sun by day, moon by night, star at dusk and dawn, the others always")
	_check(SlimeHabitat.rests("nature",AT_NIGHT) and not SlimeHabitat.rests("nature",BY_DAY) and not SlimeHabitat.rests("water",AT_NIGHT) and not SlimeHabitat.rests("nature",-1),"plan: the leaf slime alone rests, at night")
	_check(SlimeHabitat.at_home(HOME_BIOME,HOME_BIOME) and SlimeHabitat.at_home("beach",HOME_BIOME) and not SlimeHabitat.at_home(OTHER_BIOME,HOME_BIOME) and not SlimeHabitat.at_home("",HOME_BIOME) and SlimeHabitat.at_home(OTHER_BIOME,""),
		"plan: home is the biome a slime was born in, and every shore")

## A slime of `element` at `at` whose home ground ends at BORDER_X, at `minute` of the day.
func _dweller(of_element: String, at: Vector3, foe: Node3D, minute: Array, seed_value: int = 7) -> SlimeBrain:
	var slime := SlimeMotion.new()
	root.add_child(slime)
	slime.global_position = at
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,Entity.create("test@dweller","slime",1,of_element,"hostile",SlimeBrain.BASE_HEALTH),"normal",foe,_ground,seed_value)
	brain.home_biome = HOME_BIOME
	brain.biome_at = func(point: Vector3) -> String: return OTHER_BIOME if point.x>BORDER_X else HOME_BIOME
	brain.clock = func() -> int: return int(minute[0])
	return brain

func _wait(seconds: float) -> void:
	for i in range(int(seconds*Engine.physics_ticks_per_second)): await physics_frame

## A slime lives by its habitat: it wanders on its home ground alone, follows
## its foe a little way beyond and comes home, answers with its group, rests
## at night as a leaf slime (woken by its foe near it, a noise, a blow, a
## mate, the morning), melts away when its time of day is over, and is at
## home in its element's ground.
func _habitat() -> void:
	var foe := CharacterBody3D.new()
	root.add_child(foe)
	foe.global_position = FAR
	var minute := [BY_DAY]
	# Wandering: 2 m from the border, its goals reach 4.5 m.
	var wanderer := _dweller("earth",Vector3(BORDER_X-2.0,0.0,0.0),foe,minute)
	var farthest := -INF
	var wandered := false
	for i in range(int(60.0*Engine.physics_ticks_per_second)):
		await physics_frame
		farthest = maxf(farthest,wanderer.motion.global_position.x)
		wandered = wandered or wanderer.state==SlimeBrain.State.WANDER
	_check(wandered and farthest<BORDER_X+1.0,"habitat: it wanders on its home ground and turns back at its edge (%.2f m beyond)" % (farthest-BORDER_X))
	wanderer.motion.queue_free()
	# The chase: its foe leads it over the border and on.
	var hunter := _dweller("earth",Vector3(BORDER_X-2.0,0.0,0.0),foe,minute)
	await _wait(1.6)
	foe.global_position = Vector3(BORDER_X+2.0,0.0,0.0)
	farthest = -INF
	var chased := false
	var gave_up := false
	for i in range(int(30.0*Engine.physics_ticks_per_second)):
		await physics_frame
		var at := hunter.motion.global_position
		farthest = maxf(farthest,at.x)
		chased = chased or hunter.state==SlimeBrain.State.CHASE
		# The foe stays ahead of it, out of its lunge's reach.
		foe.global_position = Vector3(maxf(foe.global_position.x,at.x+3.5),0.0,0.0)
		if chased and hunter.state==SlimeBrain.State.RETURN:
			gave_up = true
			break
	_check(chased and gave_up and farthest>BORDER_X+1.0 and farthest<BORDER_X+SlimeBrain.BORDER_CHASE_M+1.5 and hunter.gave_up>0.0,
		"habitat: it follows its foe over the border and gives up about %.0f m beyond (%.2f m)" % [SlimeBrain.BORDER_CHASE_M,farthest-BORDER_X])
	foe.global_position = FAR
	await _wait(14.0)
	_check(Vector2(hunter.motion.global_position.x-hunter.home.x,hunter.motion.global_position.z-hunter.home.z).length()<5.0 and not hunter.abroad,"habitat: then it comes home")
	hunter.motion.queue_free()
	# The group: one sees its foe 5 m away, the other stands 8 m from it and does not (it sees 7 m far).
	var near := _dweller("earth",Vector3(-2.0,0.0,0.0),foe,minute)
	var far := _dweller("earth",Vector3(-2.0,0.0,3.0),foe,minute,11)
	near.mates.assign([far])
	far.mates.assign([near])
	await _wait(1.6)
	foe.global_position = Vector3(-2.0,0.0,-5.0)
	var together := false
	for i in range(int(2.0*Engine.physics_ticks_per_second)):
		await physics_frame
		if near.state==SlimeBrain.State.CHASE:
			together = far.state==SlimeBrain.State.CHASE
			break
	_check(together,"habitat: what one of a group sees, they all answer")
	foe.global_position = FAR
	near.motion.queue_free()
	far.motion.queue_free()
	# The leaf slime's rest.
	minute[0] = AT_NIGHT
	var leaf := _dweller("nature",Vector3(-2.0,0.0,0.0),foe,minute)
	var mate := _dweller("nature",Vector3(-2.0,0.0,2.0),foe,minute,11)
	var stone := _dweller("earth",Vector3(-6.0,0.0,0.0),foe,minute,13)
	leaf.mates.assign([mate])
	mate.mates.assign([leaf])
	await _wait(4.0)
	_check(leaf.state==SlimeBrain.State.ASLEEP and mate.state==SlimeBrain.State.ASLEEP and leaf.motion.asleep and stone.state!=SlimeBrain.State.ASLEEP,"habitat: at night the leaf slimes sleep, another element's does not")
	_check(leaf.motion.state==SlimeMotion.SLEEP and leaf.motion.height_px<=SlimeMotion.GROUND_PX,"habitat: it has sunk down and shows the sleep's loop (%s)" % leaf.motion.state)
	var breath := 0.0
	for pose_ms: Variant in leaf.motion.data.timing_ms[SlimeMotion.SLEEP]: breath += float(pose_ms)
	await _wait(breath/1000.0+0.2)
	_check(leaf.motion.state==SlimeMotion.SLEEP,"habitat: the loop goes on while it sleeps (%s)" % leaf.motion.state)
	foe.global_position = Vector3(-2.0,0.0,-5.0)
	await _wait(1.0)
	_check(leaf.state==SlimeBrain.State.ASLEEP,"habitat: asleep it does not see its foe 5 m away")
	foe.global_position = FAR
	leaf.hear(leaf.motion.global_position+Vector3(SlimeBrain.NOISE_RADIUS+1.0,0.0,0.0))
	var slept_on := leaf.state==SlimeBrain.State.ASLEEP
	leaf.hear(leaf.motion.global_position+Vector3(SlimeBrain.NOISE_RADIUS-1.0,0.0,0.0))
	_check(slept_on and leaf.state==SlimeBrain.State.IDLE and mate.state==SlimeBrain.State.IDLE and not leaf.motion.asleep and leaf.awake>0.0,"habitat: a noise near it wakes it and its group")
	_check(leaf.motion.state==SlimeMotion.SLEEP_STOP and leaf.motion.busy() and mate.motion.state==SlimeMotion.SLEEP_STOP,"habitat: woken, it rights itself by its own clip (%s)" % leaf.motion.state)
	await _wait(1.2)
	_check(not leaf.motion.state in SlimeMotion.SLEEP_CLIPS and not leaf.motion.busy(),"habitat: then it is up (%s)" % leaf.motion.state)
	leaf.awake = 0.0
	mate.awake = 0.0
	await _wait(3.0)
	_check(leaf.state==SlimeBrain.State.ASLEEP,"habitat: left alone it sleeps again")
	foe.global_position = leaf.motion.global_position+Vector3(0.0,0.0,-(SlimeBrain.WAKE_NEAR-0.3))
	await _wait(1.5)
	_check(leaf.state==SlimeBrain.State.CHASE and mate.state==SlimeBrain.State.CHASE,"habitat: its foe within %.1f m wakes it, and the group gives chase" % SlimeBrain.WAKE_NEAR)
	foe.global_position = FAR
	leaf.motion.queue_free()
	mate.motion.queue_free()
	stone.motion.queue_free()
	var struck := _dweller("nature",Vector3(-2.0,0.0,0.0),foe,minute)
	var stranger := Node3D.new()
	root.add_child(stranger)
	await _wait(4.0)
	var slept := struck.state==SlimeBrain.State.ASLEEP
	# A push by somebody else (no damage, so no flinch and no chase): the waking alone is seen.
	struck.take_hit(0.0,struck.motion.global_position+Vector3.BACK,"",0.5,stranger)
	_check(slept and struck.state==SlimeBrain.State.IDLE and not struck.motion.asleep and struck.motion.state!=SlimeMotion.SLEEP_STOP,"habitat: a blow wakes it at once (%s)" % struck.motion.state)
	struck.motion.queue_free()
	stranger.queue_free()
	var riser := _dweller("nature",Vector3(-2.0,0.0,0.0),foe,minute)
	await _wait(4.0)
	slept = riser.state==SlimeBrain.State.ASLEEP
	minute[0] = AT_DAWN
	await _wait(0.5)
	_check(slept and riser.state!=SlimeBrain.State.ASLEEP and not riser.motion.asleep,"habitat: it wakes with the morning")
	riser.motion.queue_free()
	# The celestial elements: out of its time a slime melts away, defeated by nobody.
	minute[0] = BY_DAY
	var sun := _dweller("sun",Vector3(-2.0,0.0,0.0),foe,minute)
	var ends := {"faded":0,"defeated":0}
	sun.faded.connect(func(_brain: SlimeBrain) -> void: ends.faded += 1)
	sun.defeated.connect(func(_brain: SlimeBrain) -> void: ends.defeated += 1)
	await _wait(3.0)
	var stayed := sun.state!=SlimeBrain.State.DEAD
	minute[0] = AT_DUSK
	await _wait(SlimeBrain.CORPSE_SECONDS+3.0)
	_check(stayed and ends.faded==1 and ends.defeated==0 and not is_instance_valid(sun),"habitat: a sun slime stays by day and melts away at dusk, defeated by nobody")
	# Each element's own ground.
	minute[0] = BY_DAY
	var bog := OneGround.new()
	root.add_child(bog)
	var paces := {}
	var proof := {}
	var sinks := {}
	for of_element: String in ["earth","water","flame","frost"]:
		var dweller := _dweller(of_element,Vector3(-2.0,0.0,0.0),foe,minute)
		bog.gait = "wade"
		bog.lava = false
		var in_water := dweller.contact.pace()
		bog.gait = "pond"
		bog.lava = true
		paces[of_element] = [in_water,dweller.contact.pace()]
		proof[of_element] = dweller._lava_proof()
		sinks[of_element] = float(dweller.motion.get_meta(GroundCoverField.SINK_META))
		dweller.motion.queue_free()
	bog.queue_free()
	_check(is_equal_approx(paces.earth[0],WorldGait.SHALLOW_SPEED) and is_equal_approx(paces.earth[1],WorldGait.POND_SPEED) and is_equal_approx(paces.water[0],1.0) and is_equal_approx(paces.water[1],WorldGait.POND_SPEED)
		and is_equal_approx(paces.flame[1],1.0) and is_equal_approx(paces.flame[0],WorldGait.SHALLOW_SPEED),"habitat: water does not slow a water slime, lava not a flame slime, each slows the others %s" % str(paces))
	_check(proof.flame and not proof.earth and not proof.water and not proof.frost,"habitat: lava burns every slime but the flame's")
	_check(is_equal_approx(sinks.frost,SlimeMotion.NO_SINK_M) and sinks.earth>SlimeMotion.NO_SINK_M and SlimeHabitat.AT_EASE.frost==[ActorContact.SNOW],"habitat: a frost slime does not sink into snow and is at home on it")
	foe.queue_free()
	await physics_frame
