extends SceneTree
## The simulation tiers (SimTiers, world actors' performance, user
## 2026-10-26) on bare walkers (a Creature that slides at its pace each tick
## it is given), the tiers switched on for the test:
##   * near ticks every physics tick with the physics delta, and slide()
##     moves it exactly as move_and_slide does (a twin body beside it);
##   * the middle ticks every SimTiers.MIDDLE_EVERY ticks in slots spread
##     evenly (as many each tick), each with that many ticks' delta, and goes
##     as far as a near one in the same time;
##   * beyond SimTiers.MIDDLE_M it is frozen (no tick, it stays) and wakes
##     when the player comes near;
##   * a middle one's picture runs between its ticks one tick's way a frame,
##     and coming back to full rate it neither jumps nor runs backwards;
##   * at full rate whatever the distance: its kind's wish, a boss, a
##     companion, one that fights (MobBars.engaged), one on screen;
##   * a kind that keeps the beat (a fish) ticks at the middle rate past
##     SimTiers.BEAT_NEAR_M, on screen and off it, nearer and with the
##     switch off at full rate, a plain one beside it at full rate;
##   * the members of a group take the most active member's tier and one
##     slot; a real Glimmfalter swarm frozen far off stands still, clock and
##     centre, and goes on when the player comes (regression, Codex
##     2026-10-26);
##   * fails toward full rate: a creature never joined, the tiers switched
##     off or gone (every picture back on its body).
## Run with `--fixed-fps 30` (one physics tick per frame).

const FRAMES := 60
const SETTLE := 3
const WALKERS := 9
## Distances from the player (m): near, middle, frozen.
const NEAR_AT := 10.0
const MIDDLE_AT := 30.0
const FROZEN_AT := 60.0
## The beat on screen: a far and a close beat keeper, a plain one beside the
## far one (m), the camera's height over them (m).
const BEAT_FAR_AT := 12.0
const BEAT_CLOSE_AT := 4.0
const BEAT_SIDE_M := 2.0
const BEAT_CAMERA_M := 30.0
## The Glimmfalter swarm: its moths, its seed, the way between its two finds (m).
const SWARM_MOTHS := 3
const SWARM_SEED := 3
const SWARM_WAY_M := 3.0
## A walker's pace (m/s) and the tolerance of a length (m).
const PACE := 3.0
const EPS := 0.0005

var checks := 0
var failures := 0
var tiers: SimTiers
var camera: Camera3D
## Where the player stands (the tiers' viewer).
var player := Vector3.ZERO

## A creature that slides along x at `pace` each tick it is given.
class Walker extends Creature:
	var visual := Node3D.new()
	var ticks := 0
	var spent := 0.0
	var spans: Array[int] = []
	var pace := Vector3.ZERO
	var full := false
	var beat := false
	var group: Object
	func _init() -> void:
		collision_layer = 0
		collision_mask = 0
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		add_child(visual)
	func _physics_process(delta: float) -> void:
		delta = SimTiers.step(self,delta)
		if delta<=0.0: return
		ticks += 1
		spent += delta
		spans.append(SimTiers.span_of(self))
		velocity = pace
		slide()
	func sim_full() -> bool:
		return full
	func sim_group() -> Object:
		return group
	func sim_keeps_beat() -> bool:
		return beat

## Reads a walker's picture after SimTiers placed it, as the frame draws it.
class Sampler extends Node:
	var walker: Walker
	var shown: Array[float] = []
	func _init() -> void:
		process_priority = 1000
	func _process(_delta: float) -> void:
		if is_instance_valid(walker): shown.append(walker.visual.global_position.x)

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	SimTiers.enabled = true
	camera = Camera3D.new()
	root.add_child(camera)
	# The camera looks straight up: no walker on the ground is on screen.
	camera.look_at_from_position(Vector3(0.0,1.0,0.0),Vector3(0.0,10.0,0.0),Vector3.FORWARD)
	camera.make_current()
	tiers = SimTiers.create(func() -> Array: return [player])
	root.add_child(tiers)
	await _near()
	await _slots()
	await _middle_way()
	await _frozen()
	await _picture()
	await _full_rate()
	await _beat()
	await _groups()
	await _swarm()
	await _fail_safe()
	print("SIM TIER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A walker joined like every creature (ActorContact.enter) at `at`.
func _walker(at: Vector3, pace: float = 0.0) -> Walker:
	var walker := Walker.new()
	walker.pace = Vector3(pace,0.0,0.0)
	walker.position = at
	SimTiers.join(walker)
	root.add_child(walker)
	return walker

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

func _free(walkers: Array) -> void:
	for walker: Variant in walkers: (walker as Node).queue_free()
	await _ticks(2)

func _near() -> void:
	player = Vector3.ZERO
	var walker := _walker(Vector3(0.0,0.0,NEAR_AT),PACE)
	var twin := CharacterBody3D.new()
	twin.collision_layer = 0
	twin.collision_mask = 0
	twin.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	twin.position = walker.position
	root.add_child(twin)
	await _ticks(SETTLE)
	var from := walker.ticks
	for frame in range(FRAMES):
		twin.velocity = Vector3(PACE,0.0,0.0)
		twin.move_and_slide()
		await physics_frame
	check(walker.ticks-from==FRAMES and walker.spans.all(func(span: int) -> bool: return span==1),"near: a tick every physics tick, each its own (%d of %d)" % [walker.ticks-from,FRAMES])
	check(is_equal_approx(walker.spent,float(walker.ticks)/float(Engine.physics_ticks_per_second)),"near: each with the physics delta")
	check(walker.global_position.distance_to(twin.global_position+Vector3(PACE,0.0,0.0)*float(walker.ticks-FRAMES)/float(Engine.physics_ticks_per_second))<EPS,"near: slide() goes as move_and_slide does")
	twin.queue_free()
	await _free([walker])

func _slots() -> void:
	var walkers: Array[Walker] = []
	for i in range(WALKERS): walkers.append(_walker(Vector3(float(i),0.0,MIDDLE_AT)))
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var per_tick: Array[int] = []
	var before := walkers.map(func(walker: Walker) -> int: return walker.ticks)
	for frame in range(FRAMES):
		var sum: int = walkers.reduce(func(total: int, walker: Walker) -> int: return total+walker.ticks,0)
		await physics_frame
		per_tick.append(walkers.reduce(func(total: int, walker: Walker) -> int: return total+walker.ticks,0)-sum)
	var even := per_tick.all(func(count: int) -> bool: return count==WALKERS/SimTiers.MIDDLE_EVERY)
	check(even,"middle: the slots are spread evenly, %d a tick (%s)" % [WALKERS/SimTiers.MIDDLE_EVERY,per_tick.slice(0,6)])
	var each := true
	for i in range(WALKERS): each = each and walkers[i].ticks-int(before[i])==FRAMES/SimTiers.MIDDLE_EVERY and walkers[i].spans.slice(1).all(func(span: int) -> bool: return span==SimTiers.MIDDLE_EVERY)
	check(each,"middle: each ticks every %d physics ticks with that many ticks' delta" % SimTiers.MIDDLE_EVERY)
	# Placed anew in their slots, a third of them a tick (performance, user 2026-10-26).
	var renewed: Array[int] = []
	for frame in range(SimTiers.DECIDE_EVERY*2):
		await physics_frame
		var last := Engine.get_physics_frames()-1
		renewed.append(walkers.filter(func(walker: Walker) -> bool: return walker.sim_tier.placed==last).size())
	check(renewed.all(func(count: int) -> bool: return count==WALKERS/SimTiers.DECIDE_EVERY),"placing: each placed anew every %d ticks in its slot, as many a tick (%s)" % [SimTiers.DECIDE_EVERY,renewed])
	await _free(walkers)

func _middle_way() -> void:
	var near := _walker(Vector3(0.0,0.0,NEAR_AT),PACE)
	var middle := _walker(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	await _ticks(FRAMES)
	check(absf(middle.global_position.x-PACE*middle.spent)<EPS and absf(near.global_position.x-PACE*near.spent)<EPS,"middle: its tick goes as far as its ticks would (%.4f m for %.3f s)" % [middle.global_position.x,middle.spent])
	check(absf(near.spent-middle.spent)<=float(SimTiers.MIDDLE_EVERY)/float(Engine.physics_ticks_per_second)+EPS,"middle: as much time passes for it as for a near one (%.3f / %.3f s)" % [middle.spent,near.spent])
	await _free([near,middle])

func _frozen() -> void:
	player = Vector3.ZERO
	var walker := _walker(Vector3(0.0,0.0,FROZEN_AT),PACE)
	await _ticks(SETTLE)
	var at := walker.global_position
	var ticks := walker.ticks
	await _ticks(FRAMES)
	check(walker.ticks==ticks and walker.global_position==at and walker.visible,"frozen: beyond the middle it does not tick and stays, shown")
	player = Vector3(0.0,0.0,FROZEN_AT-MIDDLE_AT)
	await _ticks(SimTiers.MIDDLE_EVERY*2+1)
	check(walker.ticks>ticks and walker.spans.all(func(span: int) -> bool: return span<=SimTiers.MIDDLE_EVERY),"frozen: the player coming nearer wakes it, its ticks no longer than a middle one's")
	player = Vector3(0.0,0.0,FROZEN_AT-NEAR_AT)
	await _ticks(SETTLE)
	var near_from := walker.ticks
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(walker.ticks-near_from==SimTiers.MIDDLE_EVERY*2,"frozen: nearer still it ticks every physics tick")
	player = Vector3.ZERO
	await _free([walker])

func _picture() -> void:
	player = Vector3.ZERO
	var walker := _walker(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	var step := PACE/float(Engine.physics_ticks_per_second)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var sampler := Sampler.new()
	sampler.walker = walker
	root.add_child(sampler)
	for frame in range(FRAMES/2): await process_frame
	var shown: Array[float] = sampler.shown.duplicate()
	var steady := true
	for i in range(1,shown.size()): steady = steady and absf(shown[i]-shown[i-1]-step)<EPS
	check(steady,"picture: a middle one's picture runs one tick's way a frame between its ticks")
	check(walker.visual.global_position.x<walker.global_position.x+EPS,"picture: it trails its body, never runs ahead")
	# Back to full rate: no jump, no step backwards, the offset gone soon.
	player = Vector3(0.0,0.0,MIDDLE_AT-NEAR_AT)
	sampler.shown.clear()
	for frame in range(FRAMES/2): await process_frame
	shown = sampler.shown.duplicate()
	sampler.queue_free()
	var smooth := true
	for i in range(1,shown.size()): smooth = smooth and shown[i]-shown[i-1]>=-EPS and shown[i]-shown[i-1]<=step*2.0+EPS
	check(smooth,"picture: coming back to full rate it neither jumps nor runs backwards")
	check(absf(walker.visual.global_position.x-walker.global_position.x)<EPS,"picture: at full rate its picture stands on its body again")
	player = Vector3.ZERO
	await _free([walker])

func _full_rate() -> void:
	player = Vector3.ZERO
	var wish := _walker(Vector3(0.0,0.0,FROZEN_AT))
	wish.full = true
	var boss := _walker(Vector3(2.0,0.0,FROZEN_AT))
	boss.spec = CreatureSpec.new()
	boss.spec.role = CreatureSpec.ROLE_BOSS
	var companion := _walker(Vector3(4.0,0.0,FROZEN_AT))
	companion.entity = Entity.create("test_companion","moosling",1,"nature",EnduringVitals.COMPANION,40.0)
	var seen := _walker(Vector3(6.0,0.0,FROZEN_AT))
	var plain := _walker(Vector3(-FROZEN_AT,0.0,FROZEN_AT))
	# The camera looks at the one seen.
	camera.look_at_from_position(seen.global_position+Vector3(0.0,6.0,6.0),seen.global_position,Vector3.UP)
	check(SimTiers.on_screen(camera,seen.global_position,SimTiers.DEFAULT_HEAD_M) and not SimTiers.on_screen(camera,seen.global_position+Vector3(0.0,0.0,40.0),SimTiers.DEFAULT_HEAD_M),"full rate: on screen is what the camera shows")
	await _ticks(SETTLE)
	var from := [wish.ticks,boss.ticks,companion.ticks,seen.ticks,plain.ticks]
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	var walkers := [wish,boss,companion,seen,plain]
	var names := ["its kind's wish","a boss","a companion","one on screen"]
	for i in range(names.size()): check((walkers[i] as Walker).ticks-int(from[i])==SimTiers.MIDDLE_EVERY*2,"full rate: %s ticks every physics tick, far as it is" % names[i])
	check(plain.ticks==int(from[4]),"full rate: beside them a plain one far off stays frozen")
	check(SimTiers.full_rate(plain,{plain:true}) and not SimTiers.full_rate(plain,{}),"full rate: one that fights (MobBars.engaged) is at full rate")
	# The camera turns to the plain one: at full rate within DECIDE_EVERY ticks of it.
	camera.look_at_from_position(plain.global_position+Vector3(0.0,6.0,6.0),plain.global_position,Vector3.UP)
	await _ticks(SimTiers.DECIDE_EVERY+1)
	var seen_from := plain.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(plain.ticks-seen_from==SimTiers.MIDDLE_EVERY,"full rate: one coming on screen ticks every physics tick within %d ticks" % SimTiers.DECIDE_EVERY)
	camera.look_at_from_position(Vector3(0.0,1.0,0.0),Vector3(0.0,10.0,0.0),Vector3.FORWARD)
	await _free(walkers)

func _beat() -> void:
	player = Vector3.ZERO
	var far := _walker(Vector3(0.0,0.0,BEAT_FAR_AT))
	far.beat = true
	var near := _walker(Vector3(0.0,0.0,BEAT_CLOSE_AT))
	near.beat = true
	var plain := _walker(Vector3(BEAT_SIDE_M,0.0,BEAT_FAR_AT))
	# The camera looks down on all three.
	camera.look_at_from_position(Vector3(0.0,BEAT_CAMERA_M,BEAT_FAR_AT*0.5),Vector3(0.0,0.0,BEAT_FAR_AT*0.5),Vector3.FORWARD)
	var walkers := [far,near,plain]
	check(walkers.all(func(walker: Walker) -> bool: return SimTiers.on_screen(camera,walker.global_position,SimTiers.DEFAULT_HEAD_M)),"beat on screen: all three are on screen")
	await _ticks(SETTLE+SimTiers.DECIDE_EVERY)
	var from := [far.ticks,near.ticks,plain.ticks]
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(far.ticks-int(from[0])==2 and (far.sim_tier as SimTiers.Placement).tier==SimTiers.Tier.MIDDLE,"beat on screen: one past %.0f m ticks at the middle rate (%d ticks in %d)" % [SimTiers.BEAT_NEAR_M,far.ticks-int(from[0]),SimTiers.MIDDLE_EVERY*2])
	check(near.ticks-int(from[1])==SimTiers.MIDDLE_EVERY*2,"beat on screen: one nearer ticks every physics tick")
	check(plain.ticks-int(from[2])==SimTiers.MIDDLE_EVERY*2,"beat on screen: a plain one beside the far one ticks every physics tick")
	SimTiers.keep_beat = false
	await _ticks(SimTiers.DECIDE_EVERY+1)
	var off_from := far.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(far.ticks-off_from==SimTiers.MIDDLE_EVERY,"beat on screen: switched off it ticks every physics tick")
	SimTiers.keep_beat = true
	# Off screen (the camera looks up): past BEAT_NEAR_M at the middle rate, a plain one at full rate.
	camera.look_at_from_position(Vector3(0.0,1.0,0.0),Vector3(0.0,10.0,0.0),Vector3.FORWARD)
	check(not walkers.any(func(walker: Walker) -> bool: return SimTiers.on_screen(camera,walker.global_position,SimTiers.DEFAULT_HEAD_M)),"beat off screen: none of the three is on screen")
	await _ticks(SimTiers.DECIDE_EVERY+SimTiers.MIDDLE_EVERY)
	from = [far.ticks,near.ticks,plain.ticks]
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(far.ticks-int(from[0])==2,"beat off screen: one past %.0f m ticks at the middle rate (%d ticks in %d)" % [SimTiers.BEAT_NEAR_M,far.ticks-int(from[0]),SimTiers.MIDDLE_EVERY*2])
	check(near.ticks-int(from[1])==SimTiers.MIDDLE_EVERY*2 and plain.ticks-int(from[2])==SimTiers.MIDDLE_EVERY*2,"beat off screen: one nearer and a plain one within %.0f m tick every physics tick" % SimTiers.NEAR_M)
	await _free(walkers)

func _groups() -> void:
	player = Vector3.ZERO
	var school := RefCounted.new()
	var near := _walker(Vector3(0.0,0.0,NEAR_AT))
	var far := _walker(Vector3(0.0,0.0,MIDDLE_AT))
	near.group = school
	far.group = school
	var swarm := RefCounted.new()
	var members: Array[Walker] = []
	for i in range(3):
		var member := _walker(Vector3(float(i),0.0,MIDDLE_AT))
		member.group = swarm
		members.append(member)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var from := far.ticks
	var steps := []
	for frame in range(SimTiers.MIDDLE_EVERY*3):
		await physics_frame
		steps.append(members.map(func(member: Walker) -> int: return member.ticks))
	check(far.ticks-from==SimTiers.MIDDLE_EVERY*3,"groups: a member far off takes its near member's tier")
	var together := steps.all(func(counts: Array) -> bool: return counts.all(func(count: int) -> bool: return count==int(counts[0])))
	check(together and members[0].ticks>0,"groups: the members of a middle group tick in the same physics ticks")
	await _free([near,far]+members)

## Flat ground under a moth (FragmentMob's ground probe).
func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _swarm() -> void:
	player = Vector3.ZERO
	var library: Dictionary = Creature.library_of(Glimmfalter.DATA_ROOT).data
	var route: Array[Vector3] = [Vector3(0.0,0.0,FROZEN_AT),Vector3(SWARM_WAY_M,0.0,FROZEN_AT)]
	var swarm := GlimmfalterSwarm.new(route,SWARM_SEED,float(library.runtime.pace_mps[Glimmfalter.FLUTTER]))
	var moths: Array[Glimmfalter] = []
	for index in range(SWARM_MOTHS):
		var moth := Glimmfalter.new()
		moth.swarm = swarm
		moth.index = index
		moth.configure(Entity.create("test@sim_falter%d" % index,"glimmfalter",1,"moon","wild",Glimmfalter.MAX_HEALTH),null,_ground,SWARM_SEED+index,swarm.place(index,SWARM_MOTHS),1.0)
		moth.position = moth.home
		SimTiers.join(moth)
		root.add_child(moth)
		swarm.join(moth)
		moths.append(moth)
	# It would set out at once.
	swarm.timer = 0.0
	var centre := swarm.centre
	var phase := swarm.phase
	await _ticks(FRAMES)
	check(swarm.centre==centre and swarm.phase==phase and is_zero_approx(swarm.timer),"swarm: frozen far off its clock and its centre stand still with its moths")
	player = Vector3(0.0,0.0,FROZEN_AT-NEAR_AT)
	await _ticks(FRAMES)
	check(swarm.phase!=phase or swarm.centre!=centre,"swarm: the player coming near, it sets out")
	player = Vector3.ZERO
	await _free(moths)

func _fail_safe() -> void:
	player = Vector3.ZERO
	var loose := Walker.new()
	loose.position = Vector3(0.0,0.0,FROZEN_AT)
	root.add_child(loose)
	var middle := _walker(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var from := loose.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(loose.ticks-from==SimTiers.MIDDLE_EVERY,"fail-safe: a creature never joined ticks at full rate")
	SimTiers.enabled = false
	await _ticks(2)
	var ticks := middle.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(middle.sim_tier==null and middle.ticks-ticks==SimTiers.MIDDLE_EVERY and absf(middle.visual.global_position.x-middle.global_position.x)<EPS,"fail-safe: the tiers switched off, every creature at full rate, its picture on its body")
	SimTiers.enabled = true
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	tiers.queue_free()
	await _ticks(2)
	ticks = middle.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(middle.sim_tier==null and middle.ticks-ticks==SimTiers.MIDDLE_EVERY and absf(middle.visual.global_position.x-middle.global_position.x)<EPS,"fail-safe: the tiers gone, every creature at full rate, its picture on its body")
	await _free([loose,middle])
