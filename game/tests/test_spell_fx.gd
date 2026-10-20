extends SceneTree
## Spells v1 feel pass 2 (user 2026-10-18, Documentation/plan/spells.md §5),
## headless: what casting shows (SpellFx, SpellLightning) and the camera's
## kick (Spell.shake):
##   * the Rissschild is a bubble round the whole figure: a whole sphere, its
##     bottom floating just over the ground, its top over the head, its mesh
##     covering the round outline its shader draws, drawn in two passes (its
##     far side, then its near side: Codex 2026-10-18, the far side's shimmer
##     must never cover the near side's veins), arcs crackling out of it from
##     its first beat on (without a light of their own); lowered it goes at
##     once, broken it flashes and goes after its break, its arcs with it;
##   * a charge's five runes at the feet: the first glows at the least share,
##     the last at a full charge, which flashes them all; they go with the
##     charge;
##   * Bruchwelle strikes from above with its ring running out to its
##     circle's rim, opens a pressure wave over the circle that adds light
##     (never darkens the ground), its mesh opening with it (its depth its
##     own), sends a hail of unlit bolts down inside the
##     circle and goes after its time; clear() takes everything at once, its
##     strikes and their lights too;
##   * real lightning (user 2026-10-18): a fractal path from its start to its
##     end, no piece longer than SEGMENT_M, keeping its way; forks and fibrils
##     dimmer than the bolt; it flickers (a dark beat, then a new flash on a
##     new path); a ring on the ground only with a ground under its end, out
##     at its full radius on a beat while its band still shows, also through
##     a hitch of 200 ms frames (Codex 2026-10-18: it had faded before it got
##     there; the beats followed the frames, not the time);
##   * a spell with `shake` kicks the camera at its spot, a charge by its
##     share; a spell without one, or a caster without a camera, does not;
##   * every spell sounds as it shows (sfx-master-plan §4.13): a charge loops
##     and ticks per rune, chimes when full; the discharge strikes; the shield
##     rises, loops, parries or blocks and breaks; Bruchwelle strikes and its
##     hail; the loops stop with what they belong to; every id has takes;
##   * the loops follow what they sound for (user 2026-10-18): they come in at
##     once, a charge's rises in pitch and volume beside its riser, the
##     shield's swells with a bright arc; the director starts a loop where its
##     take is full, shapes it after its fade-in and lets a loop whose anchor
##     goes with its stop fade out where it stood.

const FRAME := 1.0/60.0
## Frames the run waits at its end, so the audio server lets go of its streams.
const QUIET_FRAMES := 10
## The figure's head stands about this high in the world (m).
const HEAD_M := 2.1

## A camera tremor that only records its kicks.
class KickLog extends CameraTremor:
	var kicks: Array = []
	func kick(at: Vector3, weight: float) -> void:
		kicks.append([at,weight])

## A director that records what it is asked to play.
class SoundLog extends AudioDirector:
	var played: Array[StringName] = []
	var loops: Dictionary = {}
	var starts: Dictionary = {}
	var shapes: Dictionary = {}
	func _ready() -> void:
		add_to_group(GROUP)
	func play(id: StringName, _position: Variant = null, _volume_db: float = 0.0, _pitch: float = 1.0, _bus: StringName = &"") -> void:
		played.append(id)
	func start_loop(key: StringName, id: StringName, anchor: Node3D = null, _volume_db: float = 0.0, fade_in_s: float = LOOP_FADE_IN_S, from_s: float = 0.0) -> void:
		loops[key] = id
		starts[id] = [fade_in_s,from_s,anchor]
	func shape_loop(key: StringName, volume_db: float, pitch: float = 1.0) -> void:
		if not shapes.has(key): shapes[key] = []
		shapes[key].append(Vector2(volume_db,pitch))
	func stop_loop(key: StringName) -> void:
		loops.erase(key)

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
	_check_runes()
	await _check_wave()
	_check_bolt()
	_check_shake()
	_check_sounds()
	_check_cut()
	await _check_loops()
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
	check(centre.y-radius>feet.y and centre.y-radius<=feet.y+ShieldSpellFx.SHIELD_LIFT+0.001,"its bottom floats just over the ground")
	check(centre.y+radius>=feet.y+HEAD_M,"its top stands over the figure's head")
	# The polygon's nearest face lies half a step in along both its rings and its segments.
	check(sphere.radius*cos(PI/sphere.radial_segments)*cos(PI/(2.0*sphere.rings))>=radius,"its mesh covers the round outline the shader draws")
	var far := bubble.material_override as ShaderMaterial
	var near := far.next_pass as ShaderMaterial
	check(far.shader==ShieldSpellFx.SHIELD_SHADER and near!=null and near.shader==ShieldSpellFx.SHIELD_NEAR_SHADER and near.render_priority>far.render_priority
		and float(near.get_shader_parameter("radius"))==radius,"drawn far side first, then its near side")
	var arcs: SpellLightning = fx._shell_arcs
	check(arcs!=null and arcs.crackle and is_equal_approx(arcs.shell,ShieldSpellFx.SHIELD_RADIUS) and arcs.light==null,"arcs crackle out of it, without a light of their own")
	# Round the feet (1.25 m below) a sphere of arcs would reach within 0.1 m of the centre.
	check(arcs!=null and _nearest(arcs,centre)>=ShieldSpellFx.SHIELD_RADIUS*0.6,"from its first beat on, out of the bubble (not round the feet)")
	fx.shield(feet+Vector3(1.0,0.0,0.0),"frost",Vector3.FORWARD)
	check(fx._shell==bubble and bubble.global_position.x>centre.x+0.99 and arcs.from.is_equal_approx(bubble.global_position)
		and (near.get_shader_parameter("hit_dir") as Vector3).is_equal_approx(far.get_shader_parameter("hit_dir") as Vector3),"it follows the figure, its arcs with it, both passes alike")
	fx.end_shield(false)
	check(fx._shell==null and bubble.is_queued_for_deletion() and arcs.is_queued_for_deletion(),"lowered, it goes at once, its arcs too")
	fx.shield(feet,"frost",Vector3.FORWARD)
	bubble = fx._shell
	arcs = fx._shell_arcs
	fx.end_shield(true)
	var material := bubble.material_override as ShaderMaterial
	check(fx._shell==bubble and float(material.get_shader_parameter("flash"))>0.5 and arcs.is_queued_for_deletion(),"broken, it flashes first, its arcs gone")
	for tick in range(ceili(ShieldSpellFx.BREAK_SECONDS/FRAME)+1): fx.tick(FRAME)
	check(fx._shell==null and bubble.is_queued_for_deletion(),"and goes after its break")
	fx.clear()

func _check_runes() -> void:
	var least := 0.2
	check(SpellFx.runes_lit(least,least)==1 and SpellFx.runes_lit(0.39,least)==1 and SpellFx.runes_lit(0.4,least)==2
		and SpellFx.runes_lit(0.99,least)==LineSpellFx.RUNES-1 and SpellFx.runes_lit(1.0,least)==LineSpellFx.RUNES,"the runes: the first at the least share, the last at a full charge")
	var fx := SpellFx.new()
	fx.world = world
	var feet := Vector3(1.0,0.5,2.0)
	fx.charge(feet+Vector3(0.3,1.0,0.0),feet,0.5,least,"star")
	var runes: MeshInstance3D = fx._runes
	var material: ShaderMaterial = runes.material_override as ShaderMaterial if runes!=null else null
	check(runes!=null and is_equal_approx(runes.global_position.y,feet.y+LineSpellFx.RUNES_LIFT) and Vector2(runes.global_position.x-feet.x,runes.global_position.z-feet.z).length()<0.001,
		"a charge shows its runes at the feet")
	check(material!=null and int(material.get_shader_parameter("lit"))==SpellFx.runes_lit(0.5,least) and float(material.get_shader_parameter("full"))<0.5,"half charged, some glow")
	fx.charge(feet+Vector3(0.3,1.0,0.0),feet,1.0,least,"star")
	check(material!=null and float(material.get_shader_parameter("full"))>0.5,"full, they all flash")
	fx.end_charge()
	check(fx._runes==null and runes.is_queued_for_deletion(),"and they go with the charge")
	fx.clear()

func _check_wave() -> void:
	var fx := SpellFx.new()
	fx.world = world
	var target := Vector3(-3.0,1.25,4.0)
	fx.break_wave(target,3.0,"flame")
	var strikes := _strikes()
	var strike: SpellLightning = strikes[0] if strikes.size()==1 else null
	check(strike!=null and strike.from.y>=target.y+RingSpellFx.WAVE_SKY_M-0.001 and strike.to.is_equal_approx(target),"Bruchwelle: a bolt from above into its target")
	check(strike!=null and is_equal_approx(strike.ring_to,3.0) and is_equal_approx(strike.ground_y,target.y),"its ring runs out on the ground to the circle's rim")
	check(fx._waves.size()==1,"a pressure wave stands over the circle")
	var dome: MeshInstance3D = fx._waves[0].dome if fx._waves.size()==1 else null
	var material: ShaderMaterial = dome.material_override as ShaderMaterial if dome!=null else null
	check(material!=null and material.shader==RingSpellFx.DOME_SHADER and dome.global_position.is_equal_approx(target)
		and float(material.get_shader_parameter("radius"))<3.0*RingSpellFx.WAVE_FROM+0.001 and dome.scale.x<RingSpellFx.WAVE_FROM+0.001,
		"adding light (never darkening the ground), small at first, its mesh too")
	for tick in range(ceili(RingSpellFx.WAVE_OPEN_S/FRAME)+1): fx.tick(FRAME)
	check(material!=null and is_equal_approx(float(material.get_shader_parameter("radius")),3.0) and is_equal_approx(dome.scale.x,1.0),"it opens to the whole circle")
	for tick in range(ceili((RingSpellFx.WAVE_SECONDS-RingSpellFx.WAVE_OPEN_S)/FRAME)+1): fx.tick(FRAME)
	check(fx._waves.is_empty() and dome.is_queued_for_deletion(),"and goes after its time")
	var hail := _strikes().filter(func(bolt: SpellLightning) -> bool: return bolt!=strike)
	var inside := hail.all(func(bolt: SpellLightning) -> bool:
		return Vector2(bolt.to.x-target.x,bolt.to.z-target.z).length()<=3.0*RingSpellFx.WAVE_BOLTS_OUT+0.001 and bolt.from.y>bolt.to.y+1.0 and bolt.light==null)
	check(hail.size()==RingSpellFx.WAVE_BOLTS and inside,"a hail of unlit bolts strikes from above inside the circle")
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
	var main: Dictionary = floating._bolts[0]
	var path: PackedVector3Array = main.points
	var longest := 0.0
	var stray := 0.0
	for index in range(path.size()-1): longest = maxf(longest,path[index].distance_to(path[index+1]))
	for point: Vector3 in path: stray = maxf(stray,Geometry3D.get_closest_point_to_segment(point,from,to).distance_to(point))
	check(path[0].is_equal_approx(from) and path[path.size()-1].is_equal_approx(to) and longest<=SpellLightning.SEGMENT_M+0.001
		and path.size()>=ceili(from.distance_to(to)/SpellLightning.SEGMENT_M),"a fractal path from its start to its end, jagged in short pieces")
	check(stray<from.distance_to(to)*0.25,"which keeps its way (%.2f m off the line at most)" % stray)
	var dimmer := floating._bolts.filter(func(strip: Dictionary) -> bool: return float(strip.bright)<1.0)
	check(floating._bolts.size()>1 and dimmer.size()==floating._bolts.size()-1,"forks and fibrils branch off it, every one dimmer than the bolt")
	var lives: Array[float] = []
	var firsts: Array = []
	for frame in range(ceili(SpellLightning.STRIKE_SECONDS/FRAME)):
		var before: Mesh = floating.mesh
		floating._process(FRAME)
		if floating.is_queued_for_deletion(): break
		if floating.mesh==before: continue
		lives.append(float(floating._material.get_shader_parameter("life")))
		firsts.append((floating._bolts[0].points as PackedVector3Array)[1] if not floating._bolts.is_empty() else Vector3.ZERO)
	check(lives.size()>=3 and lives[0]==0.0 and lives[1]>0.0 and not (firsts[1] as Vector3).is_equal_approx(path[1]),"it flickers: a dark beat, then a new flash on a new path")
	grounded.free()
	floating.free()
	# The ring on the beats the strike shows: out at full radius while its band still shows.
	var ring := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	var smallest := 0.5*SpellLightning.TEXEL/(SpellLightning.RING_WIDTH*0.5)
	var full_and_seen := false
	var beats := 0
	var first_full := -1.0
	for frame in range(ceili(SpellLightning.STRIKE_SECONDS/FRAME)+2):
		var before: Mesh = ring.mesh
		ring._process(FRAME)
		if ring.is_queued_for_deletion(): break
		if ring.mesh==before: continue
		beats += 1
		var life := float(ring._material.get_shader_parameter("ring_life"))
		if _ring_radius(ring,to)>=3.0-0.001 and life>=smallest: full_and_seen = true
		if _ring_radius(ring,to)>=3.0-0.001 and first_full<0.0: first_full = (frame+1)*FRAME
	check(beats>=roundi(SpellLightning.STRIKE_SECONDS/SpellLightning.BEAT_S)-1,"a beat every %.1f s, none lost to the frames' rounding" % SpellLightning.BEAT_S)
	check(full_and_seen,"its ring is out at the full radius on a beat while its band still shows")
	# Count run 2026-10-18: Bruchwelle's rim is cut as its ring gets there, out of the release frame.
	check(first_full>0.0 and absf(first_full-RingSpell.CUT_DELAY_S)<=FRAME+0.001,
		"Bruchwelle cuts its rim as the ring gets there (%.2f s), not in the release frame (ring out at %.2f s)" % [RingSpell.CUT_DELAY_S,first_full])
	ring.free()
	var hitch := SpellLightning.strike(world,from,to,"star",0.0,3.0)
	var seen_through := false
	for frame in range(10):
		hitch._process(SpellLightning.BEAT_S*2.0)
		if hitch.is_queued_for_deletion(): break
		if _ring_radius(hitch,to)>=3.0-0.001 and float(hitch._material.get_shader_parameter("ring_life"))>=smallest: seen_through = true
	check(seen_through,"through a hitch of %.1f s frames too" % (SpellLightning.BEAT_S*2.0))
	hitch.free()

func _check_sounds() -> void:
	var log := SoundLog.new()
	root.add_child(log)
	var fx := SpellFx.new()
	fx.world = world
	var feet := Vector3(0.0,0.0,0.0)
	fx.charge(Vector3(0.3,1.0,0.0),feet,0.2,0.2,"star")
	check(log.loops.values().has(LineSpellFx.SOUND_CHARGE) and log.played.count(LineSpellFx.SOUND_RUNE)==1,"a charge loops and its first rune ticks")
	# User 2026-10-18: the loops were hardly heard and "not dynamic enough".
	check(log.loops.values().has(LineSpellFx.SOUND_RISER) and float(log.starts[LineSpellFx.SOUND_CHARGE][0])<=SpellSound.FADE_IN_S,
		"its riser starts with it, its loop comes in at once")
	# Codex 2026-10-18: the crackle's node stays at the origin, its sounds did too.
	check(log.starts[LineSpellFx.SOUND_CHARGE][2]==fx._runes and log.starts[LineSpellFx.SOUND_RISER][2]==fx._runes,"its sounds stand at the caster's feet")
	var charge_key := StringName(LineSpellFx.LOOP_CHARGE % fx.get_instance_id())
	var first: Vector2 = log.shapes[charge_key][-1] if log.shapes.has(charge_key) else Vector2.ZERO
	for share: float in [0.4,0.6,0.8,1.0]: fx.charge(Vector3(0.3,1.0,0.0),feet,share,0.2,"star")
	check(log.played.count(LineSpellFx.SOUND_RUNE)==LineSpellFx.RUNES-1 and log.played.count(LineSpellFx.SOUND_FULL)==1,"a tick per rune lit, a chime when full")
	var last: Vector2 = log.shapes[charge_key][-1] if log.shapes.has(charge_key) else Vector2.ZERO
	check(first.y>0.0 and is_equal_approx(last.y,LineSpellFx.CHARGE_PITCH.y) and last.y>first.y and last.x<=LineSpellFx.CHARGE_VOLUME_DB.y and last.x>first.x-LineSpellFx.FULL_TREMOLO_DB,
		"its loop rises in pitch and volume with the charge (%s -> %s)" % [first,last])
	fx.end_charge()
	check(not log.loops.values().has(LineSpellFx.SOUND_CHARGE) and not log.loops.values().has(LineSpellFx.SOUND_RISER),"the charge's loop and riser stop with it")
	fx.lightning(Vector3.ZERO,Vector3(4.0,0.0,0.0),"star",0.0)
	check(log.played.has(LineSpellFx.SOUND_RELEASE),"the discharge strikes")
	fx.shield(feet,"frost",Vector3.FORWARD)
	check(log.played.has(ShieldSpellFx.SOUND_SHIELD_RAISE) and log.loops.values().has(ShieldSpellFx.SOUND_SHIELD_LOOP),"the shield rises and hums")
	var shield_key := StringName(ShieldSpellFx.LOOP_SHIELD % fx.get_instance_id())
	fx._shell_arcs.flashes += 1
	fx.shield(feet,"frost",Vector3.FORWARD)
	var swelled: Vector2 = log.shapes[shield_key][-1] if log.shapes.has(shield_key) else Vector2.ZERO
	check(swelled.x>SpellSound.SWELL_DB*0.5 and swelled.y>1.0,"its hum swells with a bright arc (%s)" % swelled)
	fx.end_shield(true,SpellAuthority.GUARD_PARRY)
	check(log.played.has(ShieldSpellFx.SOUND_SHIELD_PARRY) and log.played.has(ShieldSpellFx.SOUND_SHIELD_BREAK) and not log.loops.values().has(ShieldSpellFx.SOUND_SHIELD_LOOP),
		"a parry rings and the shield breaks, its hum gone")
	for tick in range(ceili(ShieldSpellFx.BREAK_SECONDS/FRAME)+1): fx.tick(FRAME)
	fx.shield(feet,"frost",Vector3.FORWARD)
	fx.end_shield(true,SpellAuthority.GUARD_BLOCK)
	check(log.played.has(ShieldSpellFx.SOUND_SHIELD_BLOCK),"a block thuds")
	for tick in range(ceili(ShieldSpellFx.BREAK_SECONDS/FRAME)+1): fx.tick(FRAME)
	fx.break_wave(Vector3(2.0,0.0,2.0),3.0,"flame")
	for tick in range(ceili(RingSpellFx.WAVE_SECONDS/FRAME)+1): fx.tick(FRAME)
	check(log.played.has(RingSpellFx.SOUND_WAVE_STRIKE) and log.played.count(RingSpellFx.SOUND_WAVE_HAIL)==RingSpellFx.WAVE_BOLTS,"Bruchwelle strikes, then its hail")
	fx.clear()
	check(log.loops.is_empty(),"no loop outlives what it belongs to")
	# Every id the spells play has its takes in the game's catalogue.
	var catalogue := SfxCatalogue.new()
	var ids: Array[StringName] = [LineSpellFx.SOUND_CHARGE,LineSpellFx.SOUND_RUNE,LineSpellFx.SOUND_FULL,LineSpellFx.SOUND_RELEASE,ShieldSpellFx.SOUND_SHIELD_RAISE,
		ShieldSpellFx.SOUND_SHIELD_LOOP,ShieldSpellFx.SOUND_SHIELD_PARRY,ShieldSpellFx.SOUND_SHIELD_BLOCK,ShieldSpellFx.SOUND_SHIELD_BREAK,RingSpellFx.SOUND_WAVE_STRIKE,
		RingSpellFx.SOUND_WAVE_HAIL,ConeSpellFx.SOUND_BREATH_START,ConeSpellFx.SOUND_BREATH_LOOP,ConeSpellFx.SOUND_BREATH_END,AreaSlamSpellFx.SLAM_SOUND]
	for element: String in Entity.all_elements():
		ids.append(StringName(BoltSpell.CAST_SOUND % element))
		ids.append(StringName(BoltSpell.HIT_SOUND % element))
	ids.append(LineSpellFx.SOUND_RISER)
	var missing := ids.filter(func(id: StringName) -> bool: return catalogue.stream(id)==null)
	check(missing.is_empty(),"every spell sound has its takes (missing: %s)" % [missing])
	log.free()

## Everything a spell draws goes with the cave and home cuts, the depth views
## and the Riss-Sog by the ground under it (user 2026-10-16; the ults session
## 2026-10-18: the lightning was cut by the world's origin, its node's place,
## and by the Riss-Sog alone).
func _check_cut() -> void:
	for shader: Shader in [SpellLightning.SHADER,ShieldSpellFx.SHIELD_SHADER,ShieldSpellFx.SHIELD_NEAR_SHADER,RingSpellFx.DOME_SHADER,LineSpellFx.RUNES_SHADER]:
		var code := _shader_code(shader)
		check(code.contains("piece_discards(") and not code.contains("sog_discards(NODE_POSITION_WORLD"),"%s cuts by its ground with the views" % shader.resource_path.get_file())
	var target := Vector3(4.0,1.0,2.0)
	var grounded := SpellLightning.strike(world,Vector3(0.0,6.0,0.0),target,"star",0.25)
	var floating := SpellLightning.strike(world,Vector3.ZERO,target,"star")
	check(grounded.foot.is_equal_approx(Vector3(4.0,0.25,2.0)) and floating.foot.is_equal_approx(target)
		and (grounded._material.get_shader_parameter("piece_foot") as Vector3).is_equal_approx(grounded.foot),
		"a strike goes with the ground under its end (its end without one)")
	grounded.free()
	floating.free()
	var fx := SpellFx.new()
	fx.world = world
	var feet := Vector3(1.0,0.5,-2.0)
	fx.charge(feet+Vector3(0.3,1.0,0.0),feet,0.5,0.2,"star")
	check(fx._crackle.foot.is_equal_approx(feet),"a charge's crackle goes with the caster's feet")
	fx.end_charge()
	fx.shield(feet,"frost",Vector3.FORWARD)
	fx.shield(feet,"frost",Vector3.FORWARD)
	var passes: Array[float] = []
	var material := fx._shell.material_override as ShaderMaterial
	while material!=null:
		passes.append(float(material.get_shader_parameter("foot_below")))
		material = material.next_pass as ShaderMaterial
	check(passes.size()==2 and passes.all(func(below: float) -> bool: return is_equal_approx(below,ShieldSpellFx.SHIELD_RADIUS+ShieldSpellFx.SHIELD_LIFT))
		and fx._shell_arcs.foot.is_equal_approx(feet),"the shield and its arcs go with the figure's feet under them, in both passes")
	fx.clear()

## A shader's code with its includes (the cut lies in an include for some).
func _shader_code(shader: Shader) -> String:
	var code := shader.code
	for include: String in ["res://art/shaders/fx/dr_fx_rift_bubble.gdshaderinc","res://art/shaders/fx/dr_fx_charge_runes.gdshaderinc"]:
		if code.contains(include): code += (load(include) as ShaderInclude).code
	return code

## The director's loops as the spells use them (user 2026-10-18: a loop
## hardly heard, cut off at its end): a loop starts where its take is full,
## takes its shape once its fade-in is through, and fades out where it stood
## when its anchor goes with its stop.
func _check_loops() -> void:
	var audio := AudioDirector.new()
	root.add_child(audio)
	var anchor := Node3D.new()
	world.add_child(anchor)
	var key := &"test_breath"
	audio.start_loop(key,ConeSpellFx.SOUND_BREATH_LOOP,anchor,0.0,SpellSound.FADE_IN_S,ConeSpellFx.BREATH_LOOP_FROM_S)
	var players := anchor.get_children().filter(func(node: Node) -> bool: return node is AudioStreamPlayer3D)
	var player: AudioStreamPlayer3D = players[0] if players.size()==1 else null
	check(player!=null and player.get_playback_position()>=ConeSpellFx.BREATH_LOOP_FROM_S-0.01,"a loop starts where its take is full (%.2f s)" % (player.get_playback_position() if player!=null else -1.0))
	OS.delay_msec(ceili(SpellSound.FADE_IN_S*1000.0)+20)
	audio.shape_loop(key,-6.0,0.8)
	var gain: float = SfxCatalogue.mix(ConeSpellFx.SOUND_BREATH_LOOP).gain_db
	check(player!=null and is_equal_approx(player.volume_db,gain-6.0) and is_equal_approx(player.pitch_scale,0.8),"and takes its shape after its fade-in")
	# Shaped in the frame it starts (Codex 2026-10-18: it stayed at the floor).
	var early := &"test_early"
	audio.start_loop(early,LineSpellFx.SOUND_CHARGE,anchor,0.0,SpellSound.FADE_IN_S)
	audio.shape_loop(early,-3.0,1.1)
	var shaped: AudioStreamPlayer3D = anchor.get_children().filter(func(node: Node) -> bool: return node is AudioStreamPlayer3D and node!=player).front()
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec()-since<int(SpellSound.FADE_IN_S*1000.0)+60: await process_frame
	check(is_equal_approx(shaped.volume_db,SfxCatalogue.mix(LineSpellFx.SOUND_CHARGE).gain_db-3.0),"a loop shaped as it starts reaches its shape as its fade ends (%.1f dB)" % shaped.volume_db)
	audio.stop_loop(early)
	audio.stop_loop(key)
	anchor.free()
	check(is_instance_valid(player) and player.get_parent()==audio and player.playing and not player.stream_paused,"stopped as its anchor goes, it keeps playing, fading where it stood")
	var waited := Time.get_ticks_msec()
	while is_instance_valid(player) and Time.get_ticks_msec()-waited<int(AudioDirector.LOOP_FADE_OUT_S*1000.0)+500: await process_frame
	check(not is_instance_valid(player),"and goes once faded")
	# Its world closed first: out of the tree, it goes at once (Codex 2026-10-18).
	var parked := Node3D.new()
	world.add_child(parked)
	audio.start_loop(key,ShieldSpellFx.SOUND_SHIELD_LOOP,parked)
	var left_out: Node = parked.get_child(0)
	world.remove_child(parked)
	audio.stop_loop(key)
	check(left_out.is_queued_for_deletion() and left_out.get_parent()==parked,"a loop out of the tree goes at once, where it was")
	parked.free()
	audio.free()
	# The audio server lets go of a freed player's stream on its next mixes.
	for frame in range(QUIET_FRAMES): await process_frame

## How near to `centre` the mesh of `bolt` comes (m).
func _nearest(bolt: SpellLightning, centre: Vector3) -> float:
	var nearest := INF
	for point: Vector3 in (bolt.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: nearest = minf(nearest,point.distance_to(centre))
	return nearest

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
