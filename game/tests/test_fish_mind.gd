extends SceneTree
## A fish's mind and a school (fish F4, creatures.md §8.1c; user
## 2026-10-24/26), headless in the real app on SwimStage (a lake 2 m deep,
## a basin with its deep part 6 m across), the fish brought in by a
## FishSpawner with its clock and rain set by the test:
##   * a lone fish roams its water: it swims on, turns, never strands;
##   * the same spawn id roams the same way (two spawners side by side);
##   * it flees the player in the water within FishBrain.FLEE_WATER_M, keeps
##     still, swims back to where it fled from and roams on; on the bank it
##     flees a running player within FLEE_BANK_M, not a walking one;
##   * a bottom fish that rests lies on the bed by day and roams by night;
##   * a jumper's chance is higher at dusk and in rain, and a leap wished
##     for is leapt;
##   * a school keeps together, apart and aligned, bursts at a blow into the
##     water and gathers again;
##   * a school lives on in members that swam out of the chunk it came in
##     when that chunk leaves, and its members spawned again join it;
##   * a hungry Frosthecht hunts the school and eats one fish; two bites on
##     one prey in one frame eat it once (regression, Codex 2026-10-26); a
##     snap's lunge keeps clear of a body it cannot dive under, and of one
##     floating over deep water until it is under it (regressions);
##   * a fish left on dry ground vanishes;
##   * the fish cap (user 2026-10-27): a group comes only whole and only
##     while it fits, else it waits; the nearer group takes the farther's
##     place when the player comes near it, and a fish eaten stays gone when
##     its group comes back (regression, 3 fps in a world of many lakes);
##     no group leaves for one that still does not fit, and free places go
##     to a smaller waiting group when the nearest is too big for them
##     (regressions, user 2026-10-29).
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
## The kinds the checks use.
const LONE_KIND := "fish_perch"
const RESTING_KIND := "fish_wels"
const JUMPING_KIND := "fish_trout"
const SCHOOL_KIND := "fish_rudd"
const HUNTING_KIND := "fish_pike"
## Minutes of the day by its parts (SlimeHabitat.part_of_day).
const BY_DAY := 720
const AT_NIGHT := 1320
## Ticks given to roam, to flee and come back, to lie down, to leap, for a
## school to form, burst and gather, for a hunt, for a stranded fish (20 s,
## 10 s, the flee time, 25 s, 10 s, 8 s, 15 s, 1 s, 25 s, 15 s, 1 s).
const ROAM_TICKS := 20*FPS
const TWIN_TICKS := 10*FPS
const FLEE_TICKS := int(FishBrain.FLEE_S*FPS)
const BACK_TICKS := 25*FPS
const REST_TICKS := 10*FPS
const LEAP_TICKS := 8*FPS
const SCHOOL_TICKS := 15*FPS
const BURST_TICKS := FPS
const GATHER_TICKS := 25*FPS
const HUNT_TICKS := 15*FPS
const SNAP_TICKS := FPS
## The snap's body stands this far onto the shelf, the Frosthecht starts
## this far before it (m); the body's radius and height (m).
const SNAP_MOB_IN := 0.25
const SNAP_FROM := 1.6
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 1.2
const STRANDED_TICKS := 2*FPS
## The cap's test: a cap of two groups' worth less two, groups of four, a
## margin within the basin's and the lake's distance (about 17 m).
const CAP_TEST := 6
const CAP_GROUP := 4
const CAP_MARGIN_M := 4.0
## The fit's test: a group too big for the free places, and a small one.
const BIG_GROUP := 5
const SMALL_GROUP := 2
## The player is held the balance time and about 0.1 s over (5 ticks at 60 Hz,
## 3 at 30 Hz).
const CAP_TICKS := int(FishSpawner.BALANCE_S*FPS)+3
## A school keeps within this of its middle (m) and this aligned (the mean
## facing's length); it has burst when its spread grew by BURST_GROWTH.
const SCHOOL_KEEP_M := 2.5
const SCHOOL_ALIGN := 0.5
const BURST_GROWTH := 1.3
## The members of the test school, how far a lone fish must roam (m), how
## far apart the bank's walk is stepped (m/s), the height tolerance (m).
const SCHOOL_SIZE := 10
const ROAM_M := 2.0
const WALK_SPEED := 1.0
const RUN_SPEED := 4.5
const HEIGHT_TOLERANCE := 0.03

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript
var spawner: FishSpawner
var _serial := 0
## The group the last _school brought.
var _last_group: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	await _start()
	if failures==0:
		await _check_roam()
		await _check_twins()
		await _check_flee()
		await _check_bank()
		await _check_rest()
		await _check_jump()
		await _check_school()
		await _check_school_kept()
		await _check_hunt()
		await _check_two_bites()
		await _check_snap_clear()
		await _check_snap_under()
		await _check_stranded()
		await _check_cap()
		await _check_cap_fit()
	await _end()

func _start() -> void:
	_stage = load(STAGE)
	app = Node3D.new()
	app.set_script(load(STAGE_APP))
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	app.begin()
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.started or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started and app.world_root.get_script()==_stage,"the stage is open and play has started")
	spawner = _spawner()
	_park_player()

func _end() -> void:
	if app!=null:
		for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
			player.call("stop")
		app.queue_free()
	app = null
	_stage = null
	var quiet_from := Time.get_ticks_msec()
	var frame := 0
	while frame<QUIET_FRAMES or Time.get_ticks_msec()-quiet_from<QUIET_MSEC:
		frame += 1
		await process_frame
	print("FISH MIND TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the checks -------------------------------------------------------------------

## A lone fish roams the basin: it swims on, turns, never strands.
func _check_roam() -> void:
	var fish: Variant = _one(spawner,LONE_KIND,_deep())
	var start = fish.global_position
	var noted := [0]
	fish.swim.stranded.connect(func(_at: Vector3) -> void: noted[0] += 1)
	var travelled := 0.0
	var turns := 0
	var facing = fish.facing
	var always_in := true
	for tick in range(ROAM_TICKS):
		var before = fish.global_position
		await physics_frame
		travelled += Vector2(fish.global_position.x-before.x,fish.global_position.z-before.z).length()
		if fish.facing!=facing:
			turns += 1
			facing = fish.facing
		always_in = always_in and fish.swim.takes(fish.global_position)
	check(travelled>=ROAM_M and turns>=2,"a lone fish roams its water (%.1f m, %d turns, from %s)" % [travelled,turns,start])
	check(always_in and noted[0]==0,"it never leaves the water nor strands")
	_clear(spawner)

## Two spawners bring the same spawn id to the same place: they roam alike.
func _check_twins() -> void:
	var other := _spawner()
	var group := _group(LONE_KIND,[_deep()],"twin")
	var first: Variant = spawner.spawn_group("twins",group)[0]
	var second: Variant = other.spawn_group("twins",group)[0]
	var same := true
	for tick in range(TWIN_TICKS):
		await physics_frame
		same = same and first.global_position==second.global_position and first.wanted_mode==second.wanted_mode
	check(same,"the same spawn id roams the same way (%s, %s)" % [first.global_position,second.global_position])
	_clear(spawner)
	FishFixture.remove(other)

## The player in the water scares it off; once calm it swims back and roams on.
func _check_flee() -> void:
	var fish: Variant = _one(spawner,LONE_KIND,_deep())
	await _ticks(2)
	var start = fish.global_position
	app.player.global_position = Vector3(start.x+FishBrain.FLEE_WATER_M*0.6,0.0,start.z)
	var fled := false
	var near := INF
	for tick in range(FLEE_TICKS):
		await physics_frame
		fled = fled or (fish.mind.state==FishBrain.Mind.FLEE and fish.wanted_mode==FishSwim.SPRINT)
		if tick==0: near = _flat(fish.global_position,app.player.global_position)
	var away := _flat(fish.global_position,app.player.global_position)
	check(fled and away>near,"the player in the water near scares it off at a sprint (%.2f m to %.2f m off)" % [near,away])
	_park_player()
	var seen := {}
	for tick in range(BACK_TICKS):
		await physics_frame
		seen[fish.mind.state] = true
		if seen.has(FishBrain.Mind.RETURN) and fish.mind.state==FishBrain.Mind.ROAM: break
	check(seen.has(FishBrain.Mind.CALM) and seen.has(FishBrain.Mind.RETURN) and fish.mind.state==FishBrain.Mind.ROAM,"it keeps still, swims back and roams on (%s)" % [seen.keys()])
	check(Vector2(fish.global_position.x-fish.mind.fled_from.x,fish.global_position.z-fish.mind.fled_from.z).length()<=FishBrain.RETURN_M+0.5 or not seen.has(FishBrain.Mind.RETURN),"it came back to where it fled from")
	_clear(spawner)

## On the bank a running player scares it off, a walking one does not.
func _check_bank() -> void:
	var basin := SwimStage.basin_rect()
	var fish: Variant = _one(spawner,LONE_KIND,Vector3(basin.end.x-1.5,-1.0,basin.end.y-1.6))
	await _ticks(2)
	fish.mind.state = FishBrain.Mind.CALM
	fish.mind.calm_s = INF
	var bank_z := basin.end.y+0.8
	var walked := await _walk(fish,bank_z,WALK_SPEED)
	check(not walked,"a player walking on the bank does not scare it")
	var ran := await _walk(fish,bank_z,RUN_SPEED)
	check(ran,"a player running on the bank within %.0f m does" % FishBrain.FLEE_BANK_M)
	_park_player()
	_clear(spawner)

## A resting kind lies on the bed by day and roams by night.
func _check_rest() -> void:
	spawner.clock = func() -> int: return BY_DAY
	var fish: Variant = _one(spawner,RESTING_KIND,_deep())
	await _ticks(REST_TICKS)
	var bed = fish.swim.column(fish.global_position).y
	check(fish.mind.state==FishBrain.Mind.REST and fish.shown_clip()==FishSwim.REST and absf(fish.global_position.y-(bed+fish.swim.belly()+FishSwim.BELLY_CLEARANCE))<=HEIGHT_TOLERANCE,"by day a resting kind lies on the bed")
	spawner.clock = func() -> int: return AT_NIGHT
	await _ticks(REST_TICKS/4)
	check(fish.mind.state==FishBrain.Mind.ROAM,"by night it roams")
	spawner.clock = func() -> int: return BY_DAY
	_clear(spawner)

## A jumper leaps more at dusk and in rain, and leaps when it wishes to.
func _check_jump() -> void:
	var day := FishBrain.jump_chance(SlimeHabitat.DAY,false)
	check(is_equal_approx(day,FishBrain.JUMP_PER_S) and FishBrain.jump_chance(SlimeHabitat.DUSK,false)>day and FishBrain.jump_chance(SlimeHabitat.DAY,true)>day,"a jumper's chance is about once a minute, more at dusk and in rain")
	var fish: Variant = _one(spawner,JUMPING_KIND,_deep())
	await _ticks(2)
	fish.mind.jump_wish_s = FishBrain.JUMP_WISH_S
	var leapt := false
	for tick in range(LEAP_TICKS):
		await physics_frame
		leapt = leapt or fish.swim.jump!=FishSwim.Jump.NONE
	check(leapt,"a leap wished for rises to the surface and is leapt")
	_clear(spawner)

## A school keeps together, apart and aligned; a blow into the water bursts it; it gathers again.
func _check_school() -> void:
	var school := _school()
	await _ticks(SCHOOL_TICKS)
	var formed := _spread(school)
	check(formed<=SCHOOL_KEEP_M and _alignment(school)>=SCHOOL_ALIGN,"a school keeps together and aligned (spread %.2f m, alignment %.2f)" % [formed,_alignment(school)])
	check(_nearest(school)>0.0,"its members keep apart (nearest %.3f m)" % _nearest(school))
	spawner._on_blow_landed({"at":_middle(school)},{})
	await _ticks(BURST_TICKS)
	var burst := _spread(school)
	check(burst>=formed*BURST_GROWTH,"a blow into the water bursts it (spread %.2f m to %.2f m)" % [formed,burst])
	var gathered := INF
	for tick in range(GATHER_TICKS):
		await physics_frame
		gathered = _spread(school)
		if gathered<=SCHOOL_KEEP_M and tick>FPS*int(FishBrain.FLEE_S+FishBrain.CALM_S.y): break
	check(gathered<=SCHOOL_KEEP_M,"it gathers again (spread %.2f m)" % gathered)
	_clear(spawner)

## A hungry Frosthecht hunts the school and eats one fish.
func _check_hunt() -> void:
	var school := _school()
	await _ticks(FPS)
	var pike: Variant = _one(spawner,HUNTING_KIND,_deep()+Vector3(-2.0,0.0,-1.5))
	pike.mind.hunger_s = 0.0
	var eaten := [0]
	spawner.ate.connect(func(_at: Vector3) -> void: eaten[0] += 1)
	var hunted := false
	for tick in range(HUNT_TICKS):
		await physics_frame
		hunted = hunted or pike.mind.state==FishBrain.Mind.HUNT
		if eaten[0]>0: break
	await physics_frame
	var left := school.filter(func(fish: Variant) -> bool: return FishSpawner.alive(fish)).size()
	check(hunted and eaten[0]==1 and left==SCHOOL_SIZE-1 and spawner.fishes.size()==SCHOOL_SIZE,"a hungry Frosthecht hunts the school and eats one (%d eaten, %d left)" % [eaten[0],left])
	check(pike.mind.state==FishBrain.Mind.ROAM and pike.mind.hunger_s>0.0,"fed, it roams on until it is hungry again")
	_clear(spawner)

## A school lives on in its members that swam into another chunk when the
## chunk it came in leaves; its members spawned again join that school.
func _check_school_kept() -> void:
	var school := _school()
	var kept = school[0].mind.school
	var basin_key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(_deep()))
	var lake := SwimStage.lake_rect().get_center()
	for index in range(3): school[index].global_position = Vector3(lake.x+0.4*float(index),-1.0,lake.y)
	spawner.on_evicted(basin_key)
	await physics_frame
	var left := school.filter(func(fish: Variant) -> bool: return FishSpawner.alive(fish))
	check(left.size()==3 and spawner.schools.values().has(kept),"its members out of the evicted chunk live on, and so does their school (%d)" % left.size())
	var again := spawner.spawn_group("test",_last_group)
	var members = kept.members.filter(func(fish: Variant) -> bool: return FishSpawner.alive(fish)).size()
	check(again.size()==SCHOOL_SIZE-3 and again.all(func(fish: Variant) -> bool: return fish.mind.school==kept) and members==SCHOOL_SIZE,"its members spawned again join that school (%d, %d members)" % [again.size(),members])
	_clear(spawner)

## Two predators biting one prey in the same frame eat it once.
func _check_two_bites() -> void:
	var prey: Variant = _one(spawner,SCHOOL_KIND,_deep())
	var first: Variant = _one(spawner,HUNTING_KIND,_deep()+Vector3(-1.0,0.0,0.0))
	var second: Variant = _one(spawner,HUNTING_KIND,_deep()+Vector3(1.0,0.0,0.0))
	var eaten := [0]
	spawner.ate.connect(func(_at: Vector3) -> void: eaten[0] += 1)
	for hunter: Variant in [first,second]:
		hunter.mind.state = FishBrain.Mind.HUNT
		hunter.mind.prey = weakref(FishSpawner.body_of(prey))
	first.mind._on_bit(prey.global_position)
	second.mind._on_bit(prey.global_position)
	check(eaten[0]==1 and first.mind.state==FishBrain.Mind.ROAM and second.mind.state==FishBrain.Mind.HUNT,"two bites on one prey in one frame eat it once and feed one (%d eaten)" % eaten[0])
	_clear(spawner)

## A snap's lunge keeps clear of a body standing on the shelf (water too
## shallow to dive under): never past the body's edge.
func _check_snap_clear() -> void:
	var shelf := SwimStage.shelf_rect()
	var pike: Variant = _one(spawner,HUNTING_KIND,Vector3(shelf.get_center().x,-1.0,shelf.position.y+SNAP_MOB_IN-SNAP_FROM))
	pike.mind = null
	pike.turn_to(OctantFacing.from_world(Vector3.BACK,pike.facing))
	var spot = Vector3(pike.global_position.x,0.0,shelf.position.y+SNAP_MOB_IN)
	var mob := _bare_mob(Vector3(spot.x,pike.swim.column(spot).y,spot.z))
	pike.wanted_way = Vector3.BACK
	pike.wanted_mode = FishSwim.SPRINT
	pike.velocity = pike.swim.forward()*pike.swim.pace_of(FishSwim.SPRINT)
	check(pike.swim.snap(),"the Frosthecht snaps at a sprint toward a body on the shelf")
	var nearest := INF
	for tick in range(SNAP_TICKS):
		await physics_frame
		nearest = minf(nearest,_flat(pike.global_position,spot))
	var edge = MOB_RADIUS+pike.swim.length()*0.5
	check(nearest>=edge-HEIGHT_TOLERANCE,"its snap's lunge keeps clear of the body (nearest %.3f m, edge %.3f m)" % [nearest,edge])
	mob.queue_free()
	_clear(spawner)

## A snap's lunge toward a body floating over deep water at its own height:
## it never passes into the body; it closes no further than its edge until it
## is under it.
func _check_snap_under() -> void:
	var start = _deep()+Vector3(-2.5,0.0,-1.0)
	var pike: Variant = _one(spawner,HUNTING_KIND,start)
	pike.mind = null
	pike.turn_to(OctantFacing.from_world(Vector3.RIGHT,pike.facing))
	var spot = pike.global_position+Vector3.RIGHT*SNAP_FROM
	var mob := _bare_mob(Vector3(spot.x,pike.global_position.y,spot.z))
	pike.wanted_way = Vector3.RIGHT
	pike.wanted_mode = FishSwim.SPRINT
	pike.velocity = pike.swim.forward()*pike.swim.pace_of(FishSwim.SPRINT)
	check(pike.swim.snap(),"the Frosthecht snaps at a sprint toward a body floating at its height")
	var inside := false
	var under := false
	for tick in range(SNAP_TICKS*4):
		await physics_frame
		var flat := _flat(pike.global_position,spot)
		if flat<MOB_RADIUS+pike.swim.length()*0.5 and pike.global_position.y+pike.swim.back()>mob.global_position.y: inside = true
		under = under or (flat<MOB_RADIUS and pike.global_position.y+pike.swim.back()<mob.global_position.y)
	check(not inside,"it never passes into the body: it dives under it first (passed under: %s)" % under)
	mob.queue_free()
	_clear(spawner)

## A fish left on dry ground vanishes.
func _check_stranded() -> void:
	var fish: Variant = _one(spawner,LONE_KIND,_deep())
	await _ticks(2)
	fish.global_position = Vector3(4.0,0.2,4.0)
	await _ticks(STRANDED_TICKS)
	check(not FishSpawner.alive(fish) and spawner.fishes.is_empty(),"a fish left on dry ground vanishes")
	_clear(spawner)

## The fish cap: group A (the basin) comes, group B (the lake) waits whole;
## next to the lake B takes A's place, back at the basin A takes B's, and a
## B fish eaten stays gone when B comes again.
func _check_cap() -> void:
	spawner.cap = CAP_TEST
	spawner.swap_margin_m = CAP_MARGIN_M
	var lake := SwimStage.lake_rect().get_center()
	var basin_spots := []
	var lake_spots := []
	for index in range(CAP_GROUP):
		basin_spots.append(_deep()+Vector3(0.4*float(index)-0.6,0.0,0.0))
		lake_spots.append(Vector3(lake.x+0.4*float(index)-0.6,-1.0,lake.y))
	var group_a := _group(LONE_KIND,basin_spots,"capa")
	var group_b := _group(LONE_KIND,lake_spots,"capb")
	var came_a := spawner.spawn_group("test",group_a)
	var came_b := spawner.spawn_group("test",group_b)
	check(came_a.size()==CAP_GROUP and came_b.is_empty() and spawner.fishes.size()==CAP_GROUP and spawner.waiting.has(str(group_b.id)),"under the cap the first group comes whole, the next waits whole (%d, %d)" % [came_a.size(),came_b.size()])
	await _stand(Vector3(lake.x,0.0,lake.y-3.0))
	var swimming := _swimming_groups()
	check(swimming==[str(group_b.id)] and spawner.waiting.has(str(group_a.id)) and spawner.fishes.size()==CAP_GROUP,"next to the lake its group takes the basin group's place (%s)" % [swimming])
	var eaten_id := str((group_b.members[0] as Dictionary).spawn_id)
	check(spawner.eat(spawner.fishes[eaten_id]),"a lake fish is eaten")
	await _stand(_deep()+Vector3(0.0,1.0,-3.0))
	swimming = _swimming_groups()
	check(swimming==[str(group_a.id)] and spawner.waiting.has(str(group_b.id)),"back at the basin its group comes back for the lake's (%s)" % [swimming])
	await _stand(Vector3(lake.x,0.0,lake.y-3.0))
	check(_swimming_groups()==[str(group_b.id)] and spawner.fishes.size()==CAP_GROUP-1 and not spawner.fishes.has(eaten_id),"the lake group comes again without its fish eaten (%d)" % spawner.fishes.size())
	spawner.on_evicted("test")
	check(spawner.waiting.is_empty(),"its chunk leaving takes the waiting group with it")
	spawner.cap = FishSpawner.MAX_FISH
	spawner.swap_margin_m = FishSpawner.SWAP_MARGIN_M
	_clear(spawner)

## The cap's fit (regressions, user 2026-10-29): with four lake fish under
## a cap of four, a big lake group and a small basin group wait; under a cap
## of six the big one is too big for the two free places, so the small one
## takes them; then the big one, nearer the player by far, does not take
## the small group's place, as it would not fit even then.
func _check_cap_fit() -> void:
	var lake := SwimStage.lake_rect().get_center()
	var lake_spots := []
	for index in range(CAP_GROUP): lake_spots.append(Vector3(lake.x+0.4*float(index)-0.6,-1.0,lake.y))
	var big_spots := []
	for index in range(BIG_GROUP): big_spots.append(Vector3(lake.x+0.4*float(index)-0.8,-1.0,lake.y+0.8))
	var small_spots := []
	for index in range(SMALL_GROUP): small_spots.append(_deep()+Vector3(0.4*float(index),0.0,0.0))
	spawner.cap = CAP_GROUP
	spawner.swap_margin_m = CAP_MARGIN_M
	var swimming := _group(LONE_KIND,lake_spots,"fitlake")
	var big := _group(LONE_KIND,big_spots,"fitbig")
	var small := _group(LONE_KIND,small_spots,"fitsmall")
	spawner.spawn_group("test",swimming)
	spawner.spawn_group("test",big)
	spawner.spawn_group("test",small)
	check(spawner.fishes.size()==CAP_GROUP and spawner.waiting.has(str(big.id)) and spawner.waiting.has(str(small.id)),"under a cap of %d the big and the small group wait" % CAP_GROUP)
	spawner.cap = CAP_TEST
	await _stand(Vector3(lake.x,0.0,lake.y-3.0))
	var groups := _swimming_groups()
	check(groups.has(str(small.id)) and spawner.waiting.has(str(big.id)) and spawner.fishes.size()==CAP_TEST,"the small group takes the free places the nearest, too big, cannot (%s)" % [groups])
	await _stand(Vector3(lake.x,0.0,lake.y-3.0))
	groups = _swimming_groups()
	check(groups.has(str(small.id)) and groups.has(str(swimming.id)) and spawner.waiting.has(str(big.id)) and spawner.fishes.size()==CAP_TEST,"no group leaves for one that would not fit even then (%s)" % [groups])
	spawner.on_evicted("test")
	spawner.cap = FishSpawner.MAX_FISH
	spawner.swap_margin_m = FishSpawner.SWAP_MARGIN_M
	_clear(spawner)

# --- helpers --------------------------------------------------------------------

## The player stands at `at` for the cap's turn (held there each tick).
func _stand(at: Vector3) -> void:
	for tick in range(CAP_TICKS):
		app.player.global_position = at
		app.player.velocity = Vector3.ZERO
		await physics_frame

## The groups with a fish swimming, sorted.
func _swimming_groups() -> Array:
	var groups := []
	for id: String in spawner.fishes:
		if FishSpawner.alive(spawner.fishes[id]) and not groups.has(FishSpawner.group_of(id)): groups.append(FishSpawner.group_of(id))
	groups.sort()
	return groups


func _spawner() -> FishSpawner:
	var made := FishSpawner.new()
	made.player = app.player
	made.clock = func() -> int: return BY_DAY
	app.world_root.add_child(made)
	return made

## The middle of the basin's deep part, at its middle depth.
func _deep() -> Vector3:
	var basin := SwimStage.basin_rect()
	return Vector3(basin.position.x+float(SwimStage.RAMP+SwimStage.DEEP/2)*TerrainEdits.COLUMN_METRES,-1.0,basin.get_center().y-0.5)

func _group(kind: String, spots: Array, tag: String) -> Dictionary:
	_serial += 1
	var members = []
	for index in range(spots.size()):
		var at: Vector3 = spots[index]
		members.append({"spawn_id":"fish@%s%d:0:%d" % [tag,_serial if tag!="twin" else 0,index],"x":at.x,"z":at.z,"size":1.0})
	return {"id":"fish@%s%d:0" % [tag,_serial if tag!="twin" else 0],"kind":kind,"form":str((Fish.traits_of(kind).forms as Array)[0]),"members":members}

func _one(into: FishSpawner, kind: String, at: Vector3) -> Variant:
	var came := into.spawn_group("test",_group(kind,[at],"one"))
	check(came.size()==1,"%s comes at %s" % [kind,at])
	return came[0] if not came.is_empty() else null

## A school of SCHOOL_SIZE in the basin's deep part.
func _school() -> Array:
	var spots := []
	for index in range(SCHOOL_SIZE): spots.append(_deep()+Vector3(0.3*float(index%4)-0.45,0.0,0.3*float(index/4)-0.3))
	_last_group = _group(SCHOOL_KIND,spots,"school")
	var came := spawner.spawn_group("test",_last_group)
	check(came.size()==SCHOOL_SIZE and came.all(func(fish: Variant) -> bool: return fish.mind.school!=null and fish.mind.school==came[0].mind.school),"a school of %d comes as one" % SCHOOL_SIZE)
	return came

func _middle(school: Array) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for fish: Variant in school:
		if not FishSpawner.alive(fish): continue
		sum += fish.global_position
		count += 1
	return sum/float(maxi(count,1))

func _spread(school: Array) -> float:
	var middle := _middle(school)
	var most := 0.0
	for fish: Variant in school:
		if FishSpawner.alive(fish): most = maxf(most,Vector2(fish.global_position.x-middle.x,fish.global_position.z-middle.z).length())
	return most

func _alignment(school: Array) -> float:
	var sum := Vector3.ZERO
	var count := 0
	for fish: Variant in school:
		if not FishSpawner.alive(fish): continue
		sum += fish.swim.forward()
		count += 1
	return sum.length()/float(maxi(count,1))

func _nearest(school: Array) -> float:
	var least := INF
	for a: Variant in school:
		for b: Variant in school:
			if a==b or not FishSpawner.alive(a) or not FishSpawner.alive(b): continue
			least = minf(least,a.global_position.distance_to(b.global_position))
	return least

## The player walks along the bank at `speed`, past the fish; whether it fled.
func _walk(fish: Variant, bank_z: float, speed: float) -> bool:
	var basin := SwimStage.basin_rect()
	var x := basin.end.x-4.0
	var fled := false
	fish.mind.state = FishBrain.Mind.CALM
	for tick in range(int(4.0/speed*FPS)):
		x += speed/FPS
		app.player.global_position = Vector3(x,0.0,bank_z)
		app.player.velocity = Vector3.ZERO
		await physics_frame
		fled = fled or fish.mind.state==FishBrain.Mind.FLEE
	return fled

func _clear(into: FishSpawner) -> void:
	into.clear()
	_park_player()

## A bare mob at `at`: a body of the actors' group with its radius and a capsule.
func _bare_mob(at: Vector3) -> Node3D:
	var mob := Node3D.new()
	mob.name = "BareMob"
	mob.add_to_group(ActorContact.GROUP)
	mob.set_meta(ActorContact.RADIUS_META,MOB_RADIUS)
	var capsule := CapsuleShape3D.new()
	capsule.radius = MOB_RADIUS
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	mob.add_child(shape)
	mob.position = at
	app.world_root.add_child(mob)
	return mob

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame

## The player stands far off on dry ground.
func _park_player() -> void:
	app.player.global_position = Vector3(56.0,0.0,56.0)
