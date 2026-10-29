extends SceneTree
## Ground effects as data (creature-architecture.md section 11, package 6b):
##  - every spec in game/data/effects is read with the values of the classes
##    it replaced; broken data is refused whole (unknown keys, numbers out of
##    range, parts that do not fit its clock, a `leave` chain that comes back);
##  - the kinds name what they leave, and one path refuses what a kind does
##    not name or an owner cannot leave;
##  - the slag's hazard on a real authority: the splat once it lies, burn and
##    slow accepted for a player inside (flat, on its level), renewed halfway
##    through their refresh, nothing outside or above it, its sizzle stopped
##    before it is gone, inert without a world's impacts;
##  - a slag picture's seed is its place, whatever was made before it;
##  - an effect that ends with its owner is gone with it (the column used to
##    fail every tick), one that outlives it stays;
##  - an effect's and a group's state as plain data: one group by one id,
##    a stretch's segment as laid, its owner's id after the owner is gone;
##  - every effect goes whole with the cave's cut; beyond the Riss-Sog's
##    middle the slag goes whole and an Elemental's effects are left to their
##    shaders' raster, as their owner (user 2026-10-23); a light the views
##    hide gives its place in the effects' light budget up.
## Headless: Godot --headless --path game --script res://tests/test_ground_effect.gd

const SPECS: Array[String] = ["elemental_ember","elemental_column","elemental_puddle","elemental_ground_fire","slag_puddle","slime_embers"]
const LEAVES := {"elemental":["elemental_ember","elemental_column","elemental_ground_fire"],"glutkaefer":["slag_puddle"],"slime":["slime_embers"],
	"kieselmolch":[]}
const PLACE := Vector3(3.2,0.0,-1.5)
const NEAR := 0.05
const FOE_ID := "local"
## The physics rate (project.godot physics/common; PhysicsRate).
const FPS := 30
## One physics step (s), and the steps until a slag's refresh is half through
## (0.25 s is 7.5 steps, rounded up to 8), and the steps a foe is held outside
## its reach or above its level (0.5 s).
const STEP := 1.0/FPS
const REFRESH_TICKS := 8
const HELD_TICKS := FPS/2
## How far beside the slag case its fading puddle lies (m); a large Slime's size.
const FADING_M := 5.0
const SLIME_SCALE := 1.45
## A fire puddle's look (its light comes from its owner's export).
const FIRE_PUDDLE := {"mode":"fire","program":"puddle","present":"frame","light_height":0.3,"card_margin":1.1,"flame_room_m":0.4,"layers":8,"layer_m":0.002}
## Where the views' effects lie (m), a step apart, and the cave's cut above
## and below their ground; the Riss-Sog far off (its middle long passed).
const VIEWS_AT := Vector3(20.0,2.0,-6.0)
const VIEWS_STEP_M := 1.5
const CUT_ABOVE_M := 1.5
const CUT_BELOW_M := 0.5
const SOG_FAR := Vector4(-10.0,-6.0,10.0,4.0)

## A world's impacts that records each blow it is asked to deal.
class StubImpacts extends WorldImpacts:
	var dealt: Array[Dictionary] = []
	func strike(blow: Dictionary) -> Dictionary:
		dealt.append(blow)
		return {"hit":[],"player":false}

## The real authority, its status requests counted.
class CountingWorld extends DuskrootWorld:
	var asked := 0
	func apply_effect(player_id: String, id: String, duration: float, magnitude: float, source: String = "", dir: Vector2 = Vector2.ZERO, hit: bool = false) -> bool:
		asked += 1
		return super(player_id,id,duration,magnitude,source,dir,hit)

## A sound director that only notes its loops.
class StubAudio extends AudioDirector:
	var running := {}
	var stopped: Array[float] = []
	var age_of: Callable
	func _ready() -> void:
		add_to_group(GROUP)
	func start_loop(key: StringName, _id: StringName, _anchor: Node3D = null, _volume_db: float = 0.0, _fade_in_s: float = AudioDirector.LOOP_FADE_IN_S, _from_s: float = 0.0) -> void:
		running[key] = true
	func stop_loop(key: StringName) -> void:
		if running.erase(key) and age_of.is_valid(): stopped.append(float(age_of.call()))
	func is_looping(key: StringName) -> bool:
		return running.has(key)

class StubFoe extends CharacterBody3D:
	var actor_id := FOE_ID

## A creature of a kind, nothing else (its kind decides what it may leave).
class StubCreature extends Creature:
	func _init(kind: String) -> void:
		take_spec(kind)

class StubApp extends Node:
	var player: CharacterBody3D
	var world_root: Node3D

var checks := 0
var failures := 0
var impacts: StubImpacts
var authority: CountingWorld
var audio: StubAudio
var foe: StubFoe

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

func _specs() -> void:
	for spec_id: String in SPECS: check(GroundEffectSpec.of(spec_id)!=null,"the spec %s is read" % spec_id)
	var ember := GroundEffectSpec.of("elemental_ember")
	if ember!=null:
		check(ember.clock_model==GroundEffectSpec.CLIP and ember.clip=="ember" and ember.beat_ms==100.0 and ember.ends_with_owner and ember.follows_cutaway,
			"an ember: the clip ember at 100 ms beats, gone with its owner, with the cave cut")
		check(ember.events.size()==2 and ember.events[0].has("blow") and str(ember.events[1].get("leave",""))=="elemental_puddle","its burst strikes, then it leaves its puddle")
		var burst: Dictionary = ember.events[0].blow
		check(float(burst.values.reach)==0.9 and float(burst.values.damage)==24.0 and float(burst.values.push)==4.0 and float(burst.values.shake)==2.0 and str(burst.attack)=="ember",
			"the burst: 0.9 m, 24, push 4, shake 2, the owner's attack ember")
	var column := GroundEffectSpec.of("elemental_column")
	if column!=null:
		var breaks: Dictionary = column.events[0].blow
		check(float(breaks.values.damage)==26.0 and str(breaks.spare)==GroundEffectSpec.SPARE_GROUP and str(breaks.element)==GroundEffectSpec.OWNER_ELEMENT,
			"a column breaks out for 26 in its owner's element, sparing its row's volley")
	var fire := GroundEffectSpec.of("elemental_ground_fire")
	if fire!=null:
		check(fire.life_s()==5.5 and float(fire.crossing.blow.values.damage)==18.0 and not bool(fire.crossing.blow.values.mobs) and float(fire.crossing.spare_s)==1.0,
			"the ring burns 5 s and down in 0.5 s; a crossing costs the player 18, once a second")
		check(int(fire.light.share.every)==3 and int(fire.light.share.slot)==1 and float(fire.light.share.range)==1.5,"one stretch in three lights, 1.5 times as far")
	var puddle := GroundEffectSpec.of("elemental_puddle")
	if puddle!=null: check(puddle.seconds==6.0 and float(puddle.hazard.radius)==0.9 and puddle.cooling_beats()==6 and not puddle.ends_with_owner,
		"an Elemental's puddle lies 6 s, 0.9 m, cools in 6 beats, outlives its owner")
	var slag := GroundEffectSpec.of("slag_puddle")
	if slag!=null:
		check(slag.seconds==4.0 and float(slag.hazard.radius)==1.1 and float(slag.hazard.burn_dps)==6.5 and float(slag.hazard.slow)==0.4 and slag.follows_cutaway,
			"the Glutkaefer's slag: 4 s, 1.1 m, burn 6.5, slow 0.4, with the cave cut")
		check(str(slag.events[0].at)==GroundEffectSpec.START and str(slag.events[0].blow.via)=="world" and float(slag.events[0].blow.values.weight)==1.5,"it splats once it lies (weight 1.5)")
	var embers := GroundEffectSpec.of("slime_embers")
	if embers!=null: check(embers.seconds==2.0 and float(embers.hazard.radius)==0.5 and float(embers.hazard.share)==0.6,"a Slime's embers: 2 s, 0.5 m by its size, 0.6 of the burn")
	if slag!=null and embers!=null:
		check(str(slag.light.index)=="pulse" and slag.light.colour==Color8(255,140,50) and float(slag.light.range)==2.5 and bool(slag.light.dim_fade)
			and float(embers.light.range)==1.2 and embers.light.colour==slag.light.colour,
			"the slag's light (user 2026-10-23): its glow's orange by its pulse, fading, 2.5 m; a Slime's embers 1.2 m by its size")
	for kind: String in LEAVES:
		var traits := CreatureSpec.of(kind)
		check(traits!=null and traits.leaves==Array(LEAVES[kind],TYPE_STRING,"",null),"the %s leaves %s" % [kind,str(LEAVES[kind])])

func _refusals() -> void:
	var good := {"schema_version":1,"id":"probe","clock":{"model":"seconds","seconds":2.0,"fade_s":0.6},
		"hazard":{"rule":"slag","radius":0.5,"burn_dps":6.5,"slow":0.4,"refresh_s":0.5,"renew_share":0.5,"share":1.0,"source":"slag_puddle"},
		"look":{"mode":"slag","present":"frame","picture":"slag"},"owner":"outlives","cutaway":true}
	check(GroundEffectSpec.new()._read(good.duplicate(true),"probe").is_empty(),"a whole spec is read")
	var broken := {
		"an unknown key":{"glitter":true},
		"a radius of 0":{"hazard":{"rule":"slag","radius":0.0,"burn_dps":6.5,"slow":0.4,"refresh_s":0.5,"renew_share":0.5,"share":1.0,"source":"slag_puddle"}},
		"a slow above 1":{"hazard":{"rule":"slag","radius":0.5,"burn_dps":6.5,"slow":1.5,"refresh_s":0.5,"renew_share":0.5,"share":1.0,"source":"slag_puddle"}},
		"an unknown hazard":{"hazard":{"rule":"quicksand","radius":0.5,"burn_dps":6.5,"slow":0.4,"refresh_s":0.5,"renew_share":0.5,"share":1.0,"source":"x"}},
		"a crossing on a clip clock":{"clock":{"model":"clip","clip":"ember","beat_ms":100.0},"crossing":{"until_s":1.0,"spare_s":1.0,"clock":"own",
			"blow":{"via":"world","reach":0.5}}},
		"an event at a phase without a clip":{"events":[{"at":{"phase":"burst","edge":0},"blow":{"via":"world","reach":0.5}}]},
		"a blow of its owner without its attack":{"events":[{"at":"start","blow":{"via":"owner","reach":0.5}}]},
		"a world blow with a probe":{"events":[{"at":"start","blow":{"via":"world","reach":0.5,"probe":true}}]},
		"a leave of no such effect":{"events":[{"at":"start","leave":"no_such_effect"}]},
		"a fade longer than its life":{"clock":{"model":"seconds","seconds":2.0,"fade_s":3.0}},
		"an unknown owner rule":{"owner":"sometimes"},
		"a slag picture drawn each tick":{"look":{"mode":"slag","present":"tick","picture":"slag"}},
		"a slag light without its own colour, range and energy":{"look":{"mode":"slag","present":"frame","picture":"slag","light_height":0.3},
			"light":{"index":"pulse","gains":[0.4,0.45,0.5,0.5],"cycle":false}},
		"a slag light without its height":{"light":{"index":"pulse","gains":[0.4,0.45,0.5,0.5],"cycle":false,"colour":[255,140,50],"range":2.0,"energy":1.0}},
		"a light colour beyond 255":{"look":{"mode":"slag","present":"frame","picture":"slag","light_height":0.3},
			"light":{"index":"pulse","gains":[0.4,0.45,0.5,0.5],"cycle":false,"colour":[300,140,50],"range":2.0,"energy":1.0}},
		"a pulse light without a gain for each step":{"look":{"mode":"slag","present":"frame","picture":"slag","light_height":0.3},
			"light":{"index":"pulse","gains":[0.5],"cycle":false,"colour":[255,140,50],"range":2.0,"energy":1.0}},
		"a fire look's light naming its own colour":{"clock":{"model":"seconds","seconds":2.0,"fade_s":0.6,"beat_ms":100.0},"look":FIRE_PUDDLE,
			"light":{"index":"beat","gains":[0.5],"cycle":true,"colour":[255,140,50]}},
	}
	var shining: Dictionary = good.duplicate(true)
	shining.merge({"look":{"mode":"slag","present":"frame","picture":"slag","light_height":0.3},
		"light":{"index":"pulse","gains":[0.4,0.45,0.5,0.5],"cycle":false,"dim_fade":true,"colour":[255,140,50],"range":2.0,"energy":1.0}},true)
	check(GroundEffectSpec.new()._read(shining,"probe").is_empty(),"a slag picture with a light of its own is read")
	var fire_lit: Dictionary = good.duplicate(true)
	fire_lit.merge({"clock":{"model":"seconds","seconds":2.0,"fade_s":0.6,"beat_ms":100.0},"look":FIRE_PUDDLE,"light":{"index":"beat","gains":[0.5],"cycle":true}},true)
	check(GroundEffectSpec.new()._read(fire_lit,"probe").is_empty(),"a fire look's light from its owner's export is read")
	for why: String in broken:
		var data: Dictionary = good.duplicate(true)
		data.merge(broken[why],true)
		check(not GroundEffectSpec.new()._read(data,"probe").is_empty(),"refused: %s" % why)
	# A chain that comes back to a spec being read is a cycle.
	var looping: Dictionary = good.duplicate(true)
	looping["events"] = [{"at":"start","leave":"probe_loop"}]
	GroundEffectSpec._reading["probe_loop"] = true
	check(not GroundEffectSpec.new()._read(looping,"probe").is_empty(),"refused: a leave that comes back (a cycle)")
	GroundEffectSpec._reading.erase("probe_loop")
	check(GroundEffectSpec.of("no_such_effect")==null and GroundEffectSpec.of("../kinds")==null,"a missing spec or a path out of the folder is none")

## The world the slag cases stand in: impacts with a player and a real authority, a sound director.
func _world() -> Node3D:
	var floor := Node3D.new()
	floor.name = "Floor"
	root.add_child(floor)
	impacts = StubImpacts.new()
	impacts.add_to_group(WorldImpacts.GROUP)
	root.add_child(impacts)
	foe = StubFoe.new()
	root.add_child(foe)
	authority = CountingWorld.new()
	impacts.player = foe
	impacts.authority = authority
	audio = StubAudio.new()
	root.add_child(audio)
	return floor

func _slag() -> void:
	var floor := _world()
	var beetle := StubCreature.new("glutkaefer")
	floor.add_child(beetle)
	var newt := StubCreature.new("kieselmolch")
	floor.add_child(newt)
	check(GroundEffect.leave(newt,"slag_puddle",PLACE)==null,"a kind that does not name a ground effect leaves none")
	check(GroundEffect.leave(beetle,"elemental_column",PLACE)==null,"nor one its kind does not name")
	foe.global_position = PLACE
	var puddle := GroundEffect.leave(beetle,"slag_puddle",PLACE)
	check(puddle!=null and puddle.get_parent()==floor and puddle.global_position.is_equal_approx(PLACE),"the slag lies under its owner's parent where it was left")
	if puddle==null: return
	var held: WeakRef = weakref(puddle)
	audio.age_of = func() -> float: return float((held.get_ref() as GroundEffect).age) if held.get_ref()!=null else -1.0
	check(impacts.dealt.size()==1 and impacts.dealt[0].source==beetle and float(impacts.dealt[0].reach)==1.1 and not bool(impacts.dealt[0].player) and not bool(impacts.dealt[0].mobs),
		"it splats once it lies, with its owner as the source, hurting nobody")
	check(audio.running.size()==1,"it sizzles")
	# Its ticks by hand, one physics step each (a headless frame may run several).
	puddle.set_physics_process(false)
	# Its light (user 2026-10-23): its glow's colour, stepped with its pulse.
	var slag_look := puddle.look as GroundSlagLook
	check(slag_look.light!=null and slag_look.light.light_color==Color8(255,140,50) and is_equal_approx(slag_look.light.omni_range,2.5)
		and not slag_look.light.shadow_enabled,"it lights the ground in its glow's colour, 2.5 m")
	slag_look.present(puddle)
	var stepped: float = puddle.spec.light.gains[GroundSlagLook.pulse_step(puddle.age)]
	check(is_equal_approx(slag_look.light.light_energy,stepped) and stepped>=0.4 and stepped<=0.5,"its light steps with its pulse (%s)" % str(slag_look.light.light_energy))
	_step(puddle,1)
	var running: StatusEffects = authority.effects.get(FOE_ID)
	check(running!=null and running.has("burn") and running.has("slag"),"a player inside burns and is slowed (accepted by the authority)")
	check(is_equal_approx(puddle.refresh_in,0.25),"renewed halfway through the refresh (%s)" % str(puddle.refresh_in))
	var asked := authority.asked
	_step(puddle,int(REFRESH_TICKS)-1)
	check(authority.asked==asked,"not every tick")
	# At 0.25 s (a step's rounding may hold it one more).
	_step(puddle,2)
	check(authority.asked==asked+2,"once its refresh is half through (%d ticks)" % REFRESH_TICKS)
	foe.global_position = PLACE+Vector3(puddle.radius+NEAR,0.0,0.0)
	asked = authority.asked
	_step(puddle,HELD_TICKS)
	check(authority.asked==asked,"nothing beyond its edge")
	foe.global_position = PLACE+Vector3(0.0,MobFooting.CLIMB+NEAR,0.0)
	_step(puddle,HELD_TICKS)
	check(authority.asked==asked,"nothing above its level")
	foe.global_position = PLACE+Vector3(puddle.radius-NEAR,0.0,0.0)
	_step(puddle,1)
	check(authority.asked==asked+2,"at its edge inside again")
	var spec := puddle.spec
	while is_instance_valid(puddle) and not puddle.is_queued_for_deletion(): _step(puddle,1)
	check(audio.stopped.size()==1 and audio.stopped[0]>=spec.seconds-spec.sound_stop_before-NEAR and audio.stopped[0]<spec.seconds,
		"its sizzle stops %.1f s before it is gone (%s)" % [spec.sound_stop_before,str(audio.stopped)])
	await process_frame
	check(not is_instance_valid(puddle),"it is gone after its seconds")
	# Its light fades with its picture and goes dark at its end; a Slime's embers light as far as the slime is large.
	var fading := GroundEffect.leave(beetle,"slag_puddle",PLACE+Vector3(FADING_M,0.0,0.0))
	fading.set_physics_process(false)
	fading.age = fading.seconds-fading.spec.fade_s*0.5
	var fading_look := fading.look as GroundSlagLook
	fading_look.present(fading)
	var halved: float = 0.5*float(fading.spec.light.gains[GroundSlagLook.pulse_step(fading.age)])
	var wish := fading_look.light.get_instance_id()
	check(is_equal_approx(fading_look.light.light_energy,halved) and EffectLights._wishes.has(wish),
		"halfway through its fade its light is half as bright (%s)" % str(fading_look.light.light_energy))
	fading.age = fading.seconds
	fading_look.present(fading)
	check(is_zero_approx(fading.light_gain()) and not EffectLights._wishes.has(wish) and not fading_look.light.visible,"at its end its light is dark, out of the budget")
	var slime := StubCreature.new("slime")
	floor.add_child(slime)
	var grown := GroundEffect.leave(slime,"slime_embers",PLACE-Vector3(FADING_M,0.0,0.0),{GroundEffect.SCALE:SLIME_SCALE})
	check(grown!=null and is_equal_approx((grown.look as GroundSlagLook).light.omni_range,1.2*SLIME_SCALE),"a large Slime's embers light %.2f m" % (1.2*SLIME_SCALE))
	for node: Node in [fading,grown,slime]:
		if is_instance_valid(node): node.free()
	# Without a world's impacts it lies inert.
	impacts.remove_from_group(WorldImpacts.GROUP)
	var inert := GroundEffect.leave(beetle,"slag_puddle",PLACE)
	foe.global_position = PLACE
	asked = authority.asked
	for frame in range(5): await physics_frame
	check(inert!=null and inert.player==null and authority.asked==asked,"without a world's impacts its hazard is inert")
	impacts.add_to_group(WorldImpacts.GROUP)
	for node: Node in [floor,impacts,foe,audio]: node.free()

## A slag picture's seed is its place, whatever was made before it (user
## 2026-10-17; Codex read q: the look's own objects shifted later instance ids).
func _seeds() -> void:
	var crowd: Array[Node] = []
	var first := GroundSlagLook.picture_seed(PLACE)
	for i in range(5): crowd.append(Node.new())
	check(first==GroundSlagLook.picture_seed(PLACE) and first!=GroundSlagLook.picture_seed(PLACE+Vector3(0.1,0.0,0.0)),
		"a slag puddle's picture seed is its place, whatever was made before it")
	check(GroundSlagLook.image_of(first).get_data()==GroundSlagLook.image_of(GroundSlagLook.picture_seed(PLACE)).get_data(),"two puddles at one place show one picture")
	for node: Node in crowd: node.free()

## An effect that ends with its owner goes with it; one that outlives it stays.
func _owners() -> void:
	var app := StubApp.new()
	app.world_root = Node3D.new()
	foe = StubFoe.new()
	app.player = foe
	root.add_child(app)
	root.add_child(app.world_root)
	root.add_child(foe)
	foe.global_position = Vector3(40.0,0.0,0.0)
	var earth := ElementalActor.spawn(app,"earth",Vector3.ZERO,"south","medium","test@ground_earth")
	var flame := ElementalActor.spawn(app,"flame",Vector3(0.0,0.0,10.0),"south","medium","test@ground_flame")
	check(earth!=null and flame!=null,"two Elementals to leave effects")
	if earth==null or flame==null: return
	var row := GroundEffectGroup.new("test@ground_earth/columns/1")
	var column := GroundEffect.leave(earth,"elemental_column",Vector3(5.0,0.0,0.0),{GroundEffect.GROUP:row})
	var second := GroundEffect.leave(earth,"elemental_column",Vector3(6.4,0.0,0.0),{GroundEffect.GROUP:row})
	var other := GroundEffect.leave(earth,"elemental_column",Vector3(5.0,0.0,-2.0))
	var ember := GroundEffect.leave(flame,"elemental_ember",Vector3(5.0,0.0,3.0))
	check(column!=null and second!=null and other!=null and ember!=null,"columns and an ember are placed")
	check(GroundEffect.leave(earth,"elemental_ground_fire",Vector3(6.0,0.0,0.0))==null,"a stretch of a ring without where its segment starts is refused")
	var stretch := GroundEffect.leave(flame,"elemental_ground_fire",Vector3(8.0,0.0,0.0),{GroundEffect.GROUP:GroundEffectGroup.new(),GroundEffect.FROM:Vector3(7.2,0.0,0.0)})
	var puddle := GroundEffect._place(flame,GroundEffectSpec.of("elemental_puddle"),Vector3(5.0,0.0,5.0),{})
	check(stretch!=null and puddle!=null,"a stretch of a ring and a puddle are placed")
	if column==null or second==null or other==null or stretch==null or puddle==null: return
	# Their data: one group by one id, another by its own, a stretch's segment as laid, all plain data.
	var first_data := column.as_data()
	check(str(first_data.group.id)==row.id and str(second.as_data().group.id)==row.id and str(other.as_data().group.id)!=row.id
		and not str(other.as_data().group.id).is_empty(),"effects of one group share its id, another group has its own (%s)" % str(other.as_data().group.id))
	var segment: Dictionary = stretch.as_data().segment
	var from: Array = segment.get("from",[0.0,0.0,0.0])
	var to: Array = segment.get("to",[0.0,0.0,0.0])
	check(Vector3(from[0],from[1],from[2]).is_equal_approx(Vector3(7.2,0.0,0.0)) and Vector3(to[0],to[1],to[2]).is_equal_approx(Vector3(8.0,0.0,0.0))
		and float(segment.get("arc_b",0.0))>float(segment.get("arc_a",-1.0)),
		"a stretch carries its segment as laid (%s)" % JSON.stringify(segment))
	check(JSON.parse_string(JSON.stringify(first_data)) is Dictionary and JSON.parse_string(JSON.stringify(stretch.as_data())) is Dictionary,"an effect's data is plain data")
	# Two groups nobody named, left at one place, are two groups.
	var here := Vector3(5.0,0.0,-4.0)
	var lone := GroundEffect.leave(earth,"elemental_column",here)
	var again := GroundEffect.leave(earth,"elemental_column",here)
	check(lone!=null and again!=null and str(lone.as_data().group.id)!=str(again.as_data().group.id),
		"two unnamed groups at one place have their own ids (%s, %s)" % [str(lone.as_data().group.id) if lone!=null else "-",str(again.as_data().group.id) if again!=null else "-"])
	var newt := StubCreature.new("kieselmolch")
	app.world_root.add_child(newt)
	for frame in range(3): await physics_frame
	earth.queue_free()
	flame.queue_free()
	for frame in range(3): await physics_frame
	check(not is_instance_valid(column),"a column is gone with its owner (it failed every tick before)")
	check(not is_instance_valid(ember),"an ember is gone with its owner")
	check(is_instance_valid(puddle) and str(puddle.as_data().owner)=="test@ground_flame","a puddle outlives its owner and keeps its owner's id")
	var group := GroundEffectGroup.new()
	group.volley = [foe,newt]
	group.last = Vector3(1.0,0.0,2.0)
	group.picture_seed = 17.5
	var data := group.as_data(func(body: Variant) -> String: return "player" if body==foe else "other")
	check(str(data.volley)==str(["player","other"]) and str(data.last)==str([1.0,0.0,2.0]) and float(data.picture_seed)==17.5
		and JSON.parse_string(JSON.stringify(data)) is Dictionary,"a group's state is plain data (%s)" % JSON.stringify(data))
	for node: Node in [app,app.world_root,foe]: node.queue_free()
	await process_frame

## Every effect goes with the views (user 2026-10-23): whole by the cave's
## cut, the slag also beyond the Riss-Sog's middle, an Elemental's effects
## there left to their shaders' raster as their owner is; a light the views
## hide gives its place in the budget up.
func _views() -> void:
	var app := StubApp.new()
	app.world_root = Node3D.new()
	foe = StubFoe.new()
	app.player = foe
	root.add_child(app)
	root.add_child(app.world_root)
	root.add_child(foe)
	foe.global_position = Vector3(40.0,0.0,0.0)
	var earth := ElementalActor.spawn(app,"earth",VIEWS_AT+Vector3(0.0,0.0,8.0),"south","medium","test@views_earth")
	var flame := ElementalActor.spawn(app,"flame",VIEWS_AT+Vector3(0.0,0.0,12.0),"south","medium","test@views_flame")
	var beetle := StubCreature.new("glutkaefer")
	app.world_root.add_child(beetle)
	check(earth!=null and flame!=null,"two Elementals to leave effects in the views")
	if earth==null or flame==null: return
	var at := func(step: int) -> Vector3: return VIEWS_AT+Vector3(VIEWS_STEP_M*float(step),0.0,0.0)
	var effects := {
		"elemental_column":GroundEffect.leave(earth,"elemental_column",at.call(0)),
		"elemental_ember":GroundEffect.leave(flame,"elemental_ember",at.call(1)),
		"elemental_ground_fire":GroundEffect.leave(flame,"elemental_ground_fire",at.call(2),{GroundEffect.GROUP:GroundEffectGroup.new(),GroundEffect.FROM:at.call(2)-Vector3(0.8,0.0,0.0)}),
		"elemental_puddle":GroundEffect._place(flame,GroundEffectSpec.of("elemental_puddle"),at.call(3),{}),
		"slag_puddle":GroundEffect.leave(beetle,"slag_puddle",at.call(4)),
	}
	for spec_id: String in effects: check(effects[spec_id]!=null,"%s is placed for the views" % spec_id)
	if effects.values().has(null): return
	_views_put(CutawayGlobals.CAVE_CUT,VIEWS_AT.y+CUT_ABOVE_M)
	for spec_id: String in effects: check(_drawn(effects[spec_id],true),"%s shows while its ground is below the cave's cut" % spec_id)
	_views_put(CutawayGlobals.CAVE_CUT,VIEWS_AT.y-CUT_BELOW_M)
	for spec_id: String in effects: check(_drawn(effects[spec_id],false),"%s goes whole while its ground is above the cave's cut" % spec_id)
	_views_off()
	for spec_id: String in effects: check(_drawn(effects[spec_id],true),"%s comes back with the views off" % spec_id)
	_views_put(CutawayGlobals.RIFT_SOG,SOG_FAR)
	check(CutawayPieces.sog_beyond(VIEWS_AT)>=CutawayPieces.HALF,"the effects lie beyond the Riss-Sog's middle")
	for spec_id: String in effects:
		var own := (effects[spec_id] as GroundEffect).look.thins_on_sog()
		check(own==spec_id.begins_with("elemental_") and _drawn(effects[spec_id],own),
			"beyond the Riss-Sog's middle %s %s" % [spec_id,"is left to its shaders' raster" if own else "goes whole"])
	_views_off()
	# A light the views hide (no render layer) lights nothing and gives its place up.
	var lights: Array[OmniLight3D] = []
	for index in range(EffectLights.MAX_LIGHTS+1):
		var light := OmniLight3D.new()
		app.world_root.add_child(light)
		EffectLights.want(light,1.0)
		lights.append(light)
	var budget := EffectLights.new()
	budget._process(0.0)
	check(not lights[0].visible and lights.slice(1).all(func(light: OmniLight3D) -> bool: return light.visible),"the oldest of seven lights waits dark")
	CutawayPieces.follow(lights[EffectLights.MAX_LIGHTS])
	lights[EffectLights.MAX_LIGHTS].global_position = VIEWS_AT
	_views_put(CutawayGlobals.CAVE_CUT,VIEWS_AT.y-CUT_BELOW_M)
	budget._process(0.0)
	check(lights[EffectLights.MAX_LIGHTS].layers==0 and not lights[EffectLights.MAX_LIGHTS].visible and lights[0].visible,
		"a light the cave's cut hides gives its place to the one waiting")
	_views_off()
	budget._process(0.0)
	check(lights[EffectLights.MAX_LIGHTS].visible and not lights[0].visible,"with the views off it takes its place back")
	budget.free()
	for node: Node in [app,app.world_root,foe]: node.queue_free()
	await process_frame

func _views_put(name: StringName, value: Variant) -> void:
	CutawayGlobals.put(name,value)
	CutawayPieces.tick()

func _views_off() -> void:
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	CutawayGlobals.put(CutawayGlobals.RIFT_SOG,Vector4.ZERO)
	CutawayPieces.tick()

## Whether everything `effect` draws is on a render layer (`shown`) or on none.
func _drawn(effect: GroundEffect, shown: bool) -> bool:
	var drawn := effect.find_children("*","VisualInstance3D",true,false)
	return not drawn.is_empty() and drawn.all(func(node: Node) -> bool: return ((node as VisualInstance3D).layers!=0)==shown)

## `ticks` physics steps of `effect`, by hand.
func _step(effect: GroundEffect, ticks: int) -> void:
	for tick in range(ticks):
		if is_instance_valid(effect) and not effect.is_queued_for_deletion(): effect._physics_process(STEP)

func run() -> void:
	_specs()
	_refusals()
	await _slag()
	_seeds()
	await _owners()
	await _views()
	print("GROUND EFFECT: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
