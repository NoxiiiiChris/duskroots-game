extends SceneTree
## Spells v1 feel pass 2 (user 2026-10-18, Documentation/plan/spells.md §5),
## headless: what casting shows (SpellFx, SpellLightning) and the camera's
## kick (Spell.shake):
##   * the Rissschild is a bubble round the whole figure: a whole sphere, its
##     bottom floating just over the ground, its top over the head, its mesh
##     covering the round outline its shader draws; lowered it goes at once,
##     broken it flashes and goes after its break;
##   * Bruchwelle strikes from above with its ring running out to its
##     circle's rim, shows a dome over the circle that adds light (never
##     darkens the ground) and goes after its time, and clear() takes
##     everything at once, its strikes and their lights too;
##   * the thick bolt: a ring on the ground only with a ground under its end,
##     out at its full radius on a beat while its band still shows (Codex
##     2026-10-18: it had faded before it got there), every swirl streak a
##     crescent of at most half a turn;
##   * a spell with `shake` kicks the camera at its spot, a charge by its
##     share; a spell without one, or a caster without a camera, does not.

const FRAME := 1.0/60.0
## The figure's head stands about this high in the world (m).
const HEAD_M := 2.1

## A camera tremor that only records its kicks.
class KickLog extends CameraTremor:
	var kicks: Array = []
	func kick(at: Vector3, weight: float) -> void:
		kicks.append([at,weight])

## The app as a spell's kick reaches it.
class StubApp extends Node:
	var tremor: CameraTremor

var checks := 0
var failures := 0
var world: Node3D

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
	_check_shield()
	await _check_wave()
	_check_bolt()
	_check_shake()
	world.free()
	print("SPELL FX TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _strikes() -> Array:
	return world.get_children().filter(func(node: Node) -> bool: return node is SpellLightning and not node.is_queued_for_deletion())

func _check_shield() -> void:
	var fx := SpellFx.new()
	fx.world = world
	var feet := Vector3(2.0,0.5,-1.0)
	fx.shield(feet,"frost",Vector3.FORWARD)
	var bubble: MeshInstance3D = fx._shell
	check(is_instance_valid(bubble),"a raised shield shows its bubble")
	var sphere := bubble.mesh as SphereMesh
	var radius := float((bubble.material_override as ShaderMaterial).get_shader_parameter("radius"))
	var centre := bubble.global_position
	check(not sphere.is_hemisphere and is_equal_approx(sphere.height,sphere.radius*2.0),"it is a whole sphere, not a dome")
	check(Vector2(centre.x-feet.x,centre.z-feet.z).length()<0.001,"round the figure")
	check(centre.y-radius>feet.y and centre.y-radius<=feet.y+SpellFx.SHIELD_LIFT+0.001,"its bottom floats just over the ground")
	check(centre.y+radius>=feet.y+HEAD_M,"its top stands over the figure's head")
	# The polygon's nearest face lies half a step in along both its rings and its segments.
	check(sphere.radius*cos(PI/sphere.radial_segments)*cos(PI/(2.0*sphere.rings))>=radius,"its mesh covers the round outline the shader draws")
	fx.shield(feet+Vector3(1.0,0.0,0.0),"frost",Vector3.FORWARD)
	check(fx._shell==bubble and bubble.global_position.x>centre.x+0.99,"it follows the figure")
	fx.end_shield(false)
	check(fx._shell==null and bubble.is_queued_for_deletion(),"lowered, it goes at once")
	fx.shield(feet,"frost",Vector3.FORWARD)
	bubble = fx._shell
	fx.end_shield(true)
	var material := bubble.material_override as ShaderMaterial
	check(fx._shell==bubble and float(material.get_shader_parameter("flash"))>0.5,"broken, it flashes first")
	for tick in range(ceili(SpellFx.BREAK_SECONDS/FRAME)+1): fx.tick(FRAME)
	check(fx._shell==null and bubble.is_queued_for_deletion(),"and goes after its break")
	fx.clear()

func _check_wave() -> void:
	var fx := SpellFx.new()
	fx.world = world
	var target := Vector3(-3.0,1.25,4.0)
	fx.break_wave(target,3.0,"flame")
	var strikes := _strikes()
	var strike: SpellLightning = strikes[0] if strikes.size()==1 else null
	check(strike!=null and strike.from.y>=target.y+SpellFx.WAVE_SKY_M-0.001 and strike.to.is_equal_approx(target),"Bruchwelle: a bolt from above into its target")
	check(strike!=null and is_equal_approx(strike.ring_to,3.0) and is_equal_approx(strike.ground_y,target.y),"its ring runs out on the ground to the circle's rim")
	check(fx._waves.size()==1,"a dome stands over the circle")
	var dome: MeshInstance3D = fx._waves[0].dome if fx._waves.size()==1 else null
	var material: ShaderMaterial = dome.material_override as ShaderMaterial if dome!=null else null
	check(material!=null and is_equal_approx(float(material.get_shader_parameter("radius")),3.0) and material.shader==SpellFx.DOME_SHADER
		and dome.global_position.is_equal_approx(target),"over the whole circle, adding light (never darkening the ground)")
	check(material!=null and float(material.get_shader_parameter("flash"))>0.5,"it flashes first")
	for tick in range(ceili(SpellFx.WAVE_SECONDS/FRAME)+1): fx.tick(FRAME)
	check(fx._waves.is_empty() and dome.is_queued_for_deletion(),"and goes after its time")
	fx.clear()
	var lights := EffectLights.shown()
	fx.break_wave(target,3.0,"water")
	dome = fx._waves[0].dome
	fx.lightning(Vector3.ZERO,Vector3(4.0,0.0,0.0),"water",0.0)
	check(_strikes().size()==2,"a discharge and a wave strike at once")
	fx.clear()
	check(fx._waves.is_empty() and dome.is_queued_for_deletion() and _strikes().is_empty(),"clear() takes a dome and the strikes at once")
	check(EffectLights.shown()==lights,"and gives their lights back")
	await process_frame

func _check_bolt() -> void:
	var from := Vector3(0.0,1.0,0.0)
	var to := Vector3(6.0,1.0,2.0)
	var grounded := SpellLightning.strike(world,from,to,"star",0.0)
	var floating := SpellLightning.strike(world,from,to,"star")
	check(_kinds(grounded).has(float(SpellLightning.Strip.RING)),"with ground under its end, its ring runs out there")
	check(not _kinds(floating).has(float(SpellLightning.Strip.RING)),"without, no ring")
	check(_kinds(floating).has(float(SpellLightning.Strip.STREAK)) and _kinds(floating).has(float(SpellLightning.Strip.BOLT)),"a bolt with swirl streaks round it")
	var length := from.distance_to(to)
	var step := length/float(maxi(2,ceili(length/SpellLightning.STREAK_STEP_M)))
	var half_turns := true
	var crescents := grounded._swirl(from,to,0.4)
	for crescent: Array in crescents:
		half_turns = half_turns and float(crescent.size()-1)*step*SpellLightning.STREAK_TURNS_PER_M*TAU<=PI+0.001
	check(not crescents.is_empty() and half_turns,"every streak a crescent of at most half a turn")
	grounded.free()
	floating.free()
	# The ring on the beats the strike shows: out at full radius while its band still shows.
	var ring := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	var smallest := 0.5*SpellLightning.TEXEL/(SpellLightning.RING_WIDTH*0.5)
	var full_and_seen := false
	var beats := 0
	for frame in range(ceili(SpellLightning.STRIKE_SECONDS/FRAME)+2):
		var before: Mesh = ring.mesh
		ring._process(FRAME)
		if ring.is_queued_for_deletion(): break
		if ring.mesh==before: continue
		beats += 1
		var life := float(ring._material.get_shader_parameter("life"))
		if _ring_radius(ring,to)>=3.0-0.001 and life*(0.6+0.4*SpellLightning.FLICKER.x)>=smallest: full_and_seen = true
	check(beats>=roundi(SpellLightning.STRIKE_SECONDS/SpellLightning.BEAT_S)-1,"a beat every %.1f s, none lost to the frames' rounding" % SpellLightning.BEAT_S)
	check(full_and_seen,"its ring is out at the full radius on a beat while its band still shows")
	ring.free()

## How far a strike's ring stands from `centre` now (m, to its band's middle).
func _ring_radius(bolt: SpellLightning, centre: Vector3) -> float:
	var arrays := (bolt.mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var outer := 0.0
	for index in range(points.size()):
		if kinds[index].x==float(SpellLightning.Strip.RING):
			outer = maxf(outer,Vector2(points[index].x-centre.x,points[index].z-centre.z).length())
	return outer-SpellLightning.RING_WIDTH*0.5

## The strip kinds (UV2.x) of a strike's mesh.
func _kinds(bolt: SpellLightning) -> Array:
	var kinds := []
	var mesh := bolt.mesh as ArrayMesh
	if mesh==null or mesh.get_surface_count()==0: return kinds
	for uv: Vector2 in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
		if not kinds.has(uv.x): kinds.append(uv.x)
	return kinds

func _check_shake() -> void:
	var magic := RiftToolMagic.new()
	var tool := RiftTool.new()
	var app := StubApp.new()
	var kicks := KickLog.new()
	app.tremor = kicks
	tool.app = app
	magic.tool = tool
	var at := Vector3(1.0,0.0,2.0)
	for id: String in ["earth_thrust","break_wave"]:
		var spec := SpellBook.spec(id)
		kicks.kicks.clear()
		SpellKinds.of(spec).shake(magic,at)
		check(spec.value("shake")>0.0 and kicks.kicks.size()==1 and (kicks.kicks[0][0] as Vector3).is_equal_approx(at)
			and is_equal_approx(float(kicks.kicks[0][1]),spec.value("shake")),"%s kicks the camera at its spot by its shake" % id)
	var discharge := SpellBook.spec("discharge")
	kicks.kicks.clear()
	SpellKinds.of(discharge).shake(magic,at,0.5)
	check(kicks.kicks.size()==1 and is_equal_approx(float(kicks.kicks[0][1]),discharge.value("shake")*0.5),"a discharge by the share it was charged")
	kicks.kicks.clear()
	SpellKinds.of(SpellBook.spec("element_bolt")).shake(magic,at)
	check(kicks.kicks.is_empty(),"a spell without a shake leaves the camera still")
	app.tremor = null
	SpellKinds.of(SpellBook.spec("earth_thrust")).shake(magic,at)
	check(kicks.kicks.is_empty(),"and a caster without a camera stays quiet")
	kicks.free()
	app.free()
	tool.free()
