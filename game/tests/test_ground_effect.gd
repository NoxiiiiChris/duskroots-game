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
##    a stretch's segment as laid, its owner's id after the owner is gone.
## Headless: Godot --headless --path game --script res://tests/test_ground_effect.gd

const SPECS: Array[String] = ["elemental_ember","elemental_column","elemental_puddle","elemental_ground_fire","slag_puddle","slime_embers"]
const LEAVES := {"elemental":["elemental_ember","elemental_column","elemental_ground_fire"],"glutkaefer":["slag_puddle"],"slime":["slime_embers"],
	"kieselmolch":[]}
const PLACE := Vector3(3.2,0.0,-1.5)
const NEAR := 0.05
const FOE_ID := "local"
## One physics step (s), and the steps until a slag's refresh is half through (0.25 s).
const STEP := 1.0/60.0
const REFRESH_TICKS := 15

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
	func start_loop(key: StringName, _id: StringName, _anchor: Node3D = null, _volume_db: float = 0.0) -> void:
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
		check(ember.clock_model==GroundEffectSpec.CLIP and ember.clip=="ember" and ember.beat_ms==100.0 and ember.ends_with_owner and not ember.follows_cutaway,
			"an ember: the clip ember at 100 ms beats, gone with its owner, not with the cave cut")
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
	}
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
	_step(puddle,30)
	check(authority.asked==asked,"nothing beyond its edge")
	foe.global_position = PLACE+Vector3(0.0,MobFooting.CLIMB+NEAR,0.0)
	_step(puddle,30)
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
	print("GROUND EFFECT: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
