extends SceneTree
## The cave's and deep ground's ambience (A4.8 phase end, user 2026-10-29),
## headless:
##   * in a cave only the cave's loops sound (shallow near its way out, deep
##     farther in), no biome, weather or room layer, and the cave's room is
##     on (CaveReverb's goal);
##   * on the surface the gorge wind follows the depth, through the walls at
##     the outdoor share, and the room is off;
##   * the cave's room puts its reverb on the SFX bus and takes it off once
##     it has died away;
##   * AmbiencePlace: how far into a cave by the way out, NO_CAVE outside one,
##     and the depth below the ground round a point (a pit 8 m deep is full,
##     flat ground none), read again only every SAMPLE_S.

const SEED := "1"
## A flat disc of columns round CENTRE (m) with a pit of PIT_RADIUS (m) sunk
## PIT_STEPS in its middle.
const CENTRE := Vector3(40.0,0.0,40.0)
const DISC_RADIUS := 14.0
const PIT_RADIUS := 3.0
const PIT_STEPS := 32
const GROUND_STEPS := 40
const STEP := 0.1

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_director()
	_reverb()
	_cave_depth()
	_gorge()
	print("CAVE AMBIENCE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _director() -> void:
	var director := AmbienceDirector.new()
	root.add_child(director)
	director.update_state("grass",0.0,"rain",false,Vector3.ZERO,STEP,0.0,1.0)
	var targets: Dictionary = director._targets
	check(targets.size()==2 and is_equal_approx(float(targets.get(AmbienceDirector.CAVE_SHALLOW,0.0)),1.0) and is_zero_approx(float(targets.get(AmbienceDirector.CAVE_DEEP,-1.0))),"at a cave's way out only the shallow cave loop sounds: no biome, rain or gorge layer")
	check(is_equal_approx(director.reverb.goal,1.0),"in a cave the room is on")
	director.update_state("grass",0.0,"clear",false,Vector3.ZERO,STEP,1.0)
	check(is_equal_approx(float(director._targets.get(AmbienceDirector.CAVE_DEEP,0.0)),1.0) and is_zero_approx(float(director._targets.get(AmbienceDirector.CAVE_SHALLOW,-1.0))),"deep in a cave the deep loop sounds")
	director.update_state("grass",0.0,"rain",false,Vector3.ZERO,STEP,AmbienceDirector.NO_CAVE,0.5)
	targets = director._targets
	check(is_equal_approx(float(targets.get(AmbienceDirector.GORGE_WIND,0.0)),0.5) and targets.has(AmbienceDirector.WEATHER_OUTDOOR["rain"]) and not targets.has(AmbienceDirector.CAVE_SHALLOW),"on the surface the gorge wind follows the depth beside the weather")
	check(is_zero_approx(director.reverb.goal),"out of the cave the room is off")
	director.update_state("grass",0.0,"clear",true,Vector3.ZERO,STEP,AmbienceDirector.NO_CAVE,1.0)
	check(is_equal_approx(float(director._targets.get(AmbienceDirector.GORGE_WIND,0.0)),AmbienceDirector.INDOOR_OUTSIDE_WEIGHT),"indoors the gorge wind comes through the walls")
	director.update_state("grass",0.0,"clear",false,Vector3.ZERO,STEP)
	check(not director._targets.has(AmbienceDirector.GORGE_WIND),"flat ground has no gorge wind")
	director.free()

func _reverb() -> void:
	var bus := AudioServer.get_bus_index(CaveReverb.BUS)
	check(bus>=0,"the SFX bus exists")
	if bus<0: return
	var before := AudioServer.get_bus_effect_count(bus)
	var reverb := CaveReverb.new()
	root.add_child(reverb)
	reverb.goal = 1.0
	for i in range(ceili(1.0/(CaveReverb.RATE*STEP))+1): reverb._process(STEP)
	var effect: AudioEffect = AudioServer.get_bus_effect(bus,before) if AudioServer.get_bus_effect_count(bus)>before else null
	check(effect is AudioEffectReverb and is_equal_approx((effect as AudioEffectReverb).wet,CaveReverb.WET),"in a cave the reverb is on the SFX bus at its full wet share")
	reverb.goal = 0.0
	for i in range(ceili(1.0/(CaveReverb.RATE*STEP))+1): reverb._process(STEP)
	check(AudioServer.get_bus_effect_count(bus)==before,"out of the cave it comes off the bus once it has died away")
	reverb.free()

func _cave_depth() -> void:
	var spaces := WorldSpaces.new()
	var gates := RiftGates.new()
	spaces.gates = gates
	check(is_equal_approx(AmbiencePlace.cave_depth(spaces,Vector3.ZERO),AmbienceDirector.NO_CAVE),"outside a cave there is no cave depth")
	spaces.rift = {"id":"test"}
	gates.fixed = [{"origin":Vector3.ZERO}]
	check(is_zero_approx(AmbiencePlace.cave_depth(spaces,Vector3(AmbiencePlace.CAVE_SHALLOW_M,0.0,0.0))),"near the way out a cave is shallow")
	var middle := (AmbiencePlace.CAVE_SHALLOW_M+AmbiencePlace.CAVE_DEEP_M)*0.5
	check(is_equal_approx(AmbiencePlace.cave_depth(spaces,Vector3(0.0,-3.0,middle)),0.5),"halfway in, half deep (by the way on the ground)")
	check(is_equal_approx(AmbiencePlace.cave_depth(spaces,Vector3(AmbiencePlace.CAVE_DEEP_M*2.0,0.0,0.0)),1.0),"far in, deep")
	gates.free()
	spaces.free()

func _gorge() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var natural := TerrainNaturalField.create(generator)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),natural)
	var world := GeneratedWorld.new()
	world.authority = authority
	world.ground = WorldGround.create(world)
	var reach := ceili(DISC_RADIUS/TerrainEdits.COLUMN_METRES)
	var middle := TerrainEdits.column_at(CENTRE.x,CENTRE.z)
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var column := middle+Vector2i(dx,dy)
			authority.edits.set_column(column,Vector3i(GROUND_STEPS,TerrainEdits.HARD,authority.water(column)),1)
	check(is_zero_approx(AmbiencePlace.depth_at(world,CENTRE)),"flat ground is no depth")
	var pit := ceili(PIT_RADIUS/TerrainEdits.COLUMN_METRES)
	for dy in range(-pit,pit+1):
		for dx in range(-pit,pit+1):
			var column := middle+Vector2i(dx,dy)
			var value := authority.edits.column(column)
			authority.edits.set_column(column,Vector3i(GROUND_STEPS-PIT_STEPS,value.y,value.z),2)
	check(is_equal_approx(AmbiencePlace.depth_at(world,CENTRE),1.0),"at the bottom of a pit %.0f m deep the depth is full" % (PIT_STEPS*TerrainEdits.STEP_METRES))
	var place := AmbiencePlace.new()
	check(is_equal_approx(place.update(world,CENTRE,STEP),1.0) and is_equal_approx(place.update(world,CENTRE+Vector3(DISC_RADIUS*4.0,0.0,0.0),STEP),1.0),"the depth is read again only every SAMPLE_S")
	world.free()
