extends SceneTree
## Where the ground cover's prints come from (package P3 of the cells; user
## 2026-09-30: all mobs leave prints, 2026-10-14: fail-safe for every mob):
## every kind of game/data/creatures/kinds.json has its print way, an actor
## has exactly one (nothing is pressed twice), nothing is pressed in flight
## or mid-hop, a landing's crater comes once, and an actor without a contact
## way is noted. The creatures are built outside a world, on flat ground.
## Headless: Godot --headless --path game --script res://tests/test_cover_sources.gd

const Prints := preload("res://scripts/world/cover/ground_cover_prints.gd")
## A walk's length and stride (m), a walker's push radius, and the layered
## sets it is walked on: one with a furrow, one without.
const WALK_METRES := 4.0
const WALK_STRIDE := 0.07
const PUSH := GroundCoverField.PUSH_METRES
const FURROWED := "snow"
const PLAIN := "desert"
## A fall's speed (m/s) and its frames in the air.
const FALL_SPEED := 6.0
const FALL_FRAMES := 5
const FRAME_SECONDS := 1.0/60.0
## The standing cover the stub field stands in, the actors round its focus
## (one more than the field's slots) and the gap between two (m), a pace
## that throws particles (m/s), and a hop's height (texels).
const GRASS := "grass"
const CROWD := GroundCoverField.MAX_ACTORS+1
const CROWD_GAP := 0.5
const PACE := 2.0
const HOP_PX := 4.0
## A blow's radius (m) and a light one's weight (Footfalls weights).
const BLOW_METRES := 0.5
const LIGHT_BLOW := 0.4
## A quadrant's side, its layer's depth and a crater's in it (m).
const QUADRANT := GroundCoverField.QUADRANT_METRES
const LAYER_METRES := 0.3
const CRATER_METRES := 0.1
## Kinds that are no body on the ground (the fish: data in the water).
const SWIMMERS := "fish_"
## Kinds whose feet report every footfall themselves, by the script that
## says so (built on a stage with their whole library: read, not built).
const OWN_FOOTFALLS := {"elemental":"res://scripts/entities/elementals/elemental_actor.gd","ancient":"res://scripts/entities/ancients/ancient_actor.gd"}

## The cover field on a stub: every place is standing grass.
class GrassField extends GroundCoverField:
	func ground_sets(_position: Vector3) -> PackedStringArray:
		return PackedStringArray([GRASS,GRASS])

## The cover field on a stub: every place is deep snow over ground at height 0.
class SnowField extends GroundCoverField:
	func ground_sets(_position: Vector3) -> PackedStringArray:
		return PackedStringArray([FURROWED,FURROWED])
	func landing(at: Vector3) -> Variant:
		return Vector3(at.x,0.0,at.z) if GroundCoverField.on_ground(at.y,0.0) else null

## Footfalls that count the craters asked of them.
class CraterLog extends Footfalls:
	var craters := 0
	func _ready() -> void:
		add_to_group(GROUP)
	func land(_at: Vector3, _weight: float = 1.0, _radius: float = 0.0, _heading: Vector3 = Vector3.ZERO, _volume_db: float = 0.0, _puff: float = 1.0, _gait: Variant = null, _silent: bool = false) -> void:
		pass
	func fall(_at: Vector3, _drop: float) -> void:
		pass
	func crater(_at: Vector3, _radius: float, _weight: float) -> void:
		craters += 1

var failures: Array[String] = []
## Checks made (the full suite reads the summary line).
var checks := 0
var stage: Node3D
var field: GroundCoverField
var prints: GroundCoverPrints
var foe: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func _ground(x: float, z: float, _from_y: float = 0.0) -> Dictionary:
	return {"position":Vector3(x,0.0,z),"normal":Vector3.UP}

func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failures.append(what)
	print(("ok   " if ok else "FAIL ")+what)

func run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	field = GroundCoverField.new()
	root.add_child(field)
	prints = GroundCoverPrints.new(field)
	foe = CharacterBody3D.new()
	stage.add_child(foe)
	foe.global_position = Vector3(200.0,0.0,200.0)
	_contact_joins()
	_ways()
	_walks()
	_air()
	_landings()
	_far()
	_crowd()
	_blows()
	_unknown()
	_forms()
	await _kinds()
	await _slime_lands()
	_check(Prints.without_contact.is_empty(),"no actor stands in the cover without a contact way (%s)" % str(Prints.without_contact))
	GroundCover.trail().reset()
	print("COVER SOURCES: %d checks, %d failures" % [checks,failures.size()])
	for failure: String in failures: push_error(failure)
	quit(1 if not failures.is_empty() else 0)

## A plain body standing in the world through a contact, `weight` heavy.
func _body(at: Vector3, weight: float = 1.0) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	ActorContact.enter(stage,body,at)
	var contact := ActorContact.new(body,0.3,_ground)
	contact.weight = weight
	return body

## The stamps the trail took while `body` was walked WALK_METRES along x on
## the layered set `covered`, as the field walks it frame by frame.
func _walked(body: Node3D, covered: String) -> int:
	var trail := GroundCover.trail()
	trail.reset()
	var before := int(trail.stats.stamps)
	var id := body.get_instance_id()
	var from := body.global_position
	for step in range(int(WALK_METRES/WALK_STRIDE)+1):
		body.global_position = from+Vector3(step*WALK_STRIDE,0.0,0.0)
		var air := prints.air_of(body,id,FRAME_SECONDS)
		prints.press(body,id,body.global_position,covered,PUSH,air.z>0.0,air.y,0.0)
	return int(trail.stats.stamps)-before

## Whatever stands in the world through a contact stands in the cover.
func _contact_joins() -> void:
	var body := _body(Vector3.ZERO)
	_check(body.is_in_group(GroundCoverField.ACTOR_GROUP),"a body with an ActorContact is in the cover's group by that")
	_check(Prints.has_contact_way(body),"an ActorContact is a contact way")
	body.free()

## One way an actor: its feet's every footfall, its feet's steps, its body,
## its hops.
func _ways() -> void:
	var body := _body(Vector3.ZERO)
	_check(Prints.way_of(body)==Prints.Way.BODY,"a body nothing is known of presses its prints by the way it makes")
	body.set_meta(GroundCoverField.OWN_PRINTS_META,true)
	_check(Prints.way_of(body)==Prints.Way.STEPS,"known feet press the step prints")
	body.set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
	_check(Prints.way_of(body)==Prints.Way.FEET,"feet that report every footfall press all of it")
	body.free()
	var hopper := Creature.new()
	hopper.spec = CreatureSpec.of("slime")
	_check(hopper.spec!=null and hopper.spec.print_form==Prints.HOP_FORM and Prints.way_of(hopper)==Prints.Way.HOPS,"the slime's kind names its print: it hops")
	hopper.free()
	var feet_owner := CharacterBody3D.new()
	stage.add_child(feet_owner)
	var feet := ActorFeet.new()
	feet_owner.add_child(feet)
	feet.configure(2,0.09,1.0,Vector2.ZERO,0.0,false)
	_check(Prints.way_of(feet_owner)==Prints.Way.STEPS,"feet without slots of their own mark their owner: its prints are theirs alone")
	feet_owner.free()

## Nothing is pressed twice: known feet leave the field no print by the way
## made, a body's prints come by it alone, and a furrow is ploughed where
## the layer names one.
func _walks() -> void:
	var stepper := _body(Vector3(10.0,0.0,0.0))
	stepper.set_meta(GroundCoverField.OWN_PRINTS_META,true)
	_check(_walked(stepper,PLAIN)==0,"an actor with known feet gets no print by the way it makes (its feet press them)")
	var furrow := _walked(stepper,FURROWED)
	_check(furrow>0,"in a deep layer its body ploughs a furrow (%d ovals over %.0f m)" % [furrow,WALK_METRES])
	stepper.free()
	var walker := _body(Vector3(20.0,0.0,0.0))
	var steps := _walked(walker,PLAIN)
	var plain: Dictionary = Prints.FORMS[Prints.PLAIN_FORM]
	_check(absi(steps-int(WALK_METRES/float(plain.step)))<=1,"a body nothing is known of leaves a print a step (%d over %.0f m)" % [steps,WALK_METRES])
	var both := _walked(walker,FURROWED)
	_check(absi(both-steps-furrow)<=1,"in a deep layer its prints lie in its furrow, each pressed once (%d: %d prints, %d ovals)" % [both,steps,furrow])
	walker.free()
	var feet_all := _body(Vector3(30.0,0.0,0.0))
	feet_all.set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
	_check(_walked(feet_all,FURROWED)==0,"an actor whose feet report every footfall gets nothing pressed here")
	feet_all.free()
	var hopper := Creature.new()
	hopper.spec = CreatureSpec.of("slime")
	ActorContact.enter(stage,hopper,Vector3(40.0,0.0,0.0))
	hopper.contact = ActorContact.new(hopper,0.3,_ground)
	_check(_walked(hopper,FURROWED)==0,"a hopper leaves nothing between its landings")
	hopper.free()
	_check(is_equal_approx(Prints.depth_share(0.25),0.5) and Prints.depth_share(9.0)==1.0 and Prints.depth_share(0.0)==Prints.LEAST_DEPTH,
		"a light body presses shallower prints, a heavy one no deeper than a full one")

## Nothing is pressed in flight or mid-hop, and a furrow ends in the air.
func _air() -> void:
	var flier := _body(Vector3(60.0,0.0,0.0))
	ActorContact.of(flier).aloft = true
	_check(_walked(flier,FURROWED)==0,"a flier off the ground leaves no print and no furrow")
	ActorContact.of(flier).aloft = false
	ActorContact.of(flier).air = ActorContact.Air.JUMP
	_check(_walked(flier,FURROWED)==0,"a body mid-hop leaves none either")
	flier.free()

## A landing's crater comes once: with the landing where the body has a
## contact (Footfalls.crater), from its fall here where it moves by its own
## physics.
func _landings() -> void:
	var trail := GroundCover.trail()
	var body := _body(Vector3(80.0,0.0,0.0))
	var id := body.get_instance_id()
	trail.reset()
	var before := int(trail.stats.stamps)
	for frame in range(FALL_FRAMES): prints.press(body,id,body.global_position,FURROWED,PUSH,true,FALL_SPEED,0.0)
	prints.press(body,id,body.global_position,FURROWED,PUSH,false,0.0,0.0)
	_check(int(trail.stats.stamps)==before,"a body with a contact gets no crater from its fall here (its touch-down brings it)")
	body.free()
	var own := CharacterBody3D.new()
	stage.add_child(own)
	own.global_position = Vector3(90.0,0.0,0.0)
	own.set_meta(Prints.PHYSICS_META,true)
	_check(Prints.has_contact_way(own),"physics of its own that a body names is a contact way")
	id = own.get_instance_id()
	before = int(trail.stats.stamps)
	for frame in range(FALL_FRAMES): prints.press(own,id,own.global_position,FURROWED,PUSH,true,FALL_SPEED,0.0)
	prints.press(own,id,own.global_position,FURROWED,PUSH,false,0.0,0.0)
	prints.press(own,id,own.global_position,FURROWED,PUSH,false,0.0,0.0)
	_check(int(trail.stats.stamps)==before+1,"a body of its own physics presses one crater where it lands hard")
	own.free()

## Past the nearest actors a body's ground is read again only once it has
## made way.
func _far() -> void:
	var body := _body(Vector3(100.0,0.0,0.0))
	var id := body.get_instance_id()
	var here := Vector2(100.0,0.0)
	_check(prints.moved(id,here,1.0),"an actor not read yet is read")
	prints.press(body,id,body.global_position,PLAIN,PUSH,false,0.0,0.0)
	_check(not prints.moved(id,here,1.0) and not prints.moved(id,here+Vector2(Prints.READ_STEP*0.5,0.0),1.0),"standing where it was read, it is not read again")
	_check(prints.moved(id,here+Vector2(Prints.READ_STEP*1.5,0.0),1.0),"once it has made way, it is")
	prints.keep({})
	_check(prints.moved(id,here,1.0),"an actor gone is forgotten")
	body.free()

## An actor that falls out of the nearest, whose particles are followed,
## gives its emitters up (they would go on where it stood).
func _crowd() -> void:
	var grass := GrassField.new()
	grass.world = GeneratedWorld.new()
	root.add_child(grass)
	var crowd: Array[CharacterBody3D] = []
	for index in range(CROWD): crowd.append(_body(Vector3(300.0+(index+1)*CROWD_GAP,0.0,0.0)))
	grass.world.focus = Vector3(300.0,0.0,0.0)
	var runner := crowd[CROWD-2]
	runner.velocity = Vector3(PACE,0.0,0.0)
	grass._process(FRAME_SECONDS)
	var id := runner.get_instance_id()
	_check(grass._particles._emitters.has(id),"a moving actor among the nearest throws up the cover's bits")
	runner.global_position.x += CROWD_GAP*2.0
	grass._process(FRAME_SECONDS)
	_check(not grass._particles._emitters.has(id),"once it is past the nearest, its emitters are given up")
	for body: CharacterBody3D in crowd: body.free()
	var world := grass.world
	grass.free()
	world.free()

## A blow marks a layer where it lands: a heavy one its crater, a light one
## a dent by its weight, an arc a brush of it; none in the air; and what a
## layer throws aside comes from the world's pixel particles.
func _blows() -> void:
	var snow := SnowField.new()
	snow.world = GeneratedWorld.new()
	root.add_child(snow)
	var trail := GroundCover.trail()
	trail.reset()
	# The middle of a quadrant, so that its layer lies all round the blows.
	var at := Vector3(400.0+QUADRANT*0.5,0.0,QUADRANT*0.5)
	var before := int(trail.stats.stamps)
	snow.sweep(at,BLOW_METRES)
	_check(int(trail.stats.stamps)==before,"a gust that only sweeps the cover dents no layer")
	snow.sweep(at,BLOW_METRES,Footfalls.dent_share(LIGHT_BLOW,false))
	_check(int(trail.stats.stamps)==before+1,"a light blow that strikes a layer dents it")
	snow.scar(at,BLOW_METRES)
	_check(int(trail.stats.stamps)==before+2,"a heavy one presses its crater")
	var above := at+Vector3.UP*(GroundCoverField.BLOW_ABOVE_METRES+0.5)
	snow.sweep(above,BLOW_METRES,1.0)
	snow.scar(above,BLOW_METRES)
	_check(int(trail.stats.stamps)==before+2,"a blow that ends in the air marks no ground under it")
	_check(GroundCoverField.on_ground(0.5,0.0) and not GroundCoverField.on_ground(1.0,0.2),"a blow lands within reach of the ground alone")
	var light := Footfalls.dent_share(LIGHT_BLOW,false)
	_check(light>0.0 and light<1.0 and Footfalls.dent_share(LIGHT_BLOW,true)<light and Footfalls.dent_share(Footfalls.HEAVY,false)==1.0,
		"a blow dents by its weight, an arc brushes, a heavy one presses a full print")
	var falls := Footfalls.new()
	falls.add_to_group(Footfalls.GROUP)
	falls.particles = PixelParticles.new()
	falls.add_child(falls.particles)
	root.add_child(falls)
	var live := falls.particles.active
	# The quadrant's layer lies LAYER_METRES deep there, a crater in it.
	var origin := Vector2(floorf(at.x/QUADRANT)*QUADRANT,floorf(at.z/QUADRANT)*QUADRANT)
	var layers: Array[Dictionary] = [_layer(origin,LAYER_METRES)]
	snow._builds.built("chunk|0",origin,layers)
	trail.stamp(at.x,at.z,BLOW_METRES,BLOW_METRES,Vector2.ZERO,CRATER_METRES,GroundCoverTrailCells.Matter.SNOW)
	trail.step(at.x,at.z)
	var floor := at.y+LAYER_METRES+trail.height_at(at.x,at.z)
	_check(trail.height_at(at.x,at.z)<0.0 and is_equal_approx(snow.surface_y(at),floor),"the layer's surface is its ground, its depth and what its cells stand under their rest")
	snow.burst(at,FURROWED)
	_check(falls.particles.active>live,"what a layer throws aside are the world's pixel particles")
	_check(is_equal_approx(falls.particles._floor[live],floor),"and they fall back onto the layer's surface, not through it to the ground")
	# A blow that lands from a little above the ground (within its reach).
	var marked := falls.particles.active
	snow.scar(at+Vector3.UP*(GroundCoverField.BLOW_ABOVE_METRES*0.8),BLOW_METRES)
	_check(falls.particles.active>marked and is_equal_approx(falls.particles._floor[marked],floor),"a blow from a little above the ground throws its lumps onto the same surface, not above it")
	falls.free()
	var world := snow.world
	snow.free()
	world.free()
	trail.reset()

## An actor in the cover's group with no contact way is noted once, and
## still pressed by its body.
func _unknown() -> void:
	var stray := Node3D.new()
	stage.add_child(stray)
	stray.add_to_group(GroundCoverField.ACTOR_GROUP)
	var noted := Prints.without_contact.size()
	prints.air_of(stray,stray.get_instance_id(),FRAME_SECONDS)
	_check(Prints.without_contact.size()==noted+1 and not Prints.has_contact_way(stray),"an actor in the cover's group without a contact way is noted")
	var twin := Node3D.new()
	stage.add_child(twin)
	prints.air_of(twin,twin.get_instance_id(),FRAME_SECONDS)
	_check(Prints.without_contact.size()==noted+1,"once a script")
	_check(Prints.way_of(stray)==Prints.Way.BODY,"and gets its prints by its body all the same")
	Prints.without_contact.resize(noted)
	stray.free()
	twin.free()

## A kind's print is a known form or none.
func _forms() -> void:
	var entry := {"aggression":"passive","role":"","control":"own","allegiance":"wild","throws":[]}
	_check(CreatureSpec.new()._read(entry,"plain").is_empty(),"a kind needs no print entry")
	entry["print"] = "hoof"
	var hoofed := CreatureSpec.new()
	_check(hoofed._read(entry,"hoofed").is_empty() and hoofed.print_form=="hoof","a kind may name its print's form")
	entry["print"] = "wheel"
	_check(not CreatureSpec.new()._read(entry,"wheeled").is_empty(),"an unknown form refuses the kind")

## Every kind of kinds.json has its print way.
func _kinds() -> void:
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CreatureSpec.DATA_PATH))
	var makers := {"glutkaefer":_fragment.bind(Glutkaefer),"kieselmolch":_fragment.bind(Kieselmolch),"eisschnepfe":_fragment.bind(Eisschnepfe),
		"erzknacker":_erzknacker,"hohlspinne":_hohlspinne,"glimmfalter":_glimmfalter,"moosling":_moosling,"fadenfuchs":_fadenfuchs,"slime":_slime}
	for kind: String in (parsed.kinds as Dictionary).keys():
		if kind.begins_with(SWIMMERS):
			_check(not makers.has(kind),"%s: swims, no body on the ground" % kind)
			continue
		if OWN_FOOTFALLS.has(kind):
			_check(FileAccess.get_file_as_string(OWN_FOOTFALLS[kind]).contains("set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)"),"%s: its feet report every footfall" % kind)
			continue
		if not makers.has(kind):
			_check(false,"%s: a new kind names its print way here (a maker, a swimmer or feet that report)" % kind)
			continue
		var body: Node3D = (makers[kind] as Callable).call(kind)
		if body==null:
			_check(false,"%s could not be made" % kind)
			continue
		await physics_frame
		var way := Prints.way_of(body)
		var feet := body.get_node_or_null("Feet") as ActorFeet
		_check(body.is_in_group(GroundCoverField.ACTOR_GROUP) and Prints.has_contact_way(body),"%s stands in the cover through its contact" % kind)
		_check((way==Prints.Way.STEPS)==(feet!=null and not feet.cover_slots),"%s: its prints come by %s%s" % [kind,Prints.Way.keys()[way]," (its own feet)" if feet!=null else ""])
		if kind=="slime": _check(way==Prints.Way.HOPS,"slime: its landings alone leave a mark")
		prints.air_of(body,body.get_instance_id(),FRAME_SECONDS)
		body.queue_free()
		await process_frame

## A slime's landing presses one crater: its hop's own on the ground, and
## its touch-down's alone while its contact holds it in the air.
func _slime_lands() -> void:
	var falls := CraterLog.new()
	root.add_child(falls)
	var slime := _slime("slime") as SlimeMotion
	if slime==null:
		_check(false,"the slime could not be made")
		return
	await physics_frame
	falls.craters = 0
	slime._set_height(HOP_PX)
	slime._set_height(0.0)
	_check(falls.craters==1,"a slime's hop lands with one crater")
	slime.contact.air = ActorContact.Air.FALL
	slime._set_height(HOP_PX)
	slime._set_height(0.0)
	_check(falls.craters==1,"while its contact lets it fall, its clip's end is no landing")
	slime.contact.air = ActorContact.Air.NONE
	slime.contact.touched_down.emit(1.0,false)
	_check(falls.craters==2,"its touch-down brings that fall's one crater")
	slime.queue_free()
	falls.queue_free()
	await process_frame

## A quadrant's layer at `origin`, `depth` m deep everywhere (a
## GroundCoverLayer.surface's fields the trail and the queue read).
static func _layer(origin: Vector2, depth: float) -> Dictionary:
	var pad := GroundCoverLayer.VERTEX_PAD
	var span := int(QUADRANT/GroundCoverLayer.STEP)+1+2*pad
	var depths := PackedFloat32Array()
	depths.resize(span*span)
	depths.fill(depth)
	return {"origin":origin,"span":span,"depths":depths}

func _entity(kind: String, element: String) -> Entity:
	return Entity.create("test@"+kind,kind,1,element,"wild",1000.0)

func _fragment(kind: String, script: GDScript) -> Node3D:
	var mob: FragmentMob = script.new()
	mob.configure(_entity(kind,AncientRegistry.fragment_element(kind)),null,_ground,7,Vector3.ZERO)
	ActorContact.enter(stage,mob,Vector3.ZERO)
	return mob

func _erzknacker(kind: String) -> Node3D:
	var beetle := Erzknacker.new()
	beetle.ore = CaveFinds.COPPER
	beetle.configure(_entity(kind,Erzknacker.ELEMENT),null,_ground,7,Vector3.ZERO)
	ActorContact.enter(stage,beetle,Vector3.ZERO)
	return beetle

func _hohlspinne(kind: String) -> Node3D:
	var spider := Hohlspinne.new()
	spider.configure(_entity(kind,"moon"),null,_ground,11,Vector3.ZERO)
	ActorContact.enter(stage,spider,Vector3.ZERO)
	return spider

func _glimmfalter(kind: String) -> Node3D:
	var route: Array[Vector3] = [Vector3(8.0,0.0,0.0),Vector3(11.0,0.0,0.0)]
	var swarm := GlimmfalterSwarm.new(route,5,0.7)
	var moth := Glimmfalter.new()
	moth.swarm = swarm
	moth.index = 0
	moth.configure(_entity(kind,"moon"),null,_ground,13,swarm.place(0,1),1.0)
	ActorContact.enter(stage,moth,moth.home)
	swarm.join(moth)
	return moth

func _moosling(kind: String) -> Node3D:
	var moosling := Moosling.new()
	ActorContact.enter(stage,moosling,Vector3.ZERO)
	moosling.configure(_entity(kind,"nature"),foe,_ground,1)
	return moosling

func _fadenfuchs(kind: String) -> Node3D:
	var fox := Fadenfuchs.new()
	fox.configure(_entity(kind,"nature"),foe,_ground,1)
	ActorContact.enter(stage,fox,Vector3.ZERO)
	return fox

func _slime(kind: String) -> Node3D:
	var slime := SlimeMotion.new()
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	ActorContact.enter(stage,slime,Vector3.ZERO)
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	if not brain.configure(slime,_entity(kind,"nature"),"normal",foe,_ground,1):
		slime.queue_free()
		return null
	brain.set_physics_process(false)
	return slime
