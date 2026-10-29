extends SceneTree
## The flame elemental (Flammenwaechter / Flame Warden; user 2026-10-10) on its
## test stage. What every elemental shares is test_elemental.gd's (earth);
## here is what is flame's own:
##   * its runtime export: the layered library, its effects of their own;
##   * the element attacks by distance: near the fire trail, otherwise the ember rain;
##   * ember rain: five marked spots (seven in the second phase), the first where the
##     player stands, each a burst of 24 that leaves a slag puddle for 6 s;
##   * fire trail: it circles the player once at about 3 m and lays a ring of burning
##     ground; a crossing costs 18 once, the ring burns 5 s;
##   * every blow of its own sets the player alight (3 s, 4 a second);
##   * slain it leaves ember stone and basalt, 10 to 14 together;
##   * it comes in through the performance work: its library through the
##     loader with an owner, every body and effect placed before it enters,
##     every look it shows known ahead, a ring's lights shared.

const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
const LIMIT := 1500
const NEAR := 0.05
## A body stands this long on a ring's stretch (s; inside the crossing's spare).
const CROSS_S := 0.67
const ELEMENT := "flame"
## The puddle each ember leaves (its spec's `leave`).
const PUDDLE_EFFECT := "elemental_puddle"
const LookWatch := preload("res://tests/look_watch.gd")
## Who keeps the library in this test (CreatureLibraries).
const ROLE := "test"

var checks := 0
var failures := 0
var app: Node
var actor: ElementalActor
var states: Array[String] = []
var blows: Array = []
var gains := {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	var looks := LookWatch.new(self)
	await _open()
	if actor!=null:
		await _wakes()
		_choice()
		await _ember_rain()
		await _fire_trail()
		await _sets_alight()
		await _dies()
	var library_root := ElementalActor.data_root(ELEMENT)
	check(not CreatureFrameLoader.unannounced.has(library_root) and not CreatureFrameLoader.late.has(library_root),
		"its library and every effect's frames came through the loader (unannounced: %s; late: %s)" % [", ".join(CreatureFrameLoader.unannounced),", ".join(CreatureFrameLoader.late)])
	check(ActorContact.placed_late.is_empty(),"nothing was placed after it entered (placed after: %s)" % ", ".join(ActorContact.placed_late))
	check(looks.missing.is_empty(),"every look the elemental, its effects and its blows showed is in the catalogue of generated looks (%s)" % looks.named())
	await _end()

## Its library, loaded ahead through the loader like the stage's (the test keeps it).
func _load() -> void:
	var loaded := [false]
	ElementalActor.when_loaded(app,ELEMENT,func() -> void: loaded[0] = true,self,ROLE)
	await _until(func() -> bool: return bool(loaded[0]),WAIT_FRAMES)
	check(bool(loaded[0]) and not CreatureFrameLoader.failed_roots.has(ElementalActor.data_root(ELEMENT)),"its library loads through the loader")

func _library() -> void:
	var data: Dictionary = Creature.library_of(ElementalActor.data_root(ELEMENT)).data
	check(not data.is_empty(),"the layered library loads")
	if data.is_empty(): return
	check(data.layers.names==["hand_l","hand_r"],"both hands are layers")
	for own: String in ["splinter","ember","puddle","puddle_end","ground_fire","ground_fire_end"]:
		check(own in data.only_fx,"the effect of its own: "+own)
	for clip: String in ["rest","ember_rain","trail_start","trail","trail_stop","p2_ember_rain","p2_trail"]:
		check(data.timing_ms.has(clip),"the clip "+clip)
	check(bool(data.loop.get("rest",false)),"its ember bed is a loop")
	check(int(data.phases.ember.burst[0])*int(GroundEffectSpec.of(ElementalArtsFlame.EMBER_EFFECT).beat_ms)==800,"an ember lands 0.8 s after its mark shows")

func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = ElementalStage.ID
	app.open_world(null)
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await process_frame
		if app.world_ready or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready,"the stage world is ready")
	if not app.world_ready: return
	app.begin()
	app.session.time_frozen = true
	app.player.controls_enabled = false
	await _load()
	_library()
	actor = ElementalStage.build(app,ELEMENT)
	check(actor!=null,"the flame elemental stands on its stage")
	if actor==null: return
	actor.state_changed.connect(func(next: String) -> void: states.append(next))
	actor.struck.connect(func(blow: Dictionary, report: Dictionary) -> void: blows.append({"blow":blow,"report":report}))
	actor.defeated.connect(func(_who: ElementalActor, drops: Dictionary) -> void: gains = drops)

func _put(ahead: float, side: float = 0.0) -> void:
	var at := actor.global_position+GaitMotion.ground_offset(actor.facing,side,ahead,1.0)
	app.player.global_position = Vector3(at.x,actor.contact.ground_y(at.x,at.z),at.z)
	app.player.velocity = Vector3.ZERO

func _until(done: Callable, limit: int = LIMIT) -> bool:
	for frame in range(limit):
		if done.call(): return true
		await physics_frame
	return done.call()

func _state(wanted: String, limit: int = LIMIT) -> bool:
	return await _until(func() -> bool: return actor.state==wanted,limit)

func _dealt(attack: String, from: int) -> Array:
	return blows.slice(from).filter(func(entry: Dictionary) -> bool: return str(entry.blow.attack)==attack)

func _hits(entries: Array) -> int:
	return entries.filter(func(entry: Dictionary) -> bool: return bool(entry.report.player)).size()

func _wakes() -> void:
	check(actor.state=="rest" and actor.clip=="rest","it rests as an ember bed")
	_put(3.0)
	check(await _state("assemble"),"the player enters: it flares up")
	check(await _state("ready"),"then it hovers ready")
	check(float(actor.entity.health_max)==640.0,"640 health")
	var lit := actor.visual.material_override as ShaderMaterial
	var last := lit
	while last.next_pass!=null: last = last.next_pass as ShaderMaterial
	check(lit.shader==CreatureLookProfile.FIRE_SHADER and last.shader==CreatureLookProfile.FIRE_FRINGE_SHADER and bool(last.get_shader_parameter("fire_fringe")),
		"its body's rim heats are see-through, in a last pass of their own")
	# Its strips' cells drawn on the canvas (package 7b): each fire pass reads
	# the frame through the reader and counts the noise's texels from the
	# strip texel its canvas began on.
	# Its origin is the strip cell's (x - at_x, -at_y), on its strip or on its page alike.
	var shown := FrameReader.shown_by(actor.visual) as SheetFrame
	var parts := str(actor.visual.animation).rsplit("_",true,1)
	var cell: Variant = actor.data.body.get(parts[0],{}).get(parts[1] if parts.size()>1 else "",[]).get(actor.visual.frame) if parts.size()>1 else null
	var origin := Vector2i(int(cell[0])-int(cell[1]),-int(cell[2])) if cell is Array else Vector2i(-1,-1)
	var counted := shown!=null and cell is Array
	for material: ShaderMaterial in [lit,last]:
		counted = counted and material.get_shader_parameter("frame_reader")==true and material.get_shader_parameter("effect_origin")==origin
	check(counted,"its fire passes count the strip's texels from the frame's place (%s)" % str(origin))

func _choice() -> void:
	for band: Array in [[1.5,"trail",["slam","blow"]],[4.0,"ember_rain",["blow","rush"]],[8.0,"ember_rain",["throw","rush"]]]:
		var fight := ElementalFight.new(actor,7)
		var wrong := 0
		for index in range(24):
			var attack := fight.choose(float(band[0]))
			if (index+1)%int(ElementalFight.ELEMENT_EVERY[1])==0: wrong += int(attack!=str(band[1]))
			else: wrong += int(attack not in band[2])
			fight.began(attack)
		check(wrong==0,"the attack choice at %.1f m: every fourth of its element (%s)" % [float(band[0]),str(band[1])])

func _ember_rain() -> void:
	actor.fight.pause_left = 1000.0
	_home()
	_put(6.5)
	var stood: Vector3 = app.player.global_position
	var from := blows.size()
	actor.set_state("ember_rain")
	var arts := actor.fight.arts as ElementalArtsFlame
	await _until(func() -> bool: return _count(ElementalArtsFlame.EMBER_EFFECT)==int(ElementalArtsFlame.EMBERS[1]))
	var marks := _effects(ElementalArtsFlame.EMBER_EFFECT)
	check(marks.size()==5,"five spots are marked")
	check(marks.all(func(mark: GroundEffect) -> bool: return _card(mark).heart.shader==ElementalFireCard.SHADER),"each mark is shader fire")
	check(marks.any(func(mark: Node3D) -> bool: return _flat(mark.global_position-stood).length()<=NEAR),"one where the player stood")
	check(marks.all(func(mark: Node3D) -> bool: return _flat(mark.global_position-stood).length()<=ElementalArtsFlame.EMBER_SCATTER_M+NEAR),"the others within 3 m of the player")
	# The bursts and their puddles: the effects' lights stay within one budget (EffectLights).
	var most := [0]
	await _until(func() -> bool:
		most[0] = maxi(most[0],EffectLights.shown())
		return _count(PUDDLE_EFFECT)>=5)
	check(most[0]>0 and most[0]<=EffectLights.MAX_LIGHTS,"its effects light the ground, at most %d lights at once (%d)" % [EffectLights.MAX_LIGHTS,most[0]])
	await _until(func() -> bool: return arts.embers_left==0 and _count(ElementalArtsFlame.EMBER_EFFECT)==0)
	var bursts := _dealt("ember",from)
	check(bursts.size()==5 and float(bursts[0].blow.damage)==24.0,"five bursts of 24")
	check(_hits(bursts)>=1,"the ember on the player's spot hits them")
	check(_count(PUDDLE_EFFECT)==5,"each leaves a slag puddle")
	var puddle: GroundEffect = _effects(PUDDLE_EFFECT)[0]
	check(is_equal_approx(puddle.seconds,6.0) and is_equal_approx(puddle.radius,0.9),"a puddle lies 6 s, 0.9 m wide")
	check(await _state("ready"),"the ember rain ends in the hover")
	_put(20.0,20.0)
	check(await _until(func() -> bool: return _count(PUDDLE_EFFECT)==0,LIMIT),"the puddles cool and are gone")
	_put(3.0)

func _fire_trail() -> void:
	actor.fight.pause_left = 1000.0
	_home()
	await _state("ready")
	_put(2.0)
	var middle: Vector3 = app.player.global_position
	var from := blows.size()
	actor.set_state("trail")
	check(await _until(func() -> bool: return actor.plain()=="trail"),"it starts to circle")
	# The player waits in the middle: nothing burns them there.
	var farthest := [0.0]
	var nearest := [100.0]
	await _until(func() -> bool:
		if actor.plain()=="trail" and (actor.fight.arts as ElementalArtsFlame).trail_turned>1.0:
			var off := _flat(actor.global_position-middle).length()
			farthest[0] = maxf(farthest[0],off)
			nearest[0] = minf(nearest[0],off)
		return actor.state=="ready")
	check(states.count("trail")==1 and actor.state=="ready","the fire trail ends in the hover")
	check(absf(farthest[0]-ElementalArtsFlame.TRAIL_RADIUS_M)<=0.5 and nearest[0]>=1.2,
		"it circles at about 3 m and passes a pillar on the inside (%.2f to %.2f)" % [nearest[0],farthest[0]])
	check((actor.fight.arts as ElementalArtsFlame).trail_turned>=TAU,"once all the way round")
	var fires := _effects(ElementalArtsFlame.GROUND_FIRE_EFFECT)
	var share: Dictionary = GroundEffectSpec.of(ElementalArtsFlame.GROUND_FIRE_EFFECT).light.share
	check(fires.size()>=int(TAU*ElementalArtsFlame.TRAIL_RADIUS_M/ElementalArtsFlame.TRAIL_GAP_M)-6,"a ring of burning ground lies round the player (%d stretches)" % fires.size())
	check(_hits(_dealt("trail",from))==0,"inside the ring nothing burns the player")
	var lit := fires.filter(func(fire: GroundEffect) -> bool: return fire.lit).size()
	var shining := fires.filter(func(fire: GroundEffect) -> bool: return _card(fire).light.visible).size()
	check(lit==int(ceil((fires.size()-int(share.slot))/float(int(share.every)))) and shining<=lit,
		"its stretches share their lights: one in three (%d of %d lit, %d shining)" % [lit,fires.size(),shining])
	check(fires.all(func(fire: GroundEffect) -> bool: return _card(fire).heart.shader==ElementalFireCard.SHADER and _card(fire).heart.next_pass==_card(fire).fringe),
		"the ring is shader fire: an opaque pass and a see-through one")
	var joined := 0
	for index in range(1,fires.size()):
		var before: GroundEffect = fires[index-1]
		var after: GroundEffect = fires[index]
		if (_card(after).heart.get_shader_parameter("seg_a") as Vector3).is_equal_approx(before.global_position) and is_equal_approx(float(_card(after).heart.get_shader_parameter("arc_a")),float(_card(before).heart.get_shader_parameter("arc_b"))): joined += 1
	check(joined==fires.size()-1,"each stretch takes up the ring where the one before ends (%d of %d joined)" % [joined,fires.size()-1])
	if not fires.is_empty():
		var fire: GroundEffect = fires[fires.size()/2]
		app.player.global_position = fire.global_position
		for frame in range(int(CROSS_S*Engine.physics_ticks_per_second)): await physics_frame
		var crossings := _dealt("trail",from)
		check(_hits(crossings)==1 and float(crossings[0].blow.damage)==18.0,"a crossing costs 18, once (%d hits)" % _hits(crossings))
		check((crossings[0].blow.effects as Array).any(func(effect: Dictionary) -> bool: return str(effect.id)=="burn"),"and sets alight")
	app.player.global_position = middle
	check(await _until(func() -> bool: return _count(ElementalArtsFlame.GROUND_FIRE_EFFECT)==0,LIMIT),"the ring burns down (5 s)")

func _sets_alight() -> void:
	_home()
	await _state("ready")
	_put(1.2)
	var from := blows.size()
	actor.set_state("slam")
	await _state("ready")
	var slams := _dealt("slam",from)
	check(slams.size()==1 and float(slams[0].blow.damage)==34.0,"the slam is the shared one: 34")
	check(slams.size()==1 and (slams[0].blow.get("effects",[]) as Array).any(func(effect: Dictionary) -> bool:
		return str(effect.id)=="burn" and float(effect.duration)==3.0 and float(effect.magnitude)==4.0),"its blows set alight: 3 s, 4 a second")
	check(actor.take_hit(10.0,app.player.global_position)==10.0,"nothing guards it: a hit counts in full")

func _dies() -> void:
	actor.take_hit(actor.entity.health_max,app.player.global_position)
	check(actor.state=="death","the last hit slays it")
	check(await _state("dead"),"its fire dies down")
	check(int(gains.get("whirl_core_flame",0))==1,"it leaves its whirl core")
	var matter := int(gains.get("ember_stone",0))+int(gains.get("basalt",0))
	check(matter>=10 and matter<=14 and absi(int(gains.get("ember_stone",0))-int(gains.get("basalt",0)))<=1,"10 to 14 ember stone and basalt, in equal shares")
	check(int(gains.get("silver",0))>=4 and int(gains.get("silver",0))<=8,"4 to 8 silver, the ore of a medium rift")

func _home() -> void:
	actor.global_position = actor.home
	actor.facing = "south"
	actor.contact.reset()

## The ground effects of spec `spec_id` under the world, in tree order.
func _effects(spec_id: String) -> Array:
	return app.world_root.get_children().filter(func(node: Node) -> bool: return node is GroundEffect and (node as GroundEffect).spec.id==spec_id and not node.is_queued_for_deletion())

func _count(spec_id: String) -> int:
	return _effects(spec_id).size()

func _card(effect: GroundEffect) -> ElementalFireCard:
	return (effect.look as GroundFireLook).card

func _flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x,0.0,offset.z)

func _end() -> void:
	# A stream still playing when the process ends is held by the audio
	# server (test_load_job.gd): stop them and let the app go first.
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	actor = null
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("FLAME ELEMENTAL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
