extends SceneTree
## The element bolt's launch kit (spells improvement plan, package 4a; user
## 2026-10-21/24), headless through BoltLaunchFx's tool-free inputs:
##   * winding up, a ring draws in round the hand, its radius stepping only
##     on the beat, standing at the hand;
##   * a charge not shown for a tick goes by itself (a refusal, a drop), and
##     cancel takes it at once;
##   * as the bolt leaves the hand its light flashes, then glows after,
##     falling in beat steps to nothing; past the flash budget the flash is
##     dimmed; a puff leaves the hand and the ground under it answers, nothing
##     over a gap;
##   * clear takes everything, its light given back.

## The app as Footfalls reads the ground's colours from it (no world: grass).
class StubApp extends Node:
	var world_root: Node = null

const FRAME := 1.0/60.0
const HAND := Vector3(0.5,1.2,-0.5)
const FEET := Vector3(0.5,0.0,-0.5)
const ELEMENT := "flame"
## A wind-up's length in these checks (s).
const WINDUP_S := 0.35

var checks := 0
var failures := 0
var world: Node3D
var pool: PixelParticles

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	world = Node3D.new()
	root.add_child(world)
	pool = PixelParticles.new()
	root.add_child(pool)
	var app := StubApp.new()
	root.add_child(app)
	var footfalls := Footfalls.new()
	footfalls.app = app
	footfalls.particles = pool
	footfalls.add_to_group(Footfalls.GROUP)
	root.add_child(footfalls)
	_check_ring()
	_check_launch()
	world.free()
	pool.free()
	footfalls.free()
	app.free()
	print("BOLT LAUNCH TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _launcher() -> BoltLaunchFx:
	var fx := BoltLaunchFx.new()
	fx.world = world
	return fx

func _hand() -> Vector3:
	return HAND

func _feet() -> Vector3:
	return FEET

## Every particle out of the pool.
func _empty() -> void:
	while pool.active>0: pool._kill(0)

func _check_ring() -> void:
	var fx := _launcher()
	var radii: Array[float] = []
	var ages: Array[float] = []
	var frames := ceili(WINDUP_S/FRAME)
	var ring: MeshInstance3D = null
	for frame in range(frames+ceili(BoltLaunchFx.BEAT_S/FRAME)+1):
		fx.charge(7,ELEMENT,_hand,_feet,minf(1.0,float(frame)/float(frames)))
		fx.tick(FRAME)
		var entry: Dictionary = fx._charges.get(7,{})
		ring = entry.get("ring") as MeshInstance3D
		if ring==null: break
		radii.append(float((ring.material_override as ShaderMaterial).get_shader_parameter("radius")))
		ages.append(float(entry.age))
	var on_beat := true
	for index in range(1,radii.size()):
		var beat_passed := floori(ages[index]/BoltLaunchFx.BEAT_S)!=floori(ages[index-1]/BoltLaunchFx.BEAT_S)
		on_beat = on_beat and (is_equal_approx(radii[index],radii[index-1]) or beat_passed)
	check(ring!=null and ring.global_position.is_equal_approx(HAND) and radii.size()>3 and on_beat
		and is_equal_approx(radii[radii.size()-1],BoltLaunchFx.RING_TO_M),"the ring draws in round the hand, its radius stepping only on the beat")
	fx.clear()
	check(fx._charges.is_empty() and ring.is_queued_for_deletion(),"clear takes the ring")
	fx.charge(2,ELEMENT,_hand,_feet,0.2)
	var left := fx._charges[2].ring as MeshInstance3D
	fx.tick(FRAME)
	fx.tick(FRAME)
	check(fx._charges.is_empty() and left.is_queued_for_deletion(),"a charge not shown for a tick goes by itself, its ring with it")
	fx.charge(3,ELEMENT,_hand,_feet,0.2)
	fx.cancel(3)
	check(fx._charges.is_empty(),"cancel takes a charge at once")
	fx.clear()

func _check_launch() -> void:
	FlashLimiter.of(world).free()
	var fx := _launcher()
	fx.launch(9,ELEMENT,HAND,Vector3.RIGHT,func(_at: Vector3) -> float: return 0.0)
	var light := fx._light
	# Read in the middle of each beat (a beat's end may fall a frame late).
	var energies: Array[float] = []
	for frame in range(ceili(BoltLaunchFx.BEAT_S*0.5/FRAME)): fx.tick(FRAME)
	energies.append(_energy(light))
	for beat in range(BoltLaunchFx.FLASH_BEATS+BoltLaunchFx.GLOW_BEATS):
		for frame in range(roundi(BoltLaunchFx.BEAT_S/FRAME)): fx.tick(FRAME)
		energies.append(_energy(light))
	var glow := BoltLaunchFx.FLASH_BEATS
	var falling := true
	for index in range(glow+1,energies.size()): falling = falling and energies[index]<energies[index-1]
	check(light!=null and is_equal_approx(energies[glow-1],BoltLaunchFx.FLASH_ENERGY) and is_equal_approx(energies[glow],BoltLaunchFx.GLOW_ENERGY)
		and falling and energies[energies.size()-1]==0.0 and not light.visible,"the hand's light flashes, then glows after, falling in beat steps to nothing (%s)" % [energies])
	# Past the shared flash budget the flash is dimmed: the budget spent on
	# moments of their own just ahead (never in the last flash's moment).
	FlashLimiter.of(world).free()
	var limiter := FlashLimiter.of(world)
	var now := Time.get_ticks_msec()
	for index in range(FlashLimiter.MAX_FLASHES): limiter.flash(now+(index+1)*2*FlashLimiter.GROUP_MS)
	fx.launch(10,ELEMENT,HAND,Vector3.RIGHT)
	check(is_equal_approx(fx._light.light_energy,BoltLaunchFx.FLASH_ENERGY*FlashLimiter.DIMMED),"past the flash budget the hand's flash is dimmed")
	_empty()
	fx.launch(11,ELEMENT,HAND,Vector3.RIGHT,func(_at: Vector3) -> float: return NAN)
	var puff_only := pool.active
	_empty()
	fx.launch(12,ELEMENT,HAND,Vector3.RIGHT,func(_at: Vector3) -> float: return 0.0)
	var with_ground := pool.active
	check(puff_only==int(PixelParticles.PRESETS[BoltLaunchFx.PUFF].count) and with_ground>puff_only,
		"a puff leaves the hand and the ground under it answers, nothing over a gap (%d, %d)" % [puff_only,with_ground])
	var kept := fx._light
	fx.clear()
	check(kept.is_queued_for_deletion() and not kept.visible and fx._light==null,"clear gives the hand's light back")
	_empty()

## The energy the hand light asks EffectLights for (its budget shows it on
## the next frame's decision): 0 while it asks for none.
func _energy(light: OmniLight3D) -> float:
	if light==null or not EffectLights._wishes.has(light.get_instance_id()): return 0.0
	return light.light_energy
