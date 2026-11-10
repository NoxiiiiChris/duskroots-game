extends SceneTree
## The mobs' part of swimming (movement package II; user 2026-10-23/24/25),
## headless in the real app on SwimStage with a bare mob body (a capsule
## through an ActorContact, its mind replaced by a wanted way each tick):
##   * walking at the lake, deep water's lid holds it;
##   * shoved in, it floats sunk (two thirds of its height under), paddles
##     ashore whatever its mind wants, stands there and the lids hold it
##     again;
##   * a bank whose way through the water is blocked (a rock, a wall) is
##     passed over for a free one; a bank it cannot climb out onto (something
##     stands on it) is given up after a while for the next;
##   * a real Slime (SlimeMotion and SlimeBrain, no water form) shoved in
##     hops ashore by its own clips, and chasing a foe in a filled pit it
##     stops before it swims; a real Kiesel-Molch struck by the player in
##     deep water plays its hurt clip, paddles ashore with its slowest gait
##     and takes up its mind again there;
##   * a flier aloft passes over deep water; a body gone frees its contact
##     and its water state;
##   * by itself it takes no step into a filled pit's deep part (no lids);
##   * a water form passes the lid and floats at the surface, its own mind
##     steering, without paddling ashore;
##   * dry ground and lava hold no swimmer;
##   * under water a creature's sprite is tinted like the swimming player:
##     every creature shader takes the water line, which is the surface
##     while the body swims (dr_creature_water, ActorWater.surface_line).
##
## Run with `--fixed-fps 30` (one physics tick per frame).

const STAGE_APP := "res://tests/fixtures/swim_stage_app.gd"
const STAGE := "res://tests/fixtures/swim_stage.gd"
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
const DELTA := 1.0/FPS
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const QUIET_MSEC := 600
const MOB_RADIUS := 0.3
const MOB_HEIGHT := 0.8
const WALK := 1.0
const SHOVE := 7.0
## Ticks a walk, a swim ashore and a settle are given (3 s, 20 s, 1/3 s).
const WALK_TICKS := 3*FPS
const SWIM_TICKS := 20*FPS
const SETTLE_TICKS := FPS/3
## Every shader a creature is drawn with (CreatureLookProfile's sets).
const TINT_SHADERS: Array[String] = ["res://art/shaders/character/dr_creature_crack_glow.gdshader","res://art/shaders/character/dr_creature_crack_halo.gdshader",
	"res://art/shaders/character/dr_creature_palette_ramp.gdshader","res://art/shaders/character/dr_creature_unlit.gdshader",
	"res://art/shaders/character/dr_creature_fire_glow.gdshader","res://art/shaders/character/dr_creature_fire_fringe.gdshader",
	"res://art/shaders/character/dr_creature_fx_glow.gdshader","res://art/shaders/character/dr_creature_fire_fx_glow.gdshader",
	"res://art/shaders/character/dr_creature_fire_fx_fringe.gdshader"]
## How close the float comes to its height (m).
const FLOAT_TOLERANCE := 0.06
## Where in the lake a swimmer starts for the blocked-bank checks (m east of
## its west bank), and the blocks: a wall in the water before that bank, a
## block set on the bank a swimmer heads for (its size and top; like a rock
## it stands on the bed).
const NEAR_BANK := 1.0
const WALL_IN_WATER := Vector3(0.45,0.0,0.0)
const WALL_SIZE := Vector3(0.2,4.0,2.4)
const BLOCK_SIZE := Vector3(1.0,3.5,1.0)
const BLOCK_TOP := 1.0
## The swimmer held off at a blocked bank starts this far into the lake (m
## east of its west edge).
const NEAR_BLOCK := 0.6
## How far a slime chasing into a filled pit comes on before it stops (m).
const CHASE_MIN := 0.5
const SLIME_ELEMENT := "nature"
const SLIME_SEED := 7
const NEWT_KIND := "kieselmolch"
## When the newt in the lake is struck (ticks after it is set in), the
## blow's damage, and how long it is watched ashore (ticks). The ticks are
## 1/6 s and 2 s.
const STRIKE_AFTER := FPS/6
const STRIKE_DAMAGE := 1.0
const RESUME_TICKS := 2*FPS

var checks := 0
var failures := 0
var app: Node
var _stage: GDScript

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
		await _check_lid_holds()
		await _check_shoved_in()
		await _check_way_blocked()
		await _check_bank_blocked()
		await _check_slime()
		await _check_fragment_mob()
		await _check_flier()
		await _check_released()
		await _check_filled_pit()
		await _check_water_form()
		_check_no_swim_ground()
		_check_tint_shaders()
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
	# The player stands far away, out of the mobs' way.
	app.player.position = Vector3(56.0,0.0,56.0)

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
	print("MOB WATER TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

# --- the checks -------------------------------------------------------------------

## Walking at the lake: the lid holds it.
func _check_lid_holds() -> void:
	var lake := SwimStage.lake_rect()
	var mob := _mob(Vector3(lake.position.x-1.0,0.0,lake.get_center().y),false)
	await _walk(mob,Vector3.RIGHT*WALK,WALK_TICKS)
	check(mob.body.position.x<lake.position.x and not mob.water.swimming,"a mob walking at the lake is held by its lid (x %.2f)" % mob.body.position.x)
	check(mob.body.collision_mask&PhysicsLayers.DEEP_WATER!=0,"a walking mob's mask holds deep water's lids")
	_drop(mob)

## Shoved in: it floats sunk, paddles ashore against its mind, stands, the
## lids hold it again.
func _check_shoved_in() -> void:
	var lake := SwimStage.lake_rect()
	var mob := _mob(Vector3(lake.position.x-0.5,0.0,lake.get_center().y),false)
	await _ticks(SETTLE_TICKS)
	mob.launch(Vector3.RIGHT*SHOVE)
	check(mob.body.collision_mask&PhysicsLayers.DEEP_WATER==0,"a shove opens deep water's lids")
	var swam := false
	var float_right := true
	var afloat := false
	var paddled := false
	var ashore := false
	for tick in range(SWIM_TICKS):
		# Its mind wants to go on into the lake; the water takes it ashore.
		await _step(mob,Vector3.RIGHT*WALK)
		if mob.water.swimming and not mob.airborne():
			swam = true
			if absf(mob.water.float_y-(0.0-MOB_HEIGHT*ActorWater.SINK_SHARE))>FLOAT_TOLERANCE: float_right = false
			if absf(mob.body.global_position.y-mob.water.float_y)<=FLOAT_TOLERANCE: afloat = true
			if mob.paddling() and mob.shore_way()!=Vector3.ZERO: paddled = true
			if absf(mob.water.surface_line()-0.0)>FLOAT_TOLERANCE: float_right = false
		elif swam and not mob.airborne():
			ashore = true
			break
	check(swam,"shoved in, the mob swims")
	check(float_right and afloat,"it floats two thirds of its height under the surface")
	check(paddled,"it paddles ashore whatever its mind wants")
	check(ashore and absf(mob.body.global_position.y)<=FLOAT_TOLERANCE,"it hops out onto the bank and stands there (%s)" % mob.body.global_position)
	# Its mind takes it away from the lake: out of the lid, the lids hold it again.
	await _walk(mob,Vector3.LEFT*WALK,WALK_TICKS/2)
	check(mob.body.collision_mask&PhysicsLayers.DEEP_WATER!=0 and mob.body.global_position.x<lake.position.x-MOB_RADIUS,"away from the lake, the lids hold it again (%s)" % mob.body.global_position)
	await _walk(mob,Vector3.RIGHT*WALK,WALK_TICKS/2)
	check(not mob.water.swimming and mob.body.global_position.x<lake.position.x,"walking back at the lake, the lid holds it (x %.2f)" % mob.body.global_position.x)
	_drop(mob)

## A wall in the water blocks the way to the nearest bank: it heads for a
## free one and climbs out there.
func _check_way_blocked() -> void:
	var lake := SwimStage.lake_rect()
	var west := Vector3(lake.position.x,0.0,lake.get_center().y)
	var wall := _block(west+WALL_IN_WATER,WALL_SIZE)
	var mob := _mob(west+Vector3.RIGHT*NEAR_BANK,false)
	await _walk(mob,Vector3.ZERO,2)
	var shore := mob.water.shore()
	check(mob.paddling() and not is_nan(shore.x) and shore.x>wall.global_position.x,"the bank behind a wall in the water is passed over for a free one (%s)" % shore)
	var out := await _swim_out(mob)
	check(out and mob.body.global_position.x>wall.global_position.x,"it climbs out onto the free bank (%s)" % mob.body.global_position)
	_drop(mob)
	wall.queue_free()

## A block set on the bank it heads for (after it chose it) holds it off:
## after a while it gives that bank up for another and climbs out there.
func _check_bank_blocked() -> void:
	var lake := SwimStage.lake_rect()
	var mob := _mob(Vector3(lake.position.x+NEAR_BLOCK,0.0,lake.get_center().y),false)
	await _walk(mob,Vector3.ZERO,2)
	var first := mob.water.shore()
	check(not is_nan(first.x),"it heads for a bank (%s)" % first)
	var block := _block(Vector3(first.x,BLOCK_TOP-BLOCK_SIZE.y*0.5,first.z),BLOCK_SIZE)
	var other := false
	var out := false
	for tick in range(SWIM_TICKS*2):
		await _step(mob,Vector3.ZERO)
		var shore := mob.water.shore()
		if mob.water.swimming and not is_nan(shore.x) and Vector2(shore.x-first.x,shore.z-first.z).length()>ActorWater.SHORE_STEP: other = true
		if other and not mob.water.swimming and not mob.airborne():
			out = true
			break
	var exit := mob.body.global_position
	check(other,"held off at the blocked bank, it gives it up for another")
	check(out and Vector2(exit.x-first.x,exit.z-first.z).length()>BLOCK_SIZE.x*0.5,"it climbs out at the other bank (%s)" % exit)
	_drop(mob)
	block.queue_free()

## A real Slime: shoved in it hops ashore by its own clips (its body's way
## through its contact); chasing a foe in a filled pit it stops before it
## swims.
func _check_slime() -> void:
	var lake := SwimStage.lake_rect()
	var foe := Node3D.new()
	app.world_root.add_child(foe)
	foe.global_position = Vector3(lake.position.x-6.0,0.0,lake.get_center().y)
	var slime := _slime(Vector3(lake.position.x-0.5,0.0,lake.get_center().y),foe)
	var contact := slime.contact
	await _ticks(SETTLE_TICKS)
	contact.launch(Vector3.RIGHT*SHOVE)
	var swam := false
	var ashore := false
	for tick in range(SWIM_TICKS):
		await physics_frame
		if not is_instance_valid(slime): break
		if contact.water.swimming: swam = true
		elif swam and not contact.airborne():
			ashore = true
			break
	check(swam,"shoved in, a real slime swims")
	check(ashore and absf(slime.global_position.y)<=FLOAT_TOLERANCE,"it hops ashore by its own clips (%s)" % slime.global_position)
	if is_instance_valid(slime): slime.queue_free()
	# Chasing a foe that stands in a filled pit's deep part, it stops before it swims.
	var basin := SwimStage.basin_rect()
	foe.global_position = Vector3(basin.get_center().x,0.0,basin.get_center().y)
	slime = _slime(Vector3(basin.position.x-1.0,0.0,basin.get_center().y),foe)
	contact = slime.contact
	var brain: SlimeBrain = slime.get_node("Brain")
	var dry := true
	var start_x := slime.global_position.x
	for tick in range(WALK_TICKS*2):
		brain.state = SlimeBrain.State.CHASE
		await physics_frame
		if contact.water.swimming: dry = false
	check(dry and slime.global_position.x>start_x+CHASE_MIN,"chasing into a filled pit, it hops toward it and stops before it swims (%s)" % slime.global_position)
	slime.queue_free()
	foe.queue_free()

## A real Kiesel-Molch (a fragment mob that walks by planned gaits) in the
## middle of the lake, struck there by the player's blow: its hurt clip runs
## (it paddles meanwhile), it paddles ashore with its slowest gait, climbs out
## and takes up its mind again (never stuck in its recoil or its paddling).
func _check_fragment_mob() -> void:
	var lake := SwimStage.lake_rect()
	var at := Vector3(lake.get_center().x,0.0,lake.get_center().y)
	var newt := Kieselmolch.new()
	newt.name = "WaterNewt"
	var probe := func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(newt.get_world_3d().direct_space_state,x,z,from_y,[newt.get_rid()])
	newt.configure(Entity.create("test@water_newt",NEWT_KIND,1,"earth","wild",Kieselmolch.MAX_HEALTH),app.player,probe,SLIME_SEED,at)
	ActorContact.enter(app.world_root,newt,at)
	var contact := newt.contact
	await _ticks(STRIKE_AFTER)
	check(contact.water.swimming,"set into the lake, a real Kiesel-Molch swims")
	newt.take_hit(STRIKE_DAMAGE,newt.global_position+Vector3.LEFT)
	var recoiled := false
	var paddled := false
	var walked := false
	var gaits := {}
	var ashore := false
	for tick in range(SWIM_TICKS):
		await physics_frame
		if not is_instance_valid(newt): break
		if contact.water.swimming:
			if newt.state=="recoil": recoiled = true
			if newt.state==FragmentMob.PADDLE:
				paddled = true
				if newt.stride!=null: gaits[newt.stride.walker.gait] = true
				if newt.stride!=null and newt.stride.walker.gait==newt._slowest_gait(): walked = true
		elif not contact.airborne():
			ashore = true
			break
	check(recoiled and paddled,"struck in the water, it plays its hurt clip and then paddles")
	check(walked,"it paddles with its slowest gait (gaits seen: %s)" % [gaits.keys()])
	check(ashore and absf(newt.global_position.y)<=FLOAT_TOLERANCE,"it climbs out onto the bank (%s)" % newt.global_position)
	await _ticks(RESUME_TICKS)
	check(is_instance_valid(newt) and not newt.state in ["recoil",FragmentMob.PADDLE] and newt.fights_player(),"ashore it takes up its fight with the player again (state %s)" % (newt.state if is_instance_valid(newt) else "gone"))
	if is_instance_valid(newt): newt.queue_free()

## A flier aloft passes over deep water: the ground's look ahead does not
## hold it.
func _check_flier() -> void:
	var lake := SwimStage.lake_rect()
	var mob := _mob(Vector3(lake.position.x-0.5,0.0,lake.get_center().y),false)
	await _walk(mob,Vector3.ZERO,2)
	var east := Vector2(WALK,0.0)
	check(mob.steer(east)==Vector2.ZERO,"walking, it takes no step toward the lake by itself")
	mob.aloft = true
	check(mob.steer(east)==east,"aloft, a flier flies on over the lake")
	_drop(mob)

## A body gone frees its contact and its water state (the water state holds
## its contact weakly: no reference cycle).
func _check_released() -> void:
	var mob := _mob(Vector3(4.0,0.0,4.0),false)
	var contact_ref: WeakRef = weakref(mob)
	var water_ref: WeakRef = weakref(mob.water)
	_drop(mob)
	mob = null
	await _ticks(SETTLE_TICKS)
	check(contact_ref.get_ref()==null and water_ref.get_ref()==null,"a body gone frees its contact and its water state")

## A filled pit has no lids: by itself the mob takes no step into its deep
## part.
func _check_filled_pit() -> void:
	var basin := SwimStage.basin_rect()
	var mob := _mob(Vector3(basin.position.x-1.0,0.0,basin.get_center().y),false)
	await _walk(mob,Vector3.RIGHT*WALK,WALK_TICKS*2)
	check(not mob.water.swimming and mob.body.global_position.y>-MOB_HEIGHT*ActorWater.SINK_SHARE,"a mob walking down into a filled pit stops before it swims (%s)" % mob.body.global_position)
	_drop(mob)

## A water form passes the lid and floats at the surface, steered by its own
## mind, not paddling ashore.
func _check_water_form() -> void:
	var lake := SwimStage.lake_rect()
	var mob := _mob(Vector3(lake.position.x-1.0,0.0,lake.get_center().y),true)
	await _walk(mob,Vector3.RIGHT*WALK,WALK_TICKS)
	check(mob.water.swimming and not mob.paddling(),"a water form swims in the lake by itself (%s)" % mob.body.global_position)
	check(absf(mob.body.global_position.y-(0.0-MOB_HEIGHT*ActorWater.SURFACE_SHARE))<=FLOAT_TOLERANCE,"a water form floats at the surface (y %.3f)" % mob.body.global_position.y)
	check(mob.body.collision_mask&PhysicsLayers.DEEP_WATER==0,"deep water's lids stand open for a water form")
	_drop(mob)

## Every creature shader takes the water line; a body that does not swim
## draws it far below.
func _check_tint_shaders() -> void:
	for path: String in TINT_SHADERS:
		var shader := load(path) as Shader
		var names: Array = shader.get_shader_uniform_list().map(func(entry: Dictionary) -> String: return str(entry.name)) if shader!=null else []
		check("water_line" in names and "water_tint" in names and "water_mix" in names,"%s takes the water line" % path.get_file())
	var mob := _mob(Vector3(4.0,0.0,4.0),false)
	check(mob.water.surface_line()==ActorWater.DRY_LINE,"a body that does not swim draws its water line far below")
	_drop(mob)

## No swimmer on dry ground or in lava.
func _check_no_swim_ground() -> void:
	var mob := _mob(Vector3(4.0,0.0,4.0),false)
	check(is_nan(mob.water.swim_level(Vector3(4.0,0.0,4.0))),"dry ground holds no swimmer")
	var lava := SwimStage.lava_rect()
	check(is_nan(mob.water.swim_level(Vector3(lava.get_center().x,0.0,lava.get_center().y))),"lava holds no swimmer")
	_drop(mob)

# --- helpers --------------------------------------------------------------------

## A bare mob body through an ActorContact (`water_form`: at home in water).
func _mob(at: Vector3, water_form: bool) -> ActorContact:
	var body := CharacterBody3D.new()
	body.name = "WaterMob"
	body.collision_layer = PhysicsLayers.MOBS
	body.collision_mask = PhysicsLayers.MOB_MASK
	var capsule := CapsuleShape3D.new()
	capsule.radius = MOB_RADIUS
	capsule.height = MOB_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = MOB_HEIGHT*0.5
	body.add_child(shape)
	ActorContact.enter(app.world_root,body,at)
	var probe := func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(body.get_world_3d().direct_space_state,x,z,from_y,[body.get_rid()])
	var contact := ActorContact.new(body,MOB_RADIUS,probe)
	if water_form: contact.at_ease.assign([ActorContact.WATER])
	return contact

## A real Slime of no water form at `at`, its foe `foe`.
func _slime(at: Vector3, foe: Node3D) -> SlimeMotion:
	var slime := SlimeMotion.new()
	slime.name = "WaterSlime"
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	ActorContact.enter(app.world_root,slime,at)
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	var probe := func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(slime.get_world_3d().direct_space_state,x,z,from_y,[slime.get_rid()])
	var record := Entity.create("test@water_slime","slime",1,SLIME_ELEMENT,"hostile",SlimeBrain.BASE_HEALTH)
	check(brain.configure(slime,record,"normal",foe,probe,SLIME_SEED),"a real slime is dressed")
	return slime

## A solid block (a rock, a wall) centred at `at`; mobs collide with it.
func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	block.collision_layer = PhysicsLayers.SOLID_PROPS
	block.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	block.add_child(shape)
	app.world_root.add_child(block)
	block.global_position = at
	return block

## Paddles a mob that swims until it stands ashore (its mind wants nothing).
func _swim_out(contact: ActorContact) -> bool:
	var swam := false
	for tick in range(SWIM_TICKS*2):
		await _step(contact,Vector3.ZERO)
		if contact.water.swimming: swam = true
		elif swam and not contact.airborne(): return true
	return false

func _drop(contact: ActorContact) -> void:
	contact.leave()
	contact.body.queue_free()

## One tick of a mob whose mind wants `wanted` (m/s, ground plane).
func _step(contact: ActorContact, wanted: Vector3) -> void:
	await physics_frame
	var body := contact.body
	var target := contact.steer(Vector2(wanted.x,wanted.z))
	body.velocity = Vector3(target.x,0.0,target.y)
	var before := body.global_position
	body.move_and_slide()
	contact.guard(before)
	contact.settle(DELTA,Vector3(target.x,0.0,target.y))

func _walk(contact: ActorContact, wanted: Vector3, ticks: int) -> void:
	for tick in range(ticks): await _step(contact,wanted)

func _ticks(count: int) -> void:
	for tick in range(count): await physics_frame
