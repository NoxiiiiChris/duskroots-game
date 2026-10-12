extends SceneTree
## Props answer passing bodies (user 2026-10-08), on data only: which props
## of the catalogue a body touches and how (rocks, ruins and paving never;
## plants, water plants and bushes are walked through; trees, cacti and
## small solid props are run into, a stump stays rigid; floating leaves
## drift), bushes collide
## with nothing and slow a body like stream water, the field finds the
## touched props round a body and a bush's core, and a touch fills the
## shader's shake slots with its kick.

const BUSH_ID := "flora_bush_round_a_r0"
const PLANT_ID := "flora_fern_a_r0"
const CACTUS_ID := "flora_cactus_barrel_r0_sand"
const DRY_ID := "flora_thorn_bush_r3_sand"
const BED_ID := "aqua_seagrass_a_r0"
const ROCK_ID := "bp_rock_02_moss"
const LILY_ID := "aqua_lily_pads_a_r0"
const REED_ID := "aqua_reed_r0"
const STUMP_ID := "wood_charred_a_r0"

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
	var catalog := WorldPropCatalog.load_default()
	var built := {}
	var sounds := {}
	for prop: Dictionary in catalog.props:
		var touch := WorldPropScatter.touch_of(prop)
		var category := str(prop.category)
		var place := str(prop.id)
		if category in WorldPropScatter.RIGID or prop.rigid or prop.flat:
			check(touch.is_empty(),place+": rigid, never touched")
			continue
		check(not touch.is_empty() and float(touch.reach)>0.0,place+": answers a body within a reach")
		if touch.is_empty(): continue
		# One prop of every kind is built: a body runs into it exactly when it collides.
		var kind := "%s/%s/%s/%s" % [category,prop.layer,touch.bump,touch.lying]
		if not built.has(kind):
			built[kind] = true
			var body := WorldPropScatter.build({"prop":prop,"x":0.0,"z":0.0,"flip":false,"biome":"","key":""},0.0)
			check((body.collision_layer!=0)==bool(touch.bump),place+": run into exactly when it collides")
			body.free()
		check(bool(touch.bush)==(category in WorldPropScatter.SOFT),place+": a bush is walked through slowly")
		if category=="tree": check(touch.bump and touch.sound==WorldPropScatter.BUMP_TREE,place+": a tree is run into and knocks")
		if touch.bush: check(touch.sound==WorldPropScatter.RUSTLE_BUSH,place+": a bush rustles fully")
		if touch.lying: check(touch.sound==WorldPropScatter.LEAF_PLOP,place+": floating leaves plop")
		if touch.sound!=&"": sounds[touch.sound] = true
		if prop.layer==WorldPropCatalog.WATER_LAYER: check(not touch.bump and bool(touch.lying)==bool(prop.lying),place+": a water plant is walked or swum through")
	for id: String in [BUSH_ID,PLANT_ID,CACTUS_ID,ROCK_ID,LILY_ID,REED_ID,STUMP_ID,DRY_ID,BED_ID]:
		check(not catalog.by_id(id).is_empty(),"the catalogue holds "+id)
	check(WorldPropScatter.touch_of(catalog.by_id(CACTUS_ID)).get("bump",false),"a cactus is run into")
	check(WorldPropScatter.touch_of(catalog.by_id(CACTUS_ID)).get("sound",&"")==WorldPropScatter.BUMP_CACTUS,"a cactus knocks")
	check(WorldPropScatter.touch_of(catalog.by_id(DRY_ID)).get("sound",&"")==WorldPropScatter.RUSTLE_DRY,"a dry plant rustles brittle")
	check(WorldPropScatter.touch_of(catalog.by_id(BED_ID)).get("sound",&"")==&"","a plant under water is silent")
	# Every sound a touch asks for exists (a missing one would only warn in play).
	var sfx := SfxCatalogue.new()
	check(sounds.size()==7,"the catalogue's props ask for all seven touch sounds: "+str(sounds.keys()))
	for id: StringName in sounds: check(sfx.has(id) and sfx.stream(id)!=null,"the sound %s has takes" % id)
	check(WorldPropScatter.touch_of(catalog.by_id(ROCK_ID)).is_empty(),"a rock never answers")
	check(WorldPropScatter.touch_of(catalog.by_id(STUMP_ID)).is_empty(),"a stump never answers")
	check(WorldGait.SPEED.get("bush",1.0)==WorldGait.STREAM_SPEED,"a bush slows like stream water")
	_field(catalog)
	_slots()
	print("PROP TOUCH TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## The field finds touched props round a body, and a bush's core.
func _field(catalog: WorldPropCatalog) -> void:
	var field := WorldPropField.new()
	var bush := _stand(field,catalog.by_id(BUSH_ID),Vector3(10.0,0.0,10.0))
	var plant := _stand(field,catalog.by_id(PLANT_ID),Vector3(13.9,0.0,10.0))
	var rock := Node3D.new()
	rock.position = Vector3(10.0,0.0,14.0)
	field._note_touch("chunk",rock,catalog.by_id(ROCK_ID))
	var reach: float = bush.get_meta(WorldPropField.TOUCH_META).reach
	check(field.touched(Vector3(10.0,0.0,10.0),0.2)==[bush],"a body in a bush touches it alone")
	check(field.touched(Vector3(10.0+reach+0.1,0.0,10.0),0.2)==[bush],"a body's own radius reaches a prop")
	check(field.touched(Vector3(10.0+reach+0.4,0.0,10.0),0.2).is_empty(),"a body past the reach touches nothing")
	check(field.touched(Vector3(13.95,0.0,10.05),0.2)==[plant],"a prop in the next cell is found")
	check(field.touched(Vector3(10.0,0.0,14.0),0.5).is_empty(),"a rock is never found")
	check(field.in_bush(Vector3(10.1,0.0,10.0)) and not field.in_bush(Vector3(10.0+reach,0.0,10.0)),"a bush slows in its core only")
	check(not field.in_bush(Vector3(13.9,0.0,10.0)),"a plant does not slow")
	plant.visible = false
	check(field.touched(Vector3(13.9,0.0,10.0),0.2).is_empty(),"a hidden prop is not touched")
	field.detach("chunk")
	check(field.touched(Vector3(10.0,0.0,10.0),0.2).is_empty(),"an evicted chunk's props are forgotten")
	for node: Node3D in [bush,plant,rock]: node.free()

func _stand(field: WorldPropField, prop: Dictionary, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	field._note_touch("chunk",node,prop)
	return node

## A touch is a shake of its spot with a kick; a blow's shake has none.
func _slots() -> void:
	WorldPropScatter.shake_clear()
	WorldPropScatter.shake(Vector3(1.0,0.0,2.0),5.0,10.0)
	WorldPropScatter.touch(Vector3(3.0,0.0,4.0),-0.8,10.5)
	var first: Vector4 = WorldPropScatter._shakes[0]
	var second: Vector4 = WorldPropScatter._shakes[1]
	check(first==Vector4(1.0,2.0,10.0,5.0) and WorldPropScatter._kicks[0]==0.0,"a blow's shake carries no kick")
	check(second==Vector4(3.0,4.0,10.5,WorldPropScatter.TOUCH_RADIUS) and is_equal_approx(WorldPropScatter._kicks[1],-0.8),"a touch shakes its spot with its kick")
	for index in range(WorldPropScatter.MAX_SHAKES): WorldPropScatter.touch(Vector3(float(index),0.0,0.0),1.0,11.0)
	check(WorldPropScatter._shakes.size()==WorldPropScatter.MAX_SHAKES,"the newest shakes fill the shader's slots")
	check(WorldPropScatter.shake_tick(11.5) and not WorldPropScatter.shake_tick(11.0+WorldPropScatter.SHAKE_SECONDS+0.1),"the clock runs until the last shake ends")
	WorldPropScatter.shake_clear()
