extends SceneTree
## The data subjects of the simulation tiers (SimTiers, user 2026-10-26; the
## fish manager's FishBody is one): a duck type with no node, joined with
## join_data, that moves along x at its pace each tick it is given, a few bare
## walkers (a Creature) beside them, the tiers switched on for the test:
##   * placed as a node is: near ticks every physics tick with the physics
##     delta, the middle every SimTiers.MIDDLE_EVERY ticks with that many
##     ticks' delta and goes as far as a near one, beyond SimTiers.MIDDLE_M it
##     is frozen (no tick, it stays) and wakes when the player comes near,
##     with the same Placement fields (tier, span, ticked, from);
##   * the middle slots are shared with nodes and spread evenly;
##   * the beat rule: a keeper past SimTiers.BEAT_NEAR_M ticks at the middle
##     rate, on screen and off it, a keeper nearer and a plain one beside it
##     at full rate;
##   * full rate by its kind's wish, a boss, a companion and a fight through
##     its node anchor (MobBars.engaged), frozen again when the fight is over,
##     an anchor freed under it no fight;
##   * a group mixing nodes and data takes the most active member's tier and
##     one slot;
##   * joining twice changes nothing and a node is never taken; leaving
##     (leave_data) or being retired (alive false) drops the placement, the
##     registry entry and the group's share, the last member takes the group's
##     slot with it; the world's SimTiers is found from any node of it;
##   * the tiers switched off or gone release data subjects to full rate with
##     no placement, switched on again they are placed again.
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
## A data subject's pace (m/s) and the tolerance of a length (m).
const PACE := 3.0
const EPS := 0.0005

var checks := 0
var failures := 0
var tiers: SimTiers
var camera: Camera3D
## Where the player stands (the tiers' viewer).
var player := Vector3.ZERO
## Ticks the data subjects after SimTiers placed them (as a manager's ticker).
var driver: Driver
## Whether the fight of a node anchor is on (MobBars' `fights`).
var fighting := false

## A creature that counts the ticks it is given and takes part in a group.
class Walker extends Creature:
	var ticks := 0
	var group: Object
	func _physics_process(delta: float) -> void:
		delta = SimTiers.step(self,delta)
		if delta<=0.0: return
		ticks += 1
	func sim_group() -> Object:
		return group

## A data subject, as a FishBody is to SimTiers: no node, its place, its
## kind's wishes and the members SimTiers reads and writes; it moves along x
## at `pace` each tick it is given.
class Datum extends RefCounted:
	var global_position := Vector3.ZERO
	var sim_tier: SimTiers.Placement
	var head := 0.0
	var spec: CreatureSpec
	var entity: Entity
	var stand_in: Node3D
	var alive := true
	var ticks := 0
	var spent := 0.0
	var spans: Array[int] = []
	## Where and in which physics frame its last tick began.
	var begun := Vector3.ZERO
	var last := -1
	var pace := Vector3.ZERO
	var full := false
	var beat := false
	var group: Object
	func tick(delta: float) -> void:
		delta = SimTiers.step(self,delta)
		if delta<=0.0: return
		ticks += 1
		spent += delta
		spans.append(SimTiers.span_of(self))
		begun = global_position
		last = Engine.get_physics_frames()
		global_position += pace*delta
	func sim_full() -> bool:
		return full
	func sim_group() -> Object:
		return group
	func sim_keeps_beat() -> bool:
		return beat

## Ticks its data subjects each physics tick, at the priority of a creature
## (after SimTiers placed them).
class Driver extends Node:
	var subjects: Array[Datum] = []
	func _physics_process(delta: float) -> void:
		for subject: Datum in subjects: subject.tick(delta)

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
	# The camera looks straight up: nothing on the ground is on screen.
	camera.look_at_from_position(Vector3(0.0,1.0,0.0),Vector3(0.0,10.0,0.0),Vector3.FORWARD)
	camera.make_current()
	tiers = SimTiers.create(func() -> Array: return [player])
	root.add_child(tiers)
	driver = Driver.new()
	root.add_child(driver)
	await _data_tiers()
	await _data_slots()
	await _data_beat()
	await _data_full_rate()
	await _data_groups()
	await _data_leave()
	await _data_released()
	await _fail_safe_data()
	print("SIM TIER DATA TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A walker joined like every creature (ActorContact.enter) at `at`.
func _walker(at: Vector3) -> Walker:
	var walker := Walker.new()
	walker.position = at
	SimTiers.join(walker)
	root.add_child(walker)
	return walker

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

func _free(walkers: Array) -> void:
	for walker: Variant in walkers: (walker as Node).queue_free()
	await _ticks(2)

## A data subject joined like a manager's body (join_data) at `at`, ticked by
## the driver.
func _datum(at: Vector3, pace: float = 0.0) -> Datum:
	var datum := Datum.new()
	datum.pace = Vector3(pace,0.0,0.0)
	datum.global_position = at
	driver.subjects.append(datum)
	tiers.join_data(datum)
	return datum

## The data subjects leave the tiers and the driver.
func _drop(data: Array) -> void:
	for datum: Datum in data:
		tiers.leave_data(datum)
		driver.subjects.erase(datum)
	await _ticks(2)

## The ticks of all the walkers and data together.
func _total(walkers: Array, data: Array) -> int:
	var sum := 0
	for walker: Walker in walkers: sum += walker.ticks
	for datum: Datum in data: sum += datum.ticks
	return sum

func _data_tiers() -> void:
	player = Vector3.ZERO
	var near := _datum(Vector3(0.0,0.0,NEAR_AT),PACE)
	var middle := _datum(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	var frozen := _datum(Vector3(0.0,0.0,FROZEN_AT),PACE)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var from := [near.ticks,middle.ticks,frozen.ticks]
	var stays := frozen.global_position
	await _ticks(FRAMES)
	check(near.ticks-int(from[0])==FRAMES and near.spans.all(func(span: int) -> bool: return span==1),"data near: a tick every physics tick, each its own (%d of %d)" % [near.ticks-int(from[0]),FRAMES])
	check(is_equal_approx(near.spent,float(near.ticks)/float(Engine.physics_ticks_per_second)) and absf(near.global_position.x-PACE*near.spent)<EPS,"data near: each with the physics delta")
	check(middle.ticks-int(from[1])==FRAMES/SimTiers.MIDDLE_EVERY and middle.spans.slice(1).all(func(span: int) -> bool: return span==SimTiers.MIDDLE_EVERY),"data middle: ticks every %d physics ticks with that many ticks' delta" % SimTiers.MIDDLE_EVERY)
	check(absf(middle.global_position.x-PACE*middle.spent)<EPS and absf(near.spent-middle.spent)<=float(SimTiers.MIDDLE_EVERY)/float(Engine.physics_ticks_per_second)+EPS,"data middle: its tick goes as far as its ticks would, as much time passes as for a near one")
	check(frozen.ticks==int(from[2]) and frozen.global_position==stays,"data frozen: beyond the middle it does not tick and stays")
	# The same Placement fields as a node's.
	var placed := middle.sim_tier
	check(placed!=null and placed.tier==SimTiers.Tier.MIDDLE and placed.span==SimTiers.MIDDLE_EVERY and placed.ticked==middle.last and placed.from.is_equal_approx(middle.begun),"data middle: its Placement keeps tier, span, ticked and from as a node's does")
	check(near.sim_tier!=null and near.sim_tier.tier==SimTiers.Tier.NEAR and frozen.sim_tier!=null and frozen.sim_tier.tier==SimTiers.Tier.FROZEN,"data: near and frozen are placed too")
	player = Vector3(0.0,0.0,FROZEN_AT-MIDDLE_AT)
	await _ticks(SimTiers.MIDDLE_EVERY*2+1)
	check(frozen.ticks>int(from[2]) and frozen.spans.all(func(span: int) -> bool: return span<=SimTiers.MIDDLE_EVERY),"data frozen: the player coming nearer wakes it, its ticks no longer than a middle one's")
	player = Vector3.ZERO
	await _drop([near,middle,frozen])

func _data_slots() -> void:
	player = Vector3.ZERO
	var walkers: Array[Walker] = []
	var data: Array[Datum] = []
	for i in range(WALKERS):
		if i%2==0: walkers.append(_walker(Vector3(float(i),0.0,MIDDLE_AT)))
		else: data.append(_datum(Vector3(float(i),0.0,MIDDLE_AT)))
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var per_tick: Array[int] = []
	var before := [_total(walkers,[]),_total([],data)]
	for frame in range(FRAMES):
		var sum := _total(walkers,data)
		await physics_frame
		per_tick.append(_total(walkers,data)-sum)
	check(per_tick.all(func(count: int) -> bool: return count==WALKERS/SimTiers.MIDDLE_EVERY),"data slots: nodes and data share the slots, spread evenly, %d a tick (%s)" % [WALKERS/SimTiers.MIDDLE_EVERY,per_tick.slice(0,6)])
	check(_total(walkers,[])-int(before[0])==walkers.size()*FRAMES/SimTiers.MIDDLE_EVERY and _total([],data)-int(before[1])==data.size()*FRAMES/SimTiers.MIDDLE_EVERY,"data slots: each of them ticks every %d physics ticks" % SimTiers.MIDDLE_EVERY)
	await _free(walkers)
	await _drop(data)

func _data_beat() -> void:
	player = Vector3.ZERO
	var far := _datum(Vector3(0.0,0.0,BEAT_FAR_AT))
	far.beat = true
	var near := _datum(Vector3(0.0,0.0,BEAT_CLOSE_AT))
	near.beat = true
	var plain := _datum(Vector3(BEAT_SIDE_M,0.0,BEAT_FAR_AT))
	var data := [far,near,plain]
	# The camera looks down on all three.
	camera.look_at_from_position(Vector3(0.0,BEAT_CAMERA_M,BEAT_FAR_AT*0.5),Vector3(0.0,0.0,BEAT_FAR_AT*0.5),Vector3.FORWARD)
	check(data.all(func(datum: Datum) -> bool: return SimTiers.on_screen(camera,datum.global_position,SimTiers.DEFAULT_HEAD_M)),"data beat on screen: all three are on screen")
	await _ticks(SETTLE+SimTiers.DECIDE_EVERY)
	var from := [far.ticks,near.ticks,plain.ticks]
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(far.ticks-int(from[0])==2 and far.sim_tier.tier==SimTiers.Tier.MIDDLE,"data beat on screen: a keeper past %.0f m ticks at the middle rate (%d ticks in %d)" % [SimTiers.BEAT_NEAR_M,far.ticks-int(from[0]),SimTiers.MIDDLE_EVERY*2])
	check(near.ticks-int(from[1])==SimTiers.MIDDLE_EVERY*2 and plain.ticks-int(from[2])==SimTiers.MIDDLE_EVERY*2,"data beat on screen: a keeper nearer and a plain one beside the far one tick every physics tick")
	# Off screen (the camera looks up): the same.
	camera.look_at_from_position(Vector3(0.0,1.0,0.0),Vector3(0.0,10.0,0.0),Vector3.FORWARD)
	check(not data.any(func(datum: Datum) -> bool: return SimTiers.on_screen(camera,datum.global_position,SimTiers.DEFAULT_HEAD_M)),"data beat off screen: none of the three is on screen")
	await _ticks(SimTiers.DECIDE_EVERY+SimTiers.MIDDLE_EVERY)
	from = [far.ticks,near.ticks,plain.ticks]
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(far.ticks-int(from[0])==2 and near.ticks-int(from[1])==SimTiers.MIDDLE_EVERY*2 and plain.ticks-int(from[2])==SimTiers.MIDDLE_EVERY*2,"data beat off screen: the far keeper at the middle rate, the near keeper and the plain one at full rate")
	await _drop(data)

func _data_full_rate() -> void:
	player = Vector3.ZERO
	var wish := _datum(Vector3(0.0,0.0,FROZEN_AT))
	wish.full = true
	var boss := _datum(Vector3(2.0,0.0,FROZEN_AT))
	boss.spec = CreatureSpec.new()
	boss.spec.role = CreatureSpec.ROLE_BOSS
	var companion := _datum(Vector3(4.0,0.0,FROZEN_AT))
	companion.entity = Entity.create("test_companion","moosling",1,"nature",EnduringVitals.COMPANION,40.0)
	var plain := _datum(Vector3(-FROZEN_AT,0.0,FROZEN_AT))
	# A fight through the node that stands for it, MobBars tracking that node.
	var anchor := Node3D.new()
	root.add_child(anchor)
	var bars := MobBars.new()
	root.add_child(bars)
	bars.set_process(false)
	MobBars.track(anchor,Entity.create("test@sim_anchor","fadenfuchs",1,"nature","wild",40.0),anchor,1.0,func() -> bool: return fighting)
	var fighter := _datum(Vector3(6.0,0.0,FROZEN_AT))
	fighter.stand_in = anchor
	await _ticks(SETTLE)
	var data := [wish,boss,companion,plain,fighter]
	var from := data.map(func(datum: Datum) -> int: return datum.ticks)
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	var names := ["its kind's wish","a boss","a companion"]
	for i in range(names.size()): check((data[i] as Datum).ticks-int(from[i])==SimTiers.MIDDLE_EVERY*2,"data full rate: %s ticks every physics tick, far as it is" % names[i])
	check(plain.ticks==int(from[3]) and fighter.ticks==int(from[4]),"data full rate: beside them a plain one and one at peace stay frozen far off")
	fighting = true
	await _ticks(SimTiers.DECIDE_EVERY+1)
	var fought := fighter.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(fighter.ticks-fought==SimTiers.MIDDLE_EVERY,"data full rate: one that fights through its node anchor (MobBars.engaged) ticks every physics tick within %d ticks" % SimTiers.DECIDE_EVERY)
	fighting = false
	await _ticks(SimTiers.DECIDE_EVERY+1)
	var rested := fighter.ticks
	await _ticks(SimTiers.MIDDLE_EVERY*2)
	check(fighter.ticks==rested,"data full rate: the fight over, it is frozen again")
	check(SimTiers.full_rate(fighter,{anchor:true}) and not SimTiers.full_rate(fighter,{}) and not SimTiers.full_rate(plain,{anchor:true}),"data full rate: the fight is the node anchor's, in the engaged set or not")
	# An anchor freed under it is no fight and raises nothing.
	var vanished := Node3D.new()
	plain.stand_in = vanished
	vanished.free()
	check(not SimTiers.full_rate(plain,{}),"data full rate: an anchor gone is no fight")
	plain.stand_in = null
	bars.queue_free()
	anchor.queue_free()
	await _drop(data)

func _data_groups() -> void:
	player = Vector3.ZERO
	var school := RefCounted.new()
	var near := _walker(Vector3(0.0,0.0,NEAR_AT))
	var far := _datum(Vector3(0.0,0.0,MIDDLE_AT))
	near.group = school
	far.group = school
	var swarm := RefCounted.new()
	var node_member := _walker(Vector3(0.0,0.0,MIDDLE_AT))
	node_member.group = swarm
	var members: Array[Datum] = []
	for i in range(2):
		var member := _datum(Vector3(float(i+1),0.0,MIDDLE_AT))
		member.group = swarm
		members.append(member)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	var from := far.ticks
	var steps := []
	for frame in range(SimTiers.MIDDLE_EVERY*3):
		await physics_frame
		steps.append([node_member.ticks,members[0].ticks,members[1].ticks])
	check(far.ticks-from==SimTiers.MIDDLE_EVERY*3,"data groups: a data member far off takes its near node member's tier")
	var together := steps.all(func(counts: Array) -> bool: return counts.all(func(count: int) -> bool: return count==int(counts[0])))
	check(together and node_member.ticks>0,"data groups: a node and data members of a middle group tick in the same physics ticks")
	check(near.sim_tier.slot==far.sim_tier.slot and node_member.sim_tier.slot==members[0].sim_tier.slot and node_member.sim_tier.slot==members[1].sim_tier.slot,"data groups: a group's members, node or data, have one slot")
	await _free([near,node_member])
	await _drop([far]+members)

func _data_leave() -> void:
	player = Vector3.ZERO
	var group := RefCounted.new()
	var key := group.get_instance_id()
	var left := _datum(Vector3(0.0,0.0,FROZEN_AT))
	var retired := _datum(Vector3(1.0,0.0,FROZEN_AT))
	var kept := _datum(Vector3(2.0,0.0,FROZEN_AT))
	left.group = group
	retired.group = group
	kept.group = group
	var walker := _walker(Vector3(0.0,0.0,FROZEN_AT))
	await _ticks(SETTLE+SimTiers.DECIDE_EVERY)
	check(left.sim_tier!=null and tiers._data.has(left.get_instance_id()) and tiers._placed.has(left.get_instance_id()) and int(tiers._group_members.get(key,0))==3,"data leave: joined, the subject has its placement and a share of its group")
	# One placement per subject: a second join changes nothing, a node is not taken.
	var placed := left.sim_tier
	tiers.join_data(left)
	tiers.join_data(walker)
	await _ticks(SimTiers.DECIDE_EVERY)
	check(left.sim_tier==placed and not tiers._data.has(walker.get_instance_id()) and tiers._placed.has(walker.get_instance_id()),"data leave: a second join keeps its placement, a node is joined by its group alone")
	# It leaves: no placement, nothing in the registry, its group's share given back, full rate.
	tiers.leave_data(left)
	check(left.sim_tier==null and not tiers._data.has(left.get_instance_id()) and not tiers._placed.has(left.get_instance_id()) and int(tiers._group_members.get(key,0))==2,"data leave: after leave_data no placement, nothing in the registry, its group's share given back")
	var ticks := left.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(left.ticks-ticks==SimTiers.MIDDLE_EVERY and kept.sim_tier.tier==SimTiers.Tier.FROZEN,"data leave: it ticks at full rate again, its former group stays frozen")
	# It is retired (alive false): the same, by the next placement.
	retired.alive = false
	await _ticks(SimTiers.DECIDE_EVERY)
	check(retired.sim_tier==null and not tiers._data.has(retired.get_instance_id()) and not tiers._placed.has(retired.get_instance_id()) and int(tiers._group_members.get(key,0))==1,"data leave: alive false drops it: no placement, nothing in the registry, its group's share given back")
	check(kept.sim_tier!=null and tiers._data.has(kept.get_instance_id()),"data leave: the others are placed as before")
	check(SimTiers.of(tiers)==tiers and SimTiers.of(driver)==tiers,"data leave: the world's SimTiers is found from any node of it")
	var loose := Node.new()
	check(SimTiers.of(loose)==null and SimTiers.of(null)==null,"data leave: a node outside the tree finds none")
	loose.free()
	await _drop([left,retired,kept])
	check(not tiers._group_members.has(key) and not tiers._group_slots.has(key),"data leave: the last member gone, its group's slot goes")
	await _free([walker])

func _data_released() -> void:
	player = Vector3.ZERO
	var far := _datum(Vector3(0.0,0.0,FROZEN_AT),PACE)
	var middle := _datum(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	check(far.sim_tier!=null and middle.sim_tier!=null,"data off: placed while the tiers are on")
	SimTiers.enabled = false
	await _ticks(2)
	var far_ticks := far.ticks
	var middle_ticks := middle.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(far.sim_tier==null and middle.sim_tier==null and far.ticks-far_ticks==SimTiers.MIDDLE_EVERY and middle.ticks-middle_ticks==SimTiers.MIDDLE_EVERY,"data off: the tiers switched off release data subjects too, every one at full rate")
	SimTiers.enabled = true
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	check(tiers._data.has(far.get_instance_id()) and far.sim_tier!=null and far.sim_tier.tier==SimTiers.Tier.FROZEN and middle.sim_tier.tier==SimTiers.Tier.MIDDLE,"data off: switched on again they are placed again (they stayed joined)")
	await _drop([far,middle])

func _fail_safe_data() -> void:
	player = Vector3.ZERO
	var datum := _datum(Vector3(0.0,0.0,MIDDLE_AT),PACE)
	await _ticks(SETTLE+SimTiers.MIDDLE_EVERY)
	tiers.queue_free()
	await _ticks(2)
	var data_ticks := datum.ticks
	await _ticks(SimTiers.MIDDLE_EVERY)
	check(datum.sim_tier==null and datum.ticks-data_ticks==SimTiers.MIDDLE_EVERY,"fail-safe: the tiers gone, a data subject at full rate with no placement")
	driver.subjects.erase(datum)
