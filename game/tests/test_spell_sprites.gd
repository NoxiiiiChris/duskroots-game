extends SceneTree
## Spells v1 package 3 in the game: the spells' effect clips (SpellSprites,
## Documentation/plan/spells.md §5), headless:
##   * the libraries carry what the game plays (a bolt's trail, aura and
##     launch; an impact's hit and mark; the flame's heats), and Erdstoß's
##     blow delay is its spike clips' way to their rise;
##   * a clip plays once on a pooled sprite and goes back; a missing clip
##     plays nothing; a puff gives way when the pool is full, an impact takes
##     the oldest puff's sprite; a later clip waits for its time;
##   * a bolt sent off shows its launch and its see-through aura, sets puffs
##     down along its way, and where it breaks over near ground its impact and
##     mark (the flame's in the fire pair, its mark with a light while it
##     burns); over no ground neither;
##   * Erdstoß's clusters (feel pass 2, user 2026-10-18): the middle, then the
##     ring RING_M round it; the library carries its cracks under them;
##     its delayed blow waits while the world is paused (Spell.later);
##   * a flying bolt's aura is never taken for an impact; a resting sprite
##     keeps no library's textures and the pool's own scale; a sprite reused
##     changes its material;
##   * every pass reads its frame through the creatures' frame reader (bolt
##     v2 step 2): a sprite reused plain, fire, aura, plain hands each frame
##     to the passes it wears only; a released library shows its sheets'
##     cells, never on a pass that does not read through the reader, and its
##     single frames with the sheets switched off;
##   * Glutatem (feel pass 2): its tongue loops at the hands while it is
##     breathed and goes with it; on every beat its balls roll out along the
##     aim, eased from their start out to their reach, and stop there; they
##     fall from the hands to the ground and lie on its slope (user
##     2026-10-24).

const FRAME := 1.0/60.0
const ELEMENTS: Array[String] = ["flame","frost","water","earth","nature","sun","moon","star"]
const HAND := Vector3(0.0,0.7,0.0)
## What a borrower made of a lent sprite's scale.
const BORROWED_SCALE := 0.3
## The ground under Glutatem's breath: a slab tilted this much (degrees),
## rising along the aim, and how high over it the ground is looked for.
const SLOPE_DEG := 8.0
const SLOPE_SIZE := Vector3(12.0,1.0,12.0)
const PROBE_M := 10.0
## How far a spark may lie off its exact spot (m, the frame's step).
const SPARK_SLACK_M := 0.02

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
	_check_data()
	_check_spots()
	_check_pool()
	_check_aura_kept()
	_check_reader()
	await _check_breath()
	await _check_bolt()
	await _check_later()
	print("SPELL SPRITES TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _data(root: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	return parsed if parsed is Dictionary else {}

## The visible sprites of `sprites` whose animation starts with `clip`.
func _shown(sprites: SpellSprites, clip: String) -> Array[AnimatedSprite3D]:
	var found: Array[AnimatedSprite3D] = []
	for child: Node in sprites.get_children():
		var sprite := child as AnimatedSprite3D
		if sprite!=null and sprite.visible and str(sprite.animation).begins_with(clip+"_"): found.append(sprite)
	return found

func _check_data() -> void:
	for element: String in ELEMENTS:
		var bolt := _data(BoltSpell.root_of(element))
		var runtime: Dictionary = bolt.get("runtime",{})
		var timing: Dictionary = bolt.get("timing_ms",{})
		var named: Array = (runtime.get("spark_clips",[]) as Array).duplicate()
		named.append(str(runtime.get("aura_clip","")))
		named.append(str(runtime.get("launch_clip","")))
		var spacing: Array = runtime.get("spark_step_m",[])
		check(named.size()>2 and named.all(func(clip: Variant) -> bool: return timing.has(str(clip))) and spacing.size()==2 and float(spacing[0])>0.0
			and float(spacing[0])<=float(spacing[1]) and float(runtime.get("spark_side_m",-1.0))>=0.0
			and bool(bolt.get("loop",{}).get(str(runtime.get("aura_clip","")),false)) and is_equal_approx(float(runtime.get("aura_alpha",0.0)),0.5),
			"the %s bolt carries its sparks, its looping half see-through aura and its launch" % element)
		var impact := _data(BoltSpell.IMPACT_ROOT % element)
		var hit: Dictionary = impact.get("runtime",{})
		check((impact.get("timing_ms",{}) as Dictionary).has(BoltTrailFx.HIT_CLIP) and (impact.get("timing_ms",{}) as Dictionary).has(str(hit.get("mark_clip","")))
			and float(hit.get("hit_height_m",0.0))>0.0,"the %s impact carries its hit and its mark" % element)
	var heats: Array = _data(BoltSpell.IMPACT_ROOT % "flame").get("runtime",{}).get(CreatureLookProfile.FIRE_HEATS_KEY,[])
	check(heats.size()==CreatureLookProfile.FIRE_SHADER_HEATS,"the flame's impact carries its heats for the fire pair")
	var spikes := _data(AreaSlamSpellFx.SPIKES_ROOT)
	var delay := SpellBook.spec("earth_thrust").value("blow_delay_s")
	for clip: String in AreaSlamSpellFx.SPIKE_CLIPS:
		var rise: Array = spikes.get("phases",{}).get(clip,{}).get("rise",[])
		var timing: Array = spikes.get("timing_ms",{}).get(clip,[])
		var to_rise := -1.0
		if not rise.is_empty() and timing.size()>int(rise[0]):
			to_rise = 0.0
			for frame in range(int(rise[0])): to_rise += float(timing[frame])/1000.0
		check(delay>0.0 and is_equal_approx(delay,to_rise),"Erdstoß's blow lands as %s rises (%.2f s)" % [clip,to_rise])
	check((spikes.get("timing_ms",{}) as Dictionary).has(AreaSlamSpellFx.CRACKS_CLIP),"Erdstoß's library carries its cracks")

func _check_spots() -> void:
	var centre := Vector3(2.0,0.5,3.0)
	var spots := AreaSlamSpellFx.spike_spots(centre,Vector3(0.0,0.0,-2.0))
	check(spots.size()==1+AreaSlamSpellFx.RING_COUNT and spots[0]==centre,"a cluster in the middle first, then the ring")
	var ring := spots.slice(1)
	check(ring.all(func(spot: Vector3) -> bool: return is_equal_approx(spot.distance_to(centre),AreaSlamSpellFx.RING_M) and is_equal_approx(spot.y,centre.y)),
		"the ring stands RING_M round the middle")
	check((spots[1]-centre).normalized().is_equal_approx(Vector3(0.0,0.0,-1.0)),"the ring starts along the heading")

func _check_pool() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var loader := CreatureFrameLoader.of(root)
	var sprites := SpellSprites.of(world,loader)
	check(sprites!=null and SpellSprites.of(world,loader)==sprites and SpellSprites.of(null,loader)==null,"one per world, none without one")
	var impact := BoltSpell.IMPACT_ROOT % "frost"
	check(sprites.play(impact,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED) and sprites.playing()==1,"a clip plays")
	var hit := _shown(sprites,BoltTrailFx.HIT_CLIP)
	var material := hit[0].material_override as ShaderMaterial if hit.size()==1 else null
	check(material!=null and material.shader==SpellSprites.SHADER and int(material.get_shader_parameter("depth_mode"))==SpellSprites.Depth.GROUNDED
		and material.get_shader_parameter("frame_texture") is Texture2D,"unshaded, sorted at its base, reading the frame shown")
	# User 2026-10-16: everything drawn in the world goes with the views.
	check(hit.size()==1 and hit[0].has_meta(CutawayPieces.FOLLOWED_META) and (hit[0].get_meta(CutawayPieces.FOOT_META) as Vector3).is_equal_approx(Vector3.ZERO),
		"it goes with the cave and home cuts and the Riss-Sog by its place")
	check(not sprites.play(impact,"nothing",Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.UPRIGHT) and not sprites.play("","hit",Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.UPRIGHT),
		"a missing clip or no library plays nothing")
	if hit.size()==1:
		hit[0].scale = Vector3.ONE*BORROWED_SCALE
		hit[0].animation_finished.emit()
	check(hit.size()==1 and sprites.playing()==0 and not hit[0].visible,"a played clip goes back to the pool")
	check(hit.size()==1 and hit[0].scale.is_equal_approx(SpellSprites.REST_SCALE),"it comes back at the pool's own scale, whatever its borrower made of it")
	check(hit.size()==1 and hit[0].sprite_frames==null and material.get_shader_parameter("frame_texture")==null,"resting, it keeps no library's frames")
	var frost_mark := str(_data(impact).runtime.mark_clip)
	check(sprites.play(impact,frost_mark,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.FLAT),"a mark plays")
	var lying := _shown(sprites,frost_mark)
	check(lying.size()==1 and int((lying[0].material_override as ShaderMaterial).get_shader_parameter("depth_mode"))==SpellSprites.Depth.FLAT,"a mark lies flat on the ground")
	if lying.size()==1: lying[0].animation_finished.emit()
	var trail := BoltSpell.root_of("frost")
	var puffs := 0
	for index in range(SpellSprites.MAX_SPRITES+4):
		if sprites.play(trail,"spark_a",Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.UPRIGHT,false): puffs += 1
	check(puffs==SpellSprites.MAX_SPRITES and sprites.playing()==SpellSprites.MAX_SPRITES,"puffs give way when the pool is full (%d)" % puffs)
	check(sprites.play(impact,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED) and sprites.playing()==SpellSprites.MAX_SPRITES
		and _shown(sprites,BoltTrailFx.HIT_CLIP).size()==1,"an impact takes the oldest puff's sprite")
	world.queue_free()
	var later := Node3D.new()
	root.add_child(later)
	var waiting := SpellSprites.of(later,loader)
	check(waiting.play(impact,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED,true,0.1) and waiting.playing()==0,"a later clip waits")
	waiting._process(0.05)
	check(waiting.playing()==0,"until its time")
	waiting._process(0.06)
	check(waiting.playing()==1,"and then plays")
	var flame := BoltSpell.IMPACT_ROOT % "flame"
	var mark := str(_data(flame).runtime.mark_clip)
	check(waiting.play(flame,mark,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.FLAT),"the flame's mark plays")
	var burning := _shown(waiting,mark)
	var fire := burning[0].material_override as ShaderMaterial if burning.size()==1 else null
	check(fire!=null and fire.shader==CreatureLookProfile.FIRE_SHADER and fire.next_pass is ShaderMaterial and (fire.next_pass as ShaderMaterial).shader==CreatureLookProfile.FIRE_FRINGE_SHADER
		and bool(fire.get_shader_parameter("flat_depth")) and not bool(fire.get_shader_parameter("ground_depth"))
		and bool((fire.next_pass as ShaderMaterial).get_shader_parameter("flat_depth")) and int(fire.get_shader_parameter("fire_count"))==CreatureLookProfile.FIRE_SHADER_HEATS,
		"the flame's mark wears the flame elemental's fire pair, lying flat on the ground")
	check(waiting._burns.size()==1,"and gives light while it burns")
	waiting._process(2.0)
	check(waiting._burns.is_empty(),"its light goes when the burning ends")
	if burning.size()==1: burning[0].animation_finished.emit()
	check(waiting.play(impact,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED),"a frost hit plays")
	var reused := _shown(waiting,BoltTrailFx.HIT_CLIP)
	check(burning.size()==1 and reused.has(burning[0]) and (burning[0].material_override as ShaderMaterial).shader==SpellSprites.SHADER,
		"the flame's sprite reused for frost leaves the fire pair")
	later.queue_free()

## A flying bolt's aura stays its own however full the pool is.
func _check_aura_kept() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sprites := SpellSprites.of(world,CreatureFrameLoader.of(root))
	var trail := BoltSpell.root_of("frost")
	for index in range(SpellSprites.MAX_SPRITES): sprites.play(trail,"spark_a",Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.UPRIGHT,false)
	var caster := Node3D.new()
	world.add_child(caster)
	var bolt := MobProjectile.made(BoltSpell.bolt_spec())
	world.add_child(bolt)
	bolt.fly(BoltSpell.launch_for(SpellBook.spec("element_bolt"),caster,HAND,Vector3.RIGHT,HAND+Vector3.RIGHT*2.0,"frost"))
	bolt.set_physics_process(false)
	sprites.follow(bolt,trail,BoltSpell.IMPACT_ROOT % "frost",Vector3.RIGHT)
	var aura := _shown(sprites,"aura")
	check(aura.size()==1,"a bolt finds a sprite for its aura in a full pool")
	for index in range(SpellSprites.MAX_SPRITES):
		sprites.play(BoltSpell.IMPACT_ROOT % "frost",BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED)
	bolt.global_position = HAND+Vector3(2.0,0.0,0.0)
	sprites._process(FRAME)
	check(aura.size()==1 and aura[0].visible and str(aura[0].animation).begins_with("aura_") and absf(aura[0].global_position.x-2.0)<0.01,
		"impacts never take it while the bolt flies")
	world.remove_child(sprites)
	check(sprites._bolts.is_empty() and not bolt.retired.get_connections().any(func(link: Dictionary) -> bool: return (link.callable as Callable).get_object()==sprites._bolt_trail),
		"a world that goes lets go of its bolts in flight")
	sprites.free()
	world.queue_free()

## Erdstoß's blow waits blow_delay_s of the world's ticks, held by its pause.
## Every pass reads its frame through the frame reader of its pooled sprite.
func _check_reader() -> void:
	check([SpellSprites.SHADER,SpellSprites.AURA_SHADER,CreatureLookProfile.FIRE_SHADER,CreatureLookProfile.FIRE_FRINGE_SHADER].all(
		func(shader: Shader) -> bool: return FrameReader.reads(shader)),"every pass a spell clip wears reads through the frame reader")
	var world := Node3D.new()
	root.add_child(world)
	var sprites := SpellSprites.of(world,CreatureFrameLoader.of(root))
	var plain := BoltSpell.IMPACT_ROOT % "frost"
	var flame := BoltSpell.IMPACT_ROOT % "flame"
	var trail := BoltSpell.root_of("frost")
	var sprite := sprites.start_clip(plain,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED,true,false)
	check(sprite!=null and _handed(sprites,sprite),"a plain clip's pass is handed the frame shown")
	if sprite!=null:
		sprite.frame = 1
		check(_handed(sprites,sprite),"and the next frame")
	# One sprite in turn: the fire pair, the aura, plain again.
	for turn: Array in [[flame,str(_data(flame).runtime.mark_clip),false,"the fire pair"],[trail,str(_data(trail).runtime.aura_clip),true,"the aura"],
			[plain,BoltTrailFx.HIT_CLIP,false,"plain again"]]:
		if sprite!=null: sprite.animation_finished.emit()
		var next := sprites.start_clip(str(turn[0]),str(turn[1]),Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.UPRIGHT,true,bool(turn[2]))
		check(next!=null and next==sprite and _handed(sprites,next),"reused for %s, it hands the frame to the passes it wears only" % turn[3])
	if sprite!=null: sprite.animation_finished.emit()
	check(sprite!=null and sprites._passes_of(sprite).all(func(material: ShaderMaterial) -> bool: return material.get_shader_parameter("frame_texture")==null),
		"resting, none of its passes holds a frame")
	# The spells' libraries are released (sheet_release.json): read from their sheets.
	var library := sprites.library_of(plain)
	check(int(library.get("backend",-1))==LookContract.Backend.SHEETS,"a released spell library is read from its sheets")
	var cell := sprites.start_clip(plain,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED,true,false)
	check(cell!=null and FrameReader.shown_by(cell) is SheetFrame and _handed(sprites,cell),"its cells are read from the pages through the reader")
	var bare := ShaderMaterial.new()
	bare.shader = Shader.new()
	bare.shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(1.0); }\n"
	var fire_head := ShaderMaterial.new()
	fire_head.shader = CreatureLookProfile.FIRE_SHADER
	fire_head.next_pass = bare
	check(not sprites.shows(plain,library,bare) and not sprites.shows(plain,library,fire_head) and not sprites.shows(plain,library,StandardMaterial3D.new()),
		"a sheet's frame never goes to a chain with a pass that does not read through the reader")
	check(sprites.shows(plain,{"backend":LookContract.Backend.FRAMES},bare),"a library read from its frames shows on any pass")
	if cell!=null: cell.animation_finished.emit()
	# The sheets switched off (the emergency stop): the single frames, through the same reader.
	CreatureSheets.enabled = false
	Creature._libraries.clear()
	var single := sprites.start_clip(plain,BoltTrailFx.HIT_CLIP,Vector3.ZERO,Vector3.RIGHT,SpellSprites.Depth.GROUNDED,true,false)
	check(single!=null and FrameReader.shown_by(single)!=null and not FrameReader.shown_by(single) is SheetFrame and _handed(sprites,single),
		"with the sheets switched off it shows its single frames through the reader")
	CreatureSheets.enabled = true
	Creature._libraries.clear()
	world.queue_free()

## Whether every pass `sprite` wears is handed the frame it shows (a sheet's
## cell: its page), and no pass it owns but does not wear any more.
func _handed(sprites: SpellSprites, sprite: AnimatedSprite3D) -> bool:
	var shown := FrameReader.shown_by(sprite)
	var reader := sprites._reader(sprite)
	if shown==null or reader==null: return false
	var page: Texture2D = (shown as SheetFrame).page if shown is SheetFrame else shown
	var worn: Array[ShaderMaterial] = []
	var material := sprite.material_override as ShaderMaterial
	while material!=null:
		worn.append(material)
		material = material.next_pass as ShaderMaterial
	for owned: ShaderMaterial in sprites._passes_of(sprite):
		var wearing := owned in worn
		if reader.has(owned)!=wearing: return false
		if wearing and not (bool(owned.get_shader_parameter("frame_reader")) and owned.get_shader_parameter("frame_texture")==page): return false
	return not worn.is_empty()

func _check_breath() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var slope := StaticBody3D.new()
	slope.collision_layer = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SLOPE_SIZE
	shape.shape = box
	slope.add_child(shape)
	slope.position = Vector3(1.0,-SLOPE_SIZE.y*0.5,0.0)
	slope.rotation = Vector3(0.0,0.0,deg_to_rad(SLOPE_DEG))
	world.add_child(slope)
	await physics_frame
	await physics_frame
	var sprites := SpellSprites.of(world,CreatureFrameLoader.of(root))
	var runtime := sprites.runtime_of(ConeSpellFx.BREATH_ROOT)
	check(not runtime.is_empty() and int(runtime.get("balls_per_beat",0))>0,"Glutatem's library carries its stream")
	var fx := SpellFx.new()
	fx.world = world
	var hands := Vector3(1.0,1.0,0.0)
	fx.breath(sprites,hands,Vector3.RIGHT,ConeSpellFx.BREATH_BEAT_S*0.5)
	var tongue := _shown(sprites,str(runtime.get("tongue_clip","")))
	var balls: Array[AnimatedSprite3D] = []
	for clip: Variant in runtime.get("ball_clips",[]): balls.append_array(_shown(sprites,str(clip)))
	check(tongue.size()==1 and tongue[0].global_position.is_equal_approx(hands),"its tongue licks at the hands")
	check(balls.size()==int(runtime.get("balls_per_beat",0)),"a beat's balls roll out (%d)" % balls.size())
	var start := float(runtime.get("start_m",0.0))
	var reach := float(runtime.get("reach_m",0.0))
	check(balls.all(func(ball: AnimatedSprite3D) -> bool: return is_equal_approx(Vector2(ball.global_position.x-hands.x,ball.global_position.z-hands.z).length(),start)),"each from its start")
	sprites._process(float(runtime.get("travel_s",0.0))*0.5)
	var midway := balls.all(func(ball: AnimatedSprite3D) -> bool:
		var out := Vector2(ball.global_position.x-hands.x,ball.global_position.z-hands.z).length()
		return out>start+0.01 and out<reach and ball.global_position.y<hands.y and ball.global_position.x>hands.x)
	check(midway,"rolling out along the aim, falling from the hands")
	sprites._process(float(runtime.get("travel_s",0.0)))
	var lying := func(ball: AnimatedSprite3D) -> bool:
		var at := ball.global_position
		var ground := sprites.ground_at(Vector3(at.x,PROBE_M,at.z),0.0,PROBE_M*2.0)
		return is_equal_approx(Vector2(at.x-hands.x,at.z-hands.z).length(),reach) and is_equal_approx(at.y,ground+ConeSpellFx.BREATH_REST_M)
	check(balls.all(func(ball: AnimatedSprite3D) -> bool: return not ball.visible or lying.call(ball)),"stopping at their reach, lying on the slope under them")
	fx.breath(sprites,hands+Vector3(0.0,0.0,0.5),Vector3.RIGHT,ConeSpellFx.BREATH_BEAT_S)
	check(tongue.size()==1 and tongue[0].global_position.is_equal_approx(hands+Vector3(0.0,0.0,0.5)),"the tongue follows the hands")
	fx.end_breath()
	check(tongue.size()==1 and not tongue[0].visible and fx._tongue==null,"and goes when the breath ends")
	world.queue_free()

func _check_later() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var fired := [0]
	Spell.later(world,0.05,func() -> void: fired[0] += 1)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	for tick in range(12): await physics_frame
	check(fired[0]==0,"a paused world holds a delayed blow")
	world.process_mode = Node.PROCESS_MODE_INHERIT
	for tick in range(12): await physics_frame
	check(fired[0]==1 and world.get_child_count()==0,"it lands once the world runs again, once")
	Spell.later(null,0.01,func() -> void: fired[0] += 1)
	world.queue_free()

func _check_bolt() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.GROUND
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0,1.0,30.0)
	shape.shape = box
	floor_body.add_child(shape)
	world.add_child(floor_body)
	floor_body.global_position = Vector3(0.0,-0.5,0.0)
	await physics_frame
	await physics_frame
	var sprites := SpellSprites.of(world,CreatureFrameLoader.of(root))
	var caster := Node3D.new()
	world.add_child(caster)
	var bolt := MobProjectile.made(BoltSpell.bolt_spec())
	world.add_child(bolt)
	var spec := SpellBook.spec("element_bolt")
	bolt.fly(BoltSpell.launch_for(spec,caster,HAND,Vector3.RIGHT,HAND+Vector3.RIGHT*spec.value("range_m"),"flame"))
	bolt.set_physics_process(false)
	sprites.follow(bolt,BoltSpell.root_of("flame"),BoltSpell.IMPACT_ROOT % "flame",Vector3.RIGHT)
	var aura := _shown(sprites,"aura")
	check(_shown(sprites,"launch").size()==1 and aura.size()==1 and sprites.playing()==2,"a bolt sent off shows its launch and its aura")
	var veil := aura[0].material_override as ShaderMaterial if aura.size()==1 else null
	check(veil!=null and veil.shader==SpellSprites.AURA_SHADER and is_equal_approx(aura[0].modulate.a,0.5) and aura[0].alpha_cut==SpriteBase3D.ALPHA_CUT_DISABLED,
		"its aura is drawn half see-through (blended at its modulate alpha, never cut)")
	check(aura.size()==1 and GeneratedLooks.unknown_of(aura[0]).is_empty(),"its aura's look is warmed ahead (no compile at the first cast)")
	var ticks := 0
	while bolt.visible and ticks<240:
		bolt._physics_process(FRAME)
		if bolt.visible: sprites._process(FRAME)
		ticks += 1
	var runtime: Dictionary = _data(BoltSpell.root_of("flame")).runtime
	var spacing: Array = runtime.spark_step_m
	var side := float(runtime.spark_side_m)
	# Its way along its arc from the hand to its range, the sparks the fixed spread sets on it.
	var expected := 0
	var way := BoltTrailFx.spark_spacing(spacing,0)
	while way<=bolt.arc_flight.path_m+SPARK_SLACK_M:
		expected += 1
		way += BoltTrailFx.spark_spacing(spacing,expected)
	var sparks: Array[AnimatedSprite3D] = _shown(sprites,"spark_a")+_shown(sprites,"spark_b")
	check(not bolt.visible and sparks.size()>=expected-1 and sparks.size()<=expected,"a spark every 0.3 to 0.7 m of its way, the last stretch's too (%d of %d)" % [sparks.size(),expected])
	sparks.sort_custom(func(a: AnimatedSprite3D, b: AnimatedSprite3D) -> bool: return a.global_position.x<b.global_position.x)
	var spaced := true
	for index in range(1,sparks.size()):
		var gap := sparks[index].global_position.x-sparks[index-1].global_position.x
		spaced = spaced and gap>=float(spacing[0])-SPARK_SLACK_M and gap<=float(spacing[1])+SPARK_SLACK_M
	check(spaced and sparks.all(func(spark: AnimatedSprite3D) -> bool: return absf(spark.global_position.z)<=side+SPARK_SLACK_M)
		and sparks.any(func(spark: AnimatedSprite3D) -> bool: return absf(spark.global_position.z)>side*0.5),
		"each lies its spacing after the one before, up to its side offset beside the way, not all on it")
	check(_shown(sprites,"aura").is_empty(),"its aura goes with it")
	var hits := _shown(sprites,BoltTrailFx.HIT_CLIP)
	var mark := str(_data(BoltSpell.IMPACT_ROOT % "flame").runtime.mark_clip)
	check(hits.size()==1 and _shown(sprites,mark).size()==1 and absf(hits[0].global_position.y)<0.01 and absf(hits[0].global_position.x-spec.value("range_m"))<0.3,
		"where it breaks its impact and mark stand on the ground below")
	check(hits.size()==1 and (hits[0].material_override as ShaderMaterial).shader==CreatureLookProfile.FIRE_SHADER,"the flame's impact burns in the fire pair")
	# Over no ground (beyond the floor) neither shows.
	bolt.fly(BoltSpell.launch_for(spec,caster,Vector3(40.0,0.7,0.0),Vector3.RIGHT,Vector3(40.0+spec.value("range_m"),0.7,0.0),"frost"))
	bolt.set_physics_process(false)
	sprites.follow(bolt,BoltSpell.root_of("frost"),BoltSpell.IMPACT_ROOT % "frost",Vector3.RIGHT)
	ticks = 0
	while bolt.visible and ticks<240:
		bolt._physics_process(FRAME)
		ticks += 1
	check(not bolt.visible and _shown(sprites,BoltTrailFx.HIT_CLIP).size()==1,"over no ground no impact shows")
	world.queue_free()
