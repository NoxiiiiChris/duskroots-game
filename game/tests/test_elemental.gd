extends SceneTree
## The earth elemental (Geröllwächter) led through its states, headless in the
## real app on its test stage (ElementalStage):
##   * the export: both hand layers, a hand spot for every pose of every body
##     clip, the free hands' own clips, the effects that are actors, every strip;
##   * it rests as a heap until the player enters its chamber, puts itself
##     together, and its attack choice follows the distance bands, never twice
##     the same, every fourth an attack of its element;
##   * every attack is a blow with the user's values (slam 34, shell ring 30,
##     columns 26 and one hit per row, splinters 16, rush 30 with a hard throw,
##     the fist 28), the shell takes a fifth of a hit;
##   * the fist: let go where the body's picture shows it, it strikes, sticks
##     and can be hit there (one and a half times on the body), comes back and
##     is caught on the catch clip's spot;
##   * below half health the second phase (the p2_ clips);
##   * the player leaves: it glides home, falls apart and is whole again; slain, its heap
##     stays, it leaves its drops and takes no more hits.

const LookWatch := preload("res://tests/look_watch.gd")

const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
const QUIET_FRAMES := 30
## Physics frames a part of the fight may take before the test gives up.
const LIMIT := 1500
const NEAR := 0.05
const FAR_AWAY_M := 30.0

var checks := 0
var failures := 0
var app: Node
var actor: ElementalActor
var states: Array[String] = []
var blows: Array = []
## The sound events it was heard by (its cues), in order.
var heard: Array[StringName] = []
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
	_library()
	await _open()
	if actor!=null:
		await _wakes()
		_choice()
		await _attacks()
		await _fist()
		await _second_phase()
		await _leaves()
		await _dies()
	check(looks.missing.is_empty(),"every look the elemental, its pieces and its blows showed is in the catalogue of generated looks (%s)" % looks.named())
	await _end()

func _library() -> void:
	var root := ElementalActor.data_root("earth")
	var library := Creature.library_of(root)
	var data: Dictionary = library.data
	check(not data.is_empty(),"the layered library loads")
	if data.is_empty(): return
	check(LookContract.loaded(library) and Array(["body","fx"]+data.layers.names).all(func(channel: String) -> bool: return library.channel_frames.get(channel) is SpriteFrames),
		"the one builder shows it: the body, its effects and each hand (%s)" % ", ".join(library.get("errors",PackedStringArray())))
	check(data.layers.names==["hand_l","hand_r"],"both hands are layers")
	check(data.only_fx==["column","splinter"],"columns and splinters are effects of their own")
	var missing := 0
	var spots := 0
	# Its strips lie in its source version (library.json `strips`, package 7c).
	var strips := LookContract.strips_of(root,data)
	for clip: String in data.body:
		var count: int = data.timing_ms[clip].size()
		for layer: String in data.layers.names:
			if not data.hands_m.get(clip,{}).has(layer) or data.hands_m[clip][layer].size()!=count: spots += 1
			if not data.layers.frames.get(clip,{}).has(layer): missing += 1
		for direction: String in data.directions:
			if (data.body[clip][direction] as Array).any(func(cell: Variant) -> bool: return cell!=null) and not ResourceLoader.exists(strips+clip+"/"+direction+".png"): missing += 1
	for clip: String in data.layers.frames:
		for layer: String in data.layers.frames[clip]:
			for direction: String in data.directions:
				if (data.layers.frames[clip][layer][direction] as Array).any(func(cell: Variant) -> bool: return cell!=null) and not ResourceLoader.exists(strips+"layers/"+layer+"/"+clip+"/"+direction+".png"): missing += 1
	check(spots==0,"every body clip carries each hand's spot per pose")
	check(missing==0,"every body and layer strip is there")
	for side: String in ["l","r"]:
		for own: String in ["fist_fly_","fist_hit_","fist_pull_","hand_return_"]:
			check(data.only_layer.get(own+side,"")=="hand_"+side and data.hands_m.has(own+side),"the free hand's clip "+own+side)
		check(int(data.free_hand["blow_"+side].from_pose)>0 and int(data.free_hand["blow_catch_"+side].until_pose)==0,"the blow hands the "+side+" hand over and back")
	for clip: String in data.timing_ms:
		if clip.begins_with(ElementalActor.PHASE_TWO): check(data.timing_ms.has(clip.trim_prefix(ElementalActor.PHASE_TWO)),"the second-phase clip "+clip+" has its twin")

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
	actor = ElementalStage.build(app)
	check(actor!=null,"the elemental stands on its stage")
	if actor==null: return
	actor.state_changed.connect(func(next: String) -> void: states.append(next))
	actor.struck.connect(func(blow: Dictionary, report: Dictionary) -> void: blows.append({"blow":blow,"report":report}))
	actor.cue.connect(func(id: String, _at: Vector3) -> void: heard.append(StringName(id)))
	actor.defeated.connect(func(_who: ElementalActor, drops: Dictionary) -> void: gains = drops)

## Sets the player `ahead` m in front of the elemental (`side` m to its left).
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

## The blows of one attack dealt since `from`.
func _dealt(attack: String, from: int) -> Array:
	return blows.slice(from).filter(func(entry: Dictionary) -> bool: return str(entry.blow.attack)==attack)

func _hits(entries: Array) -> int:
	return entries.filter(func(entry: Dictionary) -> bool: return bool(entry.report.player)).size()

func _wakes() -> void:
	check(actor.state=="rest" and actor.clip=="rest","it rests as a heap")
	check(_flat(app.player.global_position-actor.home).length()>actor.chamber_m,"the player starts outside the chamber")
	for frame in range(30): await physics_frame
	check(actor.state=="rest","the heap stays while the player is outside")
	# Its body entered the world at its place (ActorContact.PLACEMENT_SLACK_M).
	check(ActorContact.placed_late.is_empty(),"its body entered the world at its place (placed after: %s)" % ", ".join(ActorContact.placed_late))
	check(actor.take_hit(50.0,actor.global_position)==0.0,"a heap takes no hit")
	_put(3.0)
	check(await _state("assemble"),"the player enters: it puts itself together")
	check(await _state("ready"),"then it hovers ready")
	check(actor.is_in_group(ActorContact.GROUP),"it stands in the world like every creature")

func _choice() -> void:
	for band: Array in [[1.5,"shell",["slam","blow"]],[4.0,"columns",["blow","rush"]],[8.0,"columns",["throw","rush"]]]:
		var fight := ElementalFight.new(actor,7)
		var last := ""
		var repeats := 0
		var wrong := 0
		for index in range(24):
			var attack := fight.choose(float(band[0]))
			if attack==last: repeats += 1
			if (index+1)%int(ElementalFight.ELEMENT_EVERY[1])==0: wrong += int(attack!=str(band[1]))
			else: wrong += int(attack not in band[2])
			fight.began(attack)
			last = attack
		check(repeats==0 and wrong==0,"the attack choice at %.1f m: its band, never twice, every fourth of its element" % float(band[0]))
	var waiting := ElementalFight.new(actor,7)
	waiting.pause_left = 1.0
	check(waiting.choose(1.5).is_empty(),"no attack during the pause")

func _attacks() -> void:
	actor.fight.pause_left = 1000.0
	var vitals: PlayerVitalsState = app.session.world.vitals.get(app.player.actor_id)
	var health := vitals.health
	var from := blows.size()
	_put(1.0)
	actor.set_state("slam")
	check(await _state("ready"),"the slam ends in the hover")
	var slams := _dealt("slam",from)
	check(slams.size()==1 and float(slams[0].blow.damage)==34.0 and _hits(slams)==1,"the slam is one blow of 34 that meets the player")
	check(vitals.health<health,"the slam's blow reaches the player through the world authority")
	# From here the player is only counted, not hurt (the test needs them alive).
	var impacts := WorldImpacts.of(actor)
	var authority := impacts.authority
	impacts.authority = null
	from = blows.size()
	_put(2.0)
	actor.set_state("shell")
	await _until(func() -> bool: return (actor.fight.arts as ElementalArtsEarth).shelled(actor.plain(),actor.pose))
	var before := actor.entity.health
	check(is_equal_approx(actor.take_hit(100.0,app.player.global_position),20.0) and is_equal_approx(before-actor.entity.health,20.0),"pulled tight it takes a fifth of a hit")
	check(actor.state=="shell","and does not flinch in its shell")
	_put(2.0)
	check(await _state("ready"),"the shell ends in the hover")
	var rings := _dealt("shell",from)
	check(rings.size()==1 and float(rings[0].blow.damage)==30.0 and _hits(rings)==1,"the shell bursts as one ring of 30")
	from = blows.size()
	_put(4.0)
	actor.set_state("columns")
	await _state("ready")
	await _until(func() -> bool: return (actor.fight.arts as ElementalArtsEarth).row_left==0 and _columns()==0)
	var columns := _dealt("column",from)
	check(columns.size()==int(ElementalArtsEarth.COLUMNS[1]),"a row of five columns breaks out")
	check(_hits(columns)==1 and float(columns[0].blow.damage)==26.0,"a row hits the player once, with 26")
	from = blows.size()
	_put(5.0)
	actor.set_state("throw")
	var most := [0]
	await _until(func() -> bool:
		most[0] = maxi(most[0],_splinters())
		return actor.state=="ready" and _splinters()==0)
	check(most[0]==ElementalFight.SPLINTERS,"three splinters fly")
	# A mob's projectile now (package 6): its blow its spec's 16, its hit heard as its thrower's voice.
	check(int(heard.count(ElementalVoice.id("earth","splinter_hit")))>=1 and is_equal_approx(ProjectileSpec.of(ElementalFight.SPLINTER_SPEC).damage,16.0),"a splinter hits the player with 16")
	from = blows.size()
	_home()
	_put(3.0)
	var start := actor.global_position
	actor.set_state("rush")
	check(await _state("ready"),"the rush ends in the hover")
	var run := _flat(actor.global_position-start).length()
	check(run>1.0 and run<=ElementalFight.RUSH_M+NEAR,"the rush runs at most 7 m (%.2f)" % run)
	var rams := _dealt("rush",from).filter(func(entry: Dictionary) -> bool: return bool(entry.report.player))
	check(rams.size()==1 and float(rams[0].blow.damage)==30.0 and float(rams[0].blow.push)==10.0,"it rams the player once: 30 and a hard throw")
	check(actor.collision_mask==PhysicsLayers.MOB_MASK,"after the rush the player stops it again")
	impacts.authority = authority

func _fist() -> void:
	var impacts := WorldImpacts.of(actor)
	var authority := impacts.authority
	impacts.authority = null
	var from := blows.size()
	_home()
	_put(3.5)
	actor.set_state("blow")
	var hand: ElementalHand = null
	var let_go := Vector3.ZERO
	for frame in range(LIMIT):
		# Where the body's picture shows the hand a step before it is let go.
		var free: Dictionary = actor.data.free_hand.get(actor.plain(),{})
		if free.has("from_pose") and actor.pose<int(free.from_pose): let_go = actor.hands.point(str(free.layer),actor.clip,int(free.from_pose))
		await physics_frame
		for candidate: ElementalHand in actor.hands.list:
			if candidate.away(): hand = candidate
		if hand!=null: break
	check(hand!=null,"the blow lets a hand go")
	if hand==null: return
	var step := ElementalHand.FLY_SPEED/float(Engine.physics_ticks_per_second)
	check(_flat(hand.at-let_go).length()<=step+NEAR and absf(hand.height-let_go.y)<=NEAR,"the hand is let go where the body's picture shows it")
	check(await _until(func() -> bool: return hand.exposed()),"the fist strikes and sticks in the ground")
	var strikes := _dealt("blow",from)
	check(strikes.size()==1 and float(strikes[0].blow.damage)==28.0 and _hits(strikes)==1,"the fist's blow of 28 meets a player who stays")
	check(not actor.hands.home() and actor.fight.choose(1.5)!="slam","one-handed it has no two-handed attack")
	var fist: ElementalFist = actor.hands.fists[actor.hands.list.find(hand)]
	check(fist.is_in_group(ActorContact.GROUP),"the stuck fist stands in the world")
	var before := actor.entity.health
	check(is_equal_approx(fist.take_hit(20.0,app.player.global_position),30.0) and is_equal_approx(before-actor.entity.health,30.0),"a hit on the stuck fist counts one and a half times")
	var caught := [INF]
	check(await _until(func() -> bool:
		if hand.mode==ElementalHand.Mode.WAIT: caught[0] = (hand.at-_ground(actor.hands.catch_point(hand))).length()+absf(hand.height-actor.hands.catch_point(hand).y)
		return actor.hands.home()),"the hand comes back and is caught")
	check(caught[0]<=NEAR,"it waits on the catch clip's spot (%.3f m off)" % caught[0])
	check(not fist.is_in_group(ActorContact.GROUP) and "catch" in states,"caught, the fist is part of the body again")
	await _state("ready")
	impacts.authority = authority

func _second_phase() -> void:
	check(actor.phase==1,"phase one above half health")
	actor.fight.pause_left = 1000.0
	actor.take_hit(actor.entity.health-actor.entity.health_max*ElementalActor.PHASE_TWO_SHARE+1.0,app.player.global_position)
	check(await _state("phase_change"),"below half health it rears up")
	actor.take_hit(1.0,app.player.global_position)
	check(await _state("ready") and actor.phase==2,"then it is in its second phase")
	check(actor.clip.begins_with(ElementalActor.PHASE_TWO),"and plays the second-phase clips")
	check(states.count("phase_change")==1,"it rears up once, whatever hits it meanwhile")
	check(is_equal_approx(float(ElementalActor.GLIDE_SPEED[2]),2.3) and int(ElementalArtsEarth.COLUMNS[2])==7,"faster, with seven columns")
	# Its seven columns stand lit six at a time at most: the creatures' light
	# budget (EffectLights, user 2026-10-16: 6) never darkens one of them.
	var column_from := blows.size()
	_put(4.0)
	actor.set_state("columns")
	var lit := await _column_lights()
	check(_dealt("column",column_from).size()==int(ElementalArtsEarth.COLUMNS[2]) and lit>0 and lit<=EffectLights.MAX_LIGHTS,
		"a row of seven columns wants at most %d lights at once (%d)" % [EffectLights.MAX_LIGHTS,lit])
	await _state("ready")
	var from := states.size()
	actor.fight.pause_left = 0.0
	_put(3.0)
	check(await _until(func() -> bool: return states.slice(from).any(func(entered: String) -> bool: return entered in ElementalActor.ATTACKS)),"left alone it attacks by itself")
	await _state("ready")
	check(await _until(func() -> bool: return actor.hands.home() and actor.state=="ready"),"its hands are home again")

func _leaves() -> void:
	actor.fight.pause_left = 1000.0
	var from := states.size()
	var away := actor.home+_flat(app.player.global_position-actor.home).normalized()*FAR_AWAY_M
	app.player.global_position = Vector3(away.x,app.player.global_position.y,away.z)
	check(await _state("rest",LIMIT*3),"the player leaves: it goes back to a heap")
	check("fall_apart" in states.slice(from),"by falling apart")
	check(actor.phase==1 and is_equal_approx(actor.entity.health,actor.entity.health_max),"as a heap it is whole again: full health, phase one")
	check(_flat(actor.global_position-actor.home).length()<=ElementalActor.HOME_M+NEAR,"at its home (%.2f m off)" % _flat(actor.global_position-actor.home).length())

func _dies() -> void:
	app.player.global_position = Vector3(actor.home.x+2.0,actor.home.y,actor.home.z)
	check(await _state("ready"),"the player comes back: it rises again")
	actor.take_hit(actor.entity.health_max,app.player.global_position)
	check(actor.state=="death","the last hit slays it")
	check(await _state("dead"),"its stones come to rest")
	check(not actor.is_in_group(ActorContact.GROUP) and actor.take_hit(50.0,actor.global_position)==0.0,"the heap is no body any more")
	check(int(gains.get("whirl_core_earth",0))==1,"it leaves its whirl core")
	check(int(gains.get("stone",0))>=10 and int(gains.get("stone",0))<=14,"10 to 14 stone")
	check(int(gains.get("silver",0))>=4 and int(gains.get("silver",0))<=8,"4 to 8 silver, the ore of a medium rift")
	check(str(actor.as_data().state)=="dead" and actor.pose==actor.data.timing_ms[actor.clip].size()-1,"its heap stays on the last pose")
	for frame in range(30): await physics_frame
	check(actor.state=="dead","it does not come back")

## Sets the elemental back on its home, facing south (free ground ahead).
func _home() -> void:
	actor.global_position = actor.home
	actor.facing = "south"
	actor.contact.reset()

func _columns() -> int:
	return app.world_root.get_children().filter(_is_column).size()

func _is_column(node: Node) -> bool:
	return node is GroundEffect and (node as GroundEffect).spec.id==ElementalArtsEarth.COLUMN_EFFECT and not node.is_queued_for_deletion()

## The most columns of one row that wanted their light at once (EffectLights),
## from its first column until the last has crumbled.
func _column_lights() -> int:
	var arts := actor.fight.arts as ElementalArtsEarth
	await _until(func() -> bool: return arts.row_left>0)
	var most := 0
	for frame in range(LIMIT):
		var wanting: int = app.world_root.get_children().filter(func(node: Node) -> bool: return _is_column(node) and EffectLights._wishes.has(((node as GroundEffect).look as GroundFramesLook).piece.light.get_instance_id())).size()
		most = maxi(most,wanting)
		if arts.row_left==0 and _columns()==0: break
		await physics_frame
	return most

func _splinters() -> int:
	return app.world_root.get_children().filter(_is_splinter).size()

## A splinter in flight: a mob's projectile of the Elemental's splinter spec.
static func _is_splinter(node: Node) -> bool:
	var thing := node as MobProjectile
	return thing!=null and not thing.is_queued_for_deletion() and thing.spec!=null and thing.spec.id==ElementalFight.SPLINTER_SPEC

func _flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x,0.0,offset.z)

func _ground(point: Vector3) -> Vector3:
	return Vector3(point.x,actor.contact.ground_y(point.x,point.z),point.z)

func _end() -> void:
	# A stream still playing when the process ends is held by the audio
	# server (test_load_job.gd): stop them and let the app go first.
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	actor = null
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("ELEMENTAL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
